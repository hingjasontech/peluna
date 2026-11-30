import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/models/security_settings.dart';
import 'package:peluna/providers/security_providers.dart';
import 'package:peluna/views/widgets/app_bar_widget.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';
import 'package:peluna/views/widgets/credential_dialogs.dart';
import 'package:peluna/views/widgets/security_actions.dart';
import 'package:peluna/views/widgets/settings_section.dart';

/// App lock settings: credential, biometrics, auto-lock, and turning it off.
class SecurityPage extends ConsumerWidget {
  const SecurityPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockProvider);
    final supported = ref.watch(supportsBiometricsProvider);
    final availability = ref.watch(biometricAvailabilityProvider);
    final canUseBiometrics = availability.asData?.value ?? false;

    return Scaffold(
      appBar: AppBarWidget(title: const Text('Security')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  if (!lock.enabled)
                    SettingsSection(
                      title: 'App Lock',
                      children: [
                        SettingsTile(
                          title: 'Set up app lock',
                          subtitle:
                              'Require a PIN, password, or biometrics to open '
                              'Peluna.',
                          icon: Icons.lock_outline,
                          onTap: () => enableAppLock(context, ref),
                        ),
                      ],
                    )
                  else ...[
                    SettingsSection(
                      title: 'App Lock',
                      children: [
                        SettingsTile(
                          title: 'App Lock',
                          subtitle: 'On · ${lock.method.label}',
                          icon: Icons.lock_outline,
                          trailing: Switch(
                            value: true,
                            onChanged: (_) => disableAppLock(context, ref),
                          ),
                          onTap: () => disableAppLock(context, ref),
                        ),
                        SettingsTile(
                          title: 'Change ${lock.method.label}',
                          icon: Icons.password_outlined,
                          onTap: () => changeAppLockCredential(context, ref),
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: 'Unlock',
                      children: [
                        SettingsTile(
                          title: 'Biometrics',
                          subtitle: !supported
                              ? 'Not available on this device'
                              : !canUseBiometrics
                              ? 'No fingerprint or face enrolled'
                              : lock.biometricEnabled
                              ? 'On'
                              : 'Off',
                          icon: Icons.fingerprint,
                          trailing: Switch(
                            value: lock.biometricEnabled,
                            onChanged: canUseBiometrics
                                ? (value) => _setBiometrics(context, ref, value)
                                : null,
                          ),
                          onTap: canUseBiometrics
                              ? () => _setBiometrics(
                                  context,
                                  ref,
                                  !lock.biometricEnabled,
                                )
                              : () => AppSnackBar.show(
                                  context,
                                  'Biometrics are not available on this '
                                  'device.',
                                ),
                        ),
                        SettingsTile(
                          title: 'Auto-lock',
                          subtitle: autoLockLabel(lock.autoLockSeconds),
                          icon: Icons.timer_outlined,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              _pickAutoLock(context, ref, lock.autoLockSeconds),
                        ),
                        SettingsTile(
                          title: 'Lock Now',
                          icon: Icons.lock_clock_outlined,
                          onTap: () =>
                              ref.read(appLockProvider.notifier).lock(),
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: 'Danger Zone',
                      children: [
                        SettingsTile(
                          title: 'Turn Off App Lock',
                          subtitle:
                              'You will need your '
                              '${lock.method.phrase} to confirm.',
                          icon: Icons.lock_open_outlined,
                          danger: true,
                          onTap: () => disableAppLock(context, ref),
                        ),
                      ],
                    ),
                  ],
                  const _SecurityNote(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _setBiometrics(
  BuildContext context,
  WidgetRef ref,
  bool value,
) async {
  if (!value) {
    await ref.read(appLockProvider.notifier).setBiometricEnabled(false);
    return;
  }

  final confirmed = await ref
      .read(biometricServiceProvider)
      .authenticate('Enable biometric unlock');
  if (!confirmed) {
    if (context.mounted) {
      AppSnackBar.show(context, 'Biometric check was cancelled.');
    }
    return;
  }

  await ref.read(appLockProvider.notifier).setBiometricEnabled(true);
  if (context.mounted) {
    AppSnackBar.show(context, 'Biometric unlock enabled.');
  }
}

Future<void> _pickAutoLock(
  BuildContext context,
  WidgetRef ref,
  int selected,
) async {
  final value = await showAutoLockDialog(context, selected: selected);
  if (value == null) return;

  await ref.read(appLockProvider.notifier).setAutoLockSeconds(value);
}

class _SecurityNote extends StatelessWidget {
  const _SecurityNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Peluna's lock covers the app, but diary files stay "
                'unencrypted on disk. If you forget your PIN or password, '
                'there is no way to recover it.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
