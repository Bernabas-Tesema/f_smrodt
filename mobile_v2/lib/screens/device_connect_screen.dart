import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

enum _Step { device, finding, vehicle, pairing, done }

/// Links a VSCU-100 unit to the signed-in owner:
/// 1. enter the device ID printed on the unit
/// 2. look it up on the VSCU100 server (`GET /me/devices/lookup/`)
/// 3. confirm vehicle details
/// 4. claim / create the vehicle record and send a diagnostics ping
class DeviceConnectScreen extends StatefulWidget {
  const DeviceConnectScreen({super.key});

  @override
  State<DeviceConnectScreen> createState() => _DeviceConnectScreenState();
}

class _DeviceConnectScreenState extends State<DeviceConnectScreen> {
  _Step _step = _Step.device;
  final _deviceForm = GlobalKey<FormState>();
  final _vehicleForm = GlobalKey<FormState>();
  final _deviceId = TextEditingController();
  final _plate = TextEditingController();
  final _make = TextEditingController();
  final _model = TextEditingController();
  DeviceLookup? _existing;
  int _pairStage = 0;
  String? _error;
  bool _lookupDone = false;

  @override
  void dispose() {
    for (final c in [_deviceId, _plate, _make, _model]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _id => _deviceId.text.trim().toUpperCase();

  Future<void> _find() async {
    if (!_deviceForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _step = _Step.finding;
      _error = null;
      _existing = null;
      _lookupDone = false;
    });
    try {
      final results = await Future.wait([
        AppState.instance.findDevice(_id),
        Future.delayed(const Duration(milliseconds: 1600)),
      ]);
      final d = results[0] as DeviceLookup;
      if (!mounted) return;
      if (!d.found) {
        setState(() => _error = 'No VSCU-100 with ID $_id. Check the ID printed on the '
            'device label, or contact VSCU100 support.');
        return;
      }
      if (d.linkedToOtherAccount) {
        setState(() => _error = 'This device is already linked to another account. '
            'Contact VSCU100 support to transfer it.');
        return;
      }
      setState(() {
        _lookupDone = true;
        _existing = d;
        if (d.hasVehicle) {
          _plate.text = d.plateNumber!;
          _make.text = d.make ?? '';
          _model.text = d.model ?? '';
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e is StateError ? e.message : '$e');
    }
  }

  Future<void> _pair() async {
    if (!_vehicleForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _step = _Step.pairing;
      _pairStage = 0;
      _error = null;
    });
    final s = AppState.instance;
    try {
      await Future.delayed(const Duration(milliseconds: 400));
      setState(() => _pairStage = 1); // device verified
      await s.pairDevice(
        deviceId: _id,
        plate: _plate.text.trim().toUpperCase(),
        make: _make.text.trim(),
        model: _model.text.trim(),
      );
      if (!mounted) return;
      setState(() => _pairStage = 2); // linked
      await Future.delayed(const Duration(milliseconds: 400));
      setState(() => _pairStage = 3); // synced
      await s.sendCommand('diagnostics_ping');
      if (!mounted) return;
      setState(() => _pairStage = 4);
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) setState(() => _step = _Step.done);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _step = _Step.vehicle;
        _error = e is StateError ? e.message : null;
      });
      if (_error == null) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSkip = AppState.instance.vehicle != null;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: 'Connect Device',
                showBack: Navigator.of(context).canPop(),
                trailing: _step == _Step.done
                    ? null
                    : IconButton(
                        tooltip: canSkip ? 'Close' : 'Log out',
                        icon: Icon(canSkip ? Icons.close_rounded : Icons.logout_rounded),
                        onPressed: () async {
                          if (canSkip) {
                            Navigator.of(context).pushNamedAndRemoveUntil(Routes.main, (_) => false);
                          } else {
                            await AppState.instance.signOut();
                            if (context.mounted) {
                              Navigator.of(context)
                                  .pushNamedAndRemoveUntil(Routes.login, (_) => false);
                            }
                          }
                        },
                      ),
              ),
              _StepIndicator(step: _step.index.clamp(0, 3)),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: KeyedSubtree(key: ValueKey(_step), child: _body()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    switch (_step) {
      case _Step.device:
        return _deviceStep();
      case _Step.finding:
        return _findingStep();
      case _Step.vehicle:
        return _vehicleStep();
      case _Step.pairing:
        return _pairingStep();
      case _Step.done:
        return _doneStep();
    }
  }

  Widget _deviceStep() {
    return Form(
      key: _deviceForm,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const _DeviceIllustration(),
          const SizedBox(height: 20),
          const Text('Connect Your VSCU-100',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text(
            'Enter the device ID printed on the label of the VSCU100 unit installed in your vehicle.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 22),
          AppTextField(
            hint: 'Device ID (e.g. VSCU-100-0001)',
            icon: Icons.qr_code_2_rounded,
            controller: _deviceId,
            textInputAction: TextInputAction.done,
            validator: (v) =>
                (v == null || v.trim().length < 4) ? 'Enter the device ID from the label' : null,
          ),
          const SizedBox(height: 18),
          const _Checklist(items: [
            'VSCU-100 is installed and the vehicle ignition is ON',
            'The device LED is blinking green (connected to 4G)',
            'You are signed in with the email that will own the vehicle',
          ]),
          const SizedBox(height: 24),
          PrimaryButton(label: 'Find Device', onPressed: _find),
        ],
      ),
    );
  }

  Widget _findingStep() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 230, child: _Radar()),
        const SizedBox(height: 12),
        if (_error != null) ...[
          const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 40),
          const SizedBox(height: 8),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, height: 1.5)),
          const SizedBox(height: 20),
          OutlineButtonX(
              label: 'Try another ID',
              onPressed: () => setState(() => _step = _Step.device)),
        ] else ...[
          Text(!_lookupDone ? 'Looking up $_id…' : (_existing?.hasVehicle == true ? 'Device found' : 'Device ready'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          if (_lookupDone)
            _FindResult(
              deviceId: _id,
              existing: _existing,
              onContinue: () => setState(() => _step = _Step.vehicle),
            )
          else
            const Text('Checking the VSCU100 fleet registry…',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ],
      ],
    );
  }

  Widget _vehicleStep() {
    return Form(
      key: _vehicleForm,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const CarHero(height: 160, pulse: false),
          const SizedBox(height: 12),
          const Text('Vehicle Details',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            _existing?.hasVehicle == true
                ? 'Registered by VSCU100 – confirm the details below'
                : 'Tell us about the vehicle this device protects',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.red)),
          ],
          const SizedBox(height: 22),
          AppTextField(
            hint: 'Plate number (e.g. AA 3-B12345)',
            icon: Icons.pin_outlined,
            controller: _plate,
            validator: (v) => (v == null || v.trim().length < 3) ? 'Enter the plate number' : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            hint: 'Make (e.g. Toyota)',
            icon: Icons.directions_car_outlined,
            controller: _make,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter the make' : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            hint: 'Model (e.g. Corolla)',
            icon: Icons.car_repair_rounded,
            controller: _model,
            textInputAction: TextInputAction.done,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter the model' : null,
          ),
          const SizedBox(height: 24),
          PrimaryButton(label: 'Pair Device', onPressed: _pair),
        ],
      ),
    );
  }

  Widget _pairingStep() {
    const stages = [
      'Verifying device ID',
      'Linking vehicle to your account',
      'Syncing vehicle data',
      'Sending diagnostics ping',
    ];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: 170,
            height: 170,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                width: 170,
                height: 170,
                child: CircularProgressIndicator(
                  value: _pairStage / 4,
                  strokeWidth: 8,
                  backgroundColor: Colors.white10,
                  color: AppColors.greenBright,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Text('${(_pairStage / 4 * 100).round()}%',
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(height: 24),
        const Text('Pairing Device',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(_id, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.greenBright)),
        const SizedBox(height: 24),
        GlassCard(
          child: Column(
            children: [
              for (var i = 0; i < stages.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: i < _pairStage
                          ? const Icon(Icons.check_circle_rounded, color: AppColors.greenBright)
                          : i == _pairStage
                              ? const Padding(
                                  padding: EdgeInsets.all(3),
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.4, color: AppColors.teal),
                                )
                              : const Icon(Icons.radio_button_unchecked,
                                  color: AppColors.textMuted),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(stages[i],
                          style: TextStyle(
                              color: i <= _pairStage ? Colors.white : AppColors.textMuted,
                              fontSize: 15)),
                    ),
                    if (i < _pairStage)
                      const Text('Done',
                          style: TextStyle(color: AppColors.greenBright, fontSize: 13)),
                  ]),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _doneStep() {
    final v = AppState.instance.vehicle;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 20),
        const Center(child: GlowShield(size: 130)),
        const SizedBox(height: 20),
        const Center(child: ProtectedBadge()),
        const SizedBox(height: 20),
        const Text('Device Connected!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(
          '${v?.displayName ?? 'Your vehicle'} is now protected by VSCU100 AI Intelligence.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 24),
        GlassCard(
          child: Column(children: [
            _kv('Device ID', v?.deviceId ?? _id),
            _kv('Vehicle', v?.plateNumber ?? '-'),
            _kv('Vehicle model', v?.displayName ?? '-'),
            _kv(
                'Status',
                (v?.online ?? false)
                    ? 'Online'
                    : 'Waiting for first report',
                valueColor: (v?.online ?? false) ? AppColors.greenBright : AppColors.amber),
          ]),
        ),
        const SizedBox(height: 28),
        PrimaryButton(
          label: 'Go to Dashboard',
          onPressed: () =>
              Navigator.of(context).pushNamedAndRemoveUntil(Routes.main, (_) => false),
        ),
      ],
    );
  }

  Widget _kv(String k, String v, {Color valueColor = Colors.white}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Text(k, style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(v,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: valueColor, fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

class _FindResult extends StatelessWidget {
  const _FindResult({required this.deviceId, required this.existing, required this.onContinue});
  final String deviceId;
  final DeviceLookup? existing;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final e = existing;
    return Column(children: [
      GlassCard(
        borderColor: AppColors.greenBright.withValues(alpha: 0.5),
        child: Row(children: [
          const IconCircle(icon: Icons.memory_rounded, size: 50),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(deviceId, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                e != null && e.hasVehicle
                    ? 'Registered to ${e.plateNumber}${e.make != null ? ' · ${e.make} ${e.model ?? ''}' : ''}'
                    : 'Genuine VSCU-100 · add your vehicle details next',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ]),
          ),
          const Icon(Icons.check_circle_rounded, color: AppColors.greenBright),
        ]),
      ),
      const SizedBox(height: 20),
      PrimaryButton(label: 'Continue', onPressed: onContinue),
    ]);
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    const labels = ['Device', 'Find', 'Vehicle', 'Pair'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: Column(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: i <= step ? AppColors.greenBright : Colors.white12,
                    boxShadow: i <= step
                        ? [BoxShadow(color: AppColors.greenBright.withValues(alpha: 0.5), blurRadius: 6)]
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(labels[i],
                    style: TextStyle(
                        fontSize: 11,
                        color: i <= step ? AppColors.greenBright : AppColors.textMuted)),
              ]),
            ),
            if (i < labels.length - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

class _DeviceIllustration extends StatelessWidget {
  const _DeviceIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: Stack(alignment: Alignment.center, children: [
        for (final r in [200.0, 150.0, 100.0])
          Container(
            width: r,
            height: r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.teal.withValues(alpha: 0.2)),
            ),
          ),
        Container(
          width: 110,
          height: 76,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2B3A42), Color(0xFF121A20)],
            ),
            border: Border.all(color: AppColors.greenBright.withValues(alpha: 0.6)),
            boxShadow: [BoxShadow(color: AppColors.greenBright.withValues(alpha: 0.35), blurRadius: 24)],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('VSCU100',
                style: TextStyle(fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
            const Text('VSCU-100', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final c in [AppColors.greenBright, AppColors.teal, AppColors.amber])
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
            ]),
          ]),
        ),
        const Positioned(
          top: 18,
          right: 60,
          child: Icon(Icons.bluetooth_rounded, color: AppColors.teal, size: 30),
        ),
        const Positioned(
          bottom: 18,
          left: 60,
          child: Icon(Icons.wifi_rounded, color: AppColors.greenBright, size: 28),
        ),
      ]),
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist({required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        children: [
          for (final t in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.greenBright, size: 22),
                const SizedBox(width: 12),
                Expanded(child: Text(t, style: const TextStyle(fontSize: 14))),
              ]),
            ),
        ],
      ),
    );
  }
}

class _Radar extends StatefulWidget {
  const _Radar();
  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        painter: _RadarPainter(_c.value),
        child: const Center(
          child: IconCircle(icon: Icons.bluetooth_searching_rounded, size: 70, color: AppColors.teal),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.teal.withValues(alpha: 0.18);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(c, maxR * i / 3, ring);
    }
    for (var k = 0; k < 2; k++) {
      final tt = (t + k * 0.5) % 1;
      canvas.drawCircle(
        c,
        maxR * tt,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.greenBright.withValues(alpha: (1 - tt) * 0.7),
      );
    }
    final sweep = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi / 2,
        colors: [Colors.transparent, AppColors.greenBright.withValues(alpha: 0.35)],
        transform: GradientRotation(t * math.pi * 2),
      ).createShader(Rect.fromCircle(center: c, radius: maxR));
    canvas.drawCircle(c, maxR, sweep);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.t != t;
}
