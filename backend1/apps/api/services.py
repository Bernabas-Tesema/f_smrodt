"""Domain services shared by the owner, admin and device APIs."""
from __future__ import annotations

import math
import uuid

from django.conf import settings
from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.accounts.models import UserProfile
from apps.audit_logs.models import AuditTrailRecord
from apps.commands.models import BiometricStartRequest, RemoteCommandLog
from apps.devices.models import VSCUDevice
from apps.geofences.models import Geofence, GeofenceBreachLog
from apps.security_events.models import IncidentResolutionLog, SecurityIncident
from apps.vehicles.models import Vehicle

from .permissions import role_of

SPEED_GATE_KMH = 5.0


# ----------------------------------------------------------------- profiles

def get_profile(user) -> UserProfile:
    """Returns the user's profile, creating one for legacy / superusers."""
    profile = getattr(user, 'profile', None)
    if profile is not None:
        return profile
    profile = UserProfile.objects.filter(email__iexact=user.email).first() if user.email else None
    if profile is not None:
        profile.user = user
        profile.save(update_fields=['user'])
        return profile
    return UserProfile.objects.create(
        user=user,
        email=user.email or f'{user.username}@local',
        full_name=user.get_full_name() or user.username,
        role='super_admin' if user.is_superuser else ('admin' if user.is_staff else 'owner'),
    )


def client_ip(request):
    if request is None:
        return None
    fwd = request.META.get('HTTP_X_FORWARDED_FOR')
    return (fwd.split(',')[0].strip() if fwd else request.META.get('REMOTE_ADDR')) or None


def audit(request, action: str, target: str, details: str = '', status: str = 'success', actor=None):
    user = actor or (request.user if request is not None else None)
    email = getattr(user, 'email', '') or 'system@smrod.local'
    AuditTrailRecord.objects.create(
        actor_email=email,
        actor_role=role_of(user) if user is not None else 'system',
        action=action,
        target_resource=target,
        ip_address=client_ip(request),
        status=status,
        details=details,
    )


# ------------------------------------------------------------------ devices

def device_is_online(device: VSCUDevice) -> bool:
    if device.last_ping_at is None:
        return False
    age = (timezone.now() - device.last_ping_at).total_seconds()
    return age <= settings.DEVICE_OFFLINE_AFTER_SECONDS


def owner_vehicle(user) -> Vehicle | None:
    return (
        Vehicle.objects.select_related('vscu_device')
        .filter(owner=user)
        .order_by('-updated_at')
        .first()
    )


@transaction.atomic
def pair_device(user, *, serial_number: str, plate_number: str, make: str, model: str) -> Vehicle:
    """Links a provisioned VSCU-100 to the owner and their vehicle."""
    device = (
        VSCUDevice.objects.select_for_update()
        .select_related('vehicle')
        .filter(serial_number__iexact=serial_number.strip())
        .first()
    )
    if device is None:
        raise ValidationError({'serial_number': 'Unknown device. Check the ID on the device label.'})

    vehicle = device.vehicle
    if vehicle is not None and vehicle.owner_id and vehicle.owner_id != user.id:
        raise ValidationError(
            {'serial_number': 'This device is linked to another account. Contact SMROD support.'}
        )

    plate = plate_number.strip().upper()
    clash = Vehicle.objects.filter(plate_number__iexact=plate)
    if vehicle is not None:
        clash = clash.exclude(pk=vehicle.pk)
    clash = clash.first()
    if clash is not None and clash.owner_id and clash.owner_id != user.id:
        raise ValidationError({'plate_number': 'This plate is registered to another account.'})

    profile = get_profile(user)
    if vehicle is None:
        vehicle = clash or Vehicle(plate_number=plate)
    vehicle.plate_number = plate
    vehicle.make = make.strip()
    vehicle.model = model.strip()
    vehicle.owner = user
    vehicle.owner_name = profile.full_name
    vehicle.owner_email = profile.email
    vehicle.owner_phone = profile.phone
    vehicle.save()

    if device.vehicle_id != vehicle.id:
        # One device per vehicle: release any other device bound to this vehicle.
        VSCUDevice.objects.filter(vehicle=vehicle).exclude(pk=device.pk).update(vehicle=None)
        device.vehicle = vehicle
        device.save(update_fields=['vehicle', 'updated_at'])
    return vehicle


# ----------------------------------------------------------------- commands

def create_command(vehicle: Vehicle, user, command_type: str, request=None) -> RemoteCommandLog:
    valid = dict(RemoteCommandLog.COMMAND_TYPE_CHOICES)
    if command_type not in valid:
        raise ValidationError({'command_type': f'Unknown command. Use one of: {", ".join(valid)}.'})
    device = getattr(vehicle, 'vscu_device', None)
    if device is None:
        raise ValidationError({'detail': 'This vehicle has no VSCU-100 device paired.'})
    if command_type == 'immobilize' and vehicle.current_speed > SPEED_GATE_KMH:
        raise ValidationError({
            'detail': f'Safety gate: vehicle is moving at {vehicle.current_speed:.0f} km/h. '
                      f'It must be below {SPEED_GATE_KMH:.0f} km/h to immobilize.'
        })
    if command_type == 'start_engine' and vehicle.is_immobilized:
        raise ValidationError({
            'detail': 'The engine is immobilized. Release the immobilizer before starting it.'
        })

    cmd = RemoteCommandLog.objects.create(
        idempotency_key=f'{command_type}-{uuid.uuid4().hex}',
        vehicle=vehicle,
        device=device,
        command_type=command_type,
        status='queued',
        issued_by=getattr(user, 'email', '') or 'system',
        operator_role=role_of(user),
        safety_check_passed=True,
        mqtt_topic=f'smrod/v1/devices/{device.hardware_uid}/cmd',
        payload={'command': command_type, 'speed_at_dispatch_kmh': vehicle.current_speed},
    )
    audit(request, f'COMMAND_{command_type.upper()}', f'Vehicle {vehicle.plate_number}',
          f'Command {cmd.id} queued for device {device.serial_number}', actor=user)
    return cmd


def complete_command(cmd: RemoteCommandLog, status: str, result: str = '', latency_ms=None):
    """Device acknowledgement: marks the command and applies its effect."""
    if status not in ('acknowledged', 'executed', 'failed'):
        raise ValidationError({'status': 'Use acknowledged, executed or failed.'})
    cmd.status = status
    cmd.execution_result = result or cmd.execution_result
    if latency_ms is not None:
        cmd.delivery_latency_ms = max(0, int(latency_ms))
    cmd.save(update_fields=['status', 'execution_result', 'delivery_latency_ms', 'updated_at'])
    if status == 'executed' and cmd.command_type in ('immobilize', 'mobilize'):
        v = cmd.vehicle
        v.is_immobilized = cmd.command_type == 'immobilize'
        if v.is_immobilized:
            v.current_speed = 0
            v.engine_running = False
        v.save(update_fields=['is_immobilized', 'current_speed', 'engine_running', 'updated_at'])
    elif status == 'executed' and cmd.command_type == 'start_engine':
        v = cmd.vehicle
        v.engine_running = True
        v.save(update_fields=['engine_running', 'updated_at'])
    return cmd


# ------------------------------------------------- biometric start auth

def key_is_authorized(vehicle: Vehicle, key_holder_id: str) -> bool:
    """True when the key fob / holder ID is registered for this vehicle or matches the owner."""
    key = (key_holder_id or '').strip()
    if not key:
        return False
    allowed = {str(x).strip() for x in (vehicle.authorized_key_ids or []) if str(x).strip()}
    if key in allowed:
        return True
    emails = {
        (vehicle.owner_email or '').strip().lower(),
        (getattr(vehicle.owner, 'email', '') or '').strip().lower() if vehicle.owner_id else '',
    }
    return key.lower() in emails and bool(key)


def expire_stale_start_requests(vehicle: Vehicle | None = None) -> int:
    """Marks overdue pending start-auth requests as expired. Returns how many changed."""
    now = timezone.now()
    qs = BiometricStartRequest.objects.filter(status='pending', expires_at__lt=now)
    if vehicle is not None:
        qs = qs.filter(vehicle=vehicle)
    return qs.update(status='expired', decided_at=now, denial_reason='Request expired')


def start_auth_payload(req: BiometricStartRequest) -> dict:
    return {
        'id': str(req.id),
        'status': req.status,
        'key_holder_id': req.key_holder_id,
        'vehicle_id': str(req.vehicle_id),
        'plate_number': req.vehicle.plate_number if req.vehicle_id else None,
        'expires_at': req.expires_at,
        'created_at': req.created_at,
        'decided_at': req.decided_at,
        'biometric_method': req.biometric_method,
        'denial_reason': req.denial_reason,
        'start_command_id': str(req.start_command_id) if req.start_command_id else None,
        'seconds_remaining': max(
            0, int((req.expires_at - timezone.now()).total_seconds()),
        ) if req.status == 'pending' else 0,
    }


def create_biometric_start_request(device: VSCUDevice, *, key_holder_id: str,
                                   request=None) -> BiometricStartRequest:
    """Device reports a key-start attempt; creates a pending owner biometric challenge."""
    vehicle = device.vehicle
    if vehicle is None or vehicle.owner_id is None:
        raise ValidationError({'detail': 'Device is not paired with an owned vehicle.'})

    key = (key_holder_id or '').strip()
    if not key:
        raise ValidationError({'key_holder_id': 'Provide the key fob / key-holder identifier.'})

    expire_stale_start_requests(vehicle)

    if not key_is_authorized(vehicle, key):
        # Persist the security event outside any atomic block that would roll back.
        raise_incident(
            vehicle,
            event_type='unauthorized_start',
            severity='high',
            risk_score=75,
            description=f'Key start denied: unrecognized key holder "{key}".',
            telemetry={'key_holder_id': key, 'device': device.serial_number},
        )
        audit(request, 'BIOMETRIC_START_UNAUTHORIZED_KEY', f'Vehicle {vehicle.plate_number}',
              f'Unrecognized key_holder_id={key}', status='failure')
        raise ValidationError({
            'detail': 'Key holder is not authorized for this vehicle.',
            'key_authorized': False,
        })

    if vehicle.is_immobilized:
        raise ValidationError({
            'detail': 'The engine is immobilized. Release the immobilizer before starting it.',
        })

    with transaction.atomic():
        existing = (
            BiometricStartRequest.objects.select_for_update()
            .filter(vehicle=vehicle, status='pending')
            .order_by('-created_at')
            .first()
        )
        if existing is not None:
            if existing.key_holder_id == key:
                return existing
            raise ValidationError({
                'detail': 'A start authorization is already pending for this vehicle.',
                'id': str(existing.id),
            })

        ttl = getattr(settings, 'BIOMETRIC_START_TTL_SECONDS', 90)
        req = BiometricStartRequest.objects.create(
            vehicle=vehicle,
            device=device,
            owner=vehicle.owner,
            key_holder_id=key,
            status='pending',
            expires_at=timezone.now() + timezone.timedelta(seconds=ttl),
            metadata={'device_serial': device.serial_number},
        )
        audit(request, 'BIOMETRIC_START_REQUESTED', f'Vehicle {vehicle.plate_number}',
              f'Request {req.id} for key_holder_id={key}')
        return req


def _fresh_pending(req: BiometricStartRequest) -> BiometricStartRequest:
    expire_stale_start_requests(req.vehicle)
    req.refresh_from_db()
    if req.status == 'expired':
        raise ValidationError({'detail': 'This start authorization request has expired.'})
    if req.status != 'pending':
        raise ValidationError({'detail': f'Request is already {req.status}.'})
    if timezone.now() >= req.expires_at:
        req.status = 'expired'
        req.decided_at = timezone.now()
        req.denial_reason = 'Request expired'
        req.save(update_fields=['status', 'decided_at', 'denial_reason', 'updated_at'])
        raise ValidationError({'detail': 'This start authorization request has expired.'})
    return req


@transaction.atomic
def approve_biometric_start(req: BiometricStartRequest, user, *, biometric_ok: bool,
                            biometric_method: str = '', request=None) -> BiometricStartRequest:
    """Owner biometric approval: re-checks key + freshness, then queues start_engine."""
    req = BiometricStartRequest.objects.select_for_update().select_related(
        'vehicle', 'device').get(pk=req.pk)
    _fresh_pending(req)

    if req.owner_id != user.id and req.vehicle.owner_id != user.id:
        raise ValidationError({'detail': 'Only the vehicle owner can approve this request.'})

    if not biometric_ok:
        return deny_biometric_start(
            req, user, reason='Biometric verification failed', request=request,
            event_type='biometric_start_denied',
        )

    if not key_is_authorized(req.vehicle, req.key_holder_id):
        return deny_biometric_start(
            req, user, reason='Key holder is no longer authorized', request=request,
            event_type='unauthorized_start',
        )

    method = (biometric_method or 'biometric').strip()[:40]
    now = timezone.now()
    cmd = create_command(req.vehicle, user, 'start_engine', request=request)
    req.status = 'approved'
    req.decided_at = now
    req.biometric_verified_at = now
    req.biometric_method = method
    req.start_command = cmd
    req.denial_reason = ''
    req.save(update_fields=[
        'status', 'decided_at', 'biometric_verified_at', 'biometric_method',
        'start_command', 'denial_reason', 'updated_at',
    ])
    audit(request, 'BIOMETRIC_START_APPROVED', f'Vehicle {req.vehicle.plate_number}',
          f'Request {req.id} approved via {method}; command {cmd.id}', actor=user)
    return req


@transaction.atomic
def deny_biometric_start(req: BiometricStartRequest, user, *, reason: str = 'Denied by owner',
                         request=None, event_type: str = 'biometric_start_denied',
                         ) -> BiometricStartRequest:
    req = BiometricStartRequest.objects.select_for_update().select_related('vehicle').get(pk=req.pk)
    if req.status == 'pending':
        expire_stale_start_requests(req.vehicle)
        req.refresh_from_db()
    if req.status not in ('pending',):
        if req.status == 'denied':
            return req
        raise ValidationError({'detail': f'Request is already {req.status}.'})

    if req.owner_id != user.id and req.vehicle.owner_id != user.id:
        raise ValidationError({'detail': 'Only the vehicle owner can deny this request.'})

    now = timezone.now()
    req.status = 'denied'
    req.decided_at = now
    req.denial_reason = (reason or 'Denied by owner')[:255]
    req.save(update_fields=['status', 'decided_at', 'denial_reason', 'updated_at'])
    raise_incident(
        req.vehicle,
        event_type=event_type,
        severity='high',
        risk_score=70,
        description=(
            f'Remote biometric start denied for key "{req.key_holder_id}": {req.denial_reason}'
        ),
        telemetry={
            'key_holder_id': req.key_holder_id,
            'request_id': str(req.id),
            'reason': req.denial_reason,
        },
    )
    audit(request, 'BIOMETRIC_START_DENIED', f'Vehicle {req.vehicle.plate_number}',
          f'Request {req.id}: {req.denial_reason}', status='failure', actor=user)
    return req


def poll_biometric_start(req: BiometricStartRequest) -> BiometricStartRequest:
    """Device poll: expire if needed and return the current decision."""
    if req.status == 'pending':
        expire_stale_start_requests(req.vehicle)
        req.refresh_from_db()
        if req.status == 'pending' and timezone.now() >= req.expires_at:
            req.status = 'expired'
            req.decided_at = timezone.now()
            req.denial_reason = 'Request expired'
            req.save(update_fields=['status', 'decided_at', 'denial_reason', 'updated_at'])
    return req


# ---------------------------------------------------------------- incidents

def raise_incident(vehicle: Vehicle, *, event_type: str, severity: str, description: str,
                   risk_score: int = 50, latitude=None, longitude=None, location_name='',
                   telemetry=None) -> SecurityIncident:
    incident = SecurityIncident.objects.create(
        vehicle=vehicle,
        device=getattr(vehicle, 'vscu_device', None),
        event_type=event_type,
        severity=severity,
        status='new',
        risk_score=max(0, min(100, int(risk_score))),
        latitude=latitude if latitude is not None else vehicle.last_latitude,
        longitude=longitude if longitude is not None else vehicle.last_longitude,
        location_name=location_name,
        description=description,
        telemetry_snapshot=telemetry or {
            'speed': vehicle.current_speed,
            'batteryVoltage': vehicle.battery_voltage,
        },
        occurred_at=timezone.now(),
    )
    if severity in ('critical', 'high') and vehicle.security_status != 'critical':
        vehicle.security_status = 'critical' if severity == 'critical' else 'warning'
        vehicle.save(update_fields=['security_status', 'updated_at'])
    if event_type in ('crash_detected', 'sos_emergency'):
        try:
            from apps.emergencies.services import record_post_crash_log
            record_post_crash_log(incident)
        except Exception:
            pass
    return incident


def set_incident_status(incident: SecurityIncident, status: str, actor_email: str, notes: str = ''):
    valid = dict(SecurityIncident.STATUS_CHOICES)
    if status not in valid:
        raise ValidationError({'status': f'Use one of: {", ".join(valid)}.'})
    old = incident.status
    incident.status = status
    if notes:
        incident.resolution_notes = notes
    if not incident.assigned_operator and status in ('investigating', 'resolved'):
        incident.assigned_operator = actor_email
    incident.save()
    IncidentResolutionLog.objects.create(
        incident=incident, from_status=old, to_status=status, actor_email=actor_email, notes=notes,
    )
    _refresh_security_status(incident.vehicle)
    return incident


def _refresh_security_status(vehicle: Vehicle):
    open_qs = vehicle.security_incidents.filter(status__in=['new', 'acknowledged', 'investigating'])
    if open_qs.filter(severity='critical').exists():
        status = 'critical'
    elif open_qs.filter(severity='high').exists():
        status = 'warning'
    else:
        status = 'normal'
    if vehicle.security_status != status:
        vehicle.security_status = status
        vehicle.save(update_fields=['security_status', 'updated_at'])


# ---------------------------------------------------------------- telemetry

def haversine_m(lat1, lon1, lat2, lon2) -> float:
    r = 6371000.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = math.radians(lat2 - lat1), math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def vehicle_geofences(vehicle: Vehicle):
    return Geofence.objects.filter(
        vehicle_assignments__vehicle=vehicle,
        vehicle_assignments__is_active=True,
    ).distinct()


def check_geofences(vehicle: Vehicle):
    """Logs entry/exit transitions and raises an incident when a vehicle leaves a zone."""
    if vehicle.last_latitude is None or vehicle.last_longitude is None:
        return []
    raised = []
    now = timezone.now()
    for fence in vehicle_geofences(vehicle).filter(status='active', fence_type='circle'):
        if fence.radius_meters is None:
            continue
        inside = haversine_m(vehicle.last_latitude, vehicle.last_longitude,
                             fence.center_lat, fence.center_lng) <= fence.radius_meters
        last = fence.breaches.filter(vehicle=vehicle).order_by('-recorded_at').first()
        was_inside = last is None or last.breach_type == 'entry'
        if was_inside and not inside:
            GeofenceBreachLog.objects.create(
                geofence=fence, vehicle=vehicle, breach_type='exit',
                latitude=vehicle.last_latitude, longitude=vehicle.last_longitude,
                speed_kmh=vehicle.current_speed, recorded_at=now,
            )
            fence.breach_count_24h = fence.breaches.filter(
                breach_type='exit', recorded_at__gte=now - timezone.timedelta(hours=24)).count()
            fence.save(update_fields=['breach_count_24h', 'updated_at'])
            raised.append(raise_incident(
                vehicle, event_type='geofence_breach', severity='moderate', risk_score=45,
                description=f'Vehicle left "{fence.name}" at {vehicle.current_speed:.0f} km/h.',
                location_name=fence.name,
            ))
        elif not was_inside and inside:
            GeofenceBreachLog.objects.create(
                geofence=fence, vehicle=vehicle, breach_type='entry',
                latitude=vehicle.last_latitude, longitude=vehicle.last_longitude,
                speed_kmh=vehicle.current_speed, recorded_at=now,
            )
        if inside and fence.speed_limit_kmh and vehicle.current_speed > fence.speed_limit_kmh:
            GeofenceBreachLog.objects.create(
                geofence=fence, vehicle=vehicle, breach_type='speed_limit',
                latitude=vehicle.last_latitude, longitude=vehicle.last_longitude,
                speed_kmh=vehicle.current_speed, recorded_at=now,
            )
    return raised


VEHICLE_TELEMETRY_FIELDS = {
    'speed_kmh': 'current_speed',
    'heading': 'heading',
    'battery_voltage': 'battery_voltage',
    'fuel_level': 'fuel_level',
    'odometer_km': 'odometer_km',
    'cabin_temp_c': 'cabin_temp_c',
    'engine_temp_c': 'engine_temp_c',
    'tire_pressure_kpa': 'tire_pressure_kpa',
    'engine_running': 'engine_running',
}
DEVICE_TELEMETRY_FIELDS = (
    'battery_level', 'lte_signal_rssi', 'gnss_satellites', 'gnss_fix',
    'mcu_temperature', 'uptime_seconds', 'firmware_version', 'imu_status',
)


@transaction.atomic
def ingest_telemetry(device: VSCUDevice, data: dict) -> Vehicle | None:
    now = timezone.now()
    for f in DEVICE_TELEMETRY_FIELDS:
        if f in data and data[f] is not None:
            setattr(device, f, data[f])
    if 'device_battery_voltage' in data:
        device.battery_voltage = data['device_battery_voltage']
    device.last_ping_at = now
    device.connection_status = 'online'
    device.save()

    vehicle = device.vehicle
    if vehicle is None:
        return None
    for src, dst in VEHICLE_TELEMETRY_FIELDS.items():
        if src in data and data[src] is not None:
            setattr(vehicle, dst, data[src])
    if data.get('latitude') is not None and data.get('longitude') is not None:
        vehicle.last_latitude = data['latitude']
        vehicle.last_longitude = data['longitude']
    vehicle.is_moving = (vehicle.current_speed or 0) > 2
    vehicle.last_telemetry_at = now
    vehicle.status = 'active'
    vehicle.save()

    check_geofences(vehicle)
    volts = vehicle.battery_voltage
    if volts is not None and volts < 11.5 and not vehicle.security_incidents.filter(
            event_type='power_loss', status__in=['new', 'acknowledged'],
            occurred_at__gte=now - timezone.timedelta(hours=6)).exists():
        raise_incident(vehicle, event_type='power_loss', severity='moderate', risk_score=35,
                       description=f'Vehicle battery dropped to {volts:.1f} V.')
    return vehicle
