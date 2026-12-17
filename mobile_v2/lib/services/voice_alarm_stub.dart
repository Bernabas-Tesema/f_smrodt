import 'package:flutter/services.dart';

/// Plays an alert sound and haptic feedback on non-web platforms.
Future<void> triggerVoiceAlarm(String message) async {
  try {
    await SystemSound.play(SystemSoundType.alert);
    await HapticFeedback.heavyImpact();
  } catch (_) {}
}

void stopVoiceAlarm() {}
