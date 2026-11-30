import 'package:flutter/material.dart';

import 'package:peluna/config/themes/theme_spec.dart';
import 'package:peluna/views/widgets/score_circle_widget.dart';

/// A small sample of the app rendered with a [ThemeSpec], used on the theme
/// picker and customization screens.
class ThemePreviewCard extends StatelessWidget {
  const ThemePreviewCard({
    super.key,
    required this.spec,
    required this.options,
    required this.brightness,
  });

  final ThemeSpec spec;
  final Map<String, String> options;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final theme = spec.build(brightness, options);

    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;

          return IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: scheme.surface,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Sunday, Nov 29',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var index = 0; index < 5; index++) ...[
                            if (index > 0) const SizedBox(width: 6),
                            ScoreCircleWidget(index: index, size: 22),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Card.filled(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'A quiet Sunday',
                                style: textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Wrote a little, walked a lot.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () {},
                            child: const Text('Save'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {},
                            child: const Text('Cancel'),
                          ),
                          const Spacer(),
                          Switch(value: true, onChanged: (_) {}),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
