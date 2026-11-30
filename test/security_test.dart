import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/security_settings.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/security_providers.dart';
import 'package:peluna/security/credential_hasher.dart';
import 'package:peluna/views/pages/security_page.dart';
import 'package:peluna/views/widgets/lock_gate.dart';

import 'support/test_harness.dart';

class _FakeHasher implements CredentialHasher {
  @override
  Future<String> hash(String credential) async => 'fake:$credential';

  @override
  Future<bool> verify(String credential, String encoded) async =>
      encoded == 'fake:$credential';
}

Future<void> _seedLock(
  HiveTestHarness hive, {
  LockMethod method = LockMethod.pin,
  String credential = '1234',
}) async {
  final repository = SettingsRepository(hive.settingsBox);
  await repository.setLockEnabled(true);
  await repository.setLockMethod(method);
  await repository.setLockSecret('fake:$credential');
  await repository.setLockPinLength(
    method == LockMethod.pin ? credential.length : 0,
  );
}

ProviderContainer _container(HiveTestHarness hive, {DateTime Function()? now}) {
  return ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(
        SettingsRepository(hive.settingsBox),
      ),
      credentialHasherProvider.overrideWithValue(_FakeHasher()),
      if (now != null) nowProvider.overrideWithValue(now),
    ],
  );
}

void main() {
  late HiveTestHarness hive;

  setUpAll(() async {
    hive = await HiveTestHarness.create();
  });

  tearDownAll(() async {
    await hive.dispose();
  });

  setUp(() async {
    await hive.clear();
  });

  test('PBKDF2 hashes verify the credential and reject others', () async {
    const hasher = Pbkdf2CredentialHasher();
    final encoded = await hasher.hash('1234');

    expect(encoded, startsWith(r'pbkdf2-sha256$'));
    expect(await hasher.verify('1234', encoded), isTrue);
    expect(await hasher.verify('4321', encoded), isFalse);
    expect(await hasher.verify('1234', 'not-a-hash'), isFalse);
  });

  test('the lock comes back locked after a restart', () async {
    final container = _container(hive);
    addTearDown(container.dispose);

    await container
        .read(appLockProvider.notifier)
        .enable(method: LockMethod.pin, credential: '1234');

    var state = container.read(appLockProvider);
    expect(state.enabled, isTrue);
    expect(state.locked, isFalse);
    expect(state.pinLength, 4);
    expect(SettingsRepository(hive.settingsBox).lockSecret, 'fake:1234');

    final relaunched = _container(hive);
    addTearDown(relaunched.dispose);

    expect(relaunched.read(appLockProvider).locked, isTrue);
    expect(
      await relaunched.read(appLockProvider.notifier).verify('0000'),
      isFalse,
    );

    final result = await relaunched
        .read(appLockProvider.notifier)
        .unlockWith('1234');
    expect(result.success, isTrue);

    state = relaunched.read(appLockProvider);
    expect(state.locked, isFalse);
    expect(state.failedAttempts, 0);
  });

  test('an enabled flag without a secret does not lock the app', () async {
    await SettingsRepository(hive.settingsBox).setLockEnabled(true);

    final container = _container(hive);
    addTearDown(container.dispose);

    final state = container.read(appLockProvider);
    expect(state.enabled, isFalse);
    expect(state.locked, isFalse);
  });

  test('five failures start a lockout that expires', () async {
    var now = DateTime(2026, 1, 1, 12);
    final container = _container(hive, now: () => now);
    addTearDown(container.dispose);

    final notifier = container.read(appLockProvider.notifier);
    await notifier.enable(method: LockMethod.pin, credential: '1234');

    for (var attempt = 0; attempt < 5; attempt++) {
      final result = await notifier.unlockWith('0000');
      expect(result.success, isFalse);
    }

    var state = container.read(appLockProvider);
    expect(state.failedAttempts, 5);
    expect(state.lockoutUntil, isNotNull);

    final blocked = await notifier.unlockWith('1234');
    expect(blocked.success, isFalse);
    expect(blocked.lockoutUntil, isNotNull);

    now = now.add(const Duration(seconds: 31));

    final unlocked = await notifier.unlockWith('1234');
    expect(unlocked.success, isTrue);

    state = container.read(appLockProvider);
    expect(state.failedAttempts, 0);
    expect(state.lockoutUntil, isNull);
  });

  testWidgets('lock gate blocks the app until the PIN is entered', (
    tester,
  ) async {
    await _seedLock(hive);

    await tester.pumpWidget(
      hive.wrap(
        const MaterialApp(home: LockGate(child: Text('diary'))),
        overrides: [credentialHasherProvider.overrideWithValue(_FakeHasher())],
      ),
    );
    await tester.pump();

    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.text('diary').hitTestable(), findsNothing);

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('Enter your PIN'), findsNothing);
    expect(find.text('diary').hitTestable(), findsOneWidget);
  });

  testWidgets('a wrong PIN shows an error and keeps the app locked', (
    tester,
  ) async {
    await _seedLock(hive);

    await tester.pumpWidget(
      hive.wrap(
        const MaterialApp(home: LockGate(child: Text('diary'))),
        overrides: [credentialHasherProvider.overrideWithValue(_FakeHasher())],
      ),
    );
    await tester.pump();

    for (final digit in ['0', '0', '0', '0']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);
    expect(find.text('diary').hitTestable(), findsNothing);
  });

  testWidgets('lock gate relocks only after the auto-lock delay', (
    tester,
  ) async {
    await _seedLock(hive);
    await SettingsRepository(hive.settingsBox).setAutoLockSeconds(30);
    var now = DateTime(2026, 1, 1, 12);

    await tester.pumpWidget(
      hive.wrap(
        const MaterialApp(home: LockGate(child: Text('diary'))),
        overrides: [
          credentialHasherProvider.overrideWithValue(_FakeHasher()),
          nowProvider.overrideWithValue(() => now),
        ],
      ),
    );
    await tester.pump();

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('diary').hitTestable(), findsOneWidget);

    // A short trip to the background stays within the grace period.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 10));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('diary').hitTestable(), findsOneWidget);
    expect(find.text('Enter your PIN'), findsNothing);

    // A longer trip relocks.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 31));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.text('diary').hitTestable(), findsNothing);
  });

  testWidgets('security page updates auto-lock and disables the lock', (
    tester,
  ) async {
    await _seedLock(hive);

    await tester.pumpWidget(
      hive.wrap(
        const MaterialApp(home: SecurityPage()),
        overrides: [
          credentialHasherProvider.overrideWithValue(_FakeHasher()),
          biometricAvailabilityProvider.overrideWith((ref) => false),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Change PIN'), findsOneWidget);
    expect(find.text('After 30 seconds'), findsOneWidget);

    final autoLock = find.text('Auto-lock');
    await tester.ensureVisible(autoLock);
    await tester.pumpAndSettle();
    await tester.tap(autoLock);
    await tester.pumpAndSettle();
    await tester.tap(find.text('After 1 minute'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(SettingsRepository(hive.settingsBox).autoLockSeconds, 60);
    expect(find.text('After 1 minute'), findsOneWidget);

    final turnOff = find.text('Turn Off App Lock');
    await tester.ensureVisible(turnOff);
    await tester.pumpAndSettle();
    await tester.tap(turnOff);
    await tester.pumpAndSettle();

    expect(find.text('Confirm PIN'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect PIN.'), findsOneWidget);
    expect(SettingsRepository(hive.settingsBox).lockEnabled, isTrue);

    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(SettingsRepository(hive.settingsBox).lockEnabled, isFalse);
    expect(find.text('Set up app lock'), findsOneWidget);
  });
}
