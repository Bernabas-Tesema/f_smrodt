# SMROD VSCU-100 – Flutter App

AI-powered vehicle security monitoring app built from the SMROD design mockups
(dark theme, SMROD Green `#009E4B`, Teal `#20B8A5`, Amber `#F2B544`, Red `#EB3023`, Dark `#101820`).

## Run
```bash
flutter pub get
flutter run
```
App icons (Android / iOS / Web) are already generated from `assets/images/app_icon.png`.
To regenerate after changing the logo: `dart run flutter_launcher_icons`.

## Screens
| Flow | File |
|---|---|
| Splash | `lib/screens/splash_screen.dart` |
| Onboarding (Live Tracking / Remote Control / Vehicle Safety) | `lib/screens/onboarding_screen.dart` |
| Login (+ forgot password sheet) | `lib/screens/login_screen.dart` |
| Sign Up | `lib/screens/signup_screen.dart` |
| Device connecting (prepare → scan → pair → vehicle details → success) | `lib/screens/device_connect_screen.dart` |
| Home (bottom nav: Home / Track / Security / Health / Profile + drawer) | `lib/screens/main_shell.dart`, `home_screen.dart` |
| Vehicle Overview ("Hello, Tewdros", AI engine, quick actions, SOS) | `lib/screens/vehicle_overview_screen.dart` |
| Live Tracking (place search, device GPS, vehicle follow) | `lib/screens/track_screen.dart` |
| Biometric start authorization dialog | `lib/screens/biometric_start_dialog.dart` |
| Security Center | `lib/screens/security_center_screen.dart` |
| Remote Control | `lib/screens/remote_control_screen.dart` |
| Vehicle Health | `lib/screens/vehicle_health_screen.dart` |
| AI Insights | `lib/screens/ai_insights_screen.dart` |
| Alerts | `lib/screens/alerts_screen.dart` |
| Profile tab (account card + device/security/support) | `lib/screens/profile_screen.dart` |
| Edit profile (view / edit, vehicles, account) | `lib/screens/edit_profile_screen.dart` |

Shared UI components live in `lib/widgets/common.dart`, colors/theme in `lib/theme/app_theme.dart`,
and demo data in `lib/app_state.dart`.

## Next steps for production
- Login/sign-up/pairing are simulated with delays – plug in your backend auth and a BLE package
  (e.g. `flutter_blue_plus`) in `device_connect_screen.dart`.
- The tracking map is a custom-painted demo map; swap in `google_maps_flutter` or `flutter_map`.
