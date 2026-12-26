import 'package:peluna/utils/utils.dart';

/// User-selectable display formats for diary dates.
///
/// Internal Hive keys and JSON backups always stay ISO `yyyy-MM-dd`; this
/// preference only changes how dates are formatted in the UI.
enum DateFormatOption {
  iso('YYYY-MM-DD', '2026-11-17'),
  dmySlash('DD/MM/YYYY', '17/11/2026'),
  mdySlash('MM/DD/YYYY', '11/17/2026'),
  dmyShort('DD MMM YYYY', '17 Nov 2026'),
  mdyShort('MMM D, YYYY', 'Nov 17, 2026');

  const DateFormatOption(this.label, this.example);

  /// Pattern label shown in Settings.
  final String label;

  /// Sample formatted date shown in the picker dialog.
  final String example;

  /// Default date format used when no preference has been saved yet.
  static const DateFormatOption fallback = DateFormatOption.iso;

  /// Resolves a persisted [name], falling back to [fallback] for unknown input.
  static DateFormatOption fromName(String? name) => values.firstWhere(
    (option) => option.name == name,
    orElse: () => fallback,
  );

  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Formats [date] using this display format.
  String format(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final mon = _monthsShort[date.month - 1];

    return switch (this) {
      DateFormatOption.iso => '$year-$month-$day',
      DateFormatOption.dmySlash => '$day/$month/$year',
      DateFormatOption.mdySlash => '$month/$day/$year',
      DateFormatOption.dmyShort => '${date.day} $mon $year',
      DateFormatOption.mdyShort => '$mon ${date.day}, $year',
    };
  }

  /// Formats an inclusive date range cleanly.
  String formatRange(DateTime? start, DateTime? end) {
    if (start != null && end != null) {
      if (dateOnly(start) == dateOnly(end)) return format(start);
      return '${format(start)} – ${format(end)}';
    }
    if (start != null) return 'From ${format(start)}';
    if (end != null) return 'Until ${format(end)}';
    return 'Date range';
  }
}
