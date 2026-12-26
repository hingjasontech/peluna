import 'package:flutter/material.dart';

import 'package:peluna/models/date_format_option.dart';

/// Dialog that lets the user choose how diary dates are formatted.
///
/// Pops the chosen [DateFormatOption], or `null` when cancelled.
class DateFormatMenuWidget extends StatefulWidget {
  const DateFormatMenuWidget({super.key, required this.selected});

  final DateFormatOption selected;

  @override
  State<DateFormatMenuWidget> createState() => _DateFormatMenuWidgetState();
}

class _DateFormatMenuWidgetState extends State<DateFormatMenuWidget> {
  late DateFormatOption _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AlertDialog(
      title: const Text('Date Format'),
      content: SizedBox(
        width: double.maxFinite,
        child: RadioGroup<DateFormatOption>(
          groupValue: _selected,
          onChanged: (value) {
            if (value != null) setState(() => _selected = value);
          },
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final option in DateFormatOption.values)
                  RadioListTile<DateFormatOption>(
                    minVerticalPadding: 10,
                    value: option,
                    title: Text(option.label),
                    subtitle: Text(
                      option.example,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
