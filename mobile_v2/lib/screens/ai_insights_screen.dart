import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// AI Insights – "AI Vehicle Guardian: Predict. Prevent. Protect." (mockup 10).
/// The top open incident is shown as "Potential Risk Detected" with a matching
/// smart suggestion; View Details opens the risk breakdown from the Django engine.
class AiInsightsScreen extends StatelessWidget {
  const AiInsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final open = s.openIncidents;
              final top = open.isEmpty ? null : open.first;
              final owner = _ownerName(s);
              final tip = top != null ? _tipFor(top, owner) : AiDetailsScreen._suggestions(s).first;
              return Column(children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      const ScreenHeader(title: 'AI Insights', trailing: Center(child: _AiChip())),
                      const _BrainHero(),
                      const Text('AI Vehicle Guardian',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 27, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      const Text('Predict. Prevent. Protect.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 18)),
                      const SizedBox(height: 26),
                      if (top != null)
                        _RiskAlertCard(
                          color: top.severity == 'critical' ? AppColors.red : AppColors.amber,
                          title: 'Potential Risk Detected',
                          body: _riskBody(top, owner),
                          time: timeAgo(top.createdAt).toLowerCase(),
                          onTap: () => showAnalysis(context, top),
                        )
                      else
                        _RiskAlertCard(
                          color: AppColors.greenBright,
                          icon: Icons.verified_user_rounded,
                          title: 'No Risks Detected',
                          body: 'Dear $owner, your vehicle looks safe. The AI keeps watching 24/7.',
                          time: s.vehicle?.updatedAt == null
                              ? null
                              : timeAgo(s.vehicle!.updatedAt).toLowerCase(),
                          onTap: () => _openDetails(context),
                        ),
                      const SizedBox(height: 14),
                      GlassCard(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                        radius: 18,
                        onTap: tip.$5 == null ? null : () => Navigator.pushNamed(context, tip.$5!),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(Icons.lightbulb_outline_rounded,
                              size: 42,
                              color: const Color(0xFF8FE3FF),
                              shadows: [
                                Shadow(color: AppColors.teal.withValues(alpha: 0.9), blurRadius: 18)
                              ]),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Smart Suggestion',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                              const SizedBox(height: 6),
                              Text(tip.$4,
                                  style: const TextStyle(
                                      color: AppColors.textSecondary, fontSize: 15, height: 1.35)),
                            ]),
                          ),
                        ]),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(40, 6, 40, 28),
                  child: PrimaryButton(label: 'View Details', onPressed: () => _openDetails(context)),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }

  static void _openDetails(BuildContext context) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const AiDetailsScreen()));

  static String _ownerName(AppState s) {
    final fromProfile = (s.profile?.fullName ?? '').trim();
    if (fromProfile.isNotEmpty) return fromProfile;
    final fromVehicle = (s.vehicle?.ownerName ?? '').trim();
    if (fromVehicle.isNotEmpty) return fromVehicle;
    return 'Vehicle Owner';
  }

  static String _riskBody(SecurityEvent e, String owner) {
    final d = (e.description ?? '').trim();
    final base = d.isEmpty ? '${e.title}.' : (d.endsWith('.') ? d : '$d.');
    return 'Dear $owner, $base Check your vehicle.';
  }

  /// A suggestion that fits the incident on screen.
  static (Color, IconData, String, String, String?) _tipFor(SecurityEvent e, String owner) {
    final text = switch (e.eventType) {
      'unauthorized_movement' => 'Ensure the vehicle is parked on a stable surface and locked.',
      'tampering' => 'Check the OBD port and wiring, and keep the alarm armed.',
      'power_loss' => 'Run the engine for 15 minutes or have the charging system checked.',
      'crash_detected' => 'Check on the driver. Use SOS if anyone needs help.',
      'geofence_breach' => 'Confirm who is driving. You can immobilize once the car stops.',
      'device_offline' => 'Park where there is 4G coverage, then check the VSCU-100 power.',
      'sos_emergency' => 'Help has been alerted. Stay with the vehicle if it is safe.',
      _ => 'Open the alert and run an AI analysis for next steps.',
    };
    final route = switch (e.eventType) {
      'geofence_breach' || 'unauthorized_movement' => Routes.remote,
      _ => null,
    };
    return (AppColors.teal, Icons.lightbulb_outline_rounded, 'Smart Suggestion', 'Dear $owner, $text', route);
  }
}

class _AiChip extends StatelessWidget {
  const _AiChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.greenBright,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [BoxShadow(color: AppColors.greenBright.withValues(alpha: 0.5), blurRadius: 10)],
      ),
      child: const Text('AI',
          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.dark, fontSize: 15)),
    );
  }
}

/// The glowing circuit brain, faded into the background on every side.
class _BrainHero extends StatelessWidget {
  const _BrainHero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 230,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const RadialGradient(
          radius: 0.75,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.55, 1],
        ).createShader(r),
        child: Image.asset('assets/images/ai_brain.png', fit: BoxFit.cover),
      ),
    );
  }
}

class _RiskAlertCard extends StatelessWidget {
  const _RiskAlertCard({
    required this.color,
    required this.title,
    required this.body,
    required this.onTap,
    this.time,
    this.icon = Icons.warning_rounded,
  });
  final Color color;
  final IconData icon;
  final String title;
  final String body;
  final String? time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 12),
      borderColor: color.withValues(alpha: 0.25),
      gradient: LinearGradient(colors: [
        color.withValues(alpha: 0.26),
        color.withValues(alpha: 0.06),
      ]),
      child: Row(children: [
        Icon(icon, color: color, size: 46),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 15, height: 1.35)),
            if (time != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(time!,
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
              ),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: color, size: 30),
      ]),
    );
  }
}

class AiDetailsScreen extends StatelessWidget {
  const AiDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final risk = s.risk;
              final open = s.openIncidents;
              final tips = _suggestions(s);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                children: [
                  ScreenHeader(
                    title: 'AI Details',
                    trailing: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.green,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('AI', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  if (s.aiModel != null && s.aiModel!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text('Last analysis: ${s.aiModel}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    ),
                  _RiskCard(risk: risk),
                  const SizedBox(height: 14),
                  if (open.isNotEmpty) ...[
                    const SectionTitle('Needs your attention'),
                    for (final e in open.take(3)) ...[
                      _InsightCard(
                        color: severityColor(e.severity),
                        icon: eventIcon(e.eventType),
                        title: e.title,
                        body: e.description ?? 'Risk score ${e.riskScore}/100',
                        time: timeAgo(e.createdAt),
                        action: 'Analyze with AI',
                        onTap: () => showAnalysis(context, e),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                  const SectionTitle('Smart suggestions'),
                  for (final t in tips) ...[
                    _InsightCard(
                      color: t.$1,
                      icon: t.$2,
                      title: t.$3,
                      body: t.$4,
                      onTap: t.$5 == null ? null : () => Navigator.pushNamed(context, t.$5!),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 6),
                  _WeeklyTrend(events: s.events),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'View Alerts',
                    onPressed: () => Navigator.pushNamed(context, Routes.alerts),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static List<(Color, IconData, String, String, String?)> _suggestions(AppState s) {
    final owner = AiInsightsScreen._ownerName(s);
    final v = s.vehicle;
    final out = <(Color, IconData, String, String, String?)>[];
    if (v != null && (v.batteryVoltage ?? 13) < 12.2) {
      out.add((AppColors.amber, Icons.battery_alert_rounded, 'Battery is low',
          'Dear $owner, voltage is ${v.batteryVoltage!.toStringAsFixed(1)} V. Start the engine or check the charging system.', null));
    }
    if (!s.geofences.any((g) => g.active)) {
      out.add((AppColors.teal, Icons.radar_rounded, 'Set up a geofence',
          'Dear $owner, get alerted the moment your vehicle leaves home or work.', Routes.geofences));
    }
    if (s.doorsLocked != true) {
      out.add((AppColors.teal, Icons.lock_outline_rounded, 'Lock your vehicle',
          'Dear $owner, doors are not confirmed locked. Send a lock command from Remote Control.', Routes.remote));
    }
    if (out.isEmpty && s.openIncidents.isNotEmpty) {
      out.add((AppColors.amber, Icons.notifications_active_rounded, 'Review open alerts',
          'Dear $owner, ${s.openIncidents.length} alert(s) need a look. Resolve them to lower your risk score.',
          Routes.alerts));
    }
    if (out.isEmpty) {
      out.add((AppColors.greenBright, Icons.verified_rounded, 'Everything looks good',
          'Dear $owner, no risks detected. The AI engine keeps watching your vehicle 24/7.', null));
    }
    return out;
  }
}

/// Bottom sheet that runs the Django AI incident investigation.
Future<void> showAnalysis(BuildContext context, SecurityEvent e) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, scroll) => FutureBuilder<AiAnalysis>(
        future: AppState.instance.analyze(e),
        builder: (ctx, snap) {
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.all(24),
            children: [
              Row(children: [
                const Icon(Icons.auto_awesome_rounded, color: Color(0xFF9B7BFF)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('AI analysis · ${e.title}',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 18),
              if (snap.connectionState != ConnectionState.done)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Column(children: [
                    CircularProgressIndicator(color: AppColors.greenBright),
                    SizedBox(height: 16),
                    Text('Correlating telemetry…', style: TextStyle(color: AppColors.textSecondary)),
                  ]),
                )
              else if (snap.hasError)
                Column(children: [
                  const Icon(Icons.cloud_off_rounded, color: AppColors.amber, size: 40),
                  const SizedBox(height: 10),
                  Text(
                    snap.error is StateError
                        ? (snap.error as StateError).message
                        : 'The AI engine could not be reached. Check that the VSCU100 backend '
                            'is running, then try again.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ])
              else ...[
                const Text('Summary', style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text(snap.data!.summary, style: const TextStyle(height: 1.5)),
                const SizedBox(height: 16),
                const Text('Likely cause', style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text(snap.data!.rootCause,
                    style: const TextStyle(color: AppColors.amber, height: 1.5)),
                const SizedBox(height: 16),
                const Text('Recommended steps', style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                for (final (i, step) in snap.data!.steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: AppColors.green,
                        child: Text('${i + 1}', style: const TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(step, style: const TextStyle(height: 1.4))),
                    ]),
                  ),
                const SizedBox(height: 16),
                Row(children: [
                  Icon(snap.data!.byModel ? Icons.auto_awesome_rounded : Icons.rule_rounded,
                      size: 16, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(snap.data!.sourceLabel,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ),
                ]),
                if (snap.data!.fallbackReason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 22),
                    child: Text(snap.data!.fallbackReason!,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                  ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _RiskCard extends StatelessWidget {
  const _RiskCard({required this.risk});
  final RiskBreakdown risk;

  @override
  Widget build(BuildContext context) {
    final c = switch (risk.category) {
      'critical' || 'high' => AppColors.red,
      'medium' => AppColors.amber,
      _ => AppColors.greenBright,
    };
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
            child: Text('Vehicle Risk Score', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          Text('${risk.score}',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c)),
          const Text(' /100', style: TextStyle(color: AppColors.textSecondary)),
        ]),
        Text('${risk.category[0].toUpperCase()}${risk.category.substring(1)} risk · last 30 days',
            style: TextStyle(color: c, fontSize: 13)),
        const SizedBox(height: 14),
        for (final f in risk.factors)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(f.label, style: const TextStyle(fontSize: 13))),
                Text('${f.score.round()} × ${(f.weight * 100).round()}%',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ]),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: f.score / 100,
                  minHeight: 6,
                  backgroundColor: Colors.white10,
                  color: f.score >= 60
                      ? AppColors.red
                      : f.score >= 30
                          ? AppColors.amber
                          : AppColors.greenBright,
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _WeeklyTrend extends StatelessWidget {
  const _WeeklyTrend({required this.events});
  final List<SecurityEvent> events;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = List.generate(7, (i) {
      final d = DateTime(today.year, today.month, today.day).subtract(Duration(days: 6 - i));
      final count = events.where((e) {
        final t = e.createdAt;
        return t != null && t.year == d.year && t.month == d.month && t.day == d.day;
      }).length;
      return (const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][d.weekday - 1], count);
    });
    final maxCount = days.map((d) => d.$2).fold<int>(1, (a, b) => b > a ? b : a);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Events this week', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        SizedBox(
          height: 110,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (d, n) in days)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (n > 0)
                        Text('$n',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      const SizedBox(height: 2),
                      Container(
                        width: 18,
                        height: 4 + 70 * n / maxCount,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              AppColors.green,
                              n / maxCount > .6 ? AppColors.amber : AppColors.teal,
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(d, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.body,
    this.onTap,
    this.time,
    this.action,
  });
  final Color color;
  final IconData icon;
  final String title;
  final String body;
  final String? time;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      borderColor: color.withValues(alpha: 0.45),
      gradient: LinearGradient(colors: [
        color.withValues(alpha: 0.16),
        Colors.white.withValues(alpha: 0.02),
      ]),
      child: Row(children: [
        Icon(icon, color: color, size: 34),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 3),
            Text(body, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            if (time != null || action != null) ...[
              const SizedBox(height: 6),
              Row(children: [
                if (action != null)
                  Text(action!,
                      style: const TextStyle(
                          color: Color(0xFF9B7BFF), fontSize: 12, fontWeight: FontWeight.w600)),
                const Spacer(),
                if (time != null)
                  Text(time!, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
              ]),
            ],
          ]),
        ),
        if (onTap != null) const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      ]),
    );
  }
}
