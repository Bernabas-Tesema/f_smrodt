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
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ScreenHeader(
                      title: 'Remote Control',
                      trailing: IconButton(
                        tooltip: 'Vehicle status',
                        icon: const Icon(Icons.info_outline_rounded, size: 28),
                        onPressed: () => _showStatus(context),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      final w = box.maxWidth.clamp(300.0, 430.0);
                      final h = box.maxHeight.clamp(420.0, 560.0);
                      final btn = w * 0.29;
                      return Center(
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                  child: CustomPaint(painter: _RadarPainter(w * 0.43))),
                              ShaderMask(
                                blendMode: BlendMode.dstIn,
                                shaderCallback: (r) => const LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    Colors.white,
                                    Colors.white,
                                    Colors.transparent
                                  ],
                                  stops: [0.08, 0.3, 0.7, 0.92],
                                ).createShader(r),
                                child: ShaderMask(
                                  blendMode: BlendMode.dstIn,
                                  shaderCallback: (r) => const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.white,
                                      Colors.white,
                                      Colors.transparent
                                    ],
                                    stops: [0.02, 0.12, 0.9, 1],
                                  ).createShader(r),
                                  child: Image.asset('assets/images/car_top.png', height: h * 0.56),
                                ),
                              ),
                              Positioned(
                                top: h * 0.1,
                                left: w * 0.04,
                                child: _ControlButton(
                                  size: btn,
                                  icon: Icons.lock_rounded,
                                  title: 'Lock',
                                  subtitle: 'Vehicle',
                                  busy: s.isPending('lock_doors'),
                                  active: s.doorsLocked == true,
                                  onTap: () => _send(context, 'lock_doors', 'Lock command sent'),
                                ),
                              ),
                              Positioned(
                                top: h * 0.1,
                                right: w * 0.04,
                                child: _ControlButton(
                                  size: btn,
                                  icon: Icons.lock_open_rounded,
                                  title: 'Unlock',
                                  subtitle: 'Vehicle',
                                  busy: s.isPending('unlock_doors'),
                                  active: s.doorsLocked == false,
                                  onTap: () =>
                                      _send(context, 'unlock_doors', 'Unlock command sent'),
                                ),
                              ),
                              Positioned(
                                bottom: h * 0.1,
                                left: w * 0.04,
                                child: _ControlButton(
                                  size: btn,
                                  icon: Icons.power_settings_new_rounded,
                                  title: 'Start',
                                  subtitle: 'Engine',
                                  busy: s.isPending('start_engine'),
                                  active: v?.engineRunning == true,
                                  onTap: () => _startEngine(context),
                                ),
                              ),
                              Positioned(
                                bottom: h * 0.1,
                                right: w * 0.04,
                                child: _ControlButton(
                                  size: btn,
                                  icon: Icons.location_on_rounded,
                                  title: 'Locate',
                                  subtitle: 'Vehicle',
                                  busy: s.isPending('trigger_alarm'),
                                  onTap: () => _send(context, 'trigger_alarm',
                                      'Horn & lights activated – follow the sound'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(40, 8, 40, 28),
                    child: PrimaryButton(
                      label: 'More Controls',
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        backgroundColor: AppColors.surface,
                        shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                        builder: (ctx) => _MoreControls(parent: context),
                      ),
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

  static Future<void> _startEngine(BuildContext context) async {
    final v = AppState.instance.vehicle;
    if (v?.isImmobilized == true) {
      showSnack(context, 'The immobilizer is engaged. Release it in More Controls first.',
          icon: Icons.lock_clock_rounded);
      return;
    }
    if (v?.engineRunning == true) {
      showSnack(context, 'The engine is already running.', icon: Icons.check_circle_rounded);
      return;
    }
    final ok = await confirmAction(
      context,
      title: 'Start engine?',
      message: 'Starts the engine remotely. Doors stay locked until you unlock them.',
      confirm: 'Start',
    );
    if (ok && context.mounted) await _send(context, 'start_engine', 'Start command sent');
  }

  static Future<void> _immobilize(BuildContext context) async {
    final immob = AppState.instance.vehicle?.isImmobilized == true;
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
          immob ? 'Release command sent' : 'Immobilize command sent');
    }
  }

  static void _showStatus(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => ListenableBuilder(
        listenable: AppState.instance,
        builder: (ctx, _) {
          final s = AppState.instance;
          final v = s.vehicle;
          final last = s.commands.isEmpty ? null : s.commands.first;
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Vehicle Status',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Commands reach your VSCU-100 securely over 4G LTE.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 14),
              _status('Doors', switch (s.doorsLocked) {
                true => 'Locked',
                false => 'Unlocked',
                null => 'Unknown',
              }, s.doorsLocked == true),
              _status('Engine', v?.engineRunning == true ? 'Running' : 'Off', true),
              _status('Speed', '${(v?.currentSpeed ?? 0).round()} km/h',
                  (v?.currentSpeed ?? 0) <= 5),
              _status('Immobilizer', v?.isImmobilized == true ? 'Engaged' : 'Released', true),
              _status('VSCU-100', v?.online == true ? 'Online' : 'Offline', v?.online == true),
              if (last != null)
                _status('Last command', '${last.label} · ${last.status}', last.status != 'failed'),
            ]),
          );
        },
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

  static Widget _status(String k, String v, bool good) => Padding(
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
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.size,
    this.active = false,
    this.busy = false,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double size;
  final bool active;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title $subtitle',
      child: GestureDetector(
        onTap: busy ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              (active ? AppColors.green : AppColors.teal).withValues(alpha: active ? 0.38 : 0.14),
              Colors.white.withValues(alpha: 0.03),
            ]),
            border: Border.all(
                color: active
                    ? AppColors.greenBright
                    : AppColors.teal.withValues(alpha: 0.28),
                width: 1.3),
            boxShadow: [
              BoxShadow(
                  color: AppColors.greenBright.withValues(alpha: active ? 0.4 : 0.08),
                  blurRadius: 22),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              busy
                  ? SizedBox(
                      width: size * 0.26,
                      height: size * 0.26,
                      child: const CircularProgressIndicator(
                          strokeWidth: 2.4, color: AppColors.neon),
                    )
                  : Icon(icon, color: AppColors.neon, size: size * 0.3),
              SizedBox(height: size * 0.05),
              Text(title,
                  style: TextStyle(
                      fontSize: size * 0.15, fontWeight: FontWeight.w600, height: 1.1)),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: size * 0.14, color: AppColors.textSecondary, height: 1.15)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Concentric rings and a crosshair behind the car.
class _RadarPainter extends CustomPainter {
  _RadarPainter(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(
        c,
        radius * 1.05,
        Paint()
          ..shader = RadialGradient(colors: [
            AppColors.green.withValues(alpha: 0.28),
            AppColors.green.withValues(alpha: 0.06),
            Colors.transparent,
          ], stops: const [0, 0.6, 1])
              .createShader(Rect.fromCircle(center: c, radius: radius * 1.05)));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.greenBright.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2);
    for (final f in [1.0, 0.72]) {
      canvas.drawCircle(c, radius * f, ring);
    }
    final line = Paint()
      ..strokeWidth = 1
      ..color = AppColors.greenBright.withValues(alpha: 0.22);
    canvas.drawLine(c.translate(0, -radius * 1.08), c.translate(0, radius * 1.08), line);
    canvas.drawLine(c.translate(-radius * 1.08, 0), c.translate(radius * 1.08, 0), line);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.radius != radius;
}

class _MoreControls extends StatelessWidget {
  const _MoreControls({required this.parent});
  final BuildContext parent;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, VoidCallback)>[
      (Icons.monitor_heart_rounded, 'Diagnostics',
          () => RemoteControlScreen._send(parent, 'diagnostics_ping', 'Diagnostics ping sent')),
      (
        Icons.power_off_rounded,
        AppState.instance.vehicle?.isImmobilized == true ? 'Release' : 'Immobilize',
        () => RemoteControlScreen._immobilize(parent)
      ),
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
