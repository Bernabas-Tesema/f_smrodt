import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'data/backend.dart';
import 'routes.dart';
import 'screens/brand_screen.dart';
import 'screens/ai_insights_screen.dart';
import 'screens/alerts_screen.dart';
import 'screens/biometric_login_screen.dart';
import 'screens/biometric_start_dialog.dart';
import 'screens/command_history_screen.dart';
import 'screens/device_connect_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/geofences_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/remote_control_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/vehicle_overview_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0A1015),
  ));
  await Backend.instance.init();
  runApp(const SmrodApp());
}

final messengerKey = GlobalKey<ScaffoldMessengerState>();
final navigatorKey = GlobalKey<NavigatorState>();

class SmrodApp extends StatefulWidget {
  const SmrodApp({super.key});

  @override
  State<SmrodApp> createState() => _SmrodAppState();
}

class _SmrodAppState extends State<SmrodApp> {
  StreamSubscription<String>? _notices;
  StreamSubscription? _auth;
  StreamSubscription? _startAuth;
  bool _startAuthDialogOpen = false;

  @override
  void initState() {
    super.initState();
    // Live alerts / command results as in-app banners.
    _notices = AppState.instance.notices.listen((msg) {
      messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Row(children: [
            const Icon(Icons.notifications_active_rounded, color: AppColors.greenBright),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ]),
        ));
    });
    // Refresh token expired or revoked: back to login.
    _auth = Backend.instance.sessionExpired.listen((_) {
      if (AppState.instance.demo) return;
      AppState.instance.sessionExpired();
      final nav = navigatorKey.currentState;
      if (nav == null ||
          _currentRoute == Routes.login ||
          _currentRoute == Routes.biometric ||
          _currentRoute == Routes.splash) return;
      nav.pushNamedAndRemoveUntil(Routes.login, (_) => false);
      messengerKey.currentState?.showSnackBar(
          const SnackBar(content: Text('Your session expired. Please log in again.')));
    });
    // Key-start biometric challenge from live polling.
    _startAuth = AppState.instance.startAuthRequests.listen((req) async {
      if (_startAuthDialogOpen) return;
      final nav = navigatorKey.currentState;
      if (nav == null || !nav.mounted) return;
      _startAuthDialogOpen = true;
      try {
        await showBiometricStartDialog(nav.context, req);
      } finally {
        _startAuthDialogOpen = false;
      }
    });
  }

  String? _currentRoute;

  @override
  void dispose() {
    _notices?.cancel();
    _auth?.cancel();
    _startAuth?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SMROD VSCU-100',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      navigatorObservers: [_RouteTracker((r) => _currentRoute = r)],
      initialRoute: Routes.splash,
      routes: {
        Routes.splash: (_) => const SplashScreen(),
        Routes.brand: (_) => const BrandScreen(),
        Routes.onboarding: (_) => const OnboardingScreen(),
        Routes.biometric: (_) => const BiometricLoginScreen(),
        Routes.login: (_) => const LoginScreen(),
        Routes.signup: (_) => const SignupScreen(),
        Routes.connectDevice: (_) => const DeviceConnectScreen(),
        Routes.main: (_) => const MainShell(),
        Routes.overview: (_) => const VehicleOverviewScreen(),
        Routes.remote: (_) => const RemoteControlScreen(),
        Routes.aiInsights: (_) => const AiInsightsScreen(),
        Routes.alerts: (_) => const AlertsScreen(),
        Routes.editProfile: (_) => const EditProfileScreen(),
        Routes.geofences: (_) => const GeofencesScreen(),
        Routes.commands: (_) => const CommandHistoryScreen(),
      },
    );
  }
}

class _RouteTracker extends NavigatorObserver {
  _RouteTracker(this.onChange);
  final void Function(String?) onChange;

  @override
  void didPush(Route route, Route? previousRoute) => onChange(route.settings.name);
  @override
  void didPop(Route route, Route? previousRoute) => onChange(previousRoute?.settings.name);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) => onChange(newRoute?.settings.name);
}
