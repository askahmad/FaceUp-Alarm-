// lib/utils/app_constants.dart
// FaceUp Alarm - App Constants

class AppConstants {
  // ============================================================
  // APP INFO
  // ============================================================
  static const String appName = 'FaceUp Alarm';
  static const String appNameUrdu = 'چہرہ الارم';
  static const String appVersion = '1.0.0';

  // ============================================================
  // SHARED PREFERENCES KEYS
  // ============================================================
  static const String alarmsKey = 'alarms';
  static const String wakeHistoryKey = 'wake_history';
  static const String languageKey = 'app_language';

  // ============================================================
  // FACE DETECTION THRESHOLDS
  // ============================================================
  static const double eyeOpenThreshold = 0.7;
  static const double eyeClosedThreshold = 0.35;
  static const double smileThreshold = 0.68;
  static const double minimumFaceSizeRatio = 0.15;

  // ============================================================
  // ALARM VERIFICATION SETTINGS
  // ============================================================
  static const int holdDurationSeconds = 3;
  static const int challengeTimeoutSeconds = 15;
  static const int blinkTimeWindowMs = 2500;
  static const int smileConfirmationFrames = 4;

  // ============================================================
  // ALARM SETTINGS
  // ============================================================
  static const int maxAlarms = 20;

  // ============================================================
  // METHOD CHANNELS
  // ============================================================
  static const String alarmMethodChannel = 'com.faceup/alarm_manager';
  static const String ringtoneMethodChannel = 'com.faceup/ringtone';

  // ============================================================
  // NOTIFICATION CHANNEL
  // ============================================================
  static const String notificationChannelId = 'faceup_alarm_high_priority_channel';
  static const String notificationChannelName = 'FaceUp Alarm';
  static const String notificationChannelDesc =
      'High-priority full-screen alarm alerts';

  // ============================================================
  // REPEAT DAYS (Android Calendar: 1=Sun, 2=Mon...7=Sat)
  // ============================================================
  static const List<int> orderedDays = [2, 3, 4, 5, 6, 7, 1];
  static const List<int> weekdayDays = [2, 3, 4, 5, 6];
  static const List<int> weekendDays = [7, 1];
  static const List<int> allDays = [1, 2, 3, 4, 5, 6, 7];

  static const Map<int, String> dayNames = {
    2: 'پیر\nMon',
    3: 'منگل\nTue',
    4: 'بدھ\nWed',
    5: 'جمعرات\nThu',
    6: 'جمعہ\nFri',
    7: 'ہفتہ\nSat',
    1: 'اتوار\nSun',
  };

  static const Map<int, String> dayNamesShort = {
    2: 'Mon',
    3: 'Tue',
    4: 'Wed',
    5: 'Thu',
    6: 'Fri',
    7: 'Sat',
    1: 'Sun',
  };

  static const String privacyMessage =
      'آپ کی تصویر کہیں محفوظ نہیں ہوتی\nYour face image is never stored.';
}
