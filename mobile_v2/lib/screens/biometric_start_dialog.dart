import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../app_state.dart';
import '../data/backend.dart' show friendlyError;
import '../data/models.dart';
import '../theme/app_theme.dart';

/// Shows a blocking dialog for a pending key-start biometric challenge.
Future<void> showBiometricStartDialog(BuildContext context, BiometricStartRequest request) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => BiometricStartDialog(request: request),
  );
}

class BiometricStartDialog extends StatefulWidget {
  const BiometricStartDialog({super.key, required this.request});
  final BiometricStartRequest request;

  @override
  State<BiometricStartDialog> createState() => _BiometricStartDialogState();
}

class _BiometricStartDialogState extends State<BiometricStartDialog> {
  final _auth = LocalAuthentication();
  bool _busy = false;
  String? _resultStatus; // approved | denied | error
  String? _message;
  bool _biometricsAvailable = true;
  String _fallbackNote = '';

  @override
  void initState() {
    super.initState();
    _probeBiometrics();
  }

  Future<void> _probeBiometrics() async {
    if (kIsWeb) {
      setState(() {
        _biometricsAvailable = false;
        _fallbackNote = 'Biometrics are not available on web. You can still deny the start.';
      });
      return;
    }
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      final types = await _auth.getAvailableBiometrics();
      if (!mounted) return;
      final ok = supported && (canCheck || types.isNotEmpty);
      setState(() {
        _biometricsAvailable = ok;
        if (!ok) {
          _fallbackNote =
              'No fingerprint or Face ID is set up on this device. You can deny the start request.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _biometricsAvailable = false;
        _fallbackNote = 'Could not access biometrics. You can deny the start request.';
      });
    }
  }

  Future<void> _approve() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      var method = 'biometric';
      var ok = false;
      if (_biometricsAvailable) {
        final types = await _auth.getAvailableBiometrics();
        if (types.contains(BiometricType.face)) {
          method = 'face';
        } else if (types.contains(BiometricType.fingerprint) ||
            types.contains(BiometricType.strong) ||
            types.contains(BiometricType.weak)) {
          method = 'fingerprint';
        }
        ok = await _auth.authenticate(
          localizedReason: 'Confirm it is you to authorize starting the vehicle',
          options: const AuthenticationOptions(biometricOnly: true),
        );
      } else {
        setState(() {
          _busy = false;
          _message = _fallbackNote.isNotEmpty
              ? _fallbackNote
              : 'Biometrics unavailable — deny the request or try on a phone with biometrics.';
        });
        return;
      }

      final result = await AppState.instance.approveStartAuth(
        widget.request.id,
        biometricOk: ok,
        biometricMethod: method,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _resultStatus = result.status;
        _message = result.isApproved
            ? 'Start authorized. The VSCU-100 will receive the start_engine command.'
            : (result.denialReason?.isNotEmpty == true
                ? result.denialReason
                : 'Biometric verification failed — start denied.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _resultStatus = 'error';
        _message = friendlyError(e);
      });
    }
  }

  Future<void> _deny() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await AppState.instance.denyStartAuth(
        widget.request.id,
        reason: 'Denied by owner from mobile app',
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _resultStatus = result.status;
        _message = 'Start denied. A security event was logged.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _resultStatus = 'error';
        _message = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final done = _resultStatus != null && _resultStatus != 'error';
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(children: [
        Icon(
          done
              ? (_resultStatus == 'approved'
                  ? Icons.verified_user_rounded
                  : Icons.gpp_bad_rounded)
              : Icons.fingerprint_rounded,
          color: done
              ? (_resultStatus == 'approved' ? AppColors.greenBright : AppColors.red)
              : AppColors.amber,
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text('Authorize vehicle start',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
      ]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Someone is trying to start ${req.plateNumber ?? 'your vehicle'} '
            'with key ${req.keyHolderId}.',
            style: const TextStyle(height: 1.4),
          ),
          const SizedBox(height: 10),
          Text(
            req.secondsRemaining > 0
                ? 'Expires in ~${req.secondsRemaining}s'
                : 'Respond before the request expires.',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          if (_fallbackNote.isNotEmpty && !done) ...[
            const SizedBox(height: 12),
            Text(_fallbackNote,
                style: const TextStyle(color: AppColors.amber, fontSize: 13, height: 1.35)),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(
              _message!,
              style: TextStyle(
                color: _resultStatus == 'approved'
                    ? AppColors.greenBright
                    : (_resultStatus == 'error' ? AppColors.amber : AppColors.red),
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (done)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          )
        else ...[
          TextButton(
            onPressed: _busy ? null : _deny,
            child: const Text('Deny', style: TextStyle(color: AppColors.red)),
          ),
          FilledButton.icon(
            onPressed: _busy || !_biometricsAvailable ? null : _approve,
            style: FilledButton.styleFrom(backgroundColor: AppColors.green),
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.fingerprint_rounded),
            label: Text(_busy ? 'Checking…' : 'Approve with biometrics'),
          ),
        ],
      ],
    );
  }
}
