import 'package:web/web.dart' as web;

/// Plays an audible Web Audio siren beep and speaks [message] via Web Speech API.
Future<void> triggerVoiceAlarm(String message) async {
  try {
    final ctx = web.AudioContext();
    final osc = ctx.createOscillator();
    final gain = ctx.createGain();
    osc.type = 'sawtooth';
    osc.frequency.value = 880;
    gain.gain.value = 0.18;
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start();
    osc.stop(ctx.currentTime + 0.45);
  } catch (_) {}

  try {
    final synth = web.window.speechSynthesis;
    synth.cancel();
    final utter = web.SpeechSynthesisUtterance(message);
    utter.rate = 1.0;
    utter.pitch = 1.05;
    utter.volume = 1.0;
    synth.speak(utter);
  } catch (_) {}
}

void stopVoiceAlarm() {
  try {
    web.window.speechSynthesis.cancel();
  } catch (_) {}
}
