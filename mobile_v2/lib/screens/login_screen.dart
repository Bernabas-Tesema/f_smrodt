import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:local_auth/local_auth.dart';

import '../app_state.dart';
import '../config/env.dart';

import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = LocalAuthentication();
  bool _loading = false;
  bool _bioLoading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final next = await AppState.instance.signIn(_email.text, _password.text);
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
          next == 'connect' ? Routes.connectDevice : Routes.main, (_) => false);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _googleSignIn() async {
    if (_loading || _bioLoading) return;
    setState(() => _loading = true);
    try {
      final gsi = GoogleSignIn(
        clientId: kIsWeb ? Env.googleClientId : null,
        serverClientId: kIsWeb ? null : Env.googleClientId,
        scopes: const ['email', 'profile'],
      );
      final account = await gsi.signIn();
      if (account == null) return;
      final auth = await account.authentication;
      final next = await AppState.instance.signInWithGoogle(
        idToken: auth.idToken,
        accessToken: auth.accessToken,
      );
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
          next == 'connect' ? Routes.connectDevice : Routes.main, (_) => false);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _social(String provider) {
    // Apple sign-in needs an Apple Developer Service ID; Google sign-in is live above.
    showSnack(context, '$provider sign-in is not enabled yet. Use Google or email and password.',
        icon: Icons.info_outline_rounded, color: AppColors.amber);
  }

  Future<void> _biometricLogin() async {
    if (_bioLoading || _loading) return;
    setState(() => _bioLoading = true);
    try {
      if (kIsWeb) {
        if (mounted) {
          showSnack(
            context,
            'Fingerprint login is not supported on web browsers. Please use email and password, or run on Android/iOS.',
            icon: Icons.fingerprint_rounded,
            color: AppColors.amber,
          );
        }
        return;
      }

      final hasSaved = await AppState.instance.hasSavedBiometricCredentials();
      if (!hasSaved) {
        if (mounted) {
          showSnack(
            context,
            'Sign in once with your email and password to enable fingerprint login.',
            icon: Icons.fingerprint_rounded,
            color: AppColors.amber,
          );
        }
        return;
      }

      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported || !canCheck) {
        if (mounted) {
          showSnack(
            context,
            'Biometric fingerprint sensor is not available on this device.',
            icon: Icons.fingerprint_rounded,
            color: AppColors.amber,
          );
        }
        return;
      }

      final ok = await _auth.authenticate(
        localizedReason: 'Sign in to VSCU100 with your fingerprint',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (!ok) return;

      final next = await AppState.instance.signInWithBiometrics();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
          next == 'connect' ? Routes.connectDevice : Routes.main, (_) => false);
    } on MissingPluginException {
      if (mounted) {
        showSnack(
          context,
          'Biometric sensor plugin is unavailable on this platform. Use email and password.',
          icon: Icons.fingerprint_rounded,
          color: AppColors.amber,
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _bioLoading = false);
    }
  }

  void _forgotPassword() {
    final ctrl = TextEditingController(text: _email.text);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Reset Password',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Enter your account email and we will send you a reset link.',
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            AppTextField(
                hint: 'Email', icon: Icons.mail_outline, controller: ctrl,
                keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Send Reset Link',
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await AppState.instance.resetPassword(ctrl.text);
                  if (mounted) showSnack(context, 'Reset link sent. Check your inbox.');
                } catch (e) {
                  if (mounted) showError(context, e);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        circuit: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: GlassCard(
                  radius: 28,
                  padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
                  borderColor: AppColors.greenBright.withValues(alpha: 0.25),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.surface.withValues(alpha: 0.94),
                      AppColors.darker.withValues(alpha: 0.94),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: SmrodBadge(size: 112)),
                        const SizedBox(height: 18),
                        const Text(
                          'Welcome Back',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Secure access to your vehicle dashboard',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.greenBright, fontSize: 14.5),
                        ),
                        const SizedBox(height: 24),
                        AppTextField(
                          hint: 'Email or Phone',
                          icon: Icons.mail_outline,
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.contains('@')) return null;
                            if (RegExp(r'\d').allMatches(t).length >= 7) return null;
                            return 'Enter your email or phone number';
                          },
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          hint: 'Password',
                          icon: Icons.lock_outline,
                          controller: _password,
                          isPassword: true,
                          textInputAction: TextInputAction.done,
                          validator: (v) =>
                              (v == null || v.length < 6) ? 'Password must be 6+ characters' : null,
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _forgotPassword,
                            child: const Text('Forgot Password?',
                                style: TextStyle(color: AppColors.greenBright, fontSize: 13.5)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        PrimaryButton(label: 'Login', onPressed: _login, loading: _loading),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _bioLoading ? null : _biometricLogin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.greenBright,
                            side: BorderSide(color: AppColors.greenBright.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: _bioLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.greenBright),
                                )
                              : const Icon(Icons.fingerprint_rounded, size: 22),
                          label: const Text('Sign in with Fingerprint',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                        ),
                        const SizedBox(height: 18),
                        const OrDivider(),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SocialButton(apple: false, onTap: _googleSignIn),
                            const SizedBox(width: 28),
                            SocialButton(apple: true, onTap: () => _social('Apple')),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text("Don't have an account? ",
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                            GestureDetector(
                              onTap: () => Navigator.of(context).pushNamed(Routes.signup),
                              child: const Text('Sign Up',
                                  style: TextStyle(
                                      color: AppColors.greenBright,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
