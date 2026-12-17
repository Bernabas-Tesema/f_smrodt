import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:local_auth/local_auth.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Biometric fingerprint gate shown before [LoginScreen] when saved
/// credentials are available for quick unlock.
class BiometricLoginScreen extends StatefulWidget {
  const BiometricLoginScreen({super.key});

  @override
  State<BiometricLoginScreen> createState() => _BiometricLoginScreenState();
}

class _BiometricLoginScreenState extends State<BiometricLoginScreen> {
  final _auth = LocalAuthentication();
  bool _busy = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  void _goToLogin() {
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(Routes.login);
  }

  Future<void> _authenticate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
    });

    try {
      if (kIsWeb) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Fingerprint login is not available on web. Use email and password.';
        });
        return;
      }

      final hasSaved = await AppState.instance.hasSavedBiometricCredentials();
      if (!hasSaved) {
        if (!mounted) return;
        setState(() {
          _statusMessage =
              'Sign in once with your email and password to enable fingerprint login.';
        });
        return;
      }

      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      final available = await _auth.getAvailableBiometrics();
      if (!supported || (!canCheck && available.isEmpty)) {
        if (!mounted) return;
        setState(() {
          _statusMessage =
              'No fingerprint or biometric sensor is configured on this device.';
        });
        return;
      }

      final ok = await _auth.authenticate(
        localizedReason: 'Scan your fingerprint to sign in to VSCU100',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      if (!ok) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Fingerprint verification was cancelled. Try again or use password.';
        });
        return;
      }

      final next = await AppState.instance.signInWithBiometrics();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        next == 'connect' ? Routes.connectDevice : Routes.main,
        (_) => false,
      );
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Biometric sensor plugin is unavailable on this platform. Use email and password.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Could not complete fingerprint login. Please try again or use password.';
      });
      showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        circuit: true,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Use email and password',
                    onPressed: _busy ? null : _goToLogin,
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                ),
                const Spacer(flex: 2),
                const Center(child: SmrodBadge(size: 136)),
                const SizedBox(height: 28),
                const Text(
                  'Fingerprint Unlock',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Verify your identity to access your vehicle dashboard',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.greenBright, fontSize: 15),
                ),
                const SizedBox(height: 36),
                Center(
                  child: InkWell(
                    onTap: _busy ? null : _authenticate,
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.greenBright.withValues(alpha: 0.45),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.greenBright.withValues(alpha: 0.18),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: _busy
                          ? const Center(
                              child: SizedBox(
                                width: 38,
                                height: 38,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: AppColors.greenBright,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.fingerprint_rounded,
                              size: 80,
                              color: AppColors.greenBright,
                            ),
                    ),
                  ),
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    _statusMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.amber, fontSize: 13.5),
                  ),
                ],
                const Spacer(flex: 3),
                PrimaryButton(
                  label: 'Unlock with Fingerprint',
                  onPressed: _authenticate,
                  loading: _busy,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy ? null : _goToLogin,
                  child: const Text(
                    'Use Email & Password',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
