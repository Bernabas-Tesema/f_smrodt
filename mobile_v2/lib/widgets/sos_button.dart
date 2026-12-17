import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/backend.dart' show friendlyError;
import '../theme/app_theme.dart';
import 'common.dart';

/// Full-width emergency SOS control used on Home (and reusable elsewhere).
/// Confirms before sending, then shows a clear sent / failed state.
class SosEmergencyButton extends StatefulWidget {
  const SosEmergencyButton({super.key});

  @override
  State<SosEmergencyButton> createState() => _SosEmergencyButtonState();
}

class _SosEmergencyButtonState extends State<SosEmergencyButton> {
  bool _sending = false;
  String? _status; // sent | failed
  String? _error;

  Future<void> _trigger() async {
    if (_sending) return;
    final ok = await confirmAction(
      context,
      title: 'Send SOS?',
      message: 'An emergency incident with your vehicle location will be sent to '
          'the VSCU100 operations team. Only use this if you need help.',
      confirm: 'Send SOS',
      danger: true,
    );
    if (!ok || !mounted) return;

    setState(() {
      _sending = true;
      _status = null;
      _error = null;
    });
    try {
      await AppState.instance.sendSos();
      if (!mounted) return;
      setState(() {
        _sending = false;
        _status = 'sent';
      });
      showSnack(context, 'SOS sent – the response team has been alerted',
          icon: Icons.sos_rounded, color: AppColors.red);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _status = 'failed';
        _error = friendlyError(e);
      });
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = _status == 'sent';
    final failed = _status == 'failed';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _sending ? null : _trigger,
            borderRadius: BorderRadius.circular(18),
            child: Ink(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: sent
                      ? [
                          Color.lerp(AppColors.red, Colors.white, 0.12)!,
                          AppColors.red,
                        ]
                      : failed
                          ? [
                              const Color(0xFF3A2A2A),
                              const Color(0xFF2A1A1A),
                            ]
                          : [
                              Color.lerp(AppColors.red, Colors.white, 0.12)!,
                              AppColors.red,
                            ],
                ),
                border: Border.all(
                  color: AppColors.red.withValues(alpha: failed ? 0.9 : 0.55),
                  width: failed ? 1.4 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.red.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: _sending
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            sent
                                ? Icons.check_circle_rounded
                                : (failed ? Icons.error_outline_rounded : Icons.sos_rounded),
                            color: Colors.white,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            sent
                                ? 'SOS sent'
                                : (failed ? 'SOS failed – tap to retry' : 'SOS'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
        if (failed && _error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.amber, fontSize: 12, height: 1.3),
          ),
        ],
        if (sent) ...[
          const SizedBox(height: 8),
          const Text(
            'VSCU100 operations has your alert and vehicle location.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.3),
          ),
        ],
      ],
    );
  }
}

/// Compact circular SOS control (Vehicle Overview).
class SosCircleButton extends StatelessWidget {
  const SosCircleButton({super.key});

  Future<void> _trigger(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Send SOS?',
      message: 'An emergency incident with your vehicle location will be sent to '
          'the VSCU100 operations team.',
      confirm: 'Send SOS',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await AppState.instance.sendSos();
      if (context.mounted) {
        showSnack(context, 'SOS sent – the response team has been alerted',
            icon: Icons.sos_rounded, color: AppColors.red);
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _trigger(context),
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.red,
          boxShadow: [BoxShadow(color: AppColors.red.withValues(alpha: 0.7), blurRadius: 18)],
        ),
        child: const Center(
          child: Text('SOS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
      ),
    );
  }
}
