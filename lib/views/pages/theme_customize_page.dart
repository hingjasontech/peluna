import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/config/themes/app_themes.dart';
import 'package:peluna/config/themes/theme_spec.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/views/widgets/app_bar_widget.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';
import 'package:peluna/views/widgets/settings_section.dart';
import 'package:peluna/views/widgets/theme_preview_card.dart';
import 'package:peluna/views/widgets/theme_reset_dialog.dart';

/// Lets the user tune one theme, with a live preview and a reset action.
class ThemeCustomizePage extends ConsumerStatefulWidget {
  const ThemeCustomizePage({super.key, required this.themeId});

  final String themeId;

  @override
  ConsumerState<ThemeCustomizePage> createState() => _ThemeCustomizePageState();
}

class _ThemeCustomizePageState extends ConsumerState<ThemeCustomizePage> {
  Brightness? _previewBrightness;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(themeSettingsProvider);
    final spec = AppThemes.byId(widget.themeId);
    final options = settings.optionsFor(spec);
    final brightness = _previewBrightness ?? Theme.of(context).brightness;
    final active = settings.spec.id == spec.id;
    final customized = settings.isCustomized(spec);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBarWidget(title: Text('Customize ${spec.label}')),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Preview',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      SegmentedButton<Brightness>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: Brightness.light,
                            icon: Icon(Icons.light_mode_outlined, size: 18),
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: Brightness.dark,
                            icon: Icon(Icons.dark_mode_outlined, size: 18),
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {brightness},
                        onSelectionChanged: (selection) {
                          setState(() => _previewBrightness = selection.first);
                        },
                      ),
                    ],
                  ),
                  ThemePreviewCard(
                    spec: spec,
                    options: options,
                    brightness: brightness,
                  ),
                  if (!active)
                    FilledButton.icon(
                      onPressed: () {
                        ref
                            .read(themeSettingsProvider.notifier)
                            .selectTheme(spec.id);
                        AppSnackBar.show(context, 'Theme set to ${spec.label}');
                      },
                      icon: const Icon(Icons.check),
                      label: Text('Use ${spec.label}'),
                    ),
                  for (final option in spec.options)
                    _OptionSection(
                      spec: spec,
                      option: option,
                      options: options,
                      brightness: brightness,
                      onChanged: (value) {
                        ref
                            .read(themeSettingsProvider.notifier)
                            .setOption(spec.id, option.id, value);
                      },
                    ),
                  SettingsSection(
                    title: 'Reset',
                    children: [
                      SettingsTile(
                        title: 'Reset ${spec.label} to defaults',
                        subtitle: customized
                            ? 'Restores the original colors and options.'
                            : 'This theme already uses its defaults.',
                        icon: Icons.restart_alt,
                        onTap: customized
                            ? () => _reset(context, spec, customized)
                            : null,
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

  Future<void> _reset(
    BuildContext context,
    ThemeSpec spec,
    bool customized,
  ) async {
    if (!customized) return;

    final confirmed = await confirmThemeReset(context, spec);
    if (!confirmed || !context.mounted) return;

    ref.read(themeSettingsProvider.notifier).resetTheme(spec.id);
    AppSnackBar.show(context, '${spec.label} reset to defaults.');
  }
}

class _OptionSection extends StatelessWidget {
  const _OptionSection({
    required this.spec,
    required this.option,
    required this.options,
    required this.brightness,
    required this.onChanged,
  });

  final ThemeSpec spec;
  final ThemeOption option;
  final Map<String, String> options;
  final Brightness brightness;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = options[option.id] ?? option.defaultValue;

    return SettingsSection(
      title: option.label,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                option.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (option.kind == ThemeOptionKind.color)
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final choice in option.colors)
                      _ColorSwatch(
                        label: choice.label,
                        color:
                            spec.previewColor(
                              option,
                              choice.value,
                              brightness,
                              options,
                            ) ??
                            choice.color,
                        selected: selected == choice.value,
                        onTap: () => onChanged(choice.value),
                      ),
                  ],
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final choice in option.choices)
                      ChoiceChip(
                        label: Text(choice.label),
                        selected: selected == choice.value,
                        onSelected: (_) => onChanged(choice.value),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 60,
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.onSurface : scheme.outlineVariant,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check, size: 18, color: readableOn(color))
                    : null,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
