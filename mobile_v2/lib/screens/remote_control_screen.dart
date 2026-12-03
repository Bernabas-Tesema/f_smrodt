import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Remote Control – car top view with Lock / Unlock / Start / Locate around it.
class RemoteControlScreen extends StatelessWidget {
  const RemoteControlScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final v = s.vehicle;
              final last = s.commands.isEmpty ? null : s.commands.first;
              return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
              children: [
                ScreenHeader(
                  title: 'Remote Control',
                  trailing: IconButton(
                    icon: const Icon(Icons.info_outline_rounded),
                    onPressed: () => showSnack(context,
                        'Commands are sent securely to your VSCU-100 over 4G LTE.',
                        icon: Icons.info_outline_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 380,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final r in [330.0, 250.0])
                        Container(
                          width: r,
                          height: r,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.teal.withValues(alpha: 0.18)),
                            gradient: RadialGradient(colors: [
                              AppColors.green.withValues(alpha: 0.12),
                              Colors.transparent,
                            ]),
                          ),
                        ),
                      Image.asset('assets/images/car_top.png', height: 240),
                      Positioned(
                        top: 10,
                        left: 0,
                        child: _ControlButton(
                          icon: Icons.lock_rounded,
                          label: 'Lock\nVehicle',
                          active: s.doorsLocked == true,
                          onTap: () => _send(context, 'lock_doors', 'Lock command sent'),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 0,
                        child: _ControlButton(
                          icon: Icons.lock_open_rounded,
                          label: 'Unlock\nVehicle',
                          active: s.doorsLocked == false,
                          onTap: () => _send(context, 'unlock_doors', 'Unlock command sent'),
                        ),
                      ),
                      Positioned(
                        bottom: 10,
                        left: 0,
                        child: _ControlButton(
                          icon: Icons.power_settings_new_rounded,
                          label: v?.isImmobilized == true ? 'Release\nEngine' : 'Immobilize\nEngine',
                          active: v?.isImmobilized == true,
                          onTap: () async {
                            final immob = v?.isImmobilized == true;
                            final ok = await confirmAction(
                              context,
                              title: immob ? 'Release immobilizer?' : 'Immobilize engine?',
                              message: immob
                                  ? 'The engine will be allowed to start again.'
                                  : 'Cuts the fuel relay. Only allowed below 5 km/h.',
                              confirm: immob ? 'Release' : 'Immobilize',
                              danger: !immob,
                            );
                            if (ok && context.mounted) {
                              await _send(context, immob ? 'mobilize' : 'immobilize',
                                  immob ? 'Immobilizer released' : 'Engine immobilized');
                            }
                          },
                        ),
                      ),
                      Positioned(
                        bottom: 10,
                        right: 0,
                        child: _ControlButton(
                          icon: Icons.campaign_rounded,
                          label: 'Locate\nVehicle',
                          onTap: () => _send(context, 'trigger_alarm', 'Horn & lights activated'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  child: Column(children: [
                    _status('Doors', switch (s.doorsLocked) {
                      true => 'Locked',
                      false => 'Unlocked',
                      null => 'Unknown',
                    }, s.doorsLocked == true),
                    _status('Speed', '${(v?.currentSpeed ?? 0).round()} km/h',
                        (v?.currentSpeed ?? 0) <= 5),
                    _status('Immobilizer', v?.isImmobilized == true ? 'Engaged' : 'Released', true),
                    if (last != null)
                      _status('Last command', '${last.label} · ${last.status}',
                          last.status != 'failed'),
                  ]),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'More Controls',
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    backgroundColor: AppColors.surface,
                    shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                    builder: (ctx) => _MoreControls(parent: context),
                  ),
                ),
              ],
            );
            },
          ),
        ),
      ),
    );
  }

  static Future<void> _send(BuildContext context, String type, String msg) async {
    try {
      await AppState.instance.sendCommand(type);
      if (context.mounted) showSnack(context, msg);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Widget _status(String k, String v, bool good) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Text(k, style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(v,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: good ? AppColors.greenBright : AppColors.amber,
                  fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? AppColors.green.withValues(alpha: 0.35)
                : Colors.white.withValues(alpha: 0.06),
            border: Border.all(
                color: active ? AppColors.greenBright : Colors.white.withValues(alpha: 0.15),
                width: 1.4),
            boxShadow: active
                ? [BoxShadow(color: AppColors.greenBright.withValues(alpha: 0.45), blurRadius: 18)]
                : null,
          ),
          child: Icon(icon, color: active ? Colors.white : AppColors.neon, size: 32),
        ),
        const SizedBox(height: 6),
        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
      ]),
    );
  }
}

class _MoreControls extends StatelessWidget {
  const _MoreControls({required this.parent});
  final BuildContext parent;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, VoidCallback)>[
      (Icons.monitor_heart_rounded, 'Diagnostics',
          () => RemoteControlScreen._send(parent, 'diagnostics_ping', 'Diagnostics ping sent')),
      (Icons.restart_alt_rounded, 'Reboot Unit',
          () => RemoteControlScreen._send(parent, 'reboot_device', 'Reboot command sent')),
      (Icons.radar_rounded, 'Geofences', () => Navigator.pushNamed(parent, Routes.geofences)),
      (Icons.history_rounded, 'History', () => Navigator.pushNamed(parent, Routes.commands)),
    ];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('More Controls', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final i in items)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.pop(context);
                      i.$3();
                    },
                    child: Column(children: [
                      IconCircle(icon: i.$1, size: 54),
                      const SizedBox(height: 6),
                      Text(i.$2, style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
