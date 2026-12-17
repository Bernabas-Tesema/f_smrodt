import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Security Center – "Advanced Protection Active", built from live vehicle state.
class SecurityCenterScreen extends StatelessWidget {
  const SecurityCenterScreen({super.key});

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
            final activeFences = s.geofences.where((g) => g.active).length;
            final checks = <(String, bool, String)>[
              ('Device Link', v?.online ?? false, (v?.online ?? false) ? 'Online' : 'Offline'),
              ('Threat Monitoring', s.secure, s.secure ? 'Clear' : 'Alert'),
              ('Engine Immobilizer', true, v?.isImmobilized == true ? 'Engaged' : 'Ready'),
              ('Door Locks', s.doorsLocked ?? false, switch (s.doorsLocked) {
                true => 'Locked',
                false => 'Unlocked',
                null => 'Unknown',
              }),
              ('Geo-Fencing', activeFences > 0, activeFences > 0 ? '$activeFences active' : 'Off'),
            ];
            final recent = s.events.take(4).toList();
            return RefreshIndicator(
              color: AppColors.greenBright,
              onRefresh: s.refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                children: [
                  ScreenHeader(
                    title: 'Security Center',
                    showBack: false,
                    trailing: IconButton(
                      onPressed: () => Navigator.pushNamed(context, Routes.remote),
                      icon: const Icon(Icons.settings_remote_rounded),
                    ),
                  ),
                  Center(
                      child: GlowShield(
                          size: 130, icon: s.secure ? Icons.lock_rounded : Icons.priority_high_rounded)),
                  Text(s.secure ? 'Advanced Protection Active' : 'Attention Needed',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('Powered by AI Intelligence',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 20),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Column(children: [
                      for (final c in checks)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(children: [
                            Icon(c.$2 ? Icons.check_circle_rounded : Icons.error_rounded,
                                color: c.$2 ? AppColors.greenBright : AppColors.amber, size: 26),
                            const SizedBox(width: 14),
                            Expanded(child: Text(c.$1, style: const TextStyle(fontSize: 16))),
                            Text(c.$3,
                                style: TextStyle(
                                    color: c.$2 ? AppColors.greenBright : AppColors.amber,
                                    fontWeight: FontWeight.w600)),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    child: Column(children: [
                      SectionTitle('Recent Events',
                          action: 'View All',
                          onAction: () => Navigator.pushNamed(context, Routes.alerts)),
                      if (recent.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Row(children: [
                            Icon(Icons.check_circle_rounded, color: AppColors.greenBright, size: 28),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('All clear', style: TextStyle(fontWeight: FontWeight.w600)),
                                Text('No suspicious activity',
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                              ]),
                            ),
                          ]),
                        ),
                      for (final e in recent)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(children: [
                            Icon(eventIcon(e.eventType),
                                color: e.isOpen ? severityColor(e.severity) : AppColors.textMuted,
                                size: 28),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(e.description ?? e.status,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.textSecondary, fontSize: 13)),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            Text(timeAgo(e.createdAt),
                                style: const TextStyle(
                                    color: AppColors.textSecondary, fontSize: 12)),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: PrimaryButton(
                        label: s.doorsLocked == true ? 'Unlock' : 'Lock',
                        showArrow: false,
                        color: s.doorsLocked == true ? const Color(0xFF3A4A54) : AppColors.green,
                        onPressed: () => _send(context,
                            s.doorsLocked == true ? 'unlock_doors' : 'lock_doors'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Alarm',
                        showArrow: false,
                        color: AppColors.amber,
                        onPressed: () => _send(context, 'trigger_alarm'),
                      ),
                    ),
                  ]),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _send(BuildContext context, String type) async {
    try {
      await AppState.instance.sendCommand(type);
      if (context.mounted) showSnack(context, 'Command sent to VSCU-100');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}
