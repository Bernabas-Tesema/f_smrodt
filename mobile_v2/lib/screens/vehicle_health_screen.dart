import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Vehicle Health – health ring + systems list from VSCU-100 telemetry.
class VehicleHealthScreen extends StatelessWidget {
  const VehicleHealthScreen({super.key});

  static int healthScore(Vehicle v, int openIncidents) {
    var score = 100;
    final volts = v.batteryVoltage;
    if (volts != null) {
      if (volts < 11.9) {
        score -= 30;
      } else if (volts < 12.2) {
        score -= 15;
      }
    }
    if ((v.fuelLevel ?? 100) < 15) score -= 10;
    if (!v.online) score -= 20;
    score -= math.min(30, openIncidents * 5);
    return score.clamp(0, 100);
  }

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
            if (v == null) return const SizedBox.shrink();
            final score = healthScore(v, s.openIncidents.length);
            final label = score >= 85 ? 'Excellent' : score >= 65 ? 'Good' : score >= 40 ? 'Fair' : 'Poor';
            final good = score >= 65;
            final volts = v.batteryVoltage;
            final items = <(IconData, String, String, bool)>[
              (
                Icons.battery_charging_full_rounded,
                'Battery Health',
                volts == null ? 'No data' : '${volts.toStringAsFixed(1)} V',
                volts == null || volts >= 12.2
              ),
              (
                Icons.local_gas_station_rounded,
                'Fuel Level',
                v.fuelLevel == null ? 'No data' : '${v.fuelLevel!.round()}%',
                (v.fuelLevel ?? 100) >= 15
              ),
              (
                Icons.speed_rounded,
                'Odometer',
                v.odometerKm == null ? 'No data' : '${v.odometerKm!.round()} km',
                true
              ),
              (Icons.wifi_rounded, 'Connectivity', s.connectivity, v.online),
              (
                Icons.security_rounded,
                'Open Incidents',
                '${s.openIncidents.length}',
                s.openIncidents.isEmpty
              ),
              (
                Icons.memory_rounded,
                'VSCU-100 Unit',
                v.deviceId ?? 'Not linked',
                v.deviceId != null
              ),
            ];
            return RefreshIndicator(
              color: AppColors.greenBright,
              onRefresh: s.refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                children: [
                  ScreenHeader(
                    title: 'Vehicle Health',
                    showBack: false,
                    trailing: IconButton(
                      icon: const Icon(Icons.bar_chart_rounded),
                      onPressed: () => Navigator.pushNamed(context, Routes.aiInsights),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GlassCard(
                    child: Row(children: [
                      SizedBox(width: 130, height: 130, child: _HealthRing(value: score / 100)),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Vehicle Health',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                          const SizedBox(height: 4),
                          Row(children: [
                            Flexible(
                              child: Text(label,
                                  style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: good ? AppColors.greenBright : AppColors.amber)),
                            ),
                            const SizedBox(width: 6),
                            Icon(good ? Icons.check_circle_rounded : Icons.error_rounded,
                                color: good ? AppColors.greenBright : AppColors.amber),
                          ]),
                          const SizedBox(height: 6),
                          Text('Updated ${timeAgo(v.updatedAt).toLowerCase()}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Column(children: [
                      for (final i in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(children: [
                            IconCircle(
                                icon: i.$1,
                                size: 38,
                                color: i.$4 ? AppColors.greenBright : AppColors.amber),
                            const SizedBox(width: 14),
                            Expanded(child: Text(i.$2, style: const TextStyle(fontSize: 16))),
                            Text(i.$3,
                                style: TextStyle(
                                    color: i.$4 ? AppColors.greenBright : AppColors.amber,
                                    fontWeight: FontWeight.w600)),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    child: Row(children: [
                      const Icon(Icons.monitor_heart_outlined,
                          color: AppColors.greenBright, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Last Diagnostics',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          Text(_lastDiag(s),
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                        ]),
                      ),
                      OutlinedButton(
                        onPressed: () => Navigator.pushNamed(context, Routes.commands),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.greenBright,
                          side: const BorderSide(color: AppColors.green),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('History →'),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Run Diagnostics',
                    showArrow: false,
                    onPressed: () async {
                      try {
                        await s.sendCommand('diagnostics_ping');
                        if (context.mounted) {
                          showSnack(context, 'Diagnostics ping sent to VSCU-100',
                              icon: Icons.sync_rounded);
                        }
                      } catch (e) {
                        if (context.mounted) showError(context, e);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static String _lastDiag(AppState s) {
    for (final c in s.commands) {
      if (c.commandType == 'diagnostics_ping') return '${timeAgo(c.createdAt)} · ${c.status}';
    }
    return 'Never run';
  }
}

class _HealthRing extends StatelessWidget {
  const _HealthRing({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => CustomPaint(
        painter: _RingPainter(v),
        child: Center(
          child: Text('${(v * 100).round()}%',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(8);
    canvas.drawArc(
        r,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = Colors.white10);
    canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * v,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4)
          ..shader = const SweepGradient(
            colors: [AppColors.teal, AppColors.greenBright, AppColors.teal],
          ).createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.v != v;
}
