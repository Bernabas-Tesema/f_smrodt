from django.contrib.auth import get_user_model
from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers

from apps.accounts.models import UserProfile
from apps.audit_logs.models import AuditTrailRecord
from apps.commands.models import RemoteCommandLog
from apps.devices.models import VSCUDevice
from apps.geofences.models import Geofence
from apps.security_events.models import SecurityIncident
from apps.vehicles.models import Vehicle

from .services import device_is_online, get_profile

User = get_user_model()


# --------------------------------------------------------------------- auth

class UserSerializer(serializers.Serializer):
    """The signed-in user, as returned by login / register / me."""

    def to_representation(self, user):
        p = get_profile(user)
        return {
            'id': user.id,
            'email': p.email,
            'full_name': p.full_name,
            'phone': p.phone,
            'role': p.role if not user.is_superuser else 'super_admin',
            'is_staff_role': user.is_superuser or p.role in UserProfile.STAFF_ROLES,
            'date_joined': user.date_joined,
        }


class RegisterSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True, min_length=8)
    full_name = serializers.CharField(max_length=120)
    phone = serializers.CharField(max_length=30, required=False, allow_blank=True)

    def validate_email(self, value):
        value = value.strip().lower()
        if User.objects.filter(email__iexact=value).exists() or \
                UserProfile.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError('An account with this email already exists.')
        return value

    def validate_password(self, value):
        validate_password(value)
        return value


class LoginSerializer(serializers.Serializer):
    email = serializers.CharField(max_length=254)  # email or phone number
    password = serializers.CharField(write_only=True)


class ProfileUpdateSerializer(serializers.Serializer):
    full_name = serializers.CharField(max_length=120, required=False)
    phone = serializers.CharField(max_length=30, required=False, allow_blank=True)


class ChangePasswordSerializer(serializers.Serializer):
    old_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True, min_length=8)

    def validate_new_password(self, value):
        validate_password(value, self.context['request'].user)
        return value


class PasswordResetConfirmSerializer(serializers.Serializer):
    uid = serializers.CharField()
    token = serializers.CharField()
    new_password = serializers.CharField(write_only=True, min_length=8)

    def validate_new_password(self, value):
        validate_password(value)
        return value


# ------------------------------------------------------------------ domain

class DeviceSerializer(serializers.ModelSerializer):
    online = serializers.SerializerMethodField()
    vehicle_plate = serializers.CharField(source='vehicle.plate_number', read_only=True, default=None)

    class Meta:
        model = VSCUDevice
        fields = [
            'id', 'serial_number', 'imei', 'hardware_uid', 'mac_address', 'vehicle',
            'vehicle_plate', 'connection_status', 'online', 'firmware_version', 'battery_level',
            'battery_voltage', 'lte_signal_rssi', 'lte_operator', 'gnss_satellites', 'gnss_fix',
            'imu_status', 'last_ping_at', 'mcu_temperature', 'uptime_seconds', 'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'last_ping_at', 'created_at', 'updated_at', 'connection_status']

    def get_online(self, obj):
        return device_is_online(obj)


class DeviceSummarySerializer(serializers.ModelSerializer):
    online = serializers.SerializerMethodField()

    class Meta:
        model = VSCUDevice
        fields = ['id', 'serial_number', 'firmware_version', 'battery_level', 'lte_signal_rssi',
                  'gnss_satellites', 'last_ping_at', 'online']

    def get_online(self, obj):
        return device_is_online(obj)


class VehicleSerializer(serializers.ModelSerializer):
    device = serializers.SerializerMethodField()
    latitude = serializers.FloatField(source='last_latitude', required=False, allow_null=True)
    longitude = serializers.FloatField(source='last_longitude', required=False, allow_null=True)
    owner_id = serializers.PrimaryKeyRelatedField(
        source='owner', queryset=User.objects.all(), required=False, allow_null=True)

    class Meta:
        model = Vehicle
        fields = [
            'id', 'plate_number', 'vin', 'make', 'model', 'year', 'color',
            'owner_id', 'owner_name', 'owner_email', 'owner_phone',
            'status', 'security_status', 'is_immobilized', 'current_speed', 'is_moving',
            'heading', 'latitude', 'longitude', 'last_telemetry_at', 'battery_voltage',
            'fuel_level', 'odometer_km', 'cabin_temp_c', 'engine_temp_c', 'tire_pressure_kpa',
            'engine_running', 'device', 'created_at', 'updated_at',
        ]
        read_only_fields = [
            'id', 'is_immobilized', 'engine_running', 'current_speed', 'is_moving', 'heading', 'last_telemetry_at',
            'created_at', 'updated_at',
        ]

    def get_device(self, obj):
        d = getattr(obj, 'vscu_device', None)
        return DeviceSummarySerializer(d).data if d else None


class IncidentSerializer(serializers.ModelSerializer):
    vehicle_plate = serializers.CharField(source='vehicle.plate_number', read_only=True)
    device_serial = serializers.CharField(source='device.serial_number', read_only=True, default=None)

    class Meta:
        model = SecurityIncident
        fields = [
            'id', 'vehicle', 'vehicle_plate', 'device', 'device_serial', 'event_type', 'severity',
            'status', 'risk_score', 'latitude', 'longitude', 'location_name', 'description',
            'assigned_operator', 'resolution_notes', 'telemetry_snapshot', 'occurred_at',
            'created_at', 'updated_at',
        ]
        read_only_fields = fields


class IncidentUpdateSerializer(serializers.Serializer):
    status = serializers.ChoiceField(choices=SecurityIncident.STATUS_CHOICES)
    notes = serializers.CharField(required=False, allow_blank=True)


class CommandSerializer(serializers.ModelSerializer):
    vehicle_plate = serializers.CharField(source='vehicle.plate_number', read_only=True)

    class Meta:
        model = RemoteCommandLog
        fields = [
            'id', 'vehicle', 'vehicle_plate', 'command_type', 'status', 'issued_by',
            'operator_role', 'safety_check_passed', 'delivery_latency_ms', 'execution_result',
            'created_at', 'updated_at',
        ]
        read_only_fields = fields


class CommandCreateSerializer(serializers.Serializer):
    command_type = serializers.ChoiceField(choices=RemoteCommandLog.COMMAND_TYPE_CHOICES)


class AdminCommandCreateSerializer(CommandCreateSerializer):
    vehicle = serializers.PrimaryKeyRelatedField(queryset=Vehicle.objects.all())


class GeofenceSerializer(serializers.ModelSerializer):
    vehicles = serializers.SerializerMethodField()

    class Meta:
        model = Geofence
        fields = [
            'id', 'name', 'fence_type', 'status', 'center_lat', 'center_lng', 'radius_meters',
            'polygon_coordinates', 'speed_limit_kmh', 'breach_count_24h', 'vehicles',
            'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'breach_count_24h', 'vehicles', 'created_at', 'updated_at']

    def get_vehicles(self, obj):
        return [str(a.vehicle_id) for a in obj.vehicle_assignments.all() if a.is_active]

    def validate(self, attrs):
        fence_type = attrs.get('fence_type', getattr(self.instance, 'fence_type', 'circle'))
        radius = attrs.get('radius_meters', getattr(self.instance, 'radius_meters', None))
        if fence_type == 'circle' and not radius:
            raise serializers.ValidationError({'radius_meters': 'Circle geofences need a radius.'})
        return attrs


class AuditSerializer(serializers.ModelSerializer):
    class Meta:
        model = AuditTrailRecord
        fields = ['id', 'timestamp', 'actor_email', 'actor_role', 'action', 'target_resource',
                  'ip_address', 'status', 'details']
        read_only_fields = fields


class AdminUserSerializer(serializers.ModelSerializer):
    """User management in the admin console."""

    full_name = serializers.CharField(source='profile.full_name', required=False)
    phone = serializers.CharField(source='profile.phone', required=False, allow_blank=True)
    role = serializers.ChoiceField(source='profile.role', choices=UserProfile.ROLE_CHOICES,
                                   required=False)
    department = serializers.CharField(source='profile.department', required=False,
                                       allow_blank=True)
    password = serializers.CharField(write_only=True, required=False, min_length=8)
    vehicle_count = serializers.IntegerField(source='vehicles.count', read_only=True)

    class Meta:
        model = User
        fields = ['id', 'email', 'full_name', 'phone', 'role', 'department', 'is_active',
                  'password', 'last_login', 'date_joined', 'vehicle_count']
        read_only_fields = ['id', 'last_login', 'date_joined']

    def validate_email(self, value):
        value = value.strip().lower()
        qs = User.objects.filter(email__iexact=value)
        if self.instance is not None:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError('Email already in use.')
        return value

    def create(self, validated):
        profile_data = validated.pop('profile', {})
        password = validated.pop('password', None)
        if not password:
            raise serializers.ValidationError({'password': 'Password is required.'})
        user = User.objects.create_user(
            username=validated['email'], email=validated['email'], password=password,
            is_active=validated.get('is_active', True),
        )
        UserProfile.objects.create(
            user=user, email=user.email,
            full_name=profile_data.get('full_name', user.email.split('@')[0]),
            phone=profile_data.get('phone', ''),
            role=profile_data.get('role', 'viewer'),
            department=profile_data.get('department', ''),
        )
        return user

    def update(self, user, validated):
        profile_data = validated.pop('profile', {})
        password = validated.pop('password', None)
        for k, v in validated.items():
            setattr(user, k, v)
        if 'email' in validated:
            user.username = validated['email']
        if password:
            user.set_password(password)
        user.save()
        profile = get_profile(user)
        for k, v in profile_data.items():
            setattr(profile, k, v)
        profile.email = user.email
        profile.is_active = user.is_active
        profile.save()
        return user


class EmergencyHospitalSerializer(serializers.ModelSerializer):
    class Meta:
        from apps.emergencies.models import EmergencyHospital
        model = EmergencyHospital
        fields = [
            'id', 'name', 'facility_type', 'phone', 'latitude', 'longitude',
            'address', 'is_active', 'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']


class PostCrashLogSerializer(serializers.ModelSerializer):
    class Meta:
        from apps.emergencies.models import PostCrashLog
        model = PostCrashLog
        fields = [
            'id', 'incident', 'vehicle', 'vehicle_plate', 'device_serial',
            'owner_name', 'owner_phone', 'event_type', 'severity',
            'latitude', 'longitude', 'location_name',
            'nearest_hospital_name', 'nearest_hospital_phone', 'hospital_distance_km',
            'call_status', 'sms_status', 'sms_message', 'telemetry_snapshot',
            'notes', 'occurred_at', 'created_at',
        ]
        read_only_fields = ['id', 'created_at']
