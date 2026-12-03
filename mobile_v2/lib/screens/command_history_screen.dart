import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Every command sent to the VSCU-100 (`remote_commands`), with live status.
class CommandHistoryScreen extends StatelessWidget {
  const CommandHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => Column(children: [
              const ScreenHeader(title: 'Command History'),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.greenBright,
                  onRefresh: s.refresh,
                  child: s.commands.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 100),
                          Icon(Icons.history_rounded, size: 56, color: AppColors.textMuted),
                          SizedBox(height: 10),
                          Text('No commands sent yet',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary)),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: s.commands.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) => _CommandTile(command: s.commands[i]),
                        ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CommandTile extends StatelessWidget {
  const _CommandTile({required this.command});
  final RemoteCommand command;

  @override
  Widget build(BuildContext context) {
    final c = command;
    final (color, icon) = switch (c.status) {
      'executed' => (AppColors.greenBright, Icons.check_circle_rounded),
      'failed' => (AppColors.red, Icons.cancel_rounded),
      'acknowledged' || 'dispatched' => (AppColors.teal, Icons.sync_rounded),
      _ => (AppColors.amber, Icons.schedule_rounded),
    };
    final typeIcon = switch (c.commandType) {
      'immobilize' => Icons.power_settings_new_rounded,
      'mobilize' => Icons.power_rounded,
      'lock_doors' => Icons.lock_rounded,
      'unlock_doors' => Icons.lock_open_rounded,
      'trigger_alarm' => Icons.campaign_rounded,
      'reboot_device' => Icons.restart_alt_rounded,
      _ => Icons.monitor_heart_rounded,
    };
    return GlassCard(
      child: Row(children: [
        IconCircle(icon: typeIcon, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            if (c.executionResult != null)
              Text(c.executionResult!,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 4),
            Text(
                '${timeAgo(c.createdAt)}'
                '${c.deliveryLatencyMs != null ? ' · ${c.deliveryLatencyMs} ms' : ''}'
                '${c.issuedBy != null ? ' · ${c.issuedBy}' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(children: [
          Icon(icon, color: color, size: 22),
          Text(c.status, style: TextStyle(color: color, fontSize: 11)),
        ]),
      ]),
    );
  }
}
