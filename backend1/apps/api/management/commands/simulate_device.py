"""Pretends to be a VSCU-100: sends telemetry and executes queued commands.

    python manage.py simulate_device --serial VSCU-100-0001 --interval 3

It talks to the database through the same services the HTTP device API uses,
so commands sent from the mobile app or admin console go queued → dispatched →
executed exactly as they would with real hardware.
"""
import math
import random
import time

from django.core.management.base import BaseCommand, CommandError

from apps.devices.models import VSCUDevice

from ...services import (
    complete_command,
    create_biometric_start_request,
    ingest_telemetry,
    poll_biometric_start,
    vehicle_geofences,
)


class Command(BaseCommand):
    help = 'Simulate a VSCU-100 device (telemetry + command execution).'

    def add_arguments(self, parser):
        parser.add_argument('--serial', default='VSCU-100-0001')
        parser.add_argument('--interval', type=float, default=3.0)
        parser.add_argument('--iterations', type=int, default=0, help='0 = run forever')
        parser.add_argument('--radius', type=float, default=900, help='Drive loop radius (m)')
        parser.add_argument(
            '--key-start',
            action='store_true',
            help='On the first loop, request remote biometric start for KEY-FOB-0001',
        )
        parser.add_argument('--key-holder-id', default='KEY-FOB-0001')

    def handle(self, *args, **o):
        device = VSCUDevice.objects.select_related('vehicle').filter(
            serial_number__iexact=o['serial']).first()
        if device is None:
            raise CommandError(f'No device {o["serial"]}. Run seed_smrod first.')
        v = device.vehicle
        # Drive a loop that starts at the vehicle's first geofence (its "home").
        fence = vehicle_geofences(v).first() if v else None
        center = (fence.center_lat, fence.center_lng) if fence else (9.0108, 38.7613)
        angle, n = 0.0, 0
        start_req = None
        key_start_sent = False
        self.stdout.write(f'Simulating {device.serial_number}. Ctrl+C to stop.')
        try:
            while not o['iterations'] or n < o['iterations']:
                n += 1
                device.refresh_from_db()
                v = device.vehicle
                immobilized = bool(v and v.is_immobilized)
                speed = 0.0 if immobilized else max(0.0, 32 + random.uniform(-8, 12))
                if speed:
                    angle += speed / 3.6 * o['interval'] / o['radius']
                lat = center[0] + (o['radius'] / 111_320) * math.sin(angle)
                lng = center[1] + (o['radius'] / (111_320 * math.cos(math.radians(center[0])))) \
                    * math.cos(angle) - (o['radius'] / (111_320 * math.cos(math.radians(center[0]))))
                ingest_telemetry(device, {
                    'latitude': lat, 'longitude': lng, 'speed_kmh': round(speed, 1),
                    'heading': (math.degrees(angle) + 90) % 360,
                    'battery_voltage': round(random.uniform(12.3, 12.8), 2),
                    'fuel_level': max(5, 68 - n * 0.05), 'battery_level': 90,
                    'cabin_temp_c': round(random.uniform(26.5, 29.0), 1),
                    'engine_temp_c': round(random.uniform(86, 94), 1) if speed else 40.0,
                    'tire_pressure_kpa': round(random.uniform(228, 236), 1),
                    'engine_running': bool(speed) or bool(v and v.engine_running),
                    'lte_signal_rssi': random.randint(-85, -62), 'gnss_satellites': random.randint(9, 15),
                })
                if o['key_start'] and not key_start_sent and v and not immobilized:
                    try:
                        start_req = create_biometric_start_request(
                            device, key_holder_id=o['key_holder_id'])
                        key_start_sent = True
                        self.stdout.write(
                            f'  key-start → pending {start_req.id} '
                            f'(key {o["key_holder_id"]}, expires {start_req.expires_at})')
                    except Exception as exc:  # noqa: BLE001 — simulator should keep running
                        key_start_sent = True
                        self.stdout.write(self.style.WARNING(f'  key-start failed: {exc}'))
                if start_req is not None and start_req.status == 'pending':
                    start_req = poll_biometric_start(start_req)
                    if start_req.status != 'pending':
                        self.stdout.write(
                            f'  key-start → {start_req.status}'
                            + (f' command={start_req.start_command_id}' if start_req.start_command_id else ''))
                for cmd in device.remote_commands.select_related('vehicle').filter(
                        status__in=['queued', 'dispatched']).order_by('created_at'):
                    ok = not (cmd.command_type == 'immobilize' and speed > 5)
                    if cmd.command_type == 'immobilize' and ok:
                        speed = 0
                    complete_command(cmd, 'executed' if ok else 'failed',
                                     'Done by simulator' if ok else 'Vehicle moving', random.randint(180, 900))
                    self.stdout.write(f'  {cmd.command_type} → {cmd.status}')
                self.stdout.write(f'#{n} {lat:.5f},{lng:.5f} {speed:.0f} km/h')
                time.sleep(o['interval'])
        except KeyboardInterrupt:
            pass
