import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Geofences from the shared `geofences` table. Owners can create a zone
/// around the vehicle's current position and switch zones on/off.
class GeofencesScreen extends StatelessWidget {
  const GeofencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.green,
        onPressed: () => _create(context),
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text('New zone'),
      ),
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => Column(children: [
              const ScreenHeader(title: 'Geofences'),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.greenBright,
                  onRefresh: s.refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    children: [
                      const Center(child: GlowShield(size: 90, icon: Icons.radar_rounded)),
                      const Text(
                        'Get alerted when your vehicle leaves a safe zone.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 20),
                      if (s.geofences.isEmpty)
                        const GlassCard(
                          child: Text('No geofences yet. Tap "New zone" to create one around '
                              'your vehicle\'s current location.'),
                        ),
                      for (final g in s.geofences) ...[
                        _GeofenceCard(geofence: g),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final name = TextEditingController(text: 'Home');
    double radius = 1000;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('New geofence', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Centered on your vehicle\'s current location.',
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 20),
              AppTextField(hint: 'Zone name', icon: Icons.label_outline_rounded, controller: name),
              const SizedBox(height: 18),
              Row(children: [
                const Text('Radius'),
                const Spacer(),
                Text(radius >= 1000 ? '${(radius / 1000).toStringAsFixed(1)} km' : '${radius.round()} m',
                    style: const TextStyle(color: AppColors.greenBright, fontWeight: FontWeight.w700)),
              ]),
              Slider(
                value: radius,
                min: 200,
                max: 10000,
                divisions: 49,
                activeColor: AppColors.greenBright,
                onChanged: (v) => setSheet(() => radius = v),
              ),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Create Zone', onPressed: () => Navigator.pop(ctx, true)),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await AppState.instance
          .createGeofence(name.text.trim().isEmpty ? 'Safe zone' : name.text.trim(), radius);
      if (context.mounted) showSnack(context, 'Geofence created');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}

class _GeofenceCard extends StatelessWidget {
  const _GeofenceCard({required this.geofence});
  final Geofence geofence;

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    final g = geofence;
    final inside = s.isInside(g);
    final d = s.distanceTo(g);
    final where = inside == null
        ? 'Vehicle position unknown'
        : inside
            ? 'Vehicle inside'
            : 'Vehicle outside · ${(d! / 1000).toStringAsFixed(1)} km from center';
    return GlassCard(
      borderColor: g.active && inside == false ? AppColors.amber.withValues(alpha: 0.6) : null,
      child: Row(children: [
        IconCircle(
          icon: Icons.radar_rounded,
          size: 46,
          color: !g.active
              ? AppColors.textMuted
              : inside == false
                  ? AppColors.amber
                  : AppColors.greenBright,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text(
                'Radius ${g.radiusMeters >= 1000 ? '${(g.radiusMeters / 1000).toStringAsFixed(1)} km' : '${g.radiusMeters.round()} m'}'
                '${g.breachCount24h > 0 ? ' · ${g.breachCount24h} breach(es) 24h' : ''}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 2),
            Text(where,
                style: TextStyle(
                    fontSize: 12,
                    color: inside == false && g.active ? AppColors.amber : AppColors.greenBright)),
          ]),
        ),
        Switch(
          value: g.active,
          onChanged: (_) async {
            try {
              await s.toggleGeofence(g);
            } catch (e) {
              if (context.mounted) showError(context, e);
            }
          },
        ),
      ]),
    );
  }
}
