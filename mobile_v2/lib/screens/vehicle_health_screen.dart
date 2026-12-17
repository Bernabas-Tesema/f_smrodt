import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// One system row: icon, name, status word, whether it is OK, and details for its sheet.
typedef HealthSystem = (IconData, String, String, bool, List<(String, String)>);

/// Vehicle Health – health ring, four system rows and the last diagnostics card.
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
      } else if (volts < 12.4) {
        score -= 4;
      }
    }
    final engine = v.engineTempC;
    if (engine != null && engine > 105) score -= 20;
    final tyre = v.tirePressureKpa;
    if (tyre != null && (tyre < 200 || tyre > 260)) {
      score -= 15;
    } else if (tyre != null && tyre < 220) {
      score -= 5;
    }
    if ((v.fuelLevel ?? 100) < 15) score -= 10;
    if (!v.online) score -= 20;
    score -= math.min(30, openIncidents * 5);
    return score.clamp(0, 100);
  }

  static List<HealthSystem> systems(AppState s, Vehicle v) {
    final volts = v.batteryVoltage;
    final engine = v.engineTempC;
    final tyre = v.tirePressureKpa;
    final conn = s.connectivity;
    return [
      (
        Icons.settings_suggest_rounded,
        'Engine System',
        engine == null ? 'No data' : (engine > 105 ? 'Overheating' : 'Normal'),
        engine == null || engine <= 105,
        [
          ('Coolant temperature', engine == null ? '--' : '${engine.round()}°C'),
          ('Engine', v.engineRunning ? 'Running' : 'Off'),
          ('Immobilizer', v.isImmobilized ? 'Engaged' : 'Released'),
          ('Odometer', v.odometerKm == null ? '--' : '${v.odometerKm!.round()} km'),
        ]
      ),
      (
        Icons.battery_charging_full_rounded,
        'Battery Health',
        volts == null
            ? 'No data'
            : volts >= 12.4
                ? 'Good'
                : volts >= 12.2
                    ? 'Fair'
                    : 'Low',
        volts == null || volts >= 12.2,
        [
          ('Voltage', volts == null ? '--' : '${volts.toStringAsFixed(2)} V'),
          ('Charge', v.batteryPercent == null ? '--' : '${v.batteryPercent}%'),
          ('Fuel level', v.fuelLevel == null ? '--' : '${v.fuelLevel!.round()}%'),
        ]
      ),
      (
        Icons.tire_repair_rounded,
        'Tire Pressure',
        tyre == null
            ? 'No data'
            : tyre < 200
                ? 'Low'
                : tyre > 260
                    ? 'High'
                    : tyre < 220
                        ? 'Check'
                        : 'Optimal',
        tyre == null || (tyre >= 220 && tyre <= 260),
        [
          ('Lowest tyre', tyre == null ? '--' : '${tyre.round()} kPa'),
          ('In PSI', tyre == null ? '--' : (tyre * 0.145038).toStringAsFixed(1)),
          ('Recommended', '220 – 250 kPa'),
        ]
      ),
      (
        Icons.wifi_rounded,
        'Connectivity',
        switch (conn) {
          'Excellent' || 'Good' => 'Strong',
          _ => conn,
        },
        conn == 'Excellent' || conn == 'Good',
        [
          ('VSCU-100', v.deviceId ?? 'Not linked'),
          ('Status', v.online ? 'Online' : 'Offline'),
          ('Last update', v.updatedAt == null ? '--' : timeAgo(v.updatedAt)),
        ]
      ),
    ];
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
            final label = _label(score);
            final good = score >= 65;
            final rows = systems(s, v);
            return RefreshIndicator(
              color: AppColors.greenBright,
              onRefresh: s.refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                children: [
                  ScreenHeader(
                    title: 'Vehicle Health',
                    trailing: IconButton(
                      tooltip: 'AI insights',
                      icon: const Icon(Icons.bar_chart_rounded, size: 28),
                      onPressed: () => Navigator.pushNamed(context, Routes.aiInsights),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(children: [
                    const SizedBox(width: 6),
                    SizedBox(width: 150, height: 150, child: _HealthRing(value: score / 100)),
                    const SizedBox(width: 22),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Vehicle Health', style: TextStyle(fontSize: 17)),
                        const SizedBox(height: 2),
                        Row(children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label,
                                  style: TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                      color: good ? AppColors.greenBright : AppColors.amber)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(good ? Icons.check_circle_rounded : Icons.error_rounded,
                              size: 26, color: good ? AppColors.greenBright : AppColors.amber),
                        ]),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 34),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: Column(children: [
                      for (var i = 0; i < rows.length; i++) ...[
                        if (i > 0) const _GlowDivider(),
                        _SystemRow(row: rows[i]),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 22),
                  GlassCard(
                    padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                    child: Row(children: [
                      const IconCircle(icon: Icons.monitor_heart_outlined, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Last Diagnostics',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(_lastDiag(s, v),
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                        ]),
                      ),
                      OutlinedButton(
                        onPressed: () => _showReport(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: AppColors.green.withValues(alpha: 0.12),
                          side: const BorderSide(color: AppColors.greenBright),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('View Report'),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ]),
                      ),
                    ]),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static String _label(int score) =>
      score >= 85 ? 'Excellent' : score >= 65 ? 'Good' : score >= 40 ? 'Fair' : 'Poor';

  /// "Today, 08:30 AM" – the last diagnostics run, or the last telemetry report.
  static String _lastDiag(AppState s, Vehicle v) {
    DateTime? t;
    for (final c in s.commands) {
      if (c.commandType == 'diagnostics_ping') {
        t = c.createdAt;
        break;
      }
    }
    t ??= v.updatedAt;
    return t == null ? 'Not run yet' : dayAndTime(t);
  }

  static void _showReport(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (ctx, scroll) => ListenableBuilder(
          listenable: AppState.instance,
          builder: (ctx, _) {
            final s = AppState.instance;
            final v = s.vehicle;
            if (v == null) return const SizedBox.shrink();
            final score = healthScore(v, s.openIncidents.length);
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
              children: [
                Center(
                  child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.white24, borderRadius: BorderRadius.circular(2))),
                ),
                const SizedBox(height: 16),
                const Text('Diagnostics Report',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${v.displayName} · ${v.plateNumber} · ${_lastDiag(s, v)}',
                    style: const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                _kv('Overall health', '$score% · ${_label(score)}', score >= 65),
                _kv('Open incidents', '${s.openIncidents.length}', s.openIncidents.isEmpty),
                for (final r in systems(s, v)) ...[
                  const SizedBox(height: 14),
                  Row(children: [
                    Icon(r.$1, size: 20, color: r.$4 ? AppColors.greenBright : AppColors.amber),
                    const SizedBox(width: 8),
                    Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                    const Spacer(),
                    Text(r.$3,
                        style: TextStyle(
                            color: r.$4 ? AppColors.greenBright : AppColors.amber,
                            fontWeight: FontWeight.w600)),
                  ]),
                  for (final d in r.$5) _kv(d.$1, d.$2, null),
                ],
                const SizedBox(height: 22),
                PrimaryButton(
                  label: s.isPending('diagnostics_ping') ? 'Running…' : 'Run Diagnostics',
                  showArrow: false,
                  loading: s.isPending('diagnostics_ping'),
                  onPressed: () async {
                    try {
                      await s.sendCommand('diagnostics_ping');
                      if (ctx.mounted) {
                        showSnack(ctx, 'Diagnostics ping sent to VSCU-100',
                            icon: Icons.sync_rounded);
                      }
                    } catch (e) {
                      if (ctx.mounted) showError(ctx, e);
                    }
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.psychology_rounded, color: AppColors.greenBright),
                  label: const Text('AI Diagnose Vehicle Problems',
                      style: TextStyle(color: AppColors.greenBright, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.greenBright.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _showAiDiagnosis(context),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushNamed(context, Routes.commands);
                  },
                  child: const Text('Command history',
                      style: TextStyle(color: AppColors.greenBright)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static void _showAiDiagnosis(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(children: [
          Icon(Icons.psychology_rounded, color: AppColors.greenBright),
          SizedBox(width: 8),
          Text('AI Vehicle Diagnosis', style: TextStyle(fontSize: 18)),
        ]),
        content: FutureBuilder<Map<String, dynamic>>(
          future: Backend.instance.diagnoseVehicle(),
          builder: (ctx, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 90,
                child: Center(child: CircularProgressIndicator(color: AppColors.greenBright)),
              );
            }
            if (snap.hasError) {
              return Text(friendlyError(snap.error!),
                  style: const TextStyle(color: AppColors.amber));
            }
            final d = snap.data ?? const {};
            final problems = (d['detected_problems'] as List?)?.cast<dynamic>() ?? const [];
            final steps = (d['recommended_next_steps'] as List?)?.cast<dynamic>() ?? const [];
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${d['executive_summary'] ?? ''}',
                      style: const TextStyle(fontSize: 14, height: 1.4)),
                  if (problems.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Detected Problems',
                        style: TextStyle(color: AppColors.amber, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 4),
                    for (final p in problems)
                      Text('• $p', style: const TextStyle(fontSize: 13, color: Colors.white)),
                  ],
                  if ('${d['root_cause_hypothesis'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Root Cause',
                        style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('${d['root_cause_hypothesis']}',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  ],
                  if (steps.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Recommended Steps',
                        style: TextStyle(color: AppColors.greenBright, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 4),
                    for (var i = 0; i < steps.length; i++)
                      Text('${i + 1}. ${steps[i]}', style: const TextStyle(fontSize: 13)),
                  ],
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  static Widget _kv(String k, String v, bool? good) => Padding(
        padding: const EdgeInsets.only(top: 8, left: 28),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: AppColors.textSecondary))),
          Text(v,
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: good == null
                      ? Colors.white
                      : good
                          ? AppColors.greenBright
                          : AppColors.amber)),
        ]),
      );
}

class _SystemRow extends StatelessWidget {
  const _SystemRow({required this.row});
  final HealthSystem row;

  @override
  Widget build(BuildContext context) {
    final c = row.$4 ? AppColors.greenBright : AppColors.amber;
    return InkWell(
      onTap: () => showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconCircle(icon: row.$1, color: c, size: 60),
            const SizedBox(height: 10),
            Text(row.$2, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text(row.$3, style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 14),
            for (final d in row.$5)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(
                      child:
                          Text(d.$1, style: const TextStyle(color: AppColors.textSecondary))),
                  Text(d.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 17),
        child: Row(children: [
          Icon(row.$1, color: c, size: 30),
          const SizedBox(width: 16),
          Expanded(child: Text(row.$2, style: const TextStyle(fontSize: 17))),
          Text(row.$3, style: TextStyle(color: c, fontSize: 16, fontWeight: FontWeight.w500)),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: c),
        ]),
      ),
    );
  }
}

/// Thin line that glows green in the middle (the mockup's row separators).
class _GlowDivider extends StatelessWidget {
  const _GlowDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          Colors.transparent,
          AppColors.greenBright.withValues(alpha: 0.45),
          Colors.transparent,
        ]),
      ),
    );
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
              style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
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
    final r = rect.deflate(12);
    canvas.drawCircle(
        rect.center,
        size.width / 2,
        Paint()
          ..color = AppColors.greenBright.withValues(alpha: 0.10)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawCircle(rect.center, size.width / 2 - 2, Paint()..color = const Color(0xFF0D1A1C));
    canvas.drawCircle(
        rect.center,
        size.width / 2 - 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = AppColors.greenBright.withValues(alpha: 0.35));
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
