// lib/l10n/app_strings.dart
// FaceUp Alarm - Complete Bilingual Strings (English & Urdu)

import 'package:flutter/widgets.dart';
import '../services/language_service.dart';

class AppStrings {
  final AppLanguage language;

  const AppStrings(this.language);

  static AppStrings of(BuildContext context) {
    final service = LanguageService();
    if (service.hasExplicitSelection) {
      return AppStrings(service.currentLanguage);
    }
    final code = Localizations.maybeLocaleOf(context)?.languageCode;
    if (code == 'ur') return const AppStrings(AppLanguage.urdu);
    if (code == 'en') return const AppStrings(AppLanguage.english);
    return AppStrings(service.currentLanguage);
  }

  static AppStrings forLanguage(AppLanguage language) => AppStrings(language);

  bool get isUrdu => language.isUrdu;

  // ============================================================
  // APP BRANDING
  // ============================================================
  String get appTitle => isUrdu ? 'چہرہ الارم' : 'FaceUp Alarm';
  String get appSubtitle =>
      isUrdu ? 'چہرے کی تصدیق والا اسمارٹ الارم' : 'Smart Face-Verified Alarm';
  String get languageTooltip =>
      isUrdu ? 'زبان تبدیل کریں' : 'Switch Language';

  // ============================================================
  // HOME SCREEN
  // ============================================================
  String get historyTooltip => isUrdu ? 'جاگنے کا ریکارڈ' : 'Wake-Up History';
  String get systemToolsTooltip =>
      isUrdu ? 'پرمیشنز اور ٹیسٹ' : 'Permissions & Test';
  String get noActiveAlarms =>
      isUrdu ? 'کوئی فعال الارم نہیں' : 'No active alarms';
  String nextAlarmBanner(String description) =>
      isUrdu ? 'اگلا الارم: $description' : 'Next: $description';
  String get savedAlarmsHeading =>
      isUrdu ? 'آپ کے الارم' : 'Saved Alarms';
  String alarmCountBadge(int count) {
    if (isUrdu) return '$count الارم';
    return count == 1 ? '1 alarm' : '$count alarms';
  }

  String get emptyAlarmsTitle =>
      isUrdu ? 'ابھی کوئی الارم نہیں لگا' : 'No alarms set yet';
  String get emptyAlarmsSubtitle => isUrdu
      ? 'چہرے کی تصدیق والا الارم لگانے کے لیے نیچے بٹن دبائیں۔'
      : 'Tap Set Alarm below to create your first smart wake-up alarm.';
  String get setAlarmButton => isUrdu ? 'الارم لگائیں' : 'Set Alarm';

  // ============================================================
  // ALARM CARD & DELETE DIALOG
  // ============================================================
  String get faceModeBadge => isUrdu ? 'چہرہ موڈ' : 'Face Mode';
  String get standardModeBadge => isUrdu ? 'عام الارم' : 'Standard';
  String get deleteTooltip => isUrdu ? 'حذف کریں' : 'Delete';
  String get deleteAlarmTitle =>
      isUrdu ? 'الارم حذف کریں؟' : 'Delete Alarm?';
  String deleteAlarmConfirm(String formattedTime) => isUrdu
      ? 'کیا آپ واقعی $formattedTime کا الارم ختم کرنا چاہتے ہیں؟'
      : 'Are you sure you want to delete the $formattedTime alarm?';
  String get cancel => isUrdu ? 'منسوخ کریں' : 'Cancel';
  String get delete => isUrdu ? 'حذف کریں' : 'Delete';

  // ============================================================
  // PRIVACY
  // ============================================================
  String get privacyShort => isUrdu
      ? 'آپ کی تصویر کہیں محفوظ نہیں ہوتی۔'
      : 'Your face image is never stored.';
  String get privacyDialogTitle =>
      isUrdu ? 'پرائیویسی کی ضمانت' : 'Privacy Guarantee';
  String get privacyDialogHeadline => isUrdu
      ? 'آپ کا ڈیٹا 100% محفوظ اور نجی ہے'
      : '100% On-Device & Private';
  String get privacyDialogBody => isUrdu
      ? '1. کیمرے کی کوئی تصویر یا ویڈیو کبھی محفوظ یا اپ لوڈ نہیں ہوتی۔\n'
          '2. چہرے کی تصدیق فون کے اندر ہی Google ML Kit کے ذریعے مکمل آف لائن ہوتی ہے۔\n'
          '3. کوئی اکاؤنٹ، کوئی سرور اور کوئی ٹریکنگ موجود نہیں ہے۔\n'
          '4. صرف آپ کے الارم کے اوقات اور جاگنے کا ریکارڈ فون میں محفوظ رہتا ہے۔'
      : '• No camera frames, photos, or videos are ever stored or uploaded.\n'
          '• Face verification runs 100% offline on your device via Google ML Kit.\n'
          '• No account, no external server, and zero analytics tracking.\n'
          '• Only your alarm schedules and wake-up history stay locally on your phone.';
  String get gotIt => isUrdu ? 'سمجھ گیا' : 'Got it';

  // ============================================================
  // WAKE-UP HISTORY SHEET
  // ============================================================
  String get wakeHistoryTitle =>
      isUrdu ? 'جاگنے کا ریکارڈ' : 'Wake-Up History';
  String get wakeHistorySubtitle => isUrdu
      ? 'چہرے کی تصدیق کے ساتھ جاگنے کے اوقات'
      : 'Completed wake-up verifications';
  String recordsCountBadge(int count) {
    if (isUrdu) return '$count ریکارڈز';
    return count == 1 ? '1 record' : '$count records';
  }

  String get clearHistory => isUrdu ? 'ریکارڈ صاف کریں' : 'Clear';
  String get emptyHistoryTitle => isUrdu
      ? 'ابھی تک جاگنے کا کوئی ریکارڈ نہیں'
      : 'No wake-up history yet';
  String get emptyHistorySubtitle => isUrdu
      ? 'الارم بند کرنے کے بعد آپ کا ریکارڈ یہاں نظر آئے گا۔'
      : 'Your verified wake-up records will appear here.';
  String get onTimeLabel => isUrdu ? 'بر وقت' : 'On time';
  String lateMinutesLabel(int mins) =>
      isUrdu ? '$mins منٹ تاخیر' : '$mins min late';

  // ============================================================
  // PERMISSIONS & DIAGNOSTICS / TEST TOOLS SHEET
  // ============================================================
  String get permissionsBannerTitle => isUrdu
      ? 'قابلِ اعتماد الارم کے لیے اجازتیں مکمل کریں'
      : 'Permissions needed for reliable alarms';
  String get permissionsBannerAction => isUrdu ? 'جائزہ لیں' : 'Review';
  String get toolsSheetTitle =>
      isUrdu ? 'سسٹم اسٹیٹس اور ٹیسٹ' : 'Alarm Readiness & Tools';
  String get toolsSheetSubtitle => isUrdu
      ? 'یقینی بنائیں کہ تمام اجازتیں فعال ہیں یا فوری ٹیسٹ چلائیں'
      : 'Ensure all system permissions are active or run a quick test';
  String get permCameraTitle => isUrdu ? 'کیمرہ پرمیشن' : 'Camera Permission';
  String get permCameraDesc => isUrdu
      ? 'جاگنے پر فرنٹ کیمرے سے چہرے کی تصدیق کے لیے'
      : 'Required for front-camera wake-up verification';
  String get permNotificationTitle =>
      isUrdu ? 'نوٹیفکیشن پرمیشن' : 'Notifications Permission';
  String get permNotificationDesc => isUrdu
      ? 'الارم بجنے پر اسکرین الرٹ دکھانے کے لیے'
      : 'Required to display active alarm alerts';
  String get permExactAlarmTitle =>
      isUrdu ? 'ایگزیکٹ الارم پرمیشن' : 'Exact Alarm Permission';
  String get permExactAlarmDesc => isUrdu
      ? 'بالکل مقررہ وقت پر الارم بجانے کے لیے'
      : 'Required by Android to fire alarms on time';
  String get permFullScreenTitle =>
      isUrdu ? 'لاک اسکرین فل اسکرین الرٹ' : 'Full-Screen Lock Alert';
  String get permFullScreenDesc => isUrdu
      ? 'فون لاک ہونے پر الارم اسکرین خودکار کھولنے کے لیے'
      : 'Allows alarm screen to appear over the lock screen';
  String get granted => isUrdu ? 'فعال' : 'Active';
  String get fixPermission => isUrdu ? 'اجازت دیں' : 'Grant';
  String get testToolsHeading =>
      isUrdu ? 'فوری ٹیسٹ' : 'Quick Pipeline Tests';
  String get testFacePreviewBtn =>
      isUrdu ? 'چہرہ ٹیسٹ کریں' : 'Test Face Check';
  String get testAlarm5SecBtn =>
      isUrdu ? '5 سیکنڈ ٹیسٹ الارم' : '5s Test Alarm';
  String get testAlarmScheduledMsg => isUrdu
      ? 'ٹیسٹ الارم 5 سیکنڈ میں بجے گا!'
      : 'Test alarm scheduled for 5 seconds from now!';
  String get testAlarmLabel => isUrdu ? 'ٹیسٹ الارم' : 'Test Alarm';

  // ============================================================
  // SET / EDIT ALARM SCREEN
  // ============================================================
  String get setAlarmTitle => isUrdu ? 'الارم لگائیں' : 'Set Alarm';
  String get editAlarmTitle => isUrdu ? 'الارم تبدیل کریں' : 'Edit Alarm';
  String get tapToSelectTime =>
      isUrdu ? 'وقت تبدیل کرنے کے لیے ٹیپ کریں' : 'Tap to choose time';
  String get alarmLabelTitle =>
      isUrdu ? 'الارم کا نام (اختیاری)' : 'Alarm Label (Optional)';
  String get alarmLabelHint => isUrdu
      ? 'مثلاً: فجر، دفتر، ورزش...'
      : 'e.g. Morning, Fajr, Gym...';
  String get repeatHeading => isUrdu ? 'دہرائیں' : 'Repeat';
  String get onceLabel => isUrdu ? 'صرف ایک بار' : 'Once';
  String selectedDaysCount(int count) =>
      isUrdu ? '$count دن منتخب' : '$count selected';
  String get clearLabel => isUrdu ? 'صاف کریں' : 'Clear';
  String get weekdaysLabel => isUrdu ? 'پیر تا جمعہ' : 'Weekdays';
  String get everyDayLabel => isUrdu ? 'ہر روز' : 'Every day';

  String get faceModeTitle =>
      isUrdu ? 'چہرہ دکھا کر بند کریں' : 'Face Verification Mode';
  String get faceModeEnabledDesc => isUrdu
      ? 'الارم بند کرنے کے لیے آنکھوں، چیلنج اور 3 سیکنڈ کی تصدیق لازم ہوگی'
      : 'Requires open eyes, live challenge & 3s hold to dismiss';
  String get faceModeDisabledDesc => isUrdu
      ? 'عام الارم بٹن دبا کر فوراً بند ہو جائے گا'
      : 'Standard alarm stops with a single tap';

  String get challengeModeHeading =>
      isUrdu ? 'تصدیقی چیلنج' : 'Liveness Challenge';
  String get challengeRandom => isUrdu ? 'بے ترتیب' : 'Random';
  String get challengeBlink => isUrdu ? 'پلک جھپکنا' : 'Blink';
  String get challengeSmile => isUrdu ? 'مسکرانا' : 'Smile';

  String get ringtoneHeading => isUrdu ? 'رنگ ٹون' : 'Ringtone';
  String get previewTooltip => isUrdu ? 'آواز سنیں' : 'Preview sound';
  String get stopPreviewTooltip => isUrdu ? 'آواز بند کریں' : 'Stop preview';
  String get previewPlayingLabel =>
      isUrdu ? 'رنگ ٹون چل رہی ہے...' : 'Playing preview...';

  String localizedRingtoneName(String ringtoneId, String fallbackName) {
    switch (ringtoneId) {
      case 'default_alarm':
        return isUrdu ? 'ڈیفالٹ الارم' : 'Default Alarm';
      case 'system_ringtone':
        return isUrdu ? 'فون کی گھنٹی' : 'Phone Ringtone';
      case 'system_notification':
        return isUrdu ? 'نوٹیفکیشن ساؤنڈ' : 'Notification Sound';
      default:
        return fallbackName.isNotEmpty
            ? fallbackName
            : (isUrdu ? 'ڈیفالٹ الارم' : 'Default Alarm');
    }
  }

  String get saveAlarmButton =>
      isUrdu ? 'الارم محفوظ کریں' : 'Save Alarm';
  String get updateAlarmButton =>
      isUrdu ? 'تبدیلیاں محفوظ کریں' : 'Update Alarm';
  String get invalidTimeError =>
      isUrdu ? 'غلط وقت منتخب کیا گیا ہے' : 'Invalid time selected';
  String get exactAlarmDialogTitle =>
      isUrdu ? 'ایگزیکٹ الارم پرمیشن درکار ہے' : 'Exact Alarm Permission Needed';
  String get exactAlarmDialogBody => isUrdu
      ? 'اینڈرائڈ پر بالکل وقت پر الارم بجانے کے لیے Exact Alarm اجازت آن کرنا ضروری ہے۔'
      : 'Android requires Exact Alarm permission so your alarm rings reliably on time.';
  String get openSettings => isUrdu ? 'سیٹنگز کھولیں' : 'Open Settings';
  String alarmSavedSuccess(String timeStr) => isUrdu
      ? 'الارم $timeStr کے لیے محفوظ ہو گیا ✓'
      : 'Alarm set for $timeStr ✓';
  String get alarmSaveFailed =>
      isUrdu ? 'الارم محفوظ نہیں ہو سکا' : 'Failed to save alarm';

  // ============================================================
  // ALARM RINGING SCREEN & FACE VERIFICATION
  // ============================================================
  String get ringingHeadline => isUrdu
      ? 'اٹھ جائیں! اپنا چہرہ دکھائیں'
      : 'Wake Up! Show Your Face';
  String get ringingHeadlineStandard =>
      isUrdu ? 'الارم بج رہا ہے!' : 'Alarm Ringing!';
  String get previewModeBadge =>
      isUrdu ? 'چہرہ تصدیق پیش نظارہ' : 'Face Check Preview';
  String get closePreviewButton =>
      isUrdu ? 'پیش نظارہ بند کریں' : 'Close Preview';
  String get backBlockedWarning => isUrdu
      ? 'الارم بند کرنے کے لیے پہلے چہرے کی تصدیق مکمل کریں!'
      : 'Complete face verification to dismiss the alarm!';

  String get alignFaceTitle =>
      isUrdu ? 'چہرہ دائرے میں لائیں' : 'Center your face inside the circle';
  String get cameraStarting =>
      isUrdu ? 'فرنٹ کیمرہ شروع ہو رہا ہے...' : 'Starting front camera...';
  String get cameraPermissionError => isUrdu
      ? 'کیمرہ پرمیشن درکار ہے۔ براہ کرم کیمرے کی اجازت دیں۔'
      : 'Camera permission is required to verify your face.';
  String get noCameraError =>
      isUrdu ? 'فون پر فرنٹ کیمرہ دستیاب نہیں ہے' : 'No camera available on device';
  String get cameraFailedShort =>
      isUrdu ? 'کیمرہ شروع نہیں ہو سکا' : 'Camera failed to start';
  String get retryButton => isUrdu ? 'دوبارہ کوشش کریں' : 'Retry';

  // Verification Stages
  String get stage1Title =>
      isUrdu ? 'چہرہ تلاش کریں' : 'Face Detection';
  String get stage1Subtitle =>
      isUrdu ? 'کیمرے کے سامنے سیدھا دیکھیں' : 'Look straight at camera';
  String get stage2Title =>
      isUrdu ? 'آنکھیں اور چیلنج' : 'Eyes & Challenge';
  String get stage2Subtitle =>
      isUrdu ? 'آنکھیں کھلی رکھ کر چیلنج پورا کریں' : 'Eyes open & complete action';
  String get stage3Title =>
      isUrdu ? '3 سیکنڈ تک روکیں' : 'Hold for 3 Seconds';
  String get stage3Subtitle =>
      isUrdu ? 'بغیر ہلے کیمرے کی طرف دیکھیں' : 'Keep steady with eyes open';

  String holdSecondsRemaining(double remaining) => isUrdu
      ? '${remaining.toStringAsFixed(1)} سیکنڈ باقی'
      : '${remaining.toStringAsFixed(1)}s remaining';

  // Live Face Detection Feedback
  String get faceSearching =>
      isUrdu ? 'چہرہ تلاش کر رہے ہیں...' : 'Searching for your face...';
  String get faceNotFound =>
      isUrdu ? 'چہرہ نظر نہیں آ رہا' : 'Face not detected';
  String get faceAlignStraight =>
      isUrdu ? 'اپنا چہرہ سیدھا رکھیں' : 'Look straight at the camera';
  String get faceTooFar =>
      isUrdu ? 'تھوڑا قریب آئیں' : 'Move a bit closer';
  String get faceImproveLighting =>
      isUrdu ? 'آنکھیں واضح نہیں، روشنی بہتر کریں' : 'Eyes unclear — improve lighting';
  String get eyesOpenPrompt =>
      isUrdu ? 'دونوں آنکھیں پوری کھولیں' : 'Keep both eyes open';
  String get challengeBlinkOpenFirst =>
      isUrdu ? 'آنکھیں کھولیں، پھر ایک بار پلک جھپکائیں' : 'Open eyes, then blink once';
  String get challengeBlinkNow =>
      isUrdu ? 'اب ایک بار پلک جھپکائیں!' : 'Blink once now!';
  String get challengeBlinkReopen =>
      isUrdu ? 'شاباش! اب آنکھیں کھولیں' : 'Great! Now open your eyes';
  String get challengeSmilePrompt =>
      isUrdu ? 'تھوڑا سا مسکرائیں' : 'Please smile to verify';
  String challengeHoldCountdown(String sec) => isUrdu
      ? 'بالکل درست! $sec سیکنڈ رکیں'
      : 'Hold steady for ${sec}s';
  String get verificationPassed =>
      isUrdu ? 'شاباش! تصدیق مکمل' : 'Verified! You are awake';

  String get challengeBlinkLabel =>
      isUrdu ? 'ایک بار پلک جھپکائیں' : 'Blink Once';
  String get challengeSmileLabel =>
      isUrdu ? 'مسکرائیں' : 'Smile';

  String get stopAlarmButton =>
      isUrdu ? 'الارم بند کریں' : 'Stop Alarm';
  String get emergencyStopButton =>
      isUrdu ? 'ایمرجنسی الارم بند کریں' : 'Emergency Stop';

  String get standardRingingNote => isUrdu
      ? 'عام الارم فعال ہے — بند کرنے کے لیے نیچے بٹن دبائیں۔'
      : 'Standard alarm active — tap below to turn off.';

  // Success View
  String get successHeadline =>
      isUrdu ? 'شاباش! آپ اٹھ گئے' : 'Good Morning! You are awake';
  String successTimeSubtitle(String timeStr) => isUrdu
      ? 'آج آپ $timeStr پر اٹھے'
      : 'Woke up at $timeStr';
  String get successPreviewHeadline =>
      isUrdu ? 'تصدیق کامیاب!' : 'Face Check Passed!';
  String get successPreviewSubtitle => isUrdu
      ? 'چہرے کی تصدیق بالکل درست کام کر رہی ہے۔'
      : 'Your face verification pipeline is working properly.';
}
