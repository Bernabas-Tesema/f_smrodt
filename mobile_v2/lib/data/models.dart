// Data models for the SMROD Django REST API (`backend1/apps/api/serializers.py`).

double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
int _i(dynamic v, [int fallback = 0]) =>
    v == null ? fallback : (v is num ? v.toInt() : int.tryParse('$v') ?? fallback);

DateTime? _date(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse('$v')?.toLocal();
}

class Vehicle {
  Vehicle({
    required this.id,
    required this.plateNumber,
    this.vin,
    this.make,
    this.model,
    this.year,
    this.color,
    this.ownerName,
    this.ownerEmail,
    this.ownerPhone,
    this.deviceId,
    this.deviceOnline = false,
    this.status = 'active',
    this.securityStatus = 'normal',
    this.isImmobilized = false,
    this.currentSpeed = 0,
    this.isMoving = false,
    this.hasIncident = false,
    this.heading = 0,
    this.latitude,
    this.longitude,
    this.lastLocationTime,
    this.batteryVoltage,
    this.fuelLevel,
    this.odometerKm,
    this.cabinTempC,
    this.engineTempC,
    this.tirePressureKpa,
    this.engineRunning = false,
    this.updatedAt,
  });

  final String id;
  String plateNumber;
  String? vin;
  String? make;
  String? model;
  int? year;
  String? color;
  String? ownerName;
  String? ownerEmail;
  String? ownerPhone;
  String? deviceId;
  bool deviceOnline;
  String status; // active | inactive | maintenance
  String securityStatus; // normal | warning | critical
  bool isImmobilized;
  double currentSpeed;
  bool isMoving;
  bool hasIncident;
  double heading;
  double? latitude;
  double? longitude;
  String? lastLocationTime;
  double? batteryVoltage;
  double? fuelLevel;
  double? odometerKm;
  double? cabinTempC;
  double? engineTempC;
  double? tirePressureKpa; // lowest tyre
  bool engineRunning;
  DateTime? updatedAt;

  String get displayName {
    final n = [make, model].where((e) => e != null && e.isNotEmpty).join(' ');
    return n.isEmpty ? plateNumber : n;
  }

  bool get online => deviceOnline;
  bool get hasLocation => latitude != null && longitude != null;

  /// 12 V lead-acid estimate: 11.8 V ≈ 0 %, 12.7 V ≈ 100 %.
  int? get batteryPercent {
    final v = batteryVoltage;
    if (v == null) return null;
    return (((v - 11.8) / 0.9) * 100).clamp(0, 100).round();
  }

  factory Vehicle.fromRow(Map<String, dynamic> r) {
    final device = r['device'] is Map ? Map<String, dynamic>.from(r['device']) : null;
    return Vehicle(
        id: '${r['id']}',
        plateNumber: r['plate_number'] ?? '',
        vin: r['vin'],
        make: r['make'],
        model: r['model'],
        year: r['year'] == null ? null : _i(r['year']),
        color: r['color'],
        ownerName: r['owner_name'],
        ownerEmail: r['owner_email'],
        ownerPhone: r['owner_phone'],
        deviceId: device?['serial_number'],
        deviceOnline: device?['online'] == true,
        status: r['status'] ?? 'active',
        securityStatus: r['security_status'] ?? 'normal',
        isImmobilized: r['is_immobilized'] == true,
        currentSpeed: _d(r['current_speed']) ?? 0,
        isMoving: r['is_moving'] == true,
        hasIncident: r['security_status'] == 'critical',
        heading: _d(r['heading']) ?? 0,
        latitude: _d(r['latitude']),
        longitude: _d(r['longitude']),
        lastLocationTime: r['last_telemetry_at'],
        batteryVoltage: _d(r['battery_voltage']),
        fuelLevel: _d(r['fuel_level']),
        odometerKm: _d(r['odometer_km']),
        cabinTempC: _d(r['cabin_temp_c']),
        engineTempC: _d(r['engine_temp_c']),
        tirePressureKpa: _d(r['tire_pressure_kpa']),
        engineRunning: r['engine_running'] == true,
        updatedAt: _date(r['last_telemetry_at']) ?? _date(device?['last_ping_at']),
      );
  }
}

class SecurityEvent {
  SecurityEvent({
    required this.id,
    required this.eventType,
    this.timestamp,
    this.vehicleId,
    this.vehiclePlate,
    this.severity = 'moderate',
    this.riskScore = 50,
    this.status = 'new',
    this.latitude,
    this.longitude,
    this.locationName,
    this.description,
    this.assignedOperator,
    this.resolutionNotes,
    this.createdAt,
  });

  final String id;
  final String eventType;
  final String? timestamp;
  final String? vehicleId;
  final String? vehiclePlate;
  final String severity; // critical | high | moderate | low
  final int riskScore;
  String status; // new | acknowledged | investigating | resolved
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final String? description;
  final String? assignedOperator;
  final String? resolutionNotes;
  final DateTime? createdAt;

  bool get isOpen => status != 'resolved';

  String get title => switch (eventType) {
        'unauthorized_movement' => 'Unauthorized movement',
        'tampering' => 'Tamper attempt',
        'power_loss' => 'Power loss',
        'crash_detected' => 'Crash detected',
        'geofence_breach' => 'Geofence breach',
        'device_offline' => 'Device offline',
        'sos_emergency' => 'SOS emergency',
        'unauthorized_start' => 'Unauthorized start attempt',
        'biometric_start_denied' => 'Biometric start denied',
        _ => eventType.replaceAll('_', ' '),
      };

  factory SecurityEvent.fromRow(Map<String, dynamic> r) => SecurityEvent(
        id: '${r['id']}',
        eventType: r['event_type'] ?? 'unauthorized_movement',
        timestamp: r['occurred_at'],
        vehicleId: r['vehicle']?.toString(),
        vehiclePlate: r['vehicle_plate'],
        severity: r['severity'] ?? 'moderate',
        riskScore: _i(r['risk_score'], 50),
        status: r['status'] ?? 'new',
        latitude: _d(r['latitude']),
        longitude: _d(r['longitude']),
        locationName: r['location_name'],
        description: r['description'],
        assignedOperator: r['assigned_operator'],
        resolutionNotes: r['resolution_notes'],
        createdAt: _date(r['occurred_at']) ?? _date(r['created_at']),
      );
}

class RemoteCommand {
  RemoteCommand({
    required this.id,
    required this.commandType,
    this.vehicleId,
    this.status = 'queued',
    this.issuedBy,
    this.safetyCheckPassed = false,
    this.deliveryLatencyMs,
    this.executionResult,
    this.createdAt,
  });

  final String id;
  final String commandType;
  final String? vehicleId;
  String status; // queued | dispatched | acknowledged | executed | failed
  final String? issuedBy;
  final bool safetyCheckPassed;
  final int? deliveryLatencyMs;
  final String? executionResult;
  final DateTime? createdAt;

  String get label => switch (commandType) {
        'immobilize' => 'Immobilize engine',
        'mobilize' => 'Release immobilizer',
        'trigger_alarm' => 'Horn & lights',
        'lock_doors' => 'Lock doors',
        'unlock_doors' => 'Unlock doors',
        'start_engine' => 'Start engine',
        'diagnostics_ping' => 'Diagnostics ping',
        'reboot_device' => 'Reboot device',
        _ => commandType,
      };

  factory RemoteCommand.fromRow(Map<String, dynamic> r) => RemoteCommand(
        id: '${r['id']}',
        commandType: r['command_type'] ?? 'diagnostics_ping',
        vehicleId: r['vehicle']?.toString(),
        status: r['status'] ?? 'queued',
        issuedBy: r['issued_by'],
        safetyCheckPassed: r['safety_check_passed'] == true,
        deliveryLatencyMs: r['delivery_latency_ms'] == null ? null : _i(r['delivery_latency_ms']),
        executionResult: r['execution_result'],
        createdAt: _date(r['created_at']),
      );

  bool get pending => status == 'queued' || status == 'dispatched' || status == 'acknowledged';
}

class Geofence {
  Geofence({
    required this.id,
    required this.name,
    this.type = 'circle',
    this.radiusMeters = 1500,
    this.centerLat,
    this.centerLng,
    this.status = 'active',
    this.speedLimitKmh,
    this.breachCount24h = 0,
  });

  final String id;
  final String name;
  final String type;
  final double radiusMeters;
  final double? centerLat;
  final double? centerLng;
  String status; // active | inactive
  final double? speedLimitKmh;
  final int breachCount24h;

  bool get active => status == 'active';

  factory Geofence.fromRow(Map<String, dynamic> r) => Geofence(
        id: '${r['id']}',
        name: r['name'] ?? 'Geofence',
        type: r['fence_type'] ?? 'circle',
        radiusMeters: _d(r['radius_meters']) ?? 1500,
        centerLat: _d(r['center_lat']),
        centerLng: _d(r['center_lng']),
        status: r['status'] ?? 'active',
        speedLimitKmh: _d(r['speed_limit_kmh']),
        breachCount24h: _i(r['breach_count_24h']),
      );
}

class UserProfile {
  UserProfile({
    required this.email,
    this.fullName = '',
    this.phone = '',
    this.role = 'owner',
  });

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        email: '${j['email'] ?? ''}',
        fullName: '${j['full_name'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        role: '${j['role'] ?? 'owner'}',
      );

  String email;
  String fullName;
  String phone;
  String role;

  String get firstName {
    final n = fullName.trim();
    if (n.isEmpty) return email.split('@').first;
    return n.split(' ').first;
  }
}

/// One factor of the risk score (mirrors backend RiskScoringEngine).
class RiskFactor {
  const RiskFactor(this.label, this.score, this.weight);
  final String label;
  final double score; // 0..100
  final double weight; // 0..1
  double get contribution => score * weight;
}

class RiskBreakdown {
  const RiskBreakdown(this.factors);
  final List<RiskFactor> factors;

  /// Parses `VehicleRiskScore.factor_breakdown` from the backend.
  static RiskBreakdown? fromJson(Map<String, dynamic>? j) {
    final b = j?['factor_breakdown'];
    if (b is! Map) return null;
    RiskFactor f(String key, String label, double w) {
      final m = b[key] is Map ? b[key] as Map : const {};
      return RiskFactor(label, _d(m['raw_score']) ?? 0, _d(m['weight']) ?? w);
    }

    return RiskBreakdown([
      f('theft_risk', 'Theft & unauthorized movement', 0.35),
      f('crash_history', 'Collision & impact', 0.25),
      f('geofence_breaches', 'Geofence violations', 0.20),
      f('sensor_tampering', 'Tampering & power', 0.20),
    ]);
  }

  int get score => factors.fold<double>(0, (a, f) => a + f.contribution).round().clamp(0, 100);

  String get category {
    final s = score;
    if (s >= 80) return 'critical';
    if (s >= 60) return 'high';
    if (s >= 30) return 'medium';
    return 'low';
  }

  RiskFactor get primary => factors.reduce((a, b) => a.contribution >= b.contribution ? a : b);
}

class AiAnalysis {
  const AiAnalysis({
    required this.summary,
    required this.rootCause,
    required this.steps,
    this.model,
    this.provider,
    this.confidence,
    this.fallbackReason,
  });
  final String summary;
  final String rootCause;
  final List<String> steps;
  final String? model;
  final String? provider; // "gemini" or "smrod-rules"
  final double? confidence;
  final String? fallbackReason;

  bool get byModel => provider != null && provider != 'smrod-rules';

  /// "Gemini · gemini-2.5-flash · 82% confidence" or "SMROD rules".
  String get sourceLabel {
    if (!byModel) return 'SMROD rule-based analysis';
    final name = '${provider![0].toUpperCase()}${provider!.substring(1)}';
    final c = confidence == null ? '' : ' · ${(confidence! * 100).round()}% confidence';
    return '$name · ${model ?? ''}$c';
  }

  factory AiAnalysis.fromJson(Map<String, dynamic> j) => AiAnalysis(
        summary: '${j['executive_summary'] ?? ''}',
        rootCause: '${j['root_cause_hypothesis'] ?? ''}',
        steps: ((j['recommended_next_steps'] as List?) ?? const []).map((e) => '$e').toList(),
        model: j['model_version']?.toString(),
        provider: j['provider']?.toString(),
        confidence: _d(j['confidence']),
        fallbackReason: j['fallback_reason']?.toString(),
      );
}

/// Pending remote biometric challenge for a physical key-start attempt.
class BiometricStartRequest {
  BiometricStartRequest({
    required this.id,
    required this.status,
    required this.keyHolderId,
    this.vehicleId,
    this.plateNumber,
    this.expiresAt,
    this.createdAt,
    this.decidedAt,
    this.biometricMethod,
    this.denialReason,
    this.startCommandId,
    this.secondsRemaining = 0,
  });

  final String id;
  final String status; // pending | approved | denied | expired
  final String keyHolderId;
  final String? vehicleId;
  final String? plateNumber;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final DateTime? decidedAt;
  final String? biometricMethod;
  final String? denialReason;
  final String? startCommandId;
  final int secondsRemaining;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isDenied => status == 'denied';
  bool get isExpired => status == 'expired';

  factory BiometricStartRequest.fromJson(Map<String, dynamic> j) => BiometricStartRequest(
        id: '${j['id']}',
        status: '${j['status'] ?? 'pending'}',
        keyHolderId: '${j['key_holder_id'] ?? ''}',
        vehicleId: j['vehicle_id']?.toString(),
        plateNumber: j['plate_number']?.toString(),
        expiresAt: _date(j['expires_at']),
        createdAt: _date(j['created_at']),
        decidedAt: _date(j['decided_at']),
        biometricMethod: j['biometric_method']?.toString(),
        denialReason: j['denial_reason']?.toString(),
        startCommandId: j['start_command_id']?.toString(),
        secondsRemaining: _i(j['seconds_remaining']),
      );
}

/// Everything returned by `GET /me/live/`.
class LiveSnapshot {
  const LiveSnapshot({
    this.vehicle,
    this.events = const [],
    this.commands = const [],
    this.geofences = const [],
    this.startAuthPending = const [],
    this.risk,
  });
  final Vehicle? vehicle;
  final List<SecurityEvent> events;
  final List<RemoteCommand> commands;
  final List<Geofence> geofences;
  final List<BiometricStartRequest> startAuthPending;
  final RiskBreakdown? risk;

  factory LiveSnapshot.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        ((j[k] as List?) ?? const []).map((e) => f(Map<String, dynamic>.from(e))).toList();
    return LiveSnapshot(
      vehicle: j['vehicle'] is Map ? Vehicle.fromRow(Map<String, dynamic>.from(j['vehicle'])) : null,
      events: list('events', SecurityEvent.fromRow),
      commands: list('commands', RemoteCommand.fromRow),
      geofences: list('geofences', Geofence.fromRow),
      startAuthPending: list('start_auth_pending', BiometricStartRequest.fromJson),
      risk: RiskBreakdown.fromJson(j['risk'] is Map ? Map<String, dynamic>.from(j['risk']) : null),
    );
  }
}

/// Result of `GET /me/devices/lookup/?serial=`.
class DeviceLookup {
  const DeviceLookup({
    required this.found,
    this.serialNumber,
    this.linkedToOtherAccount = false,
    this.plateNumber,
    this.make,
    this.model,
  });
  final bool found;
  final String? serialNumber;
  final bool linkedToOtherAccount;
  final String? plateNumber;
  final String? make;
  final String? model;

  bool get hasVehicle => plateNumber != null;

  factory DeviceLookup.fromJson(Map<String, dynamic> j) {
    final v = j['vehicle'] is Map ? j['vehicle'] as Map : null;
    return DeviceLookup(
      found: j['found'] == true,
      serialNumber: j['serial_number'],
      linkedToOtherAccount: j['linked_to_other_account'] == true,
      plateNumber: v?['plate_number'],
      make: v?['make'],
      model: v?['model'],
    );
  }
}
