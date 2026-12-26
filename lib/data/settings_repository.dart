import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import 'package:peluna/config/themes/app_themes.dart';
import 'package:peluna/models/date_format_option.dart';
import 'package:peluna/models/security_settings.dart';
import 'package:peluna/models/theme_settings.dart';
import 'package:peluna/models/week_start.dart';

/// Persisted, lightweight user preferences.
class SettingsRepository {
  SettingsRepository(this._box);

  final Box _box;

  static const String _showCalendarScoreKey = 'show_calendar_score';
  static const String _legacyShowCalendarMoodKey = 'show_calendar_mood';
  static const String _weekStartKey = 'week_start';
  static const String _dateFormatKey = 'date_format';
  static const String _themeModeKey = 'theme_mode';
  static const String _themeIdKey = 'theme_id';
  static const String _themeOverridesKey = 'theme_overrides';

  static const String _lockEnabledKey = 'lock_enabled';
  static const String _lockMethodKey = 'lock_method';
  static const String _lockSecretKey = 'lock_secret';
  static const String _lockPinLengthKey = 'lock_pin_length';
  static const String _biometricEnabledKey = 'biometric_enabled';
  static const String _autoLockSecondsKey = 'auto_lock_seconds';
  static const String _failedAttemptsKey = 'failed_attempts';
  static const String _lockoutUntilKey = 'lockout_until';

  /// Defaults to true and falls back to the legacy `show_calendar_mood` key
  /// so existing installs keep their calendar preference after the rename.
  bool get showCalendarScore {
    final value =
        _box.get(_showCalendarScoreKey) ?? _box.get(_legacyShowCalendarMoodKey);
    return value as bool? ?? true;
  }

  Future<void> setShowCalendarScore(bool value) =>
      _box.put(_showCalendarScoreKey, value);

  /// The day the calendar week starts on, defaulting to [WeekStart.fallback].
  WeekStart get weekStart =>
      WeekStart.fromName(_box.get(_weekStartKey) as String?);

  Future<void> setWeekStart(WeekStart value) =>
      _box.put(_weekStartKey, value.name);

  /// How dates are displayed across the UI, defaulting to `YYYY-MM-DD`.
  DateFormatOption get dateFormat =>
      DateFormatOption.fromName(_box.get(_dateFormatKey) as String?);

  Future<void> setDateFormat(DateFormatOption value) =>
      _box.put(_dateFormatKey, value.name);

  /// Whether the app follows the system brightness or forces one.
  ThemeMode get themeMode =>
      ThemeModeLabel.fromStorage(_box.get(_themeModeKey) as String?);

  Future<void> setThemeMode(ThemeMode value) =>
      _box.put(_themeModeKey, value.name);

  /// The selected theme and every theme's saved customizations.
  ThemeSettings get themeSettings => ThemeSettings(
    themeId: _box.get(_themeIdKey) as String? ?? AppThemes.defaultId,
    overrides: _decodeThemeOverrides(_box.get(_themeOverridesKey)),
  );

  Future<void> saveThemeSettings(ThemeSettings settings) async {
    await _box.put(_themeIdKey, settings.themeId);
    await _box.put(_themeOverridesKey, jsonEncode(settings.overrides));
  }

  static Map<String, Map<String, String>> _decodeThemeOverrides(dynamic raw) {
    if (raw is! String || raw.isEmpty) {
      return const <String, Map<String, String>>{};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const <String, Map<String, String>>{};

      return <String, Map<String, String>>{
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is Map)
            entry.key as String: <String, String>{
              for (final value in (entry.value as Map).entries)
                if (value.key is String && value.value is String)
                  value.key as String: value.value as String,
            },
      };
    } on FormatException {
      // A hand-edited or older settings blob must never block startup.
      return const <String, Map<String, String>>{};
    }
  }

  bool get lockEnabled => _box.get(_lockEnabledKey) as bool? ?? false;

  Future<void> setLockEnabled(bool value) => _box.put(_lockEnabledKey, value);

  LockMethod get lockMethod =>
      LockMethod.fromStorage(_box.get(_lockMethodKey) as String?);

  Future<void> setLockMethod(LockMethod value) =>
      _box.put(_lockMethodKey, value.name);

  /// The PBKDF2 hash of the PIN or password, or null when lock is off.
  String? get lockSecret => _box.get(_lockSecretKey) as String?;

  Future<void> setLockSecret(String value) => _box.put(_lockSecretKey, value);

  /// Number of digits in the PIN, used to auto-submit the lock screen.
  int get lockPinLength => _box.get(_lockPinLengthKey) as int? ?? 4;

  Future<void> setLockPinLength(int value) =>
      _box.put(_lockPinLengthKey, value);

  bool get biometricEnabled => _box.get(_biometricEnabledKey) as bool? ?? false;

  Future<void> setBiometricEnabled(bool value) =>
      _box.put(_biometricEnabledKey, value);

  int get autoLockSeconds => _box.get(_autoLockSecondsKey) as int? ?? 30;

  Future<void> setAutoLockSeconds(int value) =>
      _box.put(_autoLockSecondsKey, value);

  int get failedAttempts => _box.get(_failedAttemptsKey) as int? ?? 0;

  Future<void> setFailedAttempts(int value) =>
      _box.put(_failedAttemptsKey, value);

  DateTime? get lockoutUntil {
    final value = _box.get(_lockoutUntilKey);
    if (value is! int) return null;
    return DateTime.fromMillisecondsSinceEpoch(value);
  }

  Future<void> setLockoutUntil(DateTime? value) {
    if (value == null) return _box.delete(_lockoutUntilKey);
    return _box.put(_lockoutUntilKey, value.millisecondsSinceEpoch);
  }

  /// Removes every app-lock preference, leaving the theme settings alone.
  Future<void> clearLockSettings() async {
    await Future.wait([
      _box.delete(_lockEnabledKey),
      _box.delete(_lockMethodKey),
      _box.delete(_lockSecretKey),
      _box.delete(_lockPinLengthKey),
      _box.delete(_biometricEnabledKey),
      _box.delete(_autoLockSecondsKey),
      _box.delete(_failedAttemptsKey),
      _box.delete(_lockoutUntilKey),
    ]);
  }
}
