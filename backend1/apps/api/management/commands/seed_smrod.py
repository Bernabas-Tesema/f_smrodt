"""Seeds a demo owner, a paired vehicle, spare devices for pairing, a geofence and incidents.

    python manage.py seed_smrod            # owner + devices
    python manage.py seed_smrod --fleet    # also runs ai_engine's seed_demo fleet
"""
from datetime import timedelta

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from apps.accounts.models import UserProfile
from apps.devices.models import VSCUDevice
from apps.geofences.models import Geofence, VehicleGeofenceAssignment
from apps.security_events.models import SecurityIncident
from apps.vehicles.models import Vehicle

User = get_user_model()

OWNER_EMAIL = 'tewodros@smrod.app'
OWNER_PASSWORD = 'Smrod2026!'
HOME = (9.0108, 38.7613)  # Bole, Addis Ababa


class Command(BaseCommand):
    help = 'Seed SMROD demo data for the mobile app and admin console.'

    def add_arguments(self, parser):
        parser.add_argument('--fleet', action='store_true', help='Also seed the AI demo fleet.')

    @transaction.atomic
    def handle(self, *args, **opts):
        call_command('ensure_admin')
        if opts['fleet']:
            call_command('seed_demo')

        owner, _ = User.objects.get_or_create(
            username=OWNER_EMAIL, defaults={'email': OWNER_EMAIL})
        owner.email = OWNER_EMAIL
        owner.set_password(OWNER_PASSWORD)
        owner.save()
        UserProfile.objects.update_or_create(
            email=OWNER_EMAIL,
            defaults={'user': owner, 'full_name': 'Tewodros Alemu', 'phone': '+251 911 234 567',
                      'role': 'owner'},
        )

        now = timezone.now()
        vehicle, _ = Vehicle.objects.update_or_create(
            plate_number='AA 3-B45821',
            defaults={
                'make': 'Toyota', 'model': 'Corolla Cross', 'year': 2023, 'color': 'White',
                'owner': owner, 'owner_name': 'Tewodros Alemu', 'owner_email': OWNER_EMAIL,
                'owner_phone': '+251 911 234 567', 'status': 'active', 'security_status': 'normal',
                'last_latitude': HOME[0], 'last_longitude': HOME[1], 'last_telemetry_at': now,
                'battery_voltage': 12.6, 'fuel_level': 68, 'odometer_km': 18240,
                'cabin_temp_c': 28.0, 'engine_temp_c': 88.0, 'tire_pressure_kpa': 232.0,
                'current_speed': 0, 'is_moving': False, 'is_immobilized': False,
                'authorized_key_ids': ['KEY-FOB-0001', OWNER_EMAIL],
            },
        )
        device, _ = VSCUDevice.objects.update_or_create(
            serial_number='VSCU-100-0001',
            defaults={'imei': '359000000000001', 'hardware_uid': 'ESP32S3-SMROD-0001',
                      'mac_address': '7C:DF:A1:00:00:01', 'vehicle': vehicle,
                      'lte_operator': 'Ethio telecom 4G', 'last_ping_at': now,
                      'connection_status': 'online'},
        )
        for i in range(2, 7):
            VSCUDevice.objects.get_or_create(
                serial_number=f'VSCU-100-{i:04d}',
                defaults={'imei': f'35900000000000{i}', 'hardware_uid': f'ESP32S3-SMROD-{i:04d}',
                          'mac_address': f'7C:DF:A1:00:00:{i:02d}',
                          'lte_operator': 'Ethio telecom 4G', 'connection_status': 'offline'},
            )

        fence, _ = Geofence.objects.get_or_create(
            name='Home – Bole',
            defaults={'fence_type': 'circle', 'center_lat': HOME[0], 'center_lng': HOME[1],
                      'radius_meters': 600, 'speed_limit_kmh': 40},
        )
        VehicleGeofenceAssignment.objects.get_or_create(geofence=fence, vehicle=vehicle)

        if not vehicle.security_incidents.exists():
            samples = [
                ('unauthorized_movement', 'high', 'resolved', 2,
                 'Movement detected while the vehicle was armed.'),
                ('geofence_breach', 'moderate', 'resolved', 4, 'Vehicle left "Home – Bole".'),
                ('tampering', 'low', 'acknowledged', 1, 'Vibration on the OBD connector.'),
            ]
            for etype, sev, st, days, desc in samples:
                SecurityIncident.objects.create(
                    vehicle=vehicle, device=device, event_type=etype, severity=sev, status=st,
                    risk_score={'high': 70, 'moderate': 45, 'low': 20}[sev],
                    latitude=HOME[0], longitude=HOME[1], location_name='Bole, Addis Ababa',
                    description=desc, occurred_at=now - timedelta(days=days),
                )

        self.stdout.write(self.style.SUCCESS(
            f'Owner {OWNER_EMAIL} / {OWNER_PASSWORD} with {vehicle.plate_number} '
            f'(device {device.serial_number}, key {device.api_key}).\n'
            'Unpaired devices for the pairing flow: VSCU-100-0002 … VSCU-100-0006.'))
