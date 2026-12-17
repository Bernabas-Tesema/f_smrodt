from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIClient

from apps.accounts.models import UserProfile
from apps.devices.models import VSCUDevice
from apps.geofences.models import Geofence, VehicleGeofenceAssignment
from apps.security_events.models import SecurityIncident

User = get_user_model()
API = '/api/v1'


def make_device(serial='VSCU-100-0100'):
    n = VSCUDevice.objects.count() + 1
    return VSCUDevice.objects.create(serial_number=serial, imei=f'35{n:013d}',
                                     hardware_uid=f'HW-{serial}', mac_address='00:00:00:00:00:00')


class ApiTestBase(TestCase):
    def setUp(self):
        from django.core.cache import cache
        cache.clear()  # reset the auth throttle between tests
        self.client = APIClient()
        self.device = make_device()

    def register(self, email='owner@example.com', client=None):
        c = client or self.client
        r = c.post(f'{API}/auth/register/', {'email': email, 'password': 'S3cure-pass!',
                                             'full_name': 'Test Owner'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        c.credentials(HTTP_AUTHORIZATION=f'Bearer {r.data["access"]}')
        return r.data

    def pair(self, serial=None, plate='AA 1-00001', client=None):
        c = client or self.client
        return c.post(f'{API}/me/vehicle/pair/', {
            'serial_number': serial or self.device.serial_number, 'plate_number': plate,
            'make': 'Toyota', 'model': 'Vitz'}, format='json')

    def device_client(self):
        c = APIClient()
        c.credentials(HTTP_X_DEVICE_KEY=self.device.api_key)
        return c


class ApiFlowTests(ApiTestBase):

    def test_register_login_me_and_logout(self):
        data = self.register()
        self.assertEqual(data['user']['role'], 'owner')
        r = APIClient().post(f'{API}/auth/login/', {'email': 'OWNER@example.com',
                                                    'password': 'S3cure-pass!'}, format='json')
        self.assertEqual(r.status_code, 200)
        bad = APIClient().post(f'{API}/auth/login/', {'email': 'owner@example.com',
                                                      'password': 'nope'}, format='json')
        self.assertEqual(bad.status_code, 401)
        r = self.client.patch(f'{API}/auth/me/', {'phone': '+251900'}, format='json')
        self.assertEqual(r.data['phone'], '+251900')
        r = self.client.post(f'{API}/auth/logout/', {'refresh': data['refresh']}, format='json')
        self.assertEqual(r.status_code, 204)
        r = APIClient().post(f'{API}/auth/refresh/', {'refresh': data['refresh']}, format='json')
        self.assertEqual(r.status_code, 401)

    def test_owner_cannot_use_admin_console(self):
        self.register()
        self.assertEqual(self.client.get(f'{API}/admin/dashboard/').status_code, 403)
        self.assertEqual(self.client.get(f'{API}/ai/overview/').status_code, 403)
        r = APIClient().post(f'{API}/auth/login/?scope=admin', {
            'email': 'owner@example.com', 'password': 'S3cure-pass!'}, format='json')
        self.assertEqual(r.status_code, 403)

    def test_pairing_and_isolation(self):
        self.register()
        self.assertEqual(self.client.get(f'{API}/me/vehicle/').data, None)
        lookup = self.client.get(f'{API}/me/devices/lookup/?serial=vscu-100-0100')
        self.assertTrue(lookup.data['found'])
        r = self.pair()
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data['device']['serial_number'], 'VSCU-100-0100')

        other = APIClient()
        self.register('other@example.com', client=other)
        self.assertEqual(self.pair(client=other, plate='AA 2-2').status_code, 400)
        self.assertEqual(other.get(f'{API}/me/live/').data['vehicle'], None)
        self.assertEqual(self.pair(serial='NOPE', client=other).status_code, 400)

    def test_command_loop_and_speed_gate(self):
        self.register()
        self.pair()
        dev = self.device_client()
        r = dev.post(f'{API}/device/telemetry/', {'latitude': 9.0, 'longitude': 38.7,
                                                  'speed_kmh': 50}, format='json')
        self.assertEqual(r.status_code, 200)
        self.assertTrue(r.data['paired'])

        r = self.client.post(f'{API}/me/commands/', {'command_type': 'immobilize'}, format='json')
        self.assertEqual(r.status_code, 400)  # moving at 50 km/h

        dev.post(f'{API}/device/telemetry/', {'speed_kmh': 0}, format='json')
        r = self.client.post(f'{API}/me/commands/', {'command_type': 'immobilize'}, format='json')
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data['status'], 'queued')

        polled = dev.get(f'{API}/device/commands/').data
        self.assertEqual([c['command'] for c in polled], ['immobilize'])
        self.assertEqual(dev.get(f'{API}/device/commands/').data, [])
        r = dev.post(f'{API}/device/commands/{polled[0]["id"]}/ack/',
                     {'status': 'executed', 'latency_ms': 420}, format='json')
        self.assertEqual(r.data['status'], 'executed')
        live = self.client.get(f'{API}/me/live/').data
        self.assertTrue(live['vehicle']['is_immobilized'])
        self.assertEqual(live['commands'][0]['status'], 'executed')

        self.assertEqual(APIClient().get(f'{API}/device/commands/').status_code, 401)

    def test_geofence_exit_raises_incident_and_risk(self):
        self.register()
        self.pair()
        dev = self.device_client()
        dev.post(f'{API}/device/telemetry/', {'latitude': 9.0, 'longitude': 38.7}, format='json')
        r = self.client.post(f'{API}/me/geofences/', {
            'name': 'Home', 'center_lat': 9.0, 'center_lng': 38.7, 'radius_meters': 300},
            format='json')
        self.assertEqual(r.status_code, 201, r.data)
        dev.post(f'{API}/device/telemetry/', {'latitude': 9.0, 'longitude': 38.71,
                                              'speed_kmh': 30}, format='json')
        events = self.client.get(f'{API}/me/events/?status=open').data
        self.assertEqual(events[0]['event_type'], 'geofence_breach')
        self.assertGreater(self.client.get(f'{API}/me/risk/').data['current_score'], 0)

        r = self.client.patch(f'{API}/me/events/{events[0]["id"]}/', {'status': 'resolved'},
                              format='json')
        self.assertEqual(r.data['status'], 'resolved')

    def test_sos_and_device_event(self):
        self.register()
        self.pair()
        r = self.client.post(f'{API}/me/sos/', {}, format='json')
        self.assertEqual(r.status_code, 201)
        r = self.device_client().post(f'{API}/device/events/', {
            'event_type': 'tampering', 'severity': 'high', 'description': 'OBD unplugged'},
            format='json')
        self.assertEqual(r.status_code, 201)
        self.assertEqual(SecurityIncident.objects.count(), 2)


class AdminApiTests(TestCase):
    def setUp(self):
        self.admin = User.objects.create_user('ops@example.com', 'ops@example.com', 'S3cure-pass!')
        UserProfile.objects.create(user=self.admin, email=self.admin.email, full_name='Ops',
                                   role='operations')
        self.viewer = User.objects.create_user('view@example.com', 'view@example.com', 'S3cure-pass!')
        UserProfile.objects.create(user=self.viewer, email=self.viewer.email, full_name='V',
                                   role='viewer')
        self.client = APIClient()
        r = self.client.post(f'{API}/auth/login/?scope=admin', {
            'email': 'ops@example.com', 'password': 'S3cure-pass!'}, format='json')
        self.assertEqual(r.status_code, 200)
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {r.data["access"]}')

    def test_provision_device_vehicle_and_command(self):
        r = self.client.post(f'{API}/admin/devices/', {
            'serial_number': 'VSCU-100-9000', 'imei': '359000000009000',
            'hardware_uid': 'HW-9000', 'mac_address': 'AA:BB:CC:DD:EE:FF'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(len(r.data['api_key']), 48)
        dev_id = r.data['id']
        r = self.client.post(f'{API}/admin/vehicles/', {
            'plate_number': 'AA 9-9000', 'make': 'Isuzu', 'model': 'NPR'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        veh = r.data['id']
        self.client.patch(f'{API}/admin/devices/{dev_id}/', {'vehicle': veh}, format='json')
        r = self.client.post(f'{API}/admin/commands/', {'vehicle': veh, 'command_type': 'lock_doors'},
                             format='json')
        self.assertEqual(r.status_code, 201, r.data)
        dash = self.client.get(f'{API}/admin/dashboard/').data
        self.assertEqual(dash['vehicles']['total'], 1)
        self.assertEqual(dash['commands_24h'], 1)
        self.assertTrue(self.client.get(f'{API}/admin/audit-logs/').data['count'] >= 3)
        # Only admins rotate keys or manage users.
        self.assertEqual(self.client.post(f'{API}/admin/devices/{dev_id}/regenerate-key/').status_code, 403)
        self.assertEqual(self.client.get(f'{API}/admin/users/').status_code, 403)

    def test_viewer_is_read_only(self):
        c = APIClient()
        c.force_authenticate(self.viewer)
        self.assertEqual(c.get(f'{API}/admin/vehicles/').status_code, 200)
        r = c.post(f'{API}/admin/vehicles/', {'plate_number': 'X', 'make': 'a', 'model': 'b'},
                   format='json')
        self.assertEqual(r.status_code, 403)

    def test_admin_manages_users(self):
        self.admin.profile.role = 'admin'
        self.admin.profile.save()
        r = self.client.post(f'{API}/admin/users/', {
            'email': 'new@example.com', 'password': 'S3cure-pass!', 'full_name': 'New',
            'role': 'support'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data['role'], 'support')
        r = self.client.patch(f'{API}/admin/users/{r.data["id"]}/', {'role': 'viewer'}, format='json')
        self.assertEqual(r.data['role'], 'viewer')


class MockupFeatureTests(ApiTestBase):
    """Phone login, start-engine command and the new health telemetry."""

    def test_login_with_phone_number(self):
        self.register()
        self.client.patch(f'{API}/auth/me/', {'phone': '+251 911 234 567'}, format='json')
        for ident in ('0911234567', '+251911234567', '911 234 567'):
            r = APIClient().post(f'{API}/auth/login/', {'email': ident,
                                                        'password': 'S3cure-pass!'}, format='json')
            self.assertEqual(r.status_code, 200, (ident, r.data))
        r = APIClient().post(f'{API}/auth/login/', {'email': '0911000000',
                                                    'password': 'S3cure-pass!'}, format='json')
        self.assertEqual(r.status_code, 401)

    def test_start_engine_and_health_telemetry(self):
        self.register()
        self.pair()
        dev = self.device_client()
        r = dev.post(f'{API}/device/telemetry/', {
            'cabin_temp_c': 27.5, 'engine_temp_c': 90, 'tire_pressure_kpa': 231}, format='json')
        self.assertEqual(r.status_code, 200, r.data)
        v = self.client.get(f'{API}/me/live/').data['vehicle']
        self.assertEqual((v['cabin_temp_c'], v['tire_pressure_kpa']), (27.5, 231.0))

        r = self.client.post(f'{API}/me/commands/', {'command_type': 'start_engine'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        cmds = dev.get(f'{API}/device/commands/').data
        dev.post(f'{API}/device/commands/{cmds[0]["id"]}/ack/', {'status': 'executed'}, format='json')
        self.assertTrue(self.client.get(f'{API}/me/vehicle/').data['engine_running'])

    def test_start_engine_refused_when_immobilized(self):
        self.register()
        self.pair()
        from apps.vehicles.models import Vehicle
        Vehicle.objects.update(is_immobilized=True)
        r = self.client.post(f'{API}/me/commands/', {'command_type': 'start_engine'}, format='json')
        self.assertEqual(r.status_code, 400)


class IncidentAnalysisTests(ApiTestBase):
    """The owner's "Analyze with AI" uses Gemini when configured, rules otherwise."""

    def setUp(self):
        super().setUp()
        self.register()
        self.pair()
        r = self.device_client().post(f'{API}/device/events/', {
            'event_type': 'geofence_breach', 'severity': 'high',
            'description': 'Vehicle left "Home" at 40 km/h.'}, format='json')
        self.incident_id = r.data['id']
        self.url = f'{API}/me/events/{self.incident_id}/analyze/'

    def test_rules_without_api_key(self):
        from unittest import mock
        with mock.patch.dict('os.environ', {'GEMINI_API_KEY': ''}):
            r = self.client.post(self.url)
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data['provider'], 'smrod-rules')
        self.assertIn('AA 1-00001', r.data['executive_summary'])
        self.assertIn('Vehicle left "Home" at 40 km/h', r.data['executive_summary'])
        self.assertTrue(r.data['recommended_next_steps'])
        self.assertIsNone(r.data['confidence'])

    def test_gemini_with_api_key(self):
        import json
        from unittest import mock
        reply = mock.Mock(status_code=200)
        reply.raise_for_status = mock.Mock()
        reply.json.return_value = {
            'candidates': [{'content': {'parts': [{'text': json.dumps({
                'executive_summary': 'The car left Home.',
                'root_cause_hypothesis': 'Planned trip or misuse.',
                'recommended_next_steps': ['Call the driver', 'Track it'],
                'confidence': 0.7})}]}}],
            'usageMetadata': {'totalTokenCount': 420},
        }
        with mock.patch.dict('os.environ', {'GEMINI_API_KEY': 'test-key'}), \
                mock.patch('apps.ai_engine.providers.gemini_provider.requests.post',
                           return_value=reply) as post:
            r = self.client.post(self.url)
        self.assertEqual(r.data['provider'], 'gemini')
        self.assertEqual(r.data['executive_summary'], 'The car left Home.')
        self.assertEqual(r.data['confidence'], 0.7)
        prompt = post.call_args.kwargs['json']['contents'][0]['parts'][0]['text']
        self.assertIn('geofence_breach', prompt)
        self.assertIn('AA 1-00001', prompt)

    def test_gemini_failure_falls_back_to_rules(self):
        from unittest import mock

        import requests
        with mock.patch.dict('os.environ', {'GEMINI_API_KEY': 'test-key'}), \
                mock.patch('apps.ai_engine.providers.gemini_provider.requests.post',
                           side_effect=requests.ConnectionError('down')):
            r = self.client.post(self.url)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data['provider'], 'smrod-rules')
        self.assertIn('could not be reached', r.data['fallback_reason'])

    def test_other_owners_cannot_analyze(self):
        other = APIClient()
        self.register('x@example.com', client=other)
        self.assertEqual(other.post(self.url).status_code, 404)


class BiometricStartAuthTests(ApiTestBase):
    """Remote biometric authorization for physical key-start attempts."""

    def setUp(self):
        super().setUp()
        self.register()
        self.pair()
        from apps.vehicles.models import Vehicle
        self.vehicle = Vehicle.objects.get()
        self.vehicle.authorized_key_ids = ['KEY-FOB-0001']
        self.vehicle.save(update_fields=['authorized_key_ids'])

    def test_unauthorized_key_is_rejected_and_logged(self):
        r = self.device_client().post(f'{API}/device/start-auth/', {
            'key_holder_id': 'STRANGER-KEY'}, format='json')
        self.assertEqual(r.status_code, 400, r.data)
        events = self.client.get(f'{API}/me/events/?status=open').data
        self.assertEqual(events[0]['event_type'], 'unauthorized_start')

    def test_approve_queues_start_engine(self):
        r = self.device_client().post(f'{API}/device/start-auth/', {
            'key_fob_id': 'KEY-FOB-0001'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data['status'], 'pending')
        req_id = r.data['id']

        live = self.client.get(f'{API}/me/live/').data
        self.assertEqual(live['start_auth_pending'][0]['id'], req_id)
        pending = self.client.get(f'{API}/me/start-auth/pending/').data
        self.assertEqual(pending[0]['key_holder_id'], 'KEY-FOB-0001')

        r = self.client.post(f'{API}/me/start-auth/{req_id}/approve/', {
            'biometric_ok': True, 'biometric_method': 'fingerprint'}, format='json')
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data['status'], 'approved')
        self.assertIsNotNone(r.data['start_command_id'])

        polled = self.device_client().get(f'{API}/device/start-auth/{req_id}/').data
        self.assertEqual(polled['status'], 'approved')
        cmds = self.device_client().get(f'{API}/device/commands/').data
        self.assertEqual(cmds[0]['command'], 'start_engine')

    def test_deny_creates_security_event(self):
        r = self.device_client().post(f'{API}/device/start-auth/', {
            'key_holder_id': 'KEY-FOB-0001'}, format='json')
        req_id = r.data['id']
        r = self.client.post(f'{API}/me/start-auth/{req_id}/deny/', {
            'reason': 'Not me'}, format='json')
        self.assertEqual(r.data['status'], 'denied')
        events = self.client.get(f'{API}/me/events/?status=open').data
        self.assertEqual(events[0]['event_type'], 'biometric_start_denied')
        polled = self.device_client().get(f'{API}/device/start-auth/{req_id}/').data
        self.assertEqual(polled['status'], 'denied')

    def test_expiry_and_immobilizer_gate(self):
        from django.utils import timezone
        from apps.commands.models import BiometricStartRequest
        from apps.vehicles.models import Vehicle

        r = self.device_client().post(f'{API}/device/start-auth/', {
            'key_holder_id': 'KEY-FOB-0001'}, format='json')
        req_id = r.data['id']
        BiometricStartRequest.objects.filter(pk=req_id).update(
            expires_at=timezone.now() - timezone.timedelta(seconds=1))
        polled = self.device_client().get(f'{API}/device/start-auth/{req_id}/').data
        self.assertEqual(polled['status'], 'expired')

        Vehicle.objects.update(is_immobilized=True)
        r = self.device_client().post(f'{API}/device/start-auth/', {
            'key_holder_id': 'KEY-FOB-0001'}, format='json')
        self.assertEqual(r.status_code, 400)
        self.assertIn('immobilized', str(r.data).lower())

    def test_owner_email_counts_as_authorized_key(self):
        r = self.device_client().post(f'{API}/device/start-auth/', {
            'key_holder_id': 'owner@example.com'}, format='json')
        self.assertEqual(r.status_code, 201, r.data)
