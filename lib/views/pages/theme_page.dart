import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/config/themes/app_themes.dart';
import 'package:peluna/config/themes/theme_spec.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/views/widgets/app_bar_widget.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';
import 'package:peluna/views/widgets/settings_section.dart';
import 'package:peluna/views/widgets/theme_reset_dialog.dart';

/// Lists every theme and lets the user apply, customize, or reset it.
class ThemePage extends ConsumerWidget {
  const ThemePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeSettingsProvider);
    final anyCustomized = AppThemes.all.any(settings.isCustomized);

    return Scaffold(
      appBar: AppBarWidget(title: const Text('Theme')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  for (final spec in AppThemes.all)
                    _ThemeCard(
                      spec: spec,
                      options: settings.optionsFor(spec),
                      selected: settings.spec.id == spec.id,
                      customized: settings.isCustomized(spec),
                      onSelect: () => _select(context, ref, spec),
                      onCustomize: () =>
                          context.push('/settings/theme/${spec.id}'),
                      onReset: () => _reset(context, ref, spec),
                    ),
                  if (anyCustomized)
                    SettingsSection(
                      title: 'Reset',
                      children: [
                        SettingsTile(
                          title: 'Reset all theme customizations',
                          subtitle: 'Every theme goes back to its defaults.',
                          icon: Icons.restart_alt,
                          onTap: () => _resetAll(context, ref),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _select(BuildContext context, WidgetRef ref, ThemeSpec spec) {
  if (ref.read(themeSettingsProvider).spec.id == spec.id) return;

  ref.read(themeSettingsProvider.notifier).selectTheme(spec.id);
  AppSnackBar.show(context, 'Theme set to ${spec.label}');
}

Future<void> _reset(BuildContext context, WidgetRef ref, ThemeSpec spec) async {
  if (!ref.read(themeSettingsProvider).isCustomized(spec)) return;

  final confirmed = await confirmThemeReset(context, spec);
  if (!confirmed || !context.mounted) return;

  ref.read(themeSettingsProvider.notifier).resetTheme(spec.id);
  AppSnackBar.show(context, '${spec.label} reset to defaults.');
}

Future<void> _resetAll(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Reset all themes'),
      content: const Text(
        'Every theme goes back to its original colors and options.\n\n'
        'Your selected theme stays the same.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Reset'),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  ref.read(themeSettingsProvider.notifier).resetAll();
  AppSnackBar.show(context, 'All theme customizations reset.');
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.spec,
    required this.options,
    required this.selected,
    required this.customized,
    required this.onSelect,
    required this.onCustomize,
    required this.onReset,
  });

  final ThemeSpec spec;
  final Map<String, String> options;
  final bool selected;
  final bool customized;
  final VoidCallback onSelect;
  final VoidCallback onCustomize;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card.filled(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                spec.label,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (selected) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.check_circle,
                                size: 18,
                                color: scheme.primary,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          spec.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ThemeSwatch(
                        spec: spec,
                        options: options,
                        brightness: Brightness.light,
                      ),
                      const SizedBox(width: 8),
                      _ThemeSwatch(
                        spec: spec,
                        options: options,
                        brightness: Brightness.dark,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: onCustomize,
                    icon: const Icon(Icons.tune, size: 18),
                    label: const Text('Customize'),
                  ),
                  if (customized)
                    TextButton.icon(
                      onPressed: onReset,
                      icon: const Icon(Icons.restart_alt, size: 18),
                      label: const Text('Reset'),
                    ),
                  const Spacer(),
                  if (selected)
                    Text(
                      'Active',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two-tone mini preview of a theme, one for each brightness.
class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({
    required this.spec,
    required this.options,
    required this.brightness,
  });

  final ThemeSpec spec;
  final Map<String, String> options;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = spec.build(brightness, options).colorScheme;

    return Column(
      children: [
        Container(
          width: 52,
          height: 36,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 6,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const Spacer(),
              Container(
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 22,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          brightness == Brightness.light ? 'Light' : 'Dark',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
