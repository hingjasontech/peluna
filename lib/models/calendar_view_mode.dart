/// Display granularity of the home calendar.
enum CalendarViewMode {
  week('Week'),
  month('Month'),
  year('Year');

  const CalendarViewMode(this.label);

  /// Human-readable label shown in the view switcher.
  final String label;
}
