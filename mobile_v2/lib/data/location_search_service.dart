import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

import 'backend.dart';

class LocationSearchResult {
  const LocationSearchResult({
    required this.name,
    required this.place,
    required this.point,
  });

  final String name;
  final String place;
  final LatLng point;
}

class NearbyEmergencyPlace {
  const NearbyEmergencyPlace({
    required this.name,
    required this.kind,
    required this.point,
    required this.distanceKm,
  });

  final String name;
  final String kind; // 'hospital' | 'police'
  final LatLng point;
  final double distanceKm;
}

/// Free-form place search via OpenStreetMap Nominatim.
///
/// Sends a descriptive User-Agent as required by Nominatim's usage policy.
class LocationSearchService {
  LocationSearchService({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 12),
              headers: const {
                'User-Agent': 'SMROD-VSCU100/1.0 (com.smrod.smrod_vscu100; vehicle-security)',
                'Accept': 'application/json',
              },
            ));

  final Dio _dio;

  Future<List<LocationSearchResult>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];

    final response = await _dio.get<List<dynamic>>(
      'https://nominatim.openstreetmap.org/search',
      queryParameters: {
        'q': trimmed,
        'format': 'json',
        'addressdetails': 0,
        'limit': 6,
      },
    );

    final rows = response.data;
    if (rows == null) return const [];

    return rows
        .whereType<Map>()
        .map((row) {
          final lat = double.tryParse('${row['lat']}');
          final lon = double.tryParse('${row['lon']}');
          if (lat == null || lon == null) return null;
          final display = '${row['display_name'] ?? 'Place'}';
          final short = display.split(',').first.trim();
          return LocationSearchResult(
            name: short.isEmpty ? display : short,
            place: display,
            point: LatLng(lat, lon),
          );
        })
        .whereType<LocationSearchResult>()
        .toList();
  }

  /// Fetches nearby hospitals/clinics and police stations around [center] via the SMROD backend.
  Future<List<NearbyEmergencyPlace>> fetchNearbyEmergencyPlaces(
    LatLng center, {
    int radiusMeters = 5000,
  }) async {
    final data = await Backend.instance.nearbyEmergency(center.latitude, center.longitude);
    final out = <NearbyEmergencyPlace>[];

    void addList(dynamic rawList, String kind) {
      if (rawList is! List) return;
      for (final raw in rawList) {
        if (raw is! Map) continue;
        final lat = (raw['lat'] as num?)?.toDouble();
        final lng = (raw['lng'] as num?)?.toDouble();
        final name = '${raw['name'] ?? ''}'.trim();
        final dist = (raw['distance_km'] as num?)?.toDouble() ?? 0.0;
        if (lat == null || lng == null || name.isEmpty) continue;
        out.add(NearbyEmergencyPlace(
          name: name,
          kind: kind,
          point: LatLng(lat, lng),
          distanceKm: dist,
        ));
      }
    }

    addList(data['hospitals'], 'hospital');
    addList(data['police_stations'], 'police');
    out.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return out;
  }
}
