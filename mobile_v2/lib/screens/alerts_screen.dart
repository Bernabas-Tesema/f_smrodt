import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'ai_insights_screen.dart';

/// Alerts – security incidents for the owner's vehicle (`/me/live/`, `/me/events/`).
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    const filters = ['All', 'Open', 'Resolved'];
    final s = AppState.instance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final list = s.events.where((e) {
                if (_filter == 1) return e.status != 'resolved';
                if (_filter == 2) return e.status == 'resolved';
                return true;
              }).toList();
              return Column(children: [
                ScreenHeader(
                  title: 'Alerts',
                  trailing: IconButton(
                    tooltip: 'Mark all read',
                    icon: const Icon(Icons.done_all_rounded),
                    onPressed: s.unreadAlerts == 0
                        ? null
                        : () async {
                            try {
                              await s.markAllRead();
                            } catch (e) {
                              if (context.mounted) showError(context, e);
                            }
                          },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(children: [
                    for (var i = 0; i < filters.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(filters[i]),
                          selected: _filter == i,
                          onSelected: (_) => setState(() => _filter = i),
                          selectedColor: AppColors.green,
                          backgroundColor: Colors.white.withValues(alpha: 0.05),
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                        ),
                      ),
                  ]),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.greenBright,
                    onRefresh: s.refresh,
                    child: list.isEmpty
                        ? ListView(children: const [
                            SizedBox(height: 80),
                            Icon(Icons.verified_user_rounded, color: AppColors.greenBright, size: 60),
                            SizedBox(height: 12),
                            Text('No alerts', textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                            SizedBox(height: 4),
                            Text('Your vehicle has no security events here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary)),
                          ])
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: list.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, i) => _AlertCard(event: list[i]),
                          ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.event});
  final SecurityEvent event;

  @override
  Widget build(BuildContext context) {
    final a = event;
    final color = severityColor(a.severity);
    final unread = a.status == 'new';
    return GlassCard(
      onTap: () => _details(context),
      borderColor: unread ? color.withValues(alpha: 0.5) : null,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconCircle(icon: eventIcon(a.eventType), color: a.status == 'resolved' ? AppColors.textMuted : color, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(a.title,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              ),
              if (unread)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
            ]),
            const SizedBox(height: 3),
            Text(a.description ?? a.locationName ?? '',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            if (a.resolutionNotes != null && a.resolutionNotes!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.greenBright.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.greenBright.withValues(alpha: 0.35)),
                ),
                child: Row(children: [
                  const Icon(Icons.support_agent_rounded, color: AppColors.greenBright, size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Admin response: ${a.resolutionNotes!.trim()}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 6),
            Row(children: [
              Text(timeAgo(a.createdAt),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
              const Spacer(),
              _StatusChip(a.status),
            ]),
          ]),
        ),
      ]),
    );
  }

  void _details(BuildContext context) {
    final s = AppState.instance;
    final e = event;
    if (e.status == 'new') {
      s.setEventStatus(e, 'acknowledged').catchError((_) {});
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              IconCircle(icon: eventIcon(e.eventType), color: severityColor(e.severity), size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  Text('${e.severity.toUpperCase()} · risk ${e.riskScore}/100',
                      style: TextStyle(color: severityColor(e.severity), fontSize: 13)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            if (e.description != null) Text(e.description!, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 8),
            Text('${e.locationName ?? 'Unknown location'} · ${timeAgo(e.createdAt)}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Analyze with AI',
              onPressed: () {
                Navigator.pop(ctx);
                showAnalysis(context, e);
              },
            ),
            const SizedBox(height: 10),
            if (e.status != 'resolved')
              OutlineButtonX(
                label: 'Mark as resolved',
                icon: Icons.task_alt_rounded,
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await s.setEventStatus(e, 'resolved');
                    if (context.mounted) showSnack(context, 'Alert marked as resolved');
                  } catch (err) {
                    if (context.mounted) showError(context, err);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = switch (status) {
      'resolved' => AppColors.textMuted,
      'investigating' => AppColors.teal,
      'acknowledged' => AppColors.textSecondary,
      _ => AppColors.amber,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Text(status, style: TextStyle(color: c, fontSize: 11)),
    );
  }
}
