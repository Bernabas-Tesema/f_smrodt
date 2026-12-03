/// Backend configuration.
///
/// The app talks only to the SMROD Django REST API (`backend1`). Override the
/// URL at build time, e.g. for a local server on the Android emulator:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
class Env {
  const Env._();

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://smrod-backend.onrender.com/api/v1',
  );

  /// How often the app polls `/me/live/` for vehicle, alert and command updates.
  static const pollSeconds = int.fromEnvironment('POLL_SECONDS', defaultValue: 5);
}
