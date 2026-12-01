// lib/services/alarm_service.dart
// FaceUp Alarm - Alarm Service & Permission Bridge

import 'dart:async';
import 'package:flutter/services.dart';
import '../models/alarm_model.dart';
import '../utils/app_constants.dart';
import '../utils/date_time_utils.dart';
import 'storage_service.dart';

class AlarmPermissionsStatus {
  final bool cameraGranted;
  final bool notificationsEnabled;
  final bool exactAlarmsAllowed;
  final bool fullScreenIntentAllowed;

  const AlarmPermissionsStatus({
    required this.cameraGranted,
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
    required this.fullScreenIntentAllowed,
  });

  bool get allGranted =>
      cameraGranted &&
      notificationsEnabled &&
      exactAlarmsAllowed &&
      fullScreenIntentAllowed;
}

class AlarmService {
  static final AlarmService _instance = AlarmService._internal();
  factory AlarmService() => _instance;
  AlarmService._internal() {
    _channel.setMethodCallHandler(_handleNativeMethodCall);
  }

  final MethodChannel _channel =
      const MethodChannel(AppConstants.alarmMethodChannel);
  final StorageService _storage = StorageService();

  final StreamController<String> _alarmTriggeredController =
      StreamController<String>.broadcast();
  Stream<String> get onAlarmTriggered => _alarmTriggeredController.stream;

  Future<void> _handleNativeMethodCall(MethodCall call) async {
    if (call.method == 'onAlarmTriggered') {
      final Map<dynamic, dynamic>? args =
          call.arguments as Map<dynamic, dynamic>?;
      final alarmId = args?['alarmId']?.toString() ?? '';
      if (alarmId.isNotEmpty) {
        _alarmTriggeredController.add(alarmId);
      }
    }
  }

  /// Save and schedule an alarm in local storage + Android AlarmManager
  Future<bool> scheduleAlarm(AlarmModel alarm) async {
    try {
      await _storage.saveAlarm(alarm);

      if (!alarm.isEnabled) {
        await cancelNativeAlarm(alarm.androidAlarmId);
        return true;
      }

      final nextTime = DateTimeUtils.getNextAlarmTime(
        alarm.hour,
        alarm.minute,
        alarm.repeatDays,
      );
      if (nextTime == null) return false;

      return await _scheduleNative(alarm, nextTime);
    } catch (_) {
      return false;
    }
  }

  /// Schedule a short test alarm at an explicit DateTime (e.g. +5 seconds)
  Future<bool> scheduleTestAlarm(
    AlarmModel alarm,
    DateTime triggerAt,
  ) async {
    try {
      await _storage.saveAlarm(alarm);
      return await _scheduleNative(alarm, triggerAt);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _scheduleNative(AlarmModel alarm, DateTime triggerAt) async {
    final bool? success = await _channel.invokeMethod('scheduleAlarm', {
      'id': alarm.androidAlarmId,
      'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
      'alarmIdString': alarm.id,
      'ringtoneUri': alarm.ringtoneUri,
      'faceMode': alarm.faceMode,
    });
    return success ?? false;
  }

  /// Cancel native AlarmManager schedule without deleting from storage
  Future<bool> cancelNativeAlarm(int androidAlarmId) async {
    try {
      final bool? success = await _channel.invokeMethod('cancelAlarm', {
        'id': androidAlarmId,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Cancel native alarm and remove from storage
  Future<bool> cancelAlarm(String alarmId) async {
    try {
      final alarm = _storage.getAlarmById(alarmId);
      if (alarm != null) {
        await cancelNativeAlarm(alarm.androidAlarmId);
      }
      return await _storage.deleteAlarm(alarmId);
    } catch (_) {
      return false;
    }
  }

  /// Toggle alarm ON / OFF
  Future<bool> toggleAlarm(String alarmId, bool isEnabled) async {
    try {
      final alarm = _storage.getAlarmById(alarmId);
      if (alarm == null) return false;
      final updated = alarm.copyWith(isEnabled: isEnabled);
      return await scheduleAlarm(updated);
    } catch (_) {
      return false;
    }
  }

  /// Stop active ringing foreground service, audio, and vibration
  Future<bool> stopAlarm() async {
    try {
      final bool? success = await _channel.invokeMethod('stopAlarm');
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Update alarm state after it is dismissed:
  /// - One-time alarms are disabled (and test alarms removed if temporary)
  /// - Repeating alarms are rescheduled for their next occurrence
  Future<void> handleAlarmDismissed(String alarmId) async {
    final alarm = _storage.getAlarmById(alarmId);
    if (alarm == null) return;

    if (alarm.isRepeating) {
      await scheduleAlarm(alarm);
    } else {
      final disabled = alarm.copyWith(isEnabled: false);
      await _storage.saveAlarm(disabled);
      await cancelNativeAlarm(alarm.androidAlarmId);
    }
  }

  Future<String?> getActiveRingingAlarmId() async {
    try {
      final String? alarmId =
          await _channel.invokeMethod('getActiveRingingAlarmId');
      return (alarmId != null && alarmId.isNotEmpty) ? alarmId : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> restoreAlarmsAfterBoot() async {
    final enabledAlarms = _storage.getEnabledAlarms();
    for (final alarm in enabledAlarms) {
      await scheduleAlarm(alarm);
    }
  }

  // ============================================================
  // SYSTEM PERMISSIONS CHECK & REQUEST
  // ============================================================

  Future<bool> canScheduleExactAlarms() async {
    try {
      final bool? canSchedule =
          await _channel.invokeMethod('canScheduleExactAlarms');
      return canSchedule ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestExactAlarmPermission() async {
    try {
      final bool? success =
          await _channel.invokeMethod('requestExactAlarmPermission');
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasCameraPermission() async {
    try {
      final bool? granted =
          await _channel.invokeMethod('hasCameraPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestCameraPermission() async {
    try {
      final bool? granted =
          await _channel.invokeMethod('requestCameraPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      final bool? enabled =
          await _channel.invokeMethod('areNotificationsEnabled');
      return enabled ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final bool? granted =
          await _channel.invokeMethod('requestNotificationPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openNotificationSettings() async {
    try {
      final bool? success =
          await _channel.invokeMethod('openNotificationSettings');
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> canUseFullScreenIntent() async {
    try {
      final bool? allowed =
          await _channel.invokeMethod('canUseFullScreenIntent');
      return allowed ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestFullScreenIntentPermission() async {
    try {
      final bool? success =
          await _channel.invokeMethod('requestFullScreenIntentPermission');
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<AlarmPermissionsStatus> getPermissionsStatus() async {
    final results = await Future.wait([
      hasCameraPermission(),
      areNotificationsEnabled(),
      canScheduleExactAlarms(),
      canUseFullScreenIntent(),
    ]);
    return AlarmPermissionsStatus(
      cameraGranted: results[0],
      notificationsEnabled: results[1],
      exactAlarmsAllowed: results[2],
      fullScreenIntentAllowed: results[3],
    );
  }
}
