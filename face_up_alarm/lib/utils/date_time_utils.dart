// lib/utils/date_time_utils.dart
// FaceUp Alarm - Bilingual Date & Time Utilities

import '../services/language_service.dart';
import 'app_constants.dart';

class DateTimeUtils {
  /// Format 24h time into 12h digits only (e.g. "7:05")
  static String formatTimeDigits12Hour(int hour, int minute) {
    final displayHour = hour == 0
        ? 12
        : hour > 12
            ? hour - 12
            : hour;
    final minuteStr = minute.toString().padLeft(2, '0');
    return '$displayHour:$minuteStr';
  }

  /// Localized period label ("AM"/"PM" in English, natural Urdu period in Urdu)
  static String getPeriodLabel(
    int hour, {
    AppLanguage language = AppLanguage.english,
  }) {
    if (language == AppLanguage.english) {
      return hour < 12 ? 'AM' : 'PM';
    }
    if (hour >= 4 && hour < 12) return 'صبح';
    if (hour >= 12 && hour < 16) return 'دوپہر';
    if (hour >= 16 && hour < 20) return 'شام';
    return 'رات';
  }

  /// Format 12h time with period. Defaults to English AM/PM when language is omitted.
  static String formatTime12Hour(
    int hour,
    int minute, {
    AppLanguage? language,
  }) {
    final digits = formatTimeDigits12Hour(hour, minute);
    final period =
        getPeriodLabel(hour, language: language ?? AppLanguage.english);
    return '$digits $period';
  }

  static String formatCurrentTime(
    DateTime now, {
    AppLanguage? language,
  }) {
    return formatTime12Hour(now.hour, now.minute, language: language);
  }

  static String formatCountdown(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// Calculate the next occurrence strictly in the future
  static DateTime? getNextAlarmTime(
    int hour,
    int minute,
    List<int> repeatDays, {
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final todayWithAlarmTime = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (repeatDays.isEmpty) {
      if (todayWithAlarmTime.isAfter(now)) {
        return todayWithAlarmTime;
      } else {
        return todayWithAlarmTime.add(const Duration(days: 1));
      }
    }

    for (int i = 0; i < 8; i++) {
      final checkDate = now.add(Duration(days: i));
      final checkDateTime = DateTime(
        checkDate.year,
        checkDate.month,
        checkDate.day,
        hour,
        minute,
      );

      final dartWeekday = checkDate.weekday; // 1=Mon...7=Sun
      final androidDay = dartWeekday == 7 ? 1 : dartWeekday + 1;

      if (repeatDays.contains(androidDay) && checkDateTime.isAfter(now)) {
        return checkDateTime;
      }
    }

    return null;
  }

  /// Localized human-readable next alarm countdown
  static String getNextAlarmDescription(
    int hour,
    int minute,
    List<int> repeatDays, {
    AppLanguage language = AppLanguage.urdu,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final nextTime = getNextAlarmTime(
      hour,
      minute,
      repeatDays,
      referenceNow: now,
    );
    if (nextTime == null) {
      return language.isUrdu ? 'کوئی آنے والا الارم نہیں' : 'No upcoming alarm';
    }

    final timeStr = formatTime12Hour(hour, minute, language: language);
    final diff = nextTime.difference(now);

    if (diff.inDays == 0) {
      final totalMinutes = diff.inMinutes;
      if (totalMinutes <= 0) {
        return language.isUrdu
            ? '$timeStr • 1 منٹ سے کم'
            : '$timeStr • in < 1m';
      }
      final hours = diff.inHours;
      final minutes = totalMinutes % 60;
      if (language.isUrdu) {
        if (hours > 0 && minutes > 0) {
          return '$timeStr • $hours گھنٹے $minutes منٹ بعد';
        } else if (hours > 0) {
          return '$timeStr • $hours گھنٹے بعد';
        }
        return '$timeStr • $minutes منٹ بعد';
      } else {
        if (hours > 0 && minutes > 0) {
          return '$timeStr • in ${hours}h ${minutes}m';
        } else if (hours > 0) {
          return '$timeStr • in ${hours}h';
        }
        return '$timeStr • in ${minutes}m';
      }
    }

    final todayDate = DateTime(now.year, now.month, now.day);
    final nextDate = DateTime(nextTime.year, nextTime.month, nextTime.day);
    final dayDiff = nextDate.difference(todayDate).inDays;

    if (dayDiff == 1) {
      return language.isUrdu ? '$timeStr • کل' : '$timeStr • tomorrow';
    }
    return language.isUrdu
        ? '$timeStr • $dayDiff دن بعد'
        : '$timeStr • in $dayDiff days';
  }

  /// Localized repeat days description
  static String getRepeatDaysLabel(
    List<int> repeatDays, {
    AppLanguage? language,
  }) {
    if (language == null) {
      // Legacy bilingual default preserved for compatibility
      if (repeatDays.isEmpty) return 'صرف ایک بار / One time';
      final set = repeatDays.toSet();
      if (set.length == 7 && set.containsAll(AppConstants.allDays)) {
        return 'ہر روز / Every day';
      }
      if (set.length == 5 && set.containsAll(AppConstants.weekdayDays)) {
        return 'پیر تا جمعہ / Weekdays';
      }
      if (set.length == 2 && set.containsAll(AppConstants.weekendDays)) {
        return 'ہفتہ اتوار / Weekend';
      }
      const legacyUrdu = {
        1: 'اتوار',
        2: 'پیر',
        3: 'منگل',
        4: 'بدھ',
        5: 'جمعرات',
        6: 'جمعہ',
        7: 'ہفتہ',
      };
      final sorted = List<int>.from(repeatDays)..sort();
      return sorted.map((d) => legacyUrdu[d] ?? '').join('، ');
    }

    final isUrdu = language.isUrdu;
    if (repeatDays.isEmpty) {
      return isUrdu ? 'صرف ایک بار' : 'Once';
    }

    final set = repeatDays.toSet();
    if (set.length == 7 && set.containsAll(AppConstants.allDays)) {
      return isUrdu ? 'ہر روز' : 'Every day';
    }
    if (set.length == 5 && set.containsAll(AppConstants.weekdayDays)) {
      return isUrdu ? 'پیر تا جمعہ' : 'Weekdays';
    }
    if (set.length == 2 && set.containsAll(AppConstants.weekendDays)) {
      return isUrdu ? 'ہفتہ اور اتوار' : 'Weekend';
    }

    const dayLabelsUrdu = {
      2: 'پیر',
      3: 'منگل',
      4: 'بدھ',
      5: 'جمعرات',
      6: 'جمعہ',
      7: 'ہفتہ',
      1: 'اتوار',
    };
    const dayLabelsEng = {
      2: 'Mon',
      3: 'Tue',
      4: 'Wed',
      5: 'Thu',
      6: 'Fri',
      7: 'Sat',
      1: 'Sun',
    };

    final ordered = AppConstants.orderedDays
        .where((d) => set.contains(d))
        .map((d) => isUrdu ? dayLabelsUrdu[d]! : dayLabelsEng[d]!)
        .toList();

    return ordered.join(isUrdu ? '، ' : ', ');
  }

  /// Localized today header label (e.g. "Tue, 1 Dec" / "منگل، 1 دسمبر")
  static String getTodayLabel({
    AppLanguage language = AppLanguage.urdu,
    DateTime? date,
  }) {
    final now = date ?? DateTime.now();
    const weekdaysUrdu = [
      '',
      'پیر',
      'منگل',
      'بدھ',
      'جمعرات',
      'جمعہ',
      'ہفتہ',
      'اتوار',
    ];
    const weekdaysEng = [
      '',
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    const monthsUrdu = [
      '',
      'جنوری',
      'فروری',
      'مارچ',
      'اپریل',
      'مئی',
      'جون',
      'جولائی',
      'اگست',
      'ستمبر',
      'اکتوبر',
      'نومبر',
      'دسمبر',
    ];
    const monthsEng = [
      '',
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

    if (language.isUrdu) {
      return '${weekdaysUrdu[now.weekday]}، ${now.day} ${monthsUrdu[now.month]} ${now.year}';
    }
    return '${weekdaysEng[now.weekday]}, ${now.day} ${monthsEng[now.month]} ${now.year}';
  }

  static String formatDateShort(
    DateTime dt, {
    AppLanguage language = AppLanguage.english,
  }) {
    const monthsUrdu = [
      '',
      'جنوری',
      'فروری',
      'مارچ',
      'اپریل',
      'مئی',
      'جون',
      'جولائی',
      'اگست',
      'ستمبر',
      'اکتوبر',
      'نومبر',
      'دسمبر',
    ];
    const monthsEng = [
      '',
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
    if (language.isUrdu) {
      return '${dt.day} ${monthsUrdu[dt.month]} ${dt.year}';
    }
    return '${dt.day} ${monthsEng[dt.month]} ${dt.year}';
  }

  static DateTime fromMilliseconds(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms);

  static int toMilliseconds(DateTime dt) => dt.millisecondsSinceEpoch;
}
