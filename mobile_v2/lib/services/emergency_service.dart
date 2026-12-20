import 'dart:math' as math;

import 'package:url_launcher/url_launcher.dart';

import '../data/backend.dart';

class EmergencyStation {
  const EmergencyStation({
    required this.name,
    required this.kind,
    required this.distanceKm,
    required this.phone,
    this.lat,
    this.lng,
  });

  final String name;
  final String kind; // 'hospital' | 'police'
  final double distanceKm;
  final String phone;
  final double? lat;
  final double? lng;
}

class CrashDispatch {
  const CrashDispatch({
    required this.incidentId,
    required this.incidentTitle,
    required this.hospital,
    required this.police,
    required this.announcedAt,
    required this.sosSent,
  });

  final String incidentId;
  final String incidentTitle;
  final EmergencyStation hospital;
  final EmergencyStation police;
  final DateTime announcedAt;
  final bool sosSent;
}

class EmergencyService {
  EmergencyService._();
  static final EmergencyService instance = EmergencyService._();

  static const _fallbackHospitals = [
    ('Black Lion (Tikur Anbessa) Hospital', 9.0205, 38.7493, '907'),
    ('St. Paul\'s Hospital', 9.0488, 38.7286, '907'),
    ('Hayat Hospital', 9.0054, 38.7850, '907'),
    ('Betezata General Hospital', 9.0132, 38.7589, '907'),
  ];

  static const _fallbackPolice = [
    ('Addis Ababa Police Commission HQ', 9.0265, 38.7524, '991'),
    ('Bole Sub-City Police Station', 8.9974, 38.7867, '991'),
    ('Kirkos Sub-City Police Office', 9.0085, 38.7568, '991'),
    ('Arada Sub-City Police Office', 9.0357, 38.7517, '991'),
  ];

  Future<(EmergencyStation hospital, EmergencyStation police)> findNearest(
      double lat, double lng) async {
    try {
      final data = await Backend.instance.nearbyEmergency(lat, lng);
      final hospitals = (data['hospitals'] as List?) ?? const [];
      final policeList = (data['police_stations'] as List?) ?? const [];

      EmergencyStation? parseItem(dynamic raw, String kind, String defaultPhone) {
        if (raw is! Map) return null;
        final name = '${raw['name'] ?? ''}'.trim();
        final elLat = (raw['lat'] as num?)?.toDouble();
        final elLng = (raw['lng'] as num?)?.toDouble();
        final dist = (raw['distance_km'] as num?)?.toDouble();
        final rawPhone = '${raw['phone'] ?? ''}'.trim();
        if (name.isEmpty || elLat == null || elLng == null) return null;
        return EmergencyStation(
          name: name,
          kind: kind,
          distanceKm: dist ?? _haversineKm(lat, lng, elLat, elLng),
          phone: rawPhone.isNotEmpty ? rawPhone : defaultPhone,
          lat: elLat,
          lng: elLng,
        );
      }

      final bestHospital = hospitals.isNotEmpty ? parseItem(hospitals.first, 'hospital', '907') : null;
      final bestPolice = policeList.isNotEmpty ? parseItem(policeList.first, 'police', '991') : null;

      return (
        bestHospital ?? _nearestFallback(lat, lng, 'hospital', _fallbackHospitals),
        bestPolice ?? _nearestFallback(lat, lng, 'police', _fallbackPolice),
      );
    } catch (_) {
      return (
        _nearestFallback(lat, lng, 'hospital', _fallbackHospitals),
        _nearestFallback(lat, lng, 'police', _fallbackPolice),
      );
    }
  }

  EmergencyStation _nearestFallback(
    double lat,
    double lng,
    String kind,
    List<(String, double, double, String)> list,
  ) {
    EmergencyStation? best;
    for (final item in list) {
      final d = _haversineKm(lat, lng, item.$2, item.$3);
      if (best == null || d < best.distanceKm) {
        best = EmergencyStation(
          name: item.$1,
          kind: kind,
          distanceKm: d,
          phone: item.$4,
          lat: item.$2,
          lng: item.$3,
        );
      }
    }
    return best!;
  }

  Future<bool> callHospital(EmergencyStation hospital) async {
    final phone = hospital.phone.trim();
    if (phone.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendEmergencySms(
    EmergencyStation hospital, {
    required String plate,
    required String ownerName,
    required String eventTitle,
    required double lat,
    required double lng,
  }) async {
    final phone = hospital.phone.trim();
    if (phone.isEmpty) return false;
    final body = 'EMERGENCY $eventTitle! Vehicle: $plate, Owner: $ownerName. '
        'Location: https://maps.google.com/?q=$lat,$lng';
    final uri = Uri(scheme: 'sms', path: phone, queryParameters: {'body': body});
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
