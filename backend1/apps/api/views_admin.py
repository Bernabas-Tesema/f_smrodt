"""Admin console endpoints (staff roles). Reads for all staff, writes for operators."""
from datetime import timedelta

from django.conf import settings
from django.contrib.auth import get_user_model
from django.db.models import Count, Q
from django.db.models.functions import TruncDate
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.models import UserProfile
from apps.audit_logs.models import AuditTrailRecord
from apps.commands.models import RemoteCommandLog
from apps.devices.models import VSCUDevice, generate_device_key
from apps.emergencies.models import EmergencyHospital, PostCrashLog
from apps.emergencies.pdf_export import render_post_crash_pdf
from apps.emergencies.services import ensure_default_hospitals
from apps.geofences.models import Geofence, VehicleGeofenceAssignment
from apps.security_events.models import SecurityIncident
from apps.vehicles.models import Vehicle

from .permissions import IsAdminRole, IsStaffRole
from .serializers import (
    AdminCommandCreateSerializer, AdminUserSerializer, AuditSerializer, CommandSerializer,
    DeviceSerializer, EmergencyHospitalSerializer, GeofenceSerializer, IncidentSerializer,
    IncidentUpdateSerializer, PostCrashLogSerializer,
    VehicleSerializer,
)
from .services import audit, create_command, set_incident_status

User = get_user_model()
OPEN_STATUSES = ('new', 'acknowledged', 'investigating')


def search(qs, request, *fields):
    term = request.query_params.get('search', '').strip()
    if not term:
        return qs
    q = Q()
    for f in fields:
        q |= Q(**{f'{f}__icontains': term})
    return qs.filter(q)


def filter_eq(qs, request, *fields):
    for f in fields:
        val = request.query_params.get(f)
        if val:
            qs = qs.filter(**{f: val})
    return qs


class DashboardView(APIView):
    permission_classes = [IsStaffRole]

    def get(self, request):
        now = timezone.now()
        online_after = now - timedelta(seconds=settings.DEVICE_OFFLINE_AFTER_SECONDS)
        incidents = SecurityIncident.objects.all()
        week_ago = (now - timedelta(days=6)).replace(hour=0, minute=0, second=0, microsecond=0)
        per_day = {
            row['day']: row['n'] for row in
            incidents.filter(occurred_at__gte=week_ago)
            .annotate(day=TruncDate('occurred_at')).values('day').annotate(n=Count('id'))
        }
        trend = []
        for i in range(7):
            d = (week_ago + timedelta(days=i)).date()
            trend.append({'date': d.isoformat(), 'incidents': per_day.get(d, 0)})

        by_type = list(incidents.filter(occurred_at__gte=now - timedelta(days=30))
                       .values('event_type').annotate(count=Count('id')).order_by('-count'))
        recent = incidents.select_related('vehicle', 'device').order_by('-occurred_at')[:8]
        fleet = Vehicle.objects.filter(last_latitude__isnull=False, last_longitude__isnull=False) \
            .values('id', 'plate_number', 'make', 'model', 'last_latitude', 'last_longitude',
                    'security_status', 'is_moving', 'current_speed')[:500]
        return Response({
            'vehicles': {
                'total': Vehicle.objects.count(),
                'moving': Vehicle.objects.filter(is_moving=True).count(),
                'immobilized': Vehicle.objects.filter(is_immobilized=True).count(),
                'critical': Vehicle.objects.filter(security_status='critical').count(),
            },
            'devices': {
                'total': VSCUDevice.objects.count(),
                'online': VSCUDevice.objects.filter(last_ping_at__gte=online_after).count(),
                'unpaired': VSCUDevice.objects.filter(vehicle__isnull=True).count(),
            },
            'incidents': {
                'open': incidents.filter(status__in=OPEN_STATUSES).count(),
                'critical_open': incidents.filter(status__in=OPEN_STATUSES, severity='critical').count(),
                'last_24h': incidents.filter(occurred_at__gte=now - timedelta(hours=24)).count(),
            },
            'commands_24h': RemoteCommandLog.objects.filter(created_at__gte=now - timedelta(hours=24)).count(),
            'owners': UserProfile.objects.filter(role='owner').count(),
            'trend': trend,
            'by_type': by_type,
            'recent_incidents': IncidentSerializer(recent, many=True).data,
            'fleet': [{
                'id': str(v['id']), 'plate_number': v['plate_number'],
                'name': f"{v['make']} {v['model']}".strip(),
                'latitude': v['last_latitude'], 'longitude': v['last_longitude'],
                'security_status': v['security_status'], 'is_moving': v['is_moving'],
                'speed': v['current_speed'],
            } for v in fleet],
        })


class AuditedModelViewSet(viewsets.ModelViewSet):
    permission_classes = [IsStaffRole]
    audit_label = 'RECORD'

    def _name(self, obj):
        return str(obj)

    def perform_create(self, serializer):
        obj = serializer.save()
        audit(self.request, f'{self.audit_label}_CREATED', self._name(obj))

    def perform_update(self, serializer):
        obj = serializer.save()
        audit(self.request, f'{self.audit_label}_UPDATED', self._name(obj))

    def perform_destroy(self, instance):
        name = self._name(instance)
        instance.delete()
        audit(self.request, f'{self.audit_label}_DELETED', name)


class VehicleViewSet(AuditedModelViewSet):
    serializer_class = VehicleSerializer
    audit_label = 'VEHICLE'

    def _name(self, obj):
        return f'Vehicle {obj.plate_number}'

    def get_queryset(self):
        qs = Vehicle.objects.select_related('vscu_device').order_by('plate_number')
        qs = filter_eq(qs, self.request, 'status', 'security_status')
        return search(qs, self.request, 'plate_number', 'vin', 'make', 'model', 'owner_name',
                      'owner_email')

    @action(detail=True, methods=['get'])
    def timeline(self, request, pk=None):
        v = self.get_object()
        return Response({
            'incidents': IncidentSerializer(v.security_incidents.order_by('-occurred_at')[:30],
                                            many=True).data,
            'commands': CommandSerializer(v.remote_commands.order_by('-created_at')[:30],
                                          many=True).data,
        })


class DeviceViewSet(AuditedModelViewSet):
    serializer_class = DeviceSerializer
    audit_label = 'DEVICE'

    def _name(self, obj):
        return f'Device {obj.serial_number}'

    def get_queryset(self):
        qs = VSCUDevice.objects.select_related('vehicle').order_by('serial_number')
        st = self.request.query_params.get('online')
        if st in ('true', 'false'):
            after = timezone.now() - timedelta(seconds=settings.DEVICE_OFFLINE_AFTER_SECONDS)
            qs = qs.filter(last_ping_at__gte=after) if st == 'true' else \
                qs.exclude(last_ping_at__gte=after)
        return search(qs, self.request, 'serial_number', 'imei', 'hardware_uid',
                      'vehicle__plate_number')

    def create(self, request, *args, **kwargs):
        resp = super().create(request, *args, **kwargs)
        # The device key is shown once, at provisioning time.
        resp.data['api_key'] = VSCUDevice.objects.get(pk=resp.data['id']).api_key
        return resp

    @action(detail=True, methods=['post'], url_path='regenerate-key',
            permission_classes=[IsAdminRole])
    def regenerate_key(self, request, pk=None):
        d = self.get_object()
        d.api_key = generate_device_key()
        d.save(update_fields=['api_key', 'updated_at'])
        audit(request, 'DEVICE_KEY_ROTATED', self._name(d))
        return Response({'id': str(d.id), 'api_key': d.api_key})


class IncidentViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin,
                      viewsets.GenericViewSet):
    permission_classes = [IsStaffRole]
    serializer_class = IncidentSerializer

    def get_queryset(self):
        qs = SecurityIncident.objects.select_related('vehicle', 'device').order_by('-occurred_at')
        st = self.request.query_params.get('status')
        if st == 'open':
            qs = qs.filter(status__in=OPEN_STATUSES)
        elif st:
            qs = qs.filter(status=st)
        qs = filter_eq(qs, self.request, 'severity', 'event_type', 'vehicle')
        return search(qs, self.request, 'vehicle__plate_number', 'description', 'location_name')

    def partial_update(self, request, pk=None):
        incident = self.get_object()
        s = IncidentUpdateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        set_incident_status(incident, s.validated_data['status'], request.user.email,
                            s.validated_data.get('notes', ''))
        audit(request, 'INCIDENT_STATUS', f'Incident {incident.id}',
              f'→ {s.validated_data["status"]}')
        return Response(IncidentSerializer(incident).data)

    @action(detail=True, methods=['get'])
    def history(self, request, pk=None):
        incident = self.get_object()
        return Response([{
            'from_status': r.from_status, 'to_status': r.to_status,
            'actor_email': r.actor_email, 'notes': r.notes, 'created_at': r.created_at,
        } for r in incident.resolution_logs.order_by('created_at')])


class CommandViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin,
                     mixins.CreateModelMixin, viewsets.GenericViewSet):
    permission_classes = [IsStaffRole]
    serializer_class = CommandSerializer

    def get_queryset(self):
        qs = RemoteCommandLog.objects.select_related('vehicle').order_by('-created_at')
        qs = filter_eq(qs, self.request, 'status', 'command_type', 'vehicle')
        return search(qs, self.request, 'vehicle__plate_number', 'issued_by')

    def create(self, request, *args, **kwargs):
        s = AdminCommandCreateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        cmd = create_command(s.validated_data['vehicle'], request.user,
                             s.validated_data['command_type'], request)
        return Response(CommandSerializer(cmd).data, status=status.HTTP_201_CREATED)


class GeofenceViewSet(AuditedModelViewSet):
    serializer_class = GeofenceSerializer
    audit_label = 'GEOFENCE'

    def _name(self, obj):
        return f'Geofence {obj.name}'

    def get_queryset(self):
        qs = Geofence.objects.prefetch_related('vehicle_assignments').order_by('name')
        qs = filter_eq(qs, self.request, 'status', 'fence_type')
        return search(qs, self.request, 'name')

    @action(detail=True, methods=['post'])
    def assign(self, request, pk=None):
        """Body: {"vehicles": [ids]} — replaces the zone's vehicle list."""
        fence = self.get_object()
        ids = request.data.get('vehicles', [])
        if not isinstance(ids, list):
            return Response({'vehicles': ['Send a list of vehicle ids.']},
                            status=status.HTTP_400_BAD_REQUEST)
        vehicles = list(Vehicle.objects.filter(pk__in=ids))
        fence.vehicle_assignments.exclude(vehicle__in=vehicles).update(is_active=False)
        for v in vehicles:
            VehicleGeofenceAssignment.objects.update_or_create(
                geofence=fence, vehicle=v, defaults={'is_active': True})
        audit(request, 'GEOFENCE_ASSIGNED', self._name(fence), f'{len(vehicles)} vehicles')
        fence.refresh_from_db()
        return Response(GeofenceSerializer(fence).data)


class UserViewSet(AuditedModelViewSet):
    permission_classes = [IsAdminRole]
    serializer_class = AdminUserSerializer
    audit_label = 'USER'

    def _name(self, obj):
        return f'User {obj.email}'

    def get_queryset(self):
        qs = User.objects.select_related('profile').order_by('-date_joined')
        role = self.request.query_params.get('role')
        if role == 'staff':
            qs = qs.filter(profile__role__in=UserProfile.STAFF_ROLES)
        elif role:
            qs = qs.filter(profile__role=role)
        return search(qs, self.request, 'email', 'profile__full_name', 'profile__phone')

    def perform_destroy(self, instance):
        if instance == self.request.user:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({'detail': 'You cannot delete your own account.'})
        UserProfile.objects.filter(user=instance).delete()
        super().perform_destroy(instance)


class AuditViewSet(mixins.ListModelMixin, viewsets.GenericViewSet):
    permission_classes = [IsStaffRole]
    serializer_class = AuditSerializer

    def get_queryset(self):
        qs = AuditTrailRecord.objects.order_by('-timestamp')
        qs = filter_eq(qs, self.request, 'status')
        return search(qs, self.request, 'actor_email', 'action', 'target_resource', 'details')


class AdminNearbyEmergencyView(APIView):
    """Nearby hospitals and police stations around a device/SOS coordinate for admin maps."""
    permission_classes = [IsStaffRole]

    def get(self, request):
        from apps.ai_engine.incident_analysis import fetch_nearby_emergency_services
        try:
            lat = float(request.query_params['lat'])
            lng = float(request.query_params['lng'])
        except (KeyError, TypeError, ValueError):
            return Response({'detail': 'lat and lng query parameters are required.'}, status=400)
        return Response(fetch_nearby_emergency_services(lat, lng))


class EmergencyHospitalViewSet(AuditedModelViewSet):
    """Manage hospitals, clinics, and police stations with phone numbers."""
    serializer_class = EmergencyHospitalSerializer
    audit_label = 'HOSPITAL'

    def get_queryset(self):
        ensure_default_hospitals()
        qs = EmergencyHospital.objects.order_by('facility_type', 'name')
        ftype = self.request.query_params.get('facility_type')
        if ftype and ftype != 'all':
            qs = qs.filter(facility_type=ftype)
        return search(qs, self.request, 'name', 'phone', 'address')


class PostCrashLogViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin,
                          mixins.UpdateModelMixin, viewsets.GenericViewSet):
    """Dedicated registry of all post-crash & SOS emergency logs."""
    permission_classes = [IsStaffRole]
    serializer_class = PostCrashLogSerializer

    def get_queryset(self):
        qs = PostCrashLog.objects.order_by('-occurred_at')
        etype = self.request.query_params.get('event_type')
        if etype and etype != 'all':
            qs = qs.filter(event_type=etype)
        return search(qs, self.request, 'vehicle_plate', 'owner_name', 'nearest_hospital_name', 'notes')


class PostCrashLogPdfView(APIView):
    """Downloads a PDF report for one post-crash log or all logs."""
    permission_classes = [IsStaffRole]

    def get(self, request, pk=None):
        from django.http import HttpResponse
        if pk is not None:
            log = PostCrashLog.objects.filter(pk=pk).first()
            if log is None:
                return Response({'detail': 'Post-crash log not found.'}, status=404)
            pdf = render_post_crash_pdf([log], title=f'SMROD Post-Crash Report - {log.vehicle_plate}')
            filename = f'post-crash-{log.vehicle_plate}-{str(log.id)[:8]}.pdf'
        else:
            logs = PostCrashLog.objects.order_by('-occurred_at')[:100]
            pdf = render_post_crash_pdf(logs, title='SMROD Fleet Post-Crash Logs Registry')
            filename = 'smrod-post-crash-logs.pdf'

        resp = HttpResponse(pdf, content_type='application/pdf')
        resp['Content-Disposition'] = f'attachment; filename="{filename}"'
        return resp
