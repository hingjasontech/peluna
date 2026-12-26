import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:peluna/models/week_start.dart';

/// Shows Material's date range picker configured to start each calendar row on
/// the user's chosen [weekStart] (Saturday, Sunday, or Monday).
Future<DateTimeRange?> showPelunaDateRangePicker({
  required BuildContext context,
  required WeekStart weekStart,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  DateTime? currentDate,
  String? helpText,
  String? saveText,
}) {
  return showDateRangePicker(
    context: context,
    firstDate: firstDate,
    lastDate: lastDate,
    initialDateRange: initialDateRange,
    currentDate: currentDate,
    helpText: helpText,
    saveText: saveText,
    builder: (context, child) {
      if (child == null) return const SizedBox.shrink();
      return Localizations.override(
        context: context,
        delegates: [_WeekStartMaterialLocalizationsDelegate(weekStart)],
        child: child,
      );
    },
  );
}

class _WeekStartMaterialLocalizations extends DefaultMaterialLocalizations {
  const _WeekStartMaterialLocalizations(this._firstDayOfWeekIndex);

  final int _firstDayOfWeekIndex;

  @override
  int get firstDayOfWeekIndex => _firstDayOfWeekIndex;
}

class _WeekStartMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _WeekStartMaterialLocalizationsDelegate(this.weekStart);

  final WeekStart weekStart;

  int get _firstDayOfWeekIndex => switch (weekStart) {
    WeekStart.sunday => 0,
    WeekStart.monday => 1,
    WeekStart.saturday => 6,
  };

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        _WeekStartMaterialLocalizations(_firstDayOfWeekIndex),
      );

  @override
  bool shouldReload(_WeekStartMaterialLocalizationsDelegate old) =>
      old.weekStart != weekStart;
}
