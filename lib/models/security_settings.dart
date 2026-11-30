/// How the user unlocks Peluna when app lock is enabled.
enum LockMethod {
  pin,
  password;

  static LockMethod fromStorage(String? value) =>
      value == 'password' ? LockMethod.password : LockMethod.pin;

  String get label => switch (this) {
    LockMethod.pin => 'PIN',
    LockMethod.password => 'Password',
  };

  /// The label as it reads inside a sentence ("your PIN", "your password").
  String get phrase => switch (this) {
    LockMethod.pin => 'PIN',
    LockMethod.password => 'password',
  };
}

/// The auto-lock delays offered on the security page, in seconds.
///
/// Zero means "lock as soon as Peluna goes to the background".
const List<int> autoLockDelays = [0, 30, 60, 300];

/// Describes an [autoLockDelays] value for the settings row and dialog.
String autoLockLabel(int seconds) => switch (seconds) {
  0 => 'Immediately',
  30 => 'After 30 seconds',
  60 => 'After 1 minute',
  300 => 'After 5 minutes',
  _ => 'After $seconds seconds',
};
