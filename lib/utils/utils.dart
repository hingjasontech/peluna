const List<String> _weekdayShortNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// Normalises a [DateTime] to a local, time-free calendar date.
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Adds calendar days without relying on 24-hour durations, which break
/// across daylight-saving transitions.
DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

/// Number of calendar days in [start]..[end], both inclusive.
int daysInclusive(DateTime start, DateTime end) {
  if (end.isBefore(start)) return 0;
  final from = DateTime.utc(start.year, start.month, start.day);
  final to = DateTime.utc(end.year, end.month, end.day);
  return to.difference(from).inDays + 1;
}

/// Formats [date] as a `yyyy-MM-dd` key string.
String dateToString(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Short weekday name for a [DateTime.weekday] (`1` = `Mon` .. `7` = `Sun`).
String weekdayShortForWeekday(int weekday) => _weekdayShortNames[weekday - 1];

/// Short weekday name for [date], for example `Mon`.
String weekdayShortName(DateTime date) => weekdayShortForWeekday(date.weekday);
