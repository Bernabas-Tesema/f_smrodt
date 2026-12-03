"""Endpoints the VSCU-100 firmware calls. Authenticated with the `X-Device-Key` header."""
import hmac

from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import serializers, status
from rest_framework.exceptions import AuthenticationFailed
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.devices.models import VSCUDevice
from apps.security_events.models import SecurityIncident

from .services import complete_command, ingest_telemetry, raise_incident


def authenticate_device(request) -> VSCUDevice:
    key = request.headers.get('X-Device-Key', '').strip()
    if len(key) < 16:
        raise AuthenticationFailed('Missing or invalid X-Device-Key header.')
    device = VSCUDevice.objects.select_related('vehicle').filter(api_key=key).first()
    if device is None or not hmac.compare_digest(device.api_key, key):
        raise AuthenticationFailed('Unknown device key.')
    return device


class DeviceView(APIView):
    authentication_classes = []
    permission_classes = [AllowAny]

    def get_authenticate_header(self, request):
        return 'X-Device-Key'  # makes auth failures 401, not 403

    def initial(self, request, *args, **kwargs):
        super().initial(request, *args, **kwargs)
        request.device = authenticate_device(request)


class TelemetrySerializer(serializers.Serializer):
    latitude = serializers.FloatField(required=False, min_value=-90, max_value=90)
    longitude = serializers.FloatField(required=False, min_value=-180, max_value=180)
    speed_kmh = serializers.FloatField(required=False, min_value=0, max_value=400)
    heading = serializers.FloatField(required=False, min_value=0, max_value=360)
    battery_voltage = serializers.FloatField(required=False, min_value=0, max_value=60)
    fuel_level = serializers.FloatField(required=False, min_value=0, max_value=100)
    odometer_km = serializers.FloatField(required=False, min_value=0)
    cabin_temp_c = serializers.FloatField(required=False, min_value=-60, max_value=100)
    engine_temp_c = serializers.FloatField(required=False, min_value=-60, max_value=200)
    tire_pressure_kpa = serializers.FloatField(required=False, min_value=0, max_value=1000)
    engine_running = serializers.BooleanField(required=False)
    battery_level = serializers.IntegerField(required=False, min_value=0, max_value=100)
    device_battery_voltage = serializers.FloatField(required=False, min_value=0, max_value=60)
    lte_signal_rssi = serializers.IntegerField(required=False)
    gnss_satellites = serializers.IntegerField(required=False, min_value=0)
    gnss_fix = serializers.CharField(required=False, max_length=10)
    mcu_temperature = serializers.FloatField(required=False)
    uptime_seconds = serializers.IntegerField(required=False, min_value=0)
    firmware_version = serializers.CharField(required=False, max_length=40)
    imu_status = serializers.CharField(required=False, max_length=20)


class TelemetryView(DeviceView):
    def post(self, request):
        s = TelemetrySerializer(data=request.data)
        s.is_valid(raise_exception=True)
        vehicle = ingest_telemetry(request.device, s.validated_data)
        pending = request.device.remote_commands.filter(status='queued').count()
        return Response({
            'ok': True,
            'paired': vehicle is not None,
            'pending_commands': pending,
            'server_time': timezone.now(),
        })


class DeviceEventSerializer(serializers.Serializer):
    event_type = serializers.ChoiceField(choices=SecurityIncident.EVENT_TYPE_CHOICES)
    severity = serializers.ChoiceField(choices=SecurityIncident.SEVERITY_CHOICES, default='moderate')
    description = serializers.CharField(max_length=2000)
    risk_score = serializers.IntegerField(required=False, min_value=0, max_value=100, default=50)
    latitude = serializers.FloatField(required=False)
    longitude = serializers.FloatField(required=False)
    telemetry = serializers.DictField(required=False)


class DeviceEventView(DeviceView):
    def post(self, request):
        if request.device.vehicle is None:
            return Response({'detail': 'Device is not paired with a vehicle.'},
                            status=status.HTTP_409_CONFLICT)
        s = DeviceEventSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = s.validated_data
        incident = raise_incident(
            request.device.vehicle, event_type=d['event_type'], severity=d['severity'],
            description=d['description'], risk_score=d['risk_score'],
            latitude=d.get('latitude'), longitude=d.get('longitude'), telemetry=d.get('telemetry'),
        )
        return Response({'id': str(incident.id)}, status=status.HTTP_201_CREATED)


class CommandPollView(DeviceView):
    """Returns queued commands and marks them dispatched."""

    @transaction.atomic
    def get(self, request):
        cmds = list(request.device.remote_commands.select_for_update()
                    .filter(status='queued').order_by('created_at')[:10])
        for c in cmds:
            c.status = 'dispatched'
            c.save(update_fields=['status', 'updated_at'])
        return Response([{
            'id': str(c.id), 'command': c.command_type, 'idempotency_key': c.idempotency_key,
            'payload': c.payload, 'issued_at': c.created_at,
        } for c in cmds])


class CommandAckSerializer(serializers.Serializer):
    status = serializers.ChoiceField(choices=['acknowledged', 'executed', 'failed'])
    result = serializers.CharField(required=False, allow_blank=True, max_length=2000)
    latency_ms = serializers.IntegerField(required=False, min_value=0)


class CommandAckView(DeviceView):
    def post(self, request, pk):
        cmd = get_object_or_404(request.device.remote_commands.select_related('vehicle'), pk=pk)
        s = CommandAckSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        complete_command(cmd, s.validated_data['status'], s.validated_data.get('result', ''),
                         s.validated_data.get('latency_ms'))
        return Response({'id': str(cmd.id), 'status': cmd.status})
