import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'config/env.dart';
import 'data/backend.dart';
import 'data/models.dart';
import 'services/emergency_service.dart';
import 'services/voice_alarm.dart';

/// Single source of truth for the app. Talks to the SMROD Django API through
/// [Backend] when signed in (polling `/me/live/` for updates), or runs fully
/// offline with sample data in demo mode.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final _backend = Backend.instance;

  bool demo = false;
  UserProfile? profile;
  Vehicle? vehicle;
  List<SecurityEvent> events = [];
  List<RemoteCommand> commands = [];
  List<Geofence> geofences = [];
  List<BiometricStartRequest> startAuthPending = [];
  RiskBreakdown? _serverRisk;

  /// Fired when a new pending key-start biometric challenge appears.
  final _startAuth = StreamController<BiometricStartRequest>.broadcast();
  Stream<BiometricStartRequest> get startAuthRequests => _startAuth.stream;

  /// Door state is inferred from the last lock/unlock command.
  bool? doorsLocked;

  /// Positions received during this session (for the live trail on the map).
  final List<(double, double)> trail = [];

  String? aiModel;

  /// Set when the last poll failed (shown as "Unavailable" in Profile).
  bool lastPollFailed = false;

  /// Messages for in-app banners (new alerts, command results).
  final _notices = StreamController<String>.broadcast();
  Stream<String> get notices => _notices.stream;

  CrashDispatch? activeCrashDispatch;
  final Set<String> _announcedCrashIds = {};
  final Set<String> _readCrashIds = {};

  bool get signedIn => demo || _backend.hasSession;
  bool get backendReady => _backend.initialized && !lastPollFailed;
  String get userName => profile?.firstName ?? 'Driver';
  int get unreadAlerts => events.where((e) => e.status == 'new').length;
  List<SecurityEvent> get openIncidents => events.where((e) => e.isOpen).toList();

  /// "Protected" = vehicle not flagged critical and no open high/critical incident.
  bool get secure {
    final v = vehicle;
    if (v == null) return false;
    if (v.securityStatus == 'critical' || v.hasIncident) return false;
    return !openIncidents.any((e) => e.severity == 'critical' || e.severity == 'high');
  }

  /// Connectivity label from how fresh the last device report is.
  String get connectivity {
    final v = vehicle;
    if (v == null || !v.online) return 'Offline';
    final t = v.updatedAt;
    if (t == null) return 'Unknown';
    final age = DateTime.now().difference(t);
    if (age.inMinutes < 2) return 'Excellent';
    if (age.inMinutes < 5) return 'Good';
    return 'Weak';
  }

  // ------------------------------------------------------------ lifecycle

  /// Returns the route to open after splash: onboarding, connect or main.
  Future<String> bootstrap() async {
    if (!_backend.hasSession) return 'onboarding';
    try {
      profile = await _backend.loadProfile();
      await _poll(initial: true);
    } on ApiException catch (e) {
      if (e.statusCode == 401) return 'onboarding';
      debugPrint('bootstrap load failed: $e');
    } catch (e) {
      debugPrint('bootstrap load failed: $e');
    }
    _startPolling();
    return vehicle == null ? 'connect' : 'main';
  }

  Future<String> signIn(String email, String password) async {
    demo = false;
    profile = await _backend.signIn(email, password);
    await _backend.saveBiometricCredentials(email, password);
    await _poll(initial: true);
    _startPolling();
    return vehicle == null ? 'connect' : 'main';
  }

  Future<String> signInWithGoogle({String? idToken, String? accessToken}) async {
    demo = false;
    profile = await _backend.signInWithGoogle(idToken: idToken, accessToken: accessToken);
    await _poll(initial: true);
    _startPolling();
    return vehicle == null ? 'connect' : 'main';
  }

  Future<bool> hasSavedBiometricCredentials() async =>
      (await _backend.readBiometricCredentials()) != null;

  Future<String> signInWithBiometrics() async {
    final creds = await _backend.readBiometricCredentials();
    if (creds == null) {
      throw StateError('Sign in once with your email and password to enable fingerprint login.');
    }
    return signIn(creds.$1, creds.$2);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) async {
    demo = false;
    profile = await _backend.signUp(
        email: email, password: password, fullName: fullName, phone: phone);
    _startPolling();
    notifyListeners();
  }

  Future<void> resetPassword(String email) => _backend.resetPassword(email);

  Future<void> signOut() async {
    _pollTimer?.cancel();
    _demoTimer?.cancel();
    if (!demo) await _backend.signOut();
    _clear();
  }

  /// Called when the server rejects the refresh token.
  void sessionExpired() {
    _pollTimer?.cancel();
    _clear();
  }

  void _clear() {
    demo = false;
    profile = null;
    vehicle = null;
    events = [];
    commands = [];
    geofences = [];
    startAuthPending = [];
    _serverRisk = null;
    trail.clear();
    doorsLocked = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (demo) return;
    await _poll();
  }

  Timer? _pollTimer;
  bool _polling = false;

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(Duration(seconds: Env.pollSeconds), (_) {
      if (!demo && _backend.hasSession) _poll().catchError((_) {});
    });
  }

  Future<void> _poll({bool initial = false}) async {
    if (_polling) return;
    _polling = true;
    try {
      final snap = await _backend.live();
      lastPollFailed = false;
      if (!initial) _announce(snap);
      vehicle = snap.vehicle;
      events = snap.events;
      commands = snap.commands;
      geofences = snap.geofences;
      _publishStartAuth(snap.startAuthPending);
      startAuthPending = snap.startAuthPending;
      _serverRisk = snap.risk;
      _inferDoors();
      _pushTrail();
      notifyListeners();
      unawaited(_checkCrashAndCriticalIncidents());
    } catch (e) {
      if (!lastPollFailed) {
        lastPollFailed = true;
        notifyListeners();
      }
      if (initial) rethrow;
    } finally {
      _polling = false;
    }
  }

  /// Banners for new alerts and finished commands since the last poll.
  void _announce(LiveSnapshot snap) {
    final known = {for (final e in events) e.id};
    for (final e in snap.events.where((e) => !known.contains(e.id)).take(3)) {
      _notices.add('${e.title}: ${e.description ?? e.severity}');
    }
    final before = {for (final c in commands) c.id: c.status};
    for (final c in snap.commands) {
      final old = before[c.id];
      if (old != null && old != c.status && (c.status == 'executed' || c.status == 'failed')) {
        _notices.add('${c.label}: ${c.status}');
      }
    }
  }

  void _publishStartAuth(List<BiometricStartRequest> pending) {
    final known = {for (final r in startAuthPending) r.id};
    for (final r in pending.where((r) => r.isPending && !known.contains(r.id))) {
      _startAuth.add(r);
      _notices.add('Key start needs your biometric approval (${r.keyHolderId})');
    }
  }

  Future<BiometricStartRequest> approveStartAuth(
    String id, {
    required bool biometricOk,
    String biometricMethod = 'biometric',
  }) async {
    if (demo) {
      await Future.delayed(const Duration(milliseconds: 400));
      final prior = startAuthPending.where((r) => r.id == id).firstOrNull;
      final result = BiometricStartRequest(
        id: id,
        status: biometricOk ? 'approved' : 'denied',
        keyHolderId: prior?.keyHolderId ?? 'KEY-DEMO',
        biometricMethod: biometricMethod,
        denialReason: biometricOk ? null : 'Biometric verification failed',
      );
      startAuthPending = startAuthPending.where((r) => r.id != id).toList();
      notifyListeners();
      return result;
    }
    final result = await _backend.approveStartAuth(
      id,
      biometricOk: biometricOk,
      biometricMethod: biometricMethod,
    );
    startAuthPending = startAuthPending.where((r) => r.id != id).toList();
    notifyListeners();
    await _poll();
    return result;
  }

  Future<BiometricStartRequest> denyStartAuth(String id, {String reason = 'Denied by owner'}) async {
    if (demo) {
      await Future.delayed(const Duration(milliseconds: 300));
      startAuthPending = startAuthPending.where((r) => r.id != id).toList();
      notifyListeners();
      return BiometricStartRequest(
        id: id,
        status: 'denied',
        keyHolderId: 'KEY-DEMO',
        denialReason: reason,
      );
    }
    final result = await _backend.denyStartAuth(id, reason: reason);
    startAuthPending = startAuthPending.where((r) => r.id != id).toList();
    notifyListeners();
    await _poll();
    return result;
  }

  void _inferDoors() {
    for (final c in commands) {
      if (c.status == 'failed') continue;
      if (c.commandType == 'lock_doors') {
        doorsLocked = true;
        return;
      }
      if (c.commandType == 'unlock_doors') {
        doorsLocked = false;
        return;
      }
    }
  }

  void _pushTrail() {
    final v = vehicle;
    if (v == null || !v.hasLocation) return;
    final p = (v.latitude!, v.longitude!);
    if (trail.isEmpty || trail.last != p) trail.add(p);
    if (trail.length > 300) trail.removeAt(0);
  }

  // ---------------------------------------------------------- pairing

  /// Looks the device ID up on the server (devices are provisioned by SMROD).
  Future<DeviceLookup> findDevice(String deviceId) async {
    if (demo) {
      await Future.delayed(const Duration(milliseconds: 900));
      return DeviceLookup(found: true, serialNumber: deviceId);
    }
    return _backend.lookupDevice(deviceId);
  }

  Future<void> pairDevice({
    required String deviceId,
    required String plate,
    required String make,
    required String model,
  }) async {
    if (demo) {
      await Future.delayed(const Duration(milliseconds: 600));
      vehicle = _demoVehicle()
        ..deviceId = deviceId
        ..plateNumber = plate
        ..make = make
        ..model = model;
      notifyListeners();
      return;
    }
    vehicle = await _backend.pairDevice(
        serial: deviceId, plateNumber: plate, make: make, model: model);
    notifyListeners();
    await _poll();
  }

  // --------------------------------------------------------- commands

  /// Queues a command for the VSCU-100. The device picks it up, executes it
  /// and acknowledges; the result arrives with the next poll.
  /// Throws with a user-facing message if a safety rule blocks it.
  Future<void> sendCommand(String type) async {
    final v = vehicle;
    if (v == null) throw StateError('No vehicle paired.');
    if (type == 'immobilize' && v.currentSpeed > 5) {
      throw StateError('Safety lock: the vehicle must be below 5 km/h to immobilize '
          '(now ${v.currentSpeed.round()} km/h).');
    }

    if (demo) {
      final c = RemoteCommand.fromRow({
        'id': 'CMD-${DateTime.now().millisecondsSinceEpoch}',
        'command_type': type,
        'status': 'queued',
        'safety_check_passed': true,
        'created_at': DateTime.now().toIso8601String(),
      });
      commands.insert(0, c);
      _applyCommandLocally(type);
      notifyListeners();
      Future.delayed(const Duration(milliseconds: 1500), () {
        c.status = 'executed';
        _notices.add('${c.label}: executed');
        notifyListeners();
      });
      return;
    }

    final c = await _backend.sendCommand(type);
    if (!commands.any((x) => x.id == c.id)) commands.insert(0, c);
    // Doors and alarm feel instant; immobilizer state waits for the device ack.
    if (type == 'lock_doors' || type == 'unlock_doors') _applyCommandLocally(type);
    notifyListeners();
    Future.delayed(const Duration(seconds: 2), () => refresh().catchError((_) {}));
  }

  void _applyCommandLocally(String type) {
    final v = vehicle!;
    switch (type) {
      case 'immobilize':
        v.isImmobilized = true;
        v.currentSpeed = 0;
        v.engineRunning = false;
      case 'start_engine':
        v.engineRunning = true;
      case 'mobilize':
        v.isImmobilized = false;
      case 'lock_doors':
        doorsLocked = true;
      case 'unlock_doors':
        doorsLocked = false;
    }
  }

  /// True while a command of [type] is waiting for the device.
  bool isPending(String type) => commands.any((c) => c.commandType == type && c.pending);

  // ----------------------------------------------------------- events

  Future<void> setEventStatus(SecurityEvent e, String status) async {
    if (!demo) await _backend.setEventStatus(e.id, status);
    e.status = status;
    notifyListeners();
  }

  Future<void> markAllRead() async {
    if (!demo) await _backend.markAllRead();
    for (final e in events.where((e) => e.status == 'new')) {
      e.status = 'acknowledged';
    }
    notifyListeners();
  }

  /// Raises an SOS incident visible to SMROD operators in the admin console.
  Future<void> sendSos() async {
    final v = vehicle;
    if (v == null) throw StateError('No vehicle paired.');
    if (demo) {
      events.insert(
          0,
          SecurityEvent.fromRow({
            'id': 'EVT-SOS-${DateTime.now().millisecondsSinceEpoch}',
            'event_type': 'sos_emergency',
            'severity': 'critical',
            'risk_score': 95,
            'status': 'new',
            'vehicle_plate': v.plateNumber,
            'description': 'SOS triggered by the owner from the mobile app.',
            'occurred_at': DateTime.now().toIso8601String(),
          }));
    } else {
      final e = await _backend.sos(lat: v.latitude, lng: v.longitude);
      if (!events.any((x) => x.id == e.id)) events.insert(0, e);
    }
    notifyListeners();
    unawaited(_checkCrashAndCriticalIncidents());
  }

  Future<void> _checkCrashAndCriticalIncidents() async {
    final urgent = openIncidents
        .where((e) =>
            e.status == 'new' &&
            !_readCrashIds.contains(e.id) &&
            (e.eventType == 'crash_detected' || e.severity == 'critical'))
        .toList();
    if (urgent.isEmpty) {
      if (activeCrashDispatch != null) {
        activeCrashDispatch = null;
        stopVoiceAlarm();
        notifyListeners();
      }
      return;
    }

    final incident = urgent.first;
    if (_announcedCrashIds.contains(incident.id)) return;
    _announcedCrashIds.add(incident.id);

    final lat = vehicle?.latitude ?? 9.0192;
    final lng = vehicle?.longitude ?? 38.7525;
    final (hospital, police) = await EmergencyService.instance.findNearest(lat, lng);

    var sosSent = incident.eventType == 'sos_emergency';
    if (!demo && !sosSent && incident.eventType == 'crash_detected') {
      try {
        await _backend.sos(lat: lat, lng: lng);
        sosSent = true;
      } catch (_) {}
    }

    activeCrashDispatch = CrashDispatch(
      incidentId: incident.id,
      incidentTitle: incident.title,
      hospital: hospital,
      police: police,
      announcedAt: DateTime.now(),
      sosSent: sosSent,
    );

    final vName = vehicle?.displayName ?? 'your vehicle';
    final voiceText =
        'Emergency alert! ${incident.title} on $vName. '
        'Announcing to nearest hospital ${hospital.name}, '
        'and nearest police station ${police.name}.';
    _notices.add(
      '${incident.title}! Calling ${hospital.name} (${hospital.phone}) & preparing SMS.',
    );
    notifyListeners();
    unawaited(triggerVoiceAlarm(voiceText));
    await EmergencyService.instance.callHospital(hospital);
    await EmergencyService.instance.sendEmergencySms(
      hospital,
      plate: vehicle?.plateNumber ?? 'Unknown',
      ownerName: profile?.fullName.isNotEmpty == true ? profile!.fullName : userName,
      eventTitle: incident.title,
      lat: lat,
      lng: lng,
    );
  }

  Future<void> callNearestHospital() async {
    final d = activeCrashDispatch;
    if (d == null) return;
    await EmergencyService.instance.callHospital(d.hospital);
  }

  Future<void> smsNearestHospital() async {
    final d = activeCrashDispatch;
    if (d == null) return;
    final lat = vehicle?.latitude ?? d.hospital.lat;
    final lng = vehicle?.longitude ?? d.hospital.lng;
    await EmergencyService.instance.sendEmergencySms(
      d.hospital,
      plate: vehicle?.plateNumber ?? 'Unknown',
      ownerName: profile?.fullName.isNotEmpty == true ? profile!.fullName : userName,
      eventTitle: d.incidentTitle,
      lat: lat,
      lng: lng,
    );
  }

  Future<void> replayCrashAlarm() async {
    final d = activeCrashDispatch;
    if (d == null) return;
    final vName = vehicle?.displayName ?? 'your vehicle';
    await triggerVoiceAlarm(
      'Emergency alert! ${d.incidentTitle} on $vName. '
      'Nearest hospital ${d.hospital.name}. '
      'Nearest police station ${d.police.name}.',
    );
  }

  void silenceCrashAlarm() {
    stopVoiceAlarm();
  }

  Future<void> dismissCrashBanner() async {
    final d = activeCrashDispatch;
    stopVoiceAlarm();
    if (d != null) {
      _readCrashIds.add(d.incidentId);
      activeCrashDispatch = null;
      notifyListeners();
      final match = events.where((e) => e.id == d.incidentId).firstOrNull;
      if (match != null && match.status == 'new') {
        try {
          await setEventStatus(match, 'acknowledged');
        } catch (_) {}
      }
    }
  }

  Future<void> simulateCrash() async {
    final v = vehicle;
    final now = DateTime.now();
    events.insert(
      0,
      SecurityEvent.fromRow({
        'id': 'EVT-CRASH-${now.millisecondsSinceEpoch}',
        'event_type': 'crash_detected',
        'severity': 'critical',
        'risk_score': 98,
        'status': 'new',
        'vehicle_id': v?.id,
        'vehicle_plate': v?.plateNumber ?? 'AA 3-B45821',
        'description': 'High-G impact detected by VSCU-100 accelerometer.',
        'occurred_at': now.toIso8601String(),
      }),
    );
    notifyListeners();
    await _checkCrashAndCriticalIncidents();
  }

  Future<AiAnalysis> analyze(SecurityEvent e) async {
    if (demo) {
      await Future.delayed(const Duration(milliseconds: 1200));
      return AiAnalysis(
        summary: 'Sample analysis for "${e.title}". Sign in with a real account to analyse '
            'your own incidents.',
        rootCause: e.description ?? 'Not available in demo mode.',
        steps: const [
          'Check who has the vehicle.',
          'Follow it live on the Track tab.',
          'Immobilize from Remote Control if you did not authorise this trip.',
        ],
        provider: 'smrod-rules',
        fallbackReason: 'Demo mode – no server connected',
      );
    }
    final a = await _backend.analyzeEvent(e.id);
    aiModel = a.sourceLabel;
    return a;
  }

  // -------------------------------------------------------- geofences

  Future<void> createGeofence(String name, double radiusMeters, {double? speedLimit}) async {
    final v = vehicle;
    if (v == null || !v.hasLocation) {
      throw StateError('Vehicle location is not available yet.');
    }
    final body = {
      'name': name,
      'fence_type': 'circle',
      'radius_meters': radiusMeters,
      'center_lat': v.latitude,
      'center_lng': v.longitude,
      'status': 'active',
      if (speedLimit != null) 'speed_limit_kmh': speedLimit.round(),
    };
    if (demo) {
      geofences.insert(0, Geofence.fromRow({...body, 'id': 'GEO-${DateTime.now().millisecondsSinceEpoch}'}));
    } else {
      geofences.insert(0, await _backend.createGeofence(body));
    }
    notifyListeners();
  }

  Future<void> toggleGeofence(Geofence g) async {
    final next = g.active ? 'inactive' : 'active';
    if (!demo) await _backend.updateGeofence(g.id, {'status': next});
    g.status = next;
    notifyListeners();
  }

  Future<void> deleteGeofence(Geofence g) async {
    if (!demo) await _backend.deleteGeofence(g.id);
    geofences.removeWhere((x) => x.id == g.id);
    notifyListeners();
  }

  /// Distance in metres from the vehicle to the centre of [g].
  double? distanceTo(Geofence g) {
    final v = vehicle;
    if (v == null || !v.hasLocation || g.centerLat == null || g.centerLng == null) return null;
    return _haversine(v.latitude!, v.longitude!, g.centerLat!, g.centerLng!);
  }

  bool? isInside(Geofence g) {
    final d = distanceTo(g);
    return d == null ? null : d <= g.radiusMeters;
  }

  // ----------------------------------------------------------- profile

  Future<void> saveProfile(String fullName, String phone) async {
    if (demo) {
      profile!
        ..fullName = fullName
        ..phone = phone;
    } else {
      profile = await _backend.saveProfile(fullName, phone);
    }
    notifyListeners();
  }

  Future<void> changePassword(String current, String next) async {
    if (demo) return;
    await _backend.changePassword(current, next);
  }

  // -------------------------------------------------------------- risk

  /// Server-side risk score (backend `RiskScoringEngine`) when signed in;
  /// computed locally from events with the same weights in demo mode
  /// (theft 35 %, crash 25 %, geofence 20 %, tampering 20 %).
  RiskBreakdown get risk {
    if (!demo && _serverRisk != null) return _serverRisk!;
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final recent = events.where((e) => e.createdAt == null || e.createdAt!.isAfter(cutoff));
    double factor(Set<String> types) {
      final list = recent.where((e) => types.contains(e.eventType)).toList();
      if (list.isEmpty) return 0;
      final top = list.map((e) => e.isOpen ? e.riskScore : e.riskScore * 0.4).reduce(math.max);
      return (top + (list.length - 1) * 5).clamp(0, 100).toDouble();
    }

    return RiskBreakdown([
      RiskFactor('Theft & unauthorized movement', factor({'unauthorized_movement'}), 0.35),
      RiskFactor('Collision & impact', factor({'crash_detected'}), 0.25),
      RiskFactor('Geofence violations', factor({'geofence_breach'}), 0.20),
      RiskFactor('Tampering & power', factor({'tampering', 'power_loss', 'device_offline'}), 0.20),
    ]);
  }

  // -------------------------------------------------------------- demo

  void startDemo() {
    _pollTimer?.cancel();
    demo = true;
    profile = UserProfile(
      email: 'demo@smrod.app',
      fullName: 'Tewdros Alemu',
      phone: '+251 911 234 567',
      role: 'owner',
    );
    vehicle = _demoVehicle();
    final now = DateTime.now();
    Map<String, dynamic> ev(String id, String type, String sev, int score, String status,
            Duration ago, String desc) =>
        {
          'id': id,
          'event_type': type,
          'severity': sev,
          'risk_score': score,
          'status': status,
          'vehicle_id': vehicle!.id,
          'vehicle_plate': vehicle!.plateNumber,
          'description': desc,
          'location_name': 'Bole Road, Addis Ababa',
          'occurred_at': now.subtract(ago).toIso8601String(),
        };
    events = [
      ev('EVT-1', 'unauthorized_movement', 'moderate', 42, 'new', const Duration(minutes: 5),
          'Vibration detected while parked.'),
      ev('EVT-2', 'geofence_breach', 'low', 25, 'new', const Duration(hours: 1),
          'Vehicle left "Home" zone at 42 km/h.'),
      ev('EVT-3', 'power_loss', 'moderate', 30, 'new', const Duration(hours: 3),
          'Battery voltage dipped to 11.9 V for 3 s.'),
      ev('EVT-4', 'tampering', 'high', 70, 'resolved', const Duration(days: 1),
          'OBD port access attempt blocked by Vehicle Firewall.'),
    ].map(SecurityEvent.fromRow).toList();
    commands = [
      RemoteCommand.fromRow({
        'id': 'CMD-1',
        'command_type': 'lock_doors',
        'status': 'executed',
        'delivery_latency_ms': 142,
        'safety_check_passed': true,
        'created_at': now.subtract(const Duration(hours: 2)).toIso8601String(),
      }),
    ];
    geofences = [
      Geofence.fromRow({
        'id': 'GEO-1',
        'name': 'Home',
        'radius_meters': 2000,
        'center_lat': 8.9950,
        'center_lng': 38.7880,
        'status': 'active',
      }),
      Geofence.fromRow({
        'id': 'GEO-2',
        'name': 'Office',
        'radius_meters': 800,
        'center_lat': 9.0105,
        'center_lng': 38.7612,
        'status': 'inactive',
      }),
    ];
    doorsLocked = true;
    aiModel = 'Demo mode';
    trail
      ..clear()
      ..addAll(const [
        (8.9950, 38.7880),
        (8.9985, 38.7840),
        (9.0020, 38.7795),
        (9.0048, 38.7760),
      ]);
    notifyListeners();
    _demoTimer?.cancel();
    _demoTimer = Timer.periodic(const Duration(seconds: 3), (_) => _demoTick());
  }

  Timer? _demoTimer;
  final _rnd = math.Random();

  void _demoTick() {
    if (!demo) {
      _demoTimer?.cancel();
      return;
    }
    final v = vehicle;
    if (v == null || v.isImmobilized) return;
    v.latitude = v.latitude! + 0.0004 + _rnd.nextDouble() * 0.0002;
    v.longitude = v.longitude! - 0.0003 - _rnd.nextDouble() * 0.0002;
    v.currentSpeed = 30 + _rnd.nextInt(25).toDouble();
    v.isMoving = true;
    _pushTrail();
    notifyListeners();
  }

  Vehicle _demoVehicle() => Vehicle(
        id: 'VEH-DEMO',
        plateNumber: 'AA 3-B12345',
        make: 'Toyota',
        model: 'Corolla',
        deviceId: 'VSCU-100-DEMO',
        deviceOnline: true,
        ownerEmail: 'demo@smrod.app',
        latitude: 9.0048,
        longitude: 38.7760,
        currentSpeed: 0,
        batteryVoltage: 12.6,
        fuelLevel: 68,
        odometerKm: 48213,
        cabinTempC: 28,
        engineTempC: 88,
        tirePressureKpa: 232,
        lastLocationTime: DateTime.now().toIso8601String(),
        updatedAt: DateTime.now(),
      );
}

double _haversine(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  return 2 * r * math.asin(math.sqrt(a));
}
