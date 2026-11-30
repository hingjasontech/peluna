import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/providers/security_providers.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';
import 'package:peluna/views/widgets/credential_dialogs.dart';

/// Walks the user through choosing a method and setting a PIN/password.
Future<void> enableAppLock(BuildContext context, WidgetRef ref) async {
  final method = await showLockMethodDialog(context);
  if (method == null || !context.mounted) return;

  final credential = await showCredentialSetupDialog(context, method: method);
  if (credential == null || !context.mounted) return;

  await ref
      .read(appLockProvider.notifier)
      .enable(method: method, credential: credential);

  if (context.mounted) {
    AppSnackBar.show(context, 'App lock enabled.');
  }
}

/// Verifies the current credential before turning the lock off.
Future<void> disableAppLock(BuildContext context, WidgetRef ref) async {
  final lock = ref.read(appLockProvider);
  if (!lock.enabled) return;

  final verified = await showVerifyCredentialDialog(
    context,
    method: lock.method,
    verify: ref.read(appLockProvider.notifier).verify,
  );
  if (verified == null || !context.mounted) return;

  await ref.read(appLockProvider.notifier).disable();

  if (context.mounted) {
    AppSnackBar.show(context, 'App lock turned off.');
  }
}

/// Verifies the current credential, then lets the user pick a new one.
Future<void> changeAppLockCredential(
  BuildContext context,
  WidgetRef ref,
) async {
  final lock = ref.read(appLockProvider);
  if (!lock.enabled) return;

  final verified = await showVerifyCredentialDialog(
    context,
    method: lock.method,
    verify: ref.read(appLockProvider.notifier).verify,
  );
  if (verified == null || !context.mounted) return;

  final method = await showLockMethodDialog(
    context,
    title: 'Change Unlock Method',
  );
  if (method == null || !context.mounted) return;

  final credential = await showCredentialSetupDialog(context, method: method);
  if (credential == null || !context.mounted) return;

  await ref
      .read(appLockProvider.notifier)
      .changeCredential(method: method, credential: credential);

  if (context.mounted) {
    AppSnackBar.show(context, '${method.label} updated.');
  }
}
