import 'package:flutter/material.dart';

import '../app_state.dart';

import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _agree = false;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agree) {
      showSnack(context, 'Please accept the Terms & Privacy Policy',
          icon: Icons.info_outline_rounded);
      return;
    }
    setState(() => _loading = true);
    try {
      await AppState.instance.signUp(
        email: _email.text,
        password: _password.text,
        fullName: _name.text,
        phone: _phone.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(Routes.connectDevice, (r) => false);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        circuit: true,
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: ''),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: SmrodBadge(size: 120)),
                        const SizedBox(height: 20),
                        const Text('Create Account',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        const Text('Join VSCU100 and protect your vehicle',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.greenBright, fontSize: 16)),
                        const SizedBox(height: 26),
                        AppTextField(
                          hint: 'Full Name',
                          icon: Icons.person_outline_rounded,
                          controller: _name,
                          validator: (v) =>
                              (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          hint: 'Email Address',
                          icon: Icons.mail_outline,
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => (v == null || !v.contains('@'))
                              ? 'Enter a valid email'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          hint: 'Phone Number',
                          icon: Icons.phone_outlined,
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          validator: (v) => (v == null || v.trim().length < 7)
                              ? 'Enter a valid phone number'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          hint: 'Password',
                          icon: Icons.lock_outline,
                          controller: _password,
                          isPassword: true,
                          validator: (v) => (v == null || v.length < 8)
                              ? 'Password must be 8+ characters'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          hint: 'Confirm Password',
                          icon: Icons.lock_reset_rounded,
                          controller: _confirm,
                          isPassword: true,
                          textInputAction: TextInputAction.done,
                          validator: (v) =>
                              v != _password.text ? 'Passwords do not match' : null,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Checkbox(
                              value: _agree,
                              onChanged: (v) => setState(() => _agree = v ?? false),
                              activeColor: AppColors.green,
                              side: const BorderSide(color: AppColors.textSecondary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(5)),
                            ),
                            const Expanded(
                              child: Text.rich(TextSpan(
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                                children: [
                                  TextSpan(text: 'I agree to the '),
                                  TextSpan(
                                      text: 'Terms of Service',
                                      style: TextStyle(color: AppColors.greenBright)),
                                  TextSpan(text: ' and '),
                                  TextSpan(
                                      text: 'Privacy Policy',
                                      style: TextStyle(color: AppColors.greenBright)),
                                ],
                              )),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        PrimaryButton(label: 'Sign Up', onPressed: _signup, loading: _loading),
                        const SizedBox(height: 22),
                        const OrDivider(),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SocialButton(
                                apple: false, onTap: () => _social('Google')),
                            const SizedBox(width: 30),
                            SocialButton(
                                apple: true, onTap: () => _social('Apple')),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Already have an account? ',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                            GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: const Text('Login',
                                  style: TextStyle(
                                      color: AppColors.greenBright,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
