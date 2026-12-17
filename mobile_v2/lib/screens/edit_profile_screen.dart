import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Profile page: personal info (`/auth/me/`), vehicle,
/// password change.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final s = AppState.instance;
  final _form = GlobalKey<FormState>();
  bool _editing = false;
  bool _saving = false;
  late final _name = TextEditingController(text: s.profile?.fullName ?? '');
  late final _phone = TextEditingController(text: s.profile?.phone ?? '');

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await s.saveProfile(_name.text.trim(), _phone.text.trim());
      if (!mounted) return;
      setState(() => _editing = false);
      showSnack(context, 'Profile updated');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final ctrl = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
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
            const Text('Change Password', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            AppTextField(
                hint: 'Current password',
                icon: Icons.lock_clock_outlined,
                controller: current,
                isPassword: true),
            const SizedBox(height: 12),
            AppTextField(
                hint: 'New password (8+ characters)',
                icon: Icons.lock_outline,
                controller: ctrl,
                isPassword: true),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Update Password',
              showArrow: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (ctrl.text.length < 8) {
      showError(context, StateError('Password must be at least 8 characters.'));
      return;
    }
    try {
      await s.changePassword(current.text, ctrl.text);
      if (mounted) showSnack(context, s.demo ? 'Not available in demo mode' : 'Password updated');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final p = s.profile;
              final v = s.vehicle;
              return Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                  children: [
                    ScreenHeader(
                      title: 'My Profile',
                      trailing: IconButton(
                        icon: Icon(_editing ? Icons.close_rounded : Icons.edit_rounded),
                        onPressed: () => setState(() => _editing = !_editing),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient:
                              const LinearGradient(colors: [AppColors.greenBright, AppColors.teal]),
                          boxShadow: [
                            BoxShadow(color: AppColors.teal.withValues(alpha: 0.5), blurRadius: 24),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 52,
                          backgroundColor: AppColors.surface,
                          child: Text(
                            (p?.firstName.isNotEmpty ?? false) ? p!.firstName[0].toUpperCase() : '?',
                            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(p?.fullName.isNotEmpty == true ? p!.fullName : (p?.firstName ?? ''),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Center(
                        child: ProtectedBadge(
                            label: s.demo ? 'Demo account' : 'Vehicle owner', dot: true)),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(child: _StatBox(v == null ? '0' : '1', 'Vehicles')),
                      const SizedBox(width: 10),
                      Expanded(child: _StatBox('${s.commands.length}', 'Commands')),
                      const SizedBox(width: 10),
                      Expanded(child: _StatBox('${s.risk.score}', 'Risk Score')),
                    ]),
                    const SizedBox(height: 20),
                    const SectionTitle('Personal Information'),
                    if (_editing) ...[
                      AppTextField(
                        hint: 'Full Name',
                        icon: Icons.person_outline,
                        controller: _name,
                        validator: (v) =>
                            (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        hint: 'Phone',
                        icon: Icons.phone_outlined,
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                      ),
                      const SizedBox(height: 18),
                      PrimaryButton(
                          label: 'Save Changes',
                          showArrow: false,
                          loading: _saving,
                          onPressed: _save),
                    ] else
                      GlassCard(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(children: [
                          _info(Icons.person_outline, 'Full Name',
                              p?.fullName.isNotEmpty == true ? p!.fullName : '-'),
                          _info(Icons.mail_outline, 'Email', p?.email ?? '-'),
                          _info(Icons.phone_outlined, 'Phone',
                              p?.phone.isNotEmpty == true ? p!.phone : '-'),
                        ]),
                      ),
                    const SizedBox(height: 20),
                    SectionTitle('My Vehicle',
                        action: v == null ? 'Pair' : 'Change',
                        onAction: () => Navigator.pushNamed(context, Routes.connectDevice)),
                    if (v == null)
                      const GlassCard(child: Text('No vehicle paired yet.'))
                    else
                      GlassCard(
                        child: Row(children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset('assets/images/car_hero.png',
                                width: 90, height: 60, fit: BoxFit.cover),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(v.displayName,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              Text(v.plateNumber,
                                  style:
                                      const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                              Text(v.deviceId ?? '',
                                  style:
                                      const TextStyle(color: AppColors.greenBright, fontSize: 12)),
                            ]),
                          ),
                          Icon(Icons.verified_user_rounded,
                              color: s.secure ? AppColors.greenBright : AppColors.amber),
                        ]),
                      ),
                    const SizedBox(height: 20),
                    const SectionTitle('Account'),
                    GlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(children: [
                        ListTile(
                          onTap: _changePassword,
                          leading: const Icon(Icons.lock_reset_rounded, color: AppColors.greenBright),
                          title: const Text('Change Password'),
                          trailing: const Icon(Icons.chevron_right_rounded,
                              color: AppColors.textSecondary),
                        ),
                        ListTile(
                          onTap: () async {
                            await s.signOut();
                            if (context.mounted) {
                              Navigator.of(context)
                                  .pushNamedAndRemoveUntil(Routes.login, (_) => false);
                            }
                          },
                          leading: const Icon(Icons.logout_rounded, color: AppColors.red),
                          title: const Text('Logout', style: TextStyle(color: AppColors.red)),
                        ),
                      ]),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _info(IconData i, String label, String value) => ListTile(
        leading: Icon(i, color: AppColors.greenBright),
        title: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        subtitle: Text(value, style: const TextStyle(color: Colors.white, fontSize: 16)),
      );
}

class _StatBox extends StatelessWidget {
  const _StatBox(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(children: [
        Text(value,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.greenBright)),
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      ]),
    );
  }
}
