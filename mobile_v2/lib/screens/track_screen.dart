import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../data/location_search_service.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Live tracking on OpenStreetMap: vehicle position polled from the SMROD
/// API (`/me/live/`), device GNSS position, place search, session trail and
/// geofence circles.
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _map = MapController();
  final s = AppState.instance;
  final _search = LocationSearchService();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  bool _followVehicle = true;
  bool _mapReady = false;
  bool _searchOpen = false;
  bool _searchLoading = false;
  List<LocationSearchResult> _searchResults = const [];
  String? _searchError;
  LatLng? _searchPin;
  Timer? _searchDebounce;

  LatLng? _devicePos;
  bool _locating = false;
  String? _locationNote;
  StreamSubscription<Position>? _positionSub;

  bool _showEmergencyPlaces = false;
  bool _loadingEmergencyPlaces = false;
  List<NearbyEmergencyPlace> _emergencyPlaces = const [];

  static const _fallback = LatLng(9.0300, 38.7400); // Addis Ababa

  LatLng? get _vehiclePos {
    final v = s.vehicle;
    if (v == null || !v.hasLocation) return null;
    return LatLng(v.latitude!, v.longitude!);
  }

  @override
  void initState() {
    super.initState();
    s.addListener(_onState);
    _initDeviceLocation();
  }

  @override
  void dispose() {
    s.removeListener(_onState);
    _searchDebounce?.cancel();
    _positionSub?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onState() {
    final p = _vehiclePos;
    if (_followVehicle && _mapReady && p != null) {
      _map.move(p, _map.camera.zoom);
    }
  }

  Future<void> _initDeviceLocation() async {
    final ok = await _ensureLocationPermission(request: true);
    if (!ok || !mounted) return;
    await _refreshDeviceLocation(center: false, silent: true);
    await _startLocationStream();
  }

  Future<bool> _ensureLocationPermission({bool request = false}) async {
    try {
      final serviceOn = await Geolocator.isLocationServiceEnabled();
      if (!serviceOn) {
        if (mounted) {
          setState(() => _locationNote = 'Location services are off');
        }
        return false;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && request) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (mounted) {
          setState(() => _locationNote = 'Location permission denied');
        }
        return false;
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() =>
              _locationNote = kIsWeb
                  ? 'Location blocked in the browser'
                  : 'Location permanently denied — enable in Settings');
        }
        return false;
      }

      if (mounted && _locationNote != null) {
        setState(() => _locationNote = null);
      }
      return true;
    } catch (_) {
      if (mounted) {
        setState(() =>
            _locationNote = kIsWeb
                ? 'Location unavailable in this browser'
                : 'Unable to access device location');
      }
      return false;
    }
  }

  Future<void> _startLocationStream() async {
    await _positionSub?.cancel();
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 8,
    );
    try {
      _positionSub = Geolocator.getPositionStream(locationSettings: settings).listen(
        (pos) {
          if (!mounted) return;
          setState(() => _devicePos = LatLng(pos.latitude, pos.longitude));
        },
        onError: (_) {
          // Keep last known device position; user can retry via My Location.
        },
      );
    } catch (_) {
      // Stream unsupported (rare); one-shot refresh still works.
    }
  }

  Future<void> _refreshDeviceLocation({required bool center, bool silent = false}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final ok = await _ensureLocationPermission(request: true);
      if (!ok) {
        if (!silent && mounted) {
          showSnack(
            context,
            _locationNote ?? 'Location permission required',
            icon: Icons.location_disabled_rounded,
            color: AppColors.amber,
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _devicePos = point;
        _followVehicle = false;
        _locationNote = null;
      });
      if (center && _mapReady) {
        _map.move(point, 16);
      }
    } catch (_) {
      if (!silent && mounted) {
        showSnack(
          context,
          kIsWeb ? 'Could not read browser location' : 'Could not get a GPS fix',
          icon: Icons.gps_off_rounded,
          color: AppColors.amber,
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _recenterVehicle() {
    final p = _vehiclePos;
    if (p == null) {
      showSnack(context, 'Waiting for a GPS fix from the VSCU-100',
          icon: Icons.gps_not_fixed_rounded, color: AppColors.amber);
      return;
    }
    setState(() => _followVehicle = true);
    _map.move(p, 16);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () => _runSearch(value));
  }

  Future<void> _runSearch(String value) async {
    if (value.trim().length < 2) {
      setState(() {
        _searchResults = const [];
        _searchError = null;
        _searchLoading = false;
      });
      return;
    }
    setState(() {
      _searchLoading = true;
      _searchError = null;
    });
    try {
      final results = await _search.search(value);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searchLoading = false;
        if (results.isEmpty) _searchError = 'No places found';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchLoading = false;
        _searchError = 'Search failed. Try again.';
        _searchResults = const [];
      });
    }
  }

  void _pickSearchResult(LocationSearchResult result) {
    _searchFocus.unfocus();
    setState(() {
      _searchPin = result.point;
      _searchResults = const [];
      _searchOpen = false;
      _followVehicle = false;
      _searchCtrl.text = result.name;
    });
    if (_mapReady) _map.move(result.point, 15);
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchFocus.unfocus();
    setState(() {
      _searchOpen = false;
      _searchResults = const [];
      _searchError = null;
    });
  }

  Future<void> _toggleEmergencyPlaces() async {
    if (_loadingEmergencyPlaces) return;
    if (_showEmergencyPlaces) {
      setState(() => _showEmergencyPlaces = false);
      return;
    }
    final center = _vehiclePos ?? _devicePos ?? _fallback;
    setState(() => _loadingEmergencyPlaces = true);
    try {
      final places = await _search.fetchNearbyEmergencyPlaces(center);
      if (!mounted) return;
      setState(() {
        _emergencyPlaces = places;
        _showEmergencyPlaces = true;
      });
      if (places.isEmpty) {
        showSnack(context, 'No nearby hospitals or police stations found within 5 km.',
            icon: Icons.info_outline_rounded, color: AppColors.amber);
      } else {
        showSnack(context, 'Showing ${places.length} nearby hospitals & police stations.',
            icon: Icons.local_hospital_rounded, color: AppColors.greenBright);
      }
    } catch (_) {
      if (mounted) {
        showSnack(context, 'Could not load nearby hospitals & police stations.',
            icon: Icons.warning_amber_rounded, color: AppColors.amber);
      }
    } finally {
      if (mounted) setState(() => _loadingEmergencyPlaces = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final v = s.vehicle;
        final p = _vehiclePos;
        return Stack(children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: p ?? _devicePos ?? _fallback,
                initialZoom: 15,
                backgroundColor: AppColors.darker,
                onMapReady: () => _mapReady = true,
                onPositionChanged: (_, hasGesture) {
                  if (hasGesture && _followVehicle) setState(() => _followVehicle = false);
                },
                onTap: (_, __) {
                  if (_searchOpen) _closeSearch();
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.vscu100.app',
                  tileBuilder: darkModeTileBuilder,
                ),
                CircleLayer(circles: [
                  for (final g in s.geofences)
                    if (g.centerLat != null && g.centerLng != null)
                      CircleMarker(
                        point: LatLng(g.centerLat!, g.centerLng!),
                        radius: g.radiusMeters,
                        useRadiusInMeter: true,
                        color: (g.active ? AppColors.teal : AppColors.textMuted)
                            .withValues(alpha: 0.10),
                        borderColor: (g.active ? AppColors.teal : AppColors.textMuted)
                            .withValues(alpha: 0.7),
                        borderStrokeWidth: 1.5,
                      ),
                ]),
                if (s.trail.length > 1)
                  PolylineLayer(polylines: [
                    Polyline(
                      points: [for (final t in s.trail) LatLng(t.$1, t.$2)],
                      strokeWidth: 4,
                      color: AppColors.greenBright,
                    ),
                  ]),
                MarkerLayer(markers: [
                  if (_searchPin != null)
                    Marker(
                      point: _searchPin!,
                      width: 40,
                      height: 40,
                      child: const Icon(Icons.place_rounded, color: AppColors.amber, size: 36),
                    ),
                  if (_devicePos != null)
                    Marker(
                      point: _devicePos!,
                      width: 44,
                      height: 44,
                      child: const _DeviceLocationMarker(),
                    ),
                  if (_showEmergencyPlaces)
                    for (final place in _emergencyPlaces)
                      Marker(
                        point: place.point,
                        width: 42,
                        height: 42,
                        child: GestureDetector(
                          onTap: () => showSnack(
                            context,
                            '${place.kind == 'police' ? 'Police' : 'Hospital'}: ${place.name} (${place.distanceKm} km)',
                            icon: place.kind == 'police'
                                ? Icons.local_police_rounded
                                : Icons.local_hospital_rounded,
                            color: place.kind == 'police' ? const Color(0xFF3B82F6) : AppColors.red,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: place.kind == 'police'
                                  ? const Color(0xFF1D4ED8)
                                  : AppColors.red,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(color: Colors.black45, blurRadius: 6),
                              ],
                            ),
                            child: Icon(
                              place.kind == 'police'
                                  ? Icons.local_police_rounded
                                  : Icons.local_hospital_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                  if (p != null)
                    Marker(
                      point: p,
                      width: 56,
                      height: 56,
                      child: _VehicleMarker(heading: v?.heading ?? 0, alert: !s.secure),
                    ),
                ]),
                SimpleAttributionWidget(
                  source: const Text('© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 11)),
                  alignment: Alignment.topLeft,
                ),
              ],
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  gradient: LinearGradient(colors: [
                    AppColors.dark.withValues(alpha: 0.92),
                    AppColors.dark.withValues(alpha: 0.85),
                  ]),
                  child: Row(children: [
                    const Icon(Icons.near_me_rounded, color: AppColors.greenBright),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Live Tracking',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                    ),
                    ProtectedBadge(
                      label: p == null ? 'No GPS' : (v!.online ? 'Live' : 'Last known'),
                      dot: true,
                      warning: p == null || !v!.online,
                    ),
                  ]),
                ),
              ),
              if (_searchOpen)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _LocationSearchPanel(
                    controller: _searchCtrl,
                    focusNode: _searchFocus,
                    loading: _searchLoading,
                    error: _searchError,
                    results: _searchResults,
                    onChanged: _onSearchChanged,
                    onClose: _closeSearch,
                    onPick: _pickSearchResult,
                  ),
                )
              else
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16, top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FloatingActionButton.small(
                          heroTag: 'place-search',
                          tooltip: 'Search place',
                          backgroundColor: AppColors.surface,
                          onPressed: () {
                            setState(() => _searchOpen = true);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) _searchFocus.requestFocus();
                            });
                          },
                          child: const Icon(Icons.search_rounded, color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        FloatingActionButton.small(
                          heroTag: 'my-location',
                          tooltip: 'My location',
                          backgroundColor:
                              _devicePos != null ? AppColors.teal : AppColors.surface,
                          onPressed: _locating
                              ? null
                              : () => _refreshDeviceLocation(center: true),
                          child: _locating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.my_location_rounded, color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        FloatingActionButton.small(
                          heroTag: 'recenter-vehicle',
                          tooltip: 'Follow vehicle',
                          backgroundColor:
                              _followVehicle ? AppColors.green : AppColors.surface,
                          onPressed: _recenterVehicle,
                          child: Icon(
                              _followVehicle
                                  ? Icons.gps_fixed_rounded
                                  : Icons.gps_not_fixed_rounded,
                              color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        FloatingActionButton.small(
                          heroTag: 'nearby-emergency',
                          tooltip: 'Nearby hospitals & police',
                          backgroundColor:
                              _showEmergencyPlaces ? AppColors.red : AppColors.surface,
                          onPressed: _loadingEmergencyPlaces ? null : _toggleEmergencyPlaces,
                          child: _loadingEmergencyPlaces
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.local_hospital_rounded, color: Colors.white),
                        ),
                        if (_locationNote != null) ...[
                          const SizedBox(height: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 180),
                            child: Material(
                              color: AppColors.surface.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: Text(
                                  _locationNote!,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                      color: AppColors.amber, fontSize: 11, height: 1.25),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                child: GlassCard(
                  gradient: LinearGradient(colors: [
                    AppColors.dark.withValues(alpha: 0.95),
                    AppColors.surface.withValues(alpha: 0.95),
                  ]),
                  child: Column(children: [
                    Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/images/car_hero.png',
                            width: 80, height: 50, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(v?.displayName ?? '-',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          Text(
                              p == null
                                  ? 'Location not reported yet'
                                  : '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                        ]),
                      ),
                    ]),
                    const Divider(color: Colors.white12, height: 24),
                    Row(children: [
                      _stat(Icons.speed_rounded, '${(v?.currentSpeed ?? 0).round()} km/h', 'Speed'),
                      _stat(Icons.explore_rounded, _compass(v?.heading ?? 0), 'Heading'),
                      _stat(Icons.update_rounded, timeAgo(v?.updatedAt), 'Updated'),
                    ]),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: OutlineButtonX(
                          label: 'Geofences',
                          icon: Icons.radar_rounded,
                          onPressed: () => Navigator.pushNamed(context, Routes.geofences),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlineButtonX(
                          label: 'Horn & Lights',
                          icon: Icons.campaign_rounded,
                          onPressed: () async {
                            try {
                              await s.sendCommand('trigger_alarm');
                              if (context.mounted) showSnack(context, 'Horn & lights activated');
                            } catch (e) {
                              if (context.mounted) showError(context, e);
                            }
                          },
                        ),
                      ),
                    ]),
                  ]),
                ),
              ),
            ]),
          ),
        ]);
      },
    );
  }

  static String _compass(double h) {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return dirs[((h % 360) / 45).round() % 8];
  }

  Widget _stat(IconData i, String v, String l) => Expanded(
        child: Column(children: [
          Icon(i, color: AppColors.greenBright, size: 22),
          const SizedBox(height: 4),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(l, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ]),
      );
}

class _LocationSearchPanel extends StatelessWidget {
  const _LocationSearchPanel({
    required this.controller,
    required this.focusNode,
    required this.loading,
    required this.error,
    required this.results,
    required this.onChanged,
    required this.onClose,
    required this.onPick,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool loading;
  final String? error;
  final List<LocationSearchResult> results;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final ValueChanged<LocationSearchResult> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            const Icon(Icons.search_rounded, color: AppColors.greenBright),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Search place or address',
                  hintStyle: TextStyle(color: AppColors.textSecondary),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(10),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.greenBright),
                ),
              )
            else
              IconButton(
                tooltip: 'Close search',
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
              ),
          ]),
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          GlassCard(
            padding: const EdgeInsets.all(12),
            child: Text(error!, style: const TextStyle(color: AppColors.amber, fontSize: 13)),
          ),
        ],
        if (results.isNotEmpty) ...[
          const SizedBox(height: 8),
          GlassCard(
            padding: EdgeInsets.zero,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: results.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white12),
                itemBuilder: (context, index) {
                  final item = results[index];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.place_outlined, color: AppColors.greenBright),
                    title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(item.place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    onTap: () => onPick(item),
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DeviceLocationMarker extends StatelessWidget {
  const _DeviceLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.teal.withValues(alpha: 0.22),
        ),
      ),
      Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.teal,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.6), blurRadius: 8)],
        ),
      ),
    ]);
  }
}

class _VehicleMarker extends StatelessWidget {
  const _VehicleMarker({required this.heading, required this.alert});
  final double heading;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = alert ? AppColors.amber : AppColors.green;
    return Stack(alignment: Alignment.center, children: [
      Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.withValues(alpha: 0.25)),
      ),
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.7), blurRadius: 12)],
        ),
        child: Transform.rotate(
          angle: heading * math.pi / 180,
          child: const Icon(Icons.navigation_rounded, color: Colors.white, size: 16),
        ),
      ),
    ]);
  }
}
