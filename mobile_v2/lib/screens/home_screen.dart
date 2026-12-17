import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/crash_alert_banner.dart';
import '../widgets/sos_button.dart';
import 'main_shell.dart';

/// Home – matches the main "SMROD VSCU-100 / Protected / Vehicle Secure" mockup.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onMenu});
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final v = s.vehicle;
            // A unit that is not reporting cannot vouch for the vehicle.
            final offline = v != null && !v.online && !s.demo;
            final title = offline
                ? 'Device Offline'
                : (s.secure ? 'Vehicle secure' : 'Check Your Vehicle');
            final subtitle = offline
                ? (v.updatedAt == null
                    ? 'Waiting for the first report from your VSCU-100'
                    : 'Last report ${timeAgo(v.updatedAt).toLowerCase()}')
                : s.secure
                    ? (s.openIncidents.isEmpty
                        ? 'No unauthorized movement · All clear'
                        : 'No unauthorized movement · ${s.openIncidents.length} minor alert'
                            '${s.openIncidents.length == 1 ? '' : 's'}')
                    : '${s.openIncidents.length} open incident(s)';

            final armed = s.doorsLocked != false && s.secure;
            final risk = s.risk;
            final riskLabel = risk.score >= 60
                ? 'High'
                : (risk.score >= 30 ? 'Medium' : 'Low');
            final riskColor = risk.score >= 60
                ? AppColors.red
                : (risk.score >= 30 ? AppColors.amber : AppColors.greenBright);

            final activeFences = s.geofences.where((g) => g.active).toList();
            final geofenceBreach =
                s.openIncidents.any((e) => e.eventType == 'geofence_breach');
            final geofenceLabel = activeFences.isEmpty
                ? 'No zone'
                : (geofenceBreach ? 'Breach' : 'Inside zone');
            final geofenceColor =
                geofenceBreach ? AppColors.amber : AppColors.greenBright;

            return RefreshIndicator(
              color: AppColors.greenBright,
              onRefresh: s.refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(onPressed: onMenu, icon: const Icon(Icons.menu_rounded, size: 30)),
                      const Expanded(child: Center(child: BrandHeader())),
                      _Bell(
                        count: s.unreadAlerts,
                        onTap: () => Navigator.pushNamed(context, Routes.alerts),
                      ),
                    ],
                  ),
                  if (s.demo) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const DemoBanner(),
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.car_crash_rounded, size: 16, color: AppColors.red),
                          label: const Text('Test Crash', style: TextStyle(fontSize: 12)),
                          onPressed: s.simulateCrash,
                        ),
                      ],
                    ),
                  ],
                  if (s.activeCrashDispatch != null) ...[
                    const SizedBox(height: 12),
                    CrashAlertBanner(dispatch: s.activeCrashDispatch!),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: offline
                        ? const ProtectedBadge(label: 'Not reporting', warning: true)
                        : s.secure
                            ? const ProtectedBadge()
                            : const ProtectedBadge(label: 'Attention needed', warning: true),
                  ),
                  const SizedBox(height: 6),
                  const CarHero(height: 115),
                  if (v != null)
                    Text('${v.displayName} · ${v.plateNumber}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 14),
                  GlassCard(
                    onTap: () => MainShell.switchTab(context, 2),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: Colors.white.withValues(alpha: 0.05),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Icon(
                              offline
                                  ? Icons.cloud_off_rounded
                                  : (s.secure
                                      ? Icons.verified_user_rounded
                                      : Icons.gpp_maybe_rounded),
                              color: s.secure && !offline
                                  ? AppColors.greenBright
                                  : AppColors.amber,
                              size: 38),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title,
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(subtitle,
                                  style: const TextStyle(
                                      color: AppColors.textSecondary, fontSize: 15)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: StatTile(
                        icon: armed ? Icons.lock_rounded : Icons.lock_open_rounded,
                        label: 'Alarm',
                        value: armed ? 'Armed' : 'Disarmed',
                        valueColor: armed ? AppColors.greenBright : AppColors.amber,
                        onTap: () => MainShell.switchTab(context, 2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatTile(
                        icon: Icons.speed_rounded,
                        label: 'Risk score',
                        value: riskLabel,
                        valueColor: riskColor,
                        onTap: () => Navigator.pushNamed(context, Routes.aiInsights),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: StatTile(
                        icon: Icons.location_on_rounded,
                        label: 'Location',
                        value: v?.hasLocation == true ? 'Live' : 'No fix',
                        valueColor:
                            v?.hasLocation == true ? AppColors.greenBright : AppColors.amber,
                        onTap: () => MainShell.switchTab(context, 1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatTile(
                        icon: Icons.hexagon_outlined,
                        label: 'Geofence',
                        value: geofenceLabel,
                        valueColor: activeFences.isEmpty ? AppColors.textSecondary : geofenceColor,
                        onTap: () => Navigator.pushNamed(context, Routes.geofences),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: _HomeActionButton(
                        label: armed ? 'Disarm' : 'Arm',
                        icon: armed ? Icons.lock_open_rounded : Icons.lock_rounded,
                        filled: false,
                        onPressed: () => _toggleAlarm(context, arm: !armed),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _HomeActionButton(
                        label: v?.isImmobilized == true ? 'Mobilize' : 'Immobilize',
                        icon: v?.isImmobilized == true
                            ? Icons.lock_open_rounded
                            : Icons.block_rounded,
                        filled: true,
                        onPressed: () => _toggleImmobilizer(context),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  const SosEmergencyButton(),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'View Details',
                    onPressed: () => Navigator.pushNamed(context, Routes.overview),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static Future<void> _toggleAlarm(BuildContext context, {required bool arm}) async {
    final type = arm ? 'lock_doors' : 'unlock_doors';
    final ok = await confirmAction(
      context,
      title: arm ? 'Arm vehicle alarm?' : 'Disarm vehicle alarm?',
      message: arm
          ? 'Doors will be locked and the vehicle marked as armed.'
          : 'Doors will be unlocked. Only disarm when you are with the vehicle.',
      confirm: arm ? 'Arm' : 'Disarm',
      danger: !arm,
    );
    if (!ok || !context.mounted) return;
    try {
      await AppState.instance.sendCommand(type);
      if (context.mounted) {
        showSnack(context, arm ? 'Alarm armed – doors locked' : 'Alarm disarmed – doors unlocked');
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  static Future<void> _toggleImmobilizer(BuildContext context) async {
    final immobilized = AppState.instance.vehicle?.isImmobilized == true;
    final ok = await confirmAction(
      context,
      title: immobilized ? 'Release immobilizer?' : 'Immobilize engine?',
      message: immobilized
          ? 'The engine will be allowed to start again.'
          : 'The fuel relay will be cut. The vehicle must be stopped (below 5 km/h).',
      confirm: immobilized ? 'Release' : 'Immobilize',
      danger: !immobilized,
    );
    if (!ok || !context.mounted) return;
    try {
      await AppState.instance.sendCommand(immobilized ? 'mobilize' : 'immobilize');
      if (context.mounted) {
        showSnack(
            context, immobilized ? 'Immobilizer released' : 'Engine immobilized');
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}

class _HomeActionButton extends StatelessWidget {
  const _HomeActionButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return SizedBox(
        height: 52,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 20, color: AppColors.dark),
          label: Text(label,
              style: const TextStyle(
                  color: AppColors.dark, fontWeight: FontWeight.w700, fontSize: 15)),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.greenBright,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20, color: AppColors.greenBright),
        label: Text(label,
            style: const TextStyle(
                color: AppColors.greenBright, fontWeight: FontWeight.w700, fontSize: 15)),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.greenBright, width: 1.4),
          backgroundColor: AppColors.surface.withValues(alpha: 0.55),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Stack(clipBehavior: Clip.none, children: [
        const Icon(Icons.notifications_none_rounded, size: 30),
        if (count > 0)
          Positioned(
            right: 1,
            top: 1,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: AppColors.greenBright,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.dark, width: 1.5),
              ),
            ),
          ),
      ]),
    );
  }
}
