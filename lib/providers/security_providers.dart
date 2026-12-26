import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/security_settings.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/security/biometric_service.dart';
import 'package:peluna/security/credential_hasher.dart';

/// Biometrics only exist on phones; web and desktop builds hide the option.
final supportsBiometricsProvider = Provider<bool>((ref) {
  return !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
});

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => LocalAuthBiometricService(),
);

/// Whether this device can actually authenticate right now (enrolled
/// fingerprint/face, plugin present). Resolves to false when unavailable.
final biometricAvailabilityProvider = FutureProvider<bool>((ref) async {
  if (!ref.watch(supportsBiometricsProvider)) return false;
  return ref.watch(biometricServiceProvider).isAvailable();
});

final credentialHasherProvider = Provider<CredentialHasher>(
  (ref) => const Pbkdf2CredentialHasher(),
);

/// Everything the lock screen and security page need to render.
class AppLockState {
  const AppLockState({
    required this.enabled,
    required this.locked,
    required this.method,
    required this.biometricEnabled,
    required this.autoLockSeconds,
    required this.pinLength,
    required this.failedAttempts,
    this.lockoutUntil,
  });

  final bool enabled;
  final bool locked;
  final LockMethod method;
  final bool biometricEnabled;
  final int autoLockSeconds;
  final int pinLength;
  final int failedAttempts;
  final DateTime? lockoutUntil;

  Duration remainingLockout(DateTime now) {
    final until = lockoutUntil;
    if (until == null) return Duration.zero;
    final remaining = until.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  bool operator ==(Object other) {
    return other is AppLockState &&
        other.enabled == enabled &&
        other.locked == locked &&
        other.method == method &&
        other.biometricEnabled == biometricEnabled &&
        other.autoLockSeconds == autoLockSeconds &&
        other.pinLength == pinLength &&
        other.failedAttempts == failedAttempts &&
        other.lockoutUntil == lockoutUntil;
  }

  @override
  int get hashCode => Object.hash(
    enabled,
    locked,
    method,
    biometricEnabled,
    autoLockSeconds,
    pinLength,
    failedAttempts,
    lockoutUntil,
  );
}

class UnlockResult {
  const UnlockResult.success()
    : success = true,
      message = null,
      lockoutUntil = null;

  const UnlockResult.failure(this.message, {this.lockoutUntil})
    : success = false;

  final bool success;
  final String? message;
  final DateTime? lockoutUntil;
}

/// The single source of truth for the app lock.
///
/// Secrets live in [SettingsRepository]; this notifier only reads them and
/// keeps the in-memory locked flag in sync.
class AppLockNotifier extends Notifier<AppLockState> {
  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  @override
  AppLockState build() {
    final repository = _repository;
    return _read(repository, locked: _isConfigured(repository));
  }

  /// A half-written settings box (enabled flag without a secret) must not lock
  /// the user out permanently, so the secret is part of the configured check.
  bool _isConfigured(SettingsRepository repository) =>
      repository.lockEnabled && repository.lockSecret != null;

  AppLockState _read(SettingsRepository repository, {required bool locked}) {
    final enabled = _isConfigured(repository);
    final pinLength = repository.lockMethod == LockMethod.pin
        ? math.min(math.max(repository.lockPinLength, 4), 8)
        : 4;

    return AppLockState(
      enabled: enabled,
      locked: locked && enabled,
      method: repository.lockMethod,
      biometricEnabled: repository.biometricEnabled,
      autoLockSeconds: repository.autoLockSeconds,
      pinLength: pinLength,
      failedAttempts: repository.failedAttempts,
      lockoutUntil: repository.lockoutUntil,
    );
  }

  /// Covers the app. Used on cold start (via [build]) and after backgrounding.
  void lock() {
    if (!state.enabled || state.locked) return;
    state = _read(_repository, locked: true);
  }

  Future<UnlockResult> unlockWith(String credential) async {
    final repository = _repository;
    final now = ref.read(nowProvider)();
    final lockout = state.lockoutUntil;

    if (lockout != null && lockout.isAfter(now)) {
      return UnlockResult.failure(
        'Too many attempts. Try again in a moment.',
        lockoutUntil: lockout,
      );
    }

    final secret = repository.lockSecret;
    final valid =
        secret != null &&
        await ref.read(credentialHasherProvider).verify(credential, secret);

    if (valid) {
      await repository.setFailedAttempts(0);
      await repository.setLockoutUntil(null);
      state = _read(repository, locked: false);
      return const UnlockResult.success();
    }

    final attempts = state.failedAttempts + 1;
    DateTime? until;
    if (attempts >= 5) {
      final seconds = math.min(30 * math.pow(2, attempts - 5).toInt(), 300);
      until = now.add(Duration(seconds: seconds));
      await repository.setLockoutUntil(until);
    }
    await repository.setFailedAttempts(attempts);
    state = _read(repository, locked: state.locked);

    return UnlockResult.failure(
      until == null
          ? 'Incorrect ${state.method.label}. Try again.'
          : 'Too many attempts. Wait a moment before trying again.',
      lockoutUntil: until,
    );
  }

  /// Biometrics already proved the user's identity, so no secret check here.
  Future<void> unlockWithBiometrics() async {
    final repository = _repository;
    await repository.setFailedAttempts(0);
    await repository.setLockoutUntil(null);
    state = _read(repository, locked: false);
  }

  /// Checks a credential without changing the lock state. Used before
  /// changing or disabling the lock.
  Future<bool> verify(String credential) async {
    final secret = _repository.lockSecret;
    if (secret == null) return false;
    return ref.read(credentialHasherProvider).verify(credential, secret);
  }

  Future<void> enable({
    required LockMethod method,
    required String credential,
  }) async {
    final repository = _repository;
    final secret = await ref.read(credentialHasherProvider).hash(credential);

    await repository.setLockEnabled(true);
    await repository.setLockMethod(method);
    await repository.setLockSecret(secret);
    await repository.setLockPinLength(
      method == LockMethod.pin ? credential.length : 0,
    );
    await repository.setBiometricEnabled(false);
    await repository.setFailedAttempts(0);
    await repository.setLockoutUntil(null);

    state = _read(repository, locked: false);
  }

  Future<void> changeCredential({
    required LockMethod method,
    required String credential,
  }) async {
    final repository = _repository;
    final secret = await ref.read(credentialHasherProvider).hash(credential);

    await repository.setLockMethod(method);
    await repository.setLockSecret(secret);
    await repository.setLockPinLength(
      method == LockMethod.pin ? credential.length : 0,
    );
    await repository.setFailedAttempts(0);
    await repository.setLockoutUntil(null);

    state = _read(repository, locked: state.locked);
  }

  Future<void> disable() async {
    final repository = _repository;
    await repository.clearLockSettings();
    state = _read(repository, locked: false);
  }

  Future<void> setBiometricEnabled(bool value) async {
    final repository = _repository;
    await repository.setBiometricEnabled(value);
    state = _read(repository, locked: state.locked);
  }

  Future<void> setAutoLockSeconds(int seconds) async {
    final repository = _repository;
    await repository.setAutoLockSeconds(seconds);
    state = _read(repository, locked: state.locked);
  }
}

final appLockProvider = NotifierProvider<AppLockNotifier, AppLockState>(
  AppLockNotifier.new,
);
