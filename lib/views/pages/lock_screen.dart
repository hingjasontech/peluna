import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/models/security_settings.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/security_providers.dart';

/// Full-screen unlock UI shown by [LockGate] while the app is locked.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final TextEditingController _password = TextEditingController();

  String _pin = '';
  String? _error;
  bool _busy = false;
  bool _biometricsAvailable = false;
  bool _biometricBusy = false;
  bool _autoPrompted = false;

  Timer? _countdownTimer;
  DateTime? _countdownTarget;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncCountdown(ref.read(appLockProvider));
      _prepareBiometrics();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _password.dispose();
    super.dispose();
  }

  Future<void> _prepareBiometrics() async {
    final state = ref.read(appLockProvider);
    if (!state.biometricEnabled || !ref.read(supportsBiometricsProvider)) {
      return;
    }

    final available = await ref.read(biometricServiceProvider).isAvailable();
    if (!mounted) return;

    setState(() => _biometricsAvailable = available);

    if (available && !_autoPrompted) {
      _autoPrompted = true;
      await _authenticateBiometric();
    }
  }

  Future<void> _authenticateBiometric() async {
    if (_biometricBusy || _busy) return;

    setState(() => _biometricBusy = true);
    final success = await ref
        .read(biometricServiceProvider)
        .authenticate('Unlock Peluna');
    if (!mounted) return;

    setState(() => _biometricBusy = false);

    if (success) {
      await ref.read(appLockProvider.notifier).unlockWithBiometrics();
    }
  }

  void _appendDigit(String digit) {
    final state = ref.read(appLockProvider);
    final lockedOut =
        state.remainingLockout(ref.read(nowProvider)()) > Duration.zero;
    if (_busy || lockedOut || _pin.length >= state.pinLength) return;

    setState(() {
      _pin += digit;
      _error = null;
    });

    if (_pin.length == state.pinLength) {
      _submit(_pin);
    }
  }

  void _backspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit(String credential) async {
    if (_busy || credential.isEmpty) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    final result = await ref
        .read(appLockProvider.notifier)
        .unlockWith(credential);
    if (!mounted) return;

    if (result.success) {
      setState(() => _busy = false);
      return;
    }

    setState(() {
      _busy = false;
      _pin = '';
      _password.clear();
      _error = result.message;
    });
    _syncCountdown(ref.read(appLockProvider));
  }

  void _syncCountdown(AppLockState state) {
    final until = state.lockoutUntil;
    final now = ref.read(nowProvider)();

    if (until == null || !until.isAfter(now)) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
      _countdownTarget = null;
      return;
    }

    if (_countdownTarget == until && _countdownTimer != null) return;

    _countdownTarget = until;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (!until.isAfter(ref.read(nowProvider)())) {
        timer.cancel();
        _countdownTimer = null;
        _countdownTarget = null;
      }
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppLockState>(
      appLockProvider,
      (_, next) => _syncCountdown(next),
    );

    final state = ref.watch(appLockProvider);
    final now = ref.read(nowProvider)();
    final remaining = state.remainingLockout(now);
    final lockedOut = remaining > Duration.zero;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final message = lockedOut
        ? 'Try again in ${_formatRemaining(remaining)}'
        : _error;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.lock_outline, size: 48, color: scheme.primary),
                    const SizedBox(height: 16),
                    Text(
                      'Peluna',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      state.method == LockMethod.pin
                          ? 'Enter your PIN'
                          : 'Enter your password',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (state.method == LockMethod.pin)
                      _PinEntry(
                        state: state,
                        pin: _pin,
                        busy: _busy,
                        lockedOut: lockedOut,
                        biometricsAvailable: _biometricsAvailable,
                        biometricBusy: _biometricBusy,
                        onDigit: _appendDigit,
                        onBackspace: _backspace,
                        onBiometric: _authenticateBiometric,
                      )
                    else
                      _PasswordEntry(
                        controller: _password,
                        busy: _busy,
                        lockedOut: lockedOut,
                        biometricsAvailable: _biometricsAvailable,
                        biometricBusy: _biometricBusy,
                        onSubmit: () => _submit(_password.text),
                        onBiometric: _authenticateBiometric,
                      ),
                    if (message != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: lockedOut
                              ? scheme.onSurfaceVariant
                              : scheme.error,
                        ),
                      ),
                    ],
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

String _formatRemaining(Duration duration) {
  final seconds =
      duration.inSeconds +
      (duration.inMilliseconds.remainder(1000) > 0 ? 1 : 0);
  if (seconds < 60) return '${seconds}s';

  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

class _PinEntry extends StatelessWidget {
  const _PinEntry({
    required this.state,
    required this.pin,
    required this.busy,
    required this.lockedOut,
    required this.biometricsAvailable,
    required this.biometricBusy,
    required this.onDigit,
    required this.onBackspace,
    required this.onBiometric,
  });

  final AppLockState state;
  final String pin;
  final bool busy;
  final bool lockedOut;
  final bool biometricsAvailable;
  final bool biometricBusy;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget key(String digit) {
      return AspectRatio(
        aspectRatio: 1.5,
        child: TextButton(
          onPressed: busy || lockedOut ? null : () => onDigit(digit),
          style: TextButton.styleFrom(
            foregroundColor: scheme.onSurface,
            shape: const CircleBorder(),
          ),
          child: Text(
            digit,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < state.pinLength; index++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index < pin.length
                      ? scheme.primary
                      : Colors.transparent,
                  border: Border.all(
                    color: index < pin.length ? scheme.primary : scheme.outline,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(children: [for (final digit in row) Expanded(child: key(digit))]),
        Row(
          children: [
            Expanded(
              child: biometricsAvailable
                  ? AspectRatio(
                      aspectRatio: 1.5,
                      child: IconButton(
                        onPressed: biometricBusy ? null : onBiometric,
                        tooltip: 'Unlock with biometrics',
                        icon: biometricBusy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.fingerprint),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(child: key('0')),
            Expanded(
              child: AspectRatio(
                aspectRatio: 1.5,
                child: IconButton(
                  onPressed: pin.isEmpty || busy || lockedOut
                      ? null
                      : onBackspace,
                  tooltip: 'Delete',
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PasswordEntry extends StatelessWidget {
  const _PasswordEntry({
    required this.controller,
    required this.busy,
    required this.lockedOut,
    required this.biometricsAvailable,
    required this.biometricBusy,
    required this.onSubmit,
    required this.onBiometric,
  });

  final TextEditingController controller;
  final bool busy;
  final bool lockedOut;
  final bool biometricsAvailable;
  final bool biometricBusy;
  final VoidCallback onSubmit;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          enabled: !busy && !lockedOut,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          decoration: const InputDecoration(
            labelText: 'Password',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: busy || lockedOut ? null : onSubmit,
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Unlock'),
          ),
        ),
        if (biometricsAvailable) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: biometricBusy ? null : onBiometric,
            icon: const Icon(Icons.fingerprint),
            label: const Text('Unlock with biometrics'),
          ),
        ],
      ],
    );
  }
}
