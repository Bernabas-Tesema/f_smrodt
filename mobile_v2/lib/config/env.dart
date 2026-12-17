/// Backend configuration.
///
/// The app talks only to the SMROD Django REST API (`backend1`). Override the
/// URL at build time, e.g. for a physical phone on your Wi-Fi:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1
class Env {
  const Env._();

  static const _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_configuredApiBaseUrl.isNotEmpty) return _configuredApiBaseUrl;
    return 'https://ais-dev-laycknwfos2o5fz3bzofei-994004043949.europe-west2.run.app/api/v1';
  }

  /// How often the app polls `/me/live/` for vehicle, alert and command updates.
  static const pollSeconds = int.fromEnvironment('POLL_SECONDS', defaultValue: 5);

  /// Google OAuth Client ID for Web and Android Sign-In.
  static const googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '282352212036-7tn5i0so9n9ddb8qqjranafpn3cigl84.apps.googleusercontent.com',
  );
}
