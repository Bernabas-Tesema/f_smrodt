import 'package:flutter/material.dart';

import '../app_state.dart';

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
  bool _loading = false;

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

  void _social(String provider) {
    // The Django backend signs in with email + password. Social sign-in needs
    // OAuth client IDs registered for the app, so it is not enabled yet.
    showSnack(context, '$provider sign-in is not enabled yet. Use your email and password.',
        icon: Icons.info_outline_rounded, color: AppColors.amber);
  }

  void _demo() {
    AppState.instance.startDemo();
    Navigator.of(context).pushNamedAndRemoveUntil(Routes.main, (_) => false);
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: SmrodBadge(size: 150)),
                    const SizedBox(height: 28),
                    const Text('Welcome Back',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text('Secure access to your vehicle dashboard',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.greenBright, fontSize: 16)),
                    const SizedBox(height: 28),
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
                    const SizedBox(height: 14),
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
                            style: TextStyle(color: AppColors.greenBright)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    PrimaryButton(label: 'Login', onPressed: _login, loading: _loading),
                    const SizedBox(height: 22),
                    const OrDivider(),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SocialButton(apple: false, onTap: () => _social('Google')),
                        const SizedBox(width: 30),
                        SocialButton(apple: true, onTap: () => _social('Apple')),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text("Don't have an account? ",
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pushNamed(Routes.signup),
                          child: const Text('Sign Up',
                              style: TextStyle(
                                  color: AppColors.greenBright,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: _demo,
                        icon: const Icon(Icons.play_circle_outline_rounded,
                            color: AppColors.textSecondary, size: 20),
                        label: const Text('Explore demo (no account)',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
