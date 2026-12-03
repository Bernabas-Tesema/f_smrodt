import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Live tracking on OpenStreetMap: vehicle position polled from the SMROD
/// API (`/me/live/`), session trail and geofence circles.
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _map = MapController();
  final s = AppState.instance;
  bool _follow = true;
  bool _mapReady = false;

  static const _fallback = LatLng(9.0300, 38.7400); // Addis Ababa

  LatLng? get _pos {
    final v = s.vehicle;
    if (v == null || !v.hasLocation) return null;
    return LatLng(v.latitude!, v.longitude!);
  }

  @override
  void initState() {
    super.initState();
    s.addListener(_onState);
  }

  @override
  void dispose() {
    s.removeListener(_onState);
    super.dispose();
  }

  void _onState() {
    final p = _pos;
    if (_follow && _mapReady && p != null) {
      _map.move(p, _map.camera.zoom);
    }
  }

  void _recenter() {
    final p = _pos;
    if (p == null) {
      showSnack(context, 'Waiting for a GPS fix from the VSCU-100',
          icon: Icons.gps_not_fixed_rounded, color: AppColors.amber);
      return;
    }
    setState(() => _follow = true);
    _map.move(p, 16);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final v = s.vehicle;
        final p = _pos;
        return Stack(children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: p ?? _fallback,
                initialZoom: 15,
                backgroundColor: AppColors.darker,
                onMapReady: () => _mapReady = true,
                onPositionChanged: (_, hasGesture) {
                  if (hasGesture && _follow) setState(() => _follow = false);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.smrod.smrod_vscu100',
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
                if (p != null)
                  MarkerLayer(markers: [
                    Marker(
                      point: p,
                      width: 56,
                      height: 56,
                      child: _VehicleMarker(heading: v?.heading ?? 0, alert: !s.secure),
                    ),
                  ]),
                SimpleAttributionLayer(
                  builder: (_) => const Text('© OpenStreetMap contributors',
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
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16, top: 12),
                  child: FloatingActionButton.small(
                    heroTag: 'recenter',
                    backgroundColor: _follow ? AppColors.green : AppColors.surface,
                    onPressed: _recenter,
                    child: Icon(_follow ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
                        color: Colors.white),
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
