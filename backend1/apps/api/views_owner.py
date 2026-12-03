"""Owner (mobile app) endpoints. Every query is scoped to the signed-in user's vehicle."""
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import serializers, status
from rest_framework.exceptions import NotFound
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.ai_engine.serializers import VehicleRiskScoreSerializer
from apps.ai_engine.services.intelligence_service import AIIntelligenceService
from apps.ai_engine.services.risk_scoring import RiskScoringEngine
from apps.devices.models import VSCUDevice
from apps.emergencies.models import EmergencyIncident
from apps.geofences.models import Geofence, VehicleGeofenceAssignment

from .serializers import (
    CommandCreateSerializer, CommandSerializer, GeofenceSerializer, IncidentSerializer,
    IncidentUpdateSerializer, VehicleSerializer,
)
from .services import (
    audit, create_command, device_is_online, get_profile, owner_vehicle, pair_device,
    raise_incident, set_incident_status, vehicle_geofences,
)

OPEN_STATUSES = ('new', 'acknowledged', 'investigating')


def require_vehicle(user):
    v = owner_vehicle(user)
    if v is None:
        raise NotFound('No vehicle is paired with this account yet.')
    return v


def risk_payload(vehicle):
    return VehicleRiskScoreSerializer(RiskScoringEngine.calculate_vehicle_risk(vehicle)).data


class OwnerView(APIView):
    permission_classes = [IsAuthenticated]


class MyVehicleView(OwnerView):
    def get(self, request):
        v = owner_vehicle(request.user)
        return Response(VehicleSerializer(v).data if v else None)

    def patch(self, request):
        v = require_vehicle(request.user)
        allowed = {k: request.data[k] for k in ('make', 'model', 'year', 'color')
                   if k in request.data}
        s = VehicleSerializer(v, data=allowed, partial=True)
        s.is_valid(raise_exception=True)
        s.save()
        return Response(s.data)


class PairSerializer(serializers.Serializer):
    serial_number = serializers.CharField(max_length=64)
    plate_number = serializers.CharField(max_length=20)
    make = serializers.CharField(max_length=60)
    model = serializers.CharField(max_length=60)


class PairDeviceView(OwnerView):
    def post(self, request):
        s = PairSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        vehicle = pair_device(request.user, **s.validated_data)
        audit(request, 'DEVICE_PAIRED', f'Vehicle {vehicle.plate_number}',
              f'Device {s.validated_data["serial_number"]}')
        vehicle.refresh_from_db()
        return Response(VehicleSerializer(vehicle).data, status=status.HTTP_201_CREATED)


class DeviceLookupView(OwnerView):
    """Checks a device ID from the label before pairing."""

    def get(self, request):
        serial = request.query_params.get('serial', '').strip()
        if not serial:
            return Response({'serial': ['Enter the device ID.']}, status=status.HTTP_400_BAD_REQUEST)
        d = VSCUDevice.objects.select_related('vehicle').filter(serial_number__iexact=serial).first()
        if d is None:
            return Response({'found': False})
        v = d.vehicle
        return Response({
            'found': True,
            'serial_number': d.serial_number,
            'firmware_version': d.firmware_version,
            'online': device_is_online(d),
            'linked_to_other_account': bool(v and v.owner_id and v.owner_id != request.user.id),
            'vehicle': None if v is None else {
                'plate_number': v.plate_number, 'make': v.make, 'model': v.model,
            },
        })


class LiveView(OwnerView):
    """One poll for the whole app: vehicle, recent events and commands, geofences, risk."""

    def get(self, request):
        v = owner_vehicle(request.user)
        if v is None:
            return Response({'vehicle': None, 'events': [], 'commands': [], 'geofences': [],
                             'risk': None, 'server_time': timezone.now()})
        events = v.security_incidents.select_related('vehicle', 'device').order_by('-occurred_at')[:50]
        commands = v.remote_commands.select_related('vehicle').order_by('-created_at')[:30]
        fences = vehicle_geofences(v).prefetch_related('vehicle_assignments')
        return Response({
            'vehicle': VehicleSerializer(v).data,
            'events': IncidentSerializer(events, many=True).data,
            'commands': CommandSerializer(commands, many=True).data,
            'geofences': GeofenceSerializer(fences, many=True).data,
            'risk': risk_payload(v),
            'server_time': timezone.now(),
        })


class MyEventsView(OwnerView):
    def get(self, request):
        v = require_vehicle(request.user)
        qs = v.security_incidents.select_related('vehicle', 'device').order_by('-occurred_at')
        st = request.query_params.get('status')
        if st == 'open':
            qs = qs.filter(status__in=OPEN_STATUSES)
        elif st:
            qs = qs.filter(status=st)
        return Response(IncidentSerializer(qs[:200], many=True).data)


class MyEventDetailView(OwnerView):
    def _get(self, request, pk):
        v = require_vehicle(request.user)
        return get_object_or_404(v.security_incidents.all(), pk=pk)

    def get(self, request, pk):
        return Response(IncidentSerializer(self._get(request, pk)).data)

    def patch(self, request, pk):
        incident = self._get(request, pk)
        s = IncidentUpdateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        set_incident_status(incident, s.validated_data['status'], request.user.email,
                            s.validated_data.get('notes', ''))
        return Response(IncidentSerializer(incident).data)


class MarkAllReadView(OwnerView):
    def post(self, request):
        v = require_vehicle(request.user)
        n = v.security_incidents.filter(status='new').update(status='acknowledged')
        return Response({'updated': n})


class AnalyzeEventView(OwnerView):
    def post(self, request, pk):
        v = require_vehicle(request.user)
        incident = get_object_or_404(v.security_incidents.all(), pk=pk)
        result = AIIntelligenceService.execute_with_failover(
            'generate_incident_summary',
            event_data={
                'id': str(incident.id),
                'eventType': incident.event_type,
                'severity': incident.severity,
                'description': incident.description,
                'vehiclePlate': v.plate_number,
                'occurredAt': incident.occurred_at.isoformat(),
                'telemetry': incident.telemetry_snapshot,
            },
        )
        return Response(result)


class SosView(OwnerView):
    def post(self, request):
        v = require_vehicle(request.user)
        lat = request.data.get('latitude')
        lng = request.data.get('longitude')
        incident = raise_incident(
            v, event_type='sos_emergency', severity='critical', risk_score=95,
            description=str(request.data.get('message') or 'SOS triggered by the owner from the mobile app.'),
            latitude=float(lat) if lat is not None else None,
            longitude=float(lng) if lng is not None else None,
        )
        EmergencyIncident.objects.create(
            title=f'SOS – {v.plate_number}', description=incident.description,
            severity='critical', triggered_by=request.user.email,
            related_vehicle=v, related_security_event=incident,
        )
        audit(request, 'SOS_TRIGGERED', f'Vehicle {v.plate_number}')
        return Response(IncidentSerializer(incident).data, status=status.HTTP_201_CREATED)


class MyCommandsView(OwnerView):
    def get(self, request):
        v = require_vehicle(request.user)
        qs = v.remote_commands.select_related('vehicle').order_by('-created_at')[:100]
        return Response(CommandSerializer(qs, many=True).data)

    def post(self, request):
        v = require_vehicle(request.user)
        s = CommandCreateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        if s.validated_data['command_type'] == 'reboot_device':
            return Response({'detail': 'Only SMROD operators can reboot a device.'},
                            status=status.HTTP_403_FORBIDDEN)
        cmd = create_command(v, request.user, s.validated_data['command_type'], request)
        return Response(CommandSerializer(cmd).data, status=status.HTTP_201_CREATED)


class MyGeofencesView(OwnerView):
    def get(self, request):
        v = require_vehicle(request.user)
        fences = vehicle_geofences(v).prefetch_related('vehicle_assignments')
        return Response(GeofenceSerializer(fences, many=True).data)

    def post(self, request):
        v = require_vehicle(request.user)
        data = {**request.data, 'fence_type': 'circle'}
        s = GeofenceSerializer(data=data)
        s.is_valid(raise_exception=True)
        fence = s.save()
        VehicleGeofenceAssignment.objects.create(geofence=fence, vehicle=v)
        audit(request, 'GEOFENCE_CREATED', f'Geofence {fence.name}', f'Vehicle {v.plate_number}')
        return Response(GeofenceSerializer(fence).data, status=status.HTTP_201_CREATED)


class MyGeofenceDetailView(OwnerView):
    def _get(self, request, pk):
        v = require_vehicle(request.user)
        fence = get_object_or_404(Geofence, pk=pk, vehicle_assignments__vehicle=v)
        # Owners may only change zones that belong to their vehicle alone.
        shared = fence.vehicle_assignments.filter(~Q(vehicle=v)).exists()
        return fence, shared

    def patch(self, request, pk):
        fence, shared = self._get(request, pk)
        if shared:
            return Response({'detail': 'This zone is managed by SMROD operations.'},
                            status=status.HTTP_403_FORBIDDEN)
        allowed = {k: request.data[k] for k in
                   ('name', 'status', 'center_lat', 'center_lng', 'radius_meters', 'speed_limit_kmh')
                   if k in request.data}
        s = GeofenceSerializer(fence, data=allowed, partial=True)
        s.is_valid(raise_exception=True)
        s.save()
        return Response(s.data)

    def delete(self, request, pk):
        fence, shared = self._get(request, pk)
        if shared:
            return Response({'detail': 'This zone is managed by SMROD operations.'},
                            status=status.HTTP_403_FORBIDDEN)
        fence.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


class MyRiskView(OwnerView):
    def get(self, request):
        return Response(risk_payload(require_vehicle(request.user)))


class ProfileSummaryView(OwnerView):
    """Counts for the profile page."""

    def get(self, request):
        v = owner_vehicle(request.user)
        p = get_profile(request.user)
        return Response({
            'vehicles': request.user.vehicles.count(),
            'commands': v.remote_commands.count() if v else 0,
            'open_incidents': v.security_incidents.filter(status__in=OPEN_STATUSES).count() if v else 0,
            'member_since': request.user.date_joined,
            'role': p.role,
        })
