// lib/services/storage_service.dart
// FaceUp Alarm - Local Storage Service

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/alarm_model.dart';
import '../models/wake_history_model.dart';
import '../utils/app_constants.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  SharedPreferences? _prefs;

  /// Initialize SharedPreferences - call before accessing prefs
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  SharedPreferences get prefs {
    if (_prefs == null) {
      throw StateError(
        'StorageService not initialized. Call init() first.',
      );
    }
    return _prefs!;
  }

  // ============================================================
  // LANGUAGE PREFERENCE
  // ============================================================

  String? getLanguageCode() {
    return prefs.getString(AppConstants.languageKey);
  }

  Future<bool> saveLanguageCode(String languageCode) async {
    return await prefs.setString(AppConstants.languageKey, languageCode);
  }

  // ============================================================
  // ALARM OPERATIONS
  // ============================================================

  List<AlarmModel> getAllAlarms() {
    try {
      final jsonString = prefs.getString(AppConstants.alarmsKey);
      if (jsonString == null || jsonString.isEmpty) return [];

      final List<dynamic> jsonList = jsonDecode(jsonString) as List<dynamic>;
      return jsonList
          .map((item) {
            try {
              return AlarmModel.fromJson(item as Map<String, dynamic>);
            } catch (_) {
              return null;
            }
          })
          .whereType<AlarmModel>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveAlarm(AlarmModel alarm) async {
    try {
      final alarms = getAllAlarms();
      final existingIndex = alarms.indexWhere((a) => a.id == alarm.id);
      if (existingIndex >= 0) {
        alarms[existingIndex] = alarm;
      } else {
        alarms.add(alarm);
      }
      return await _saveAllAlarms(alarms);
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteAlarm(String alarmId) async {
    try {
      final alarms = getAllAlarms();
      alarms.removeWhere((a) => a.id == alarmId);
      return await _saveAllAlarms(alarms);
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleAlarm(String alarmId, bool isEnabled) async {
    try {
      final alarms = getAllAlarms();
      final index = alarms.indexWhere((a) => a.id == alarmId);
      if (index < 0) return false;

      alarms[index] = alarms[index].copyWith(isEnabled: isEnabled);
      return await _saveAllAlarms(alarms);
    } catch (_) {
      return false;
    }
  }

  AlarmModel? getAlarmById(String alarmId) {
    final alarms = getAllAlarms();
    for (final alarm in alarms) {
      if (alarm.id == alarmId) return alarm;
    }
    return null;
  }

  List<AlarmModel> getEnabledAlarms() {
    return getAllAlarms().where((a) => a.isEnabled).toList();
  }

  // ============================================================
  // WAKE HISTORY
  // ============================================================

  Future<bool> saveWakeHistory(WakeHistoryModel history) async {
    try {
      final histories = getAllWakeHistory();
      histories.add(history);

      final trimmed = histories.length > 30
          ? histories.sublist(histories.length - 30)
          : histories;

      final jsonString = jsonEncode(trimmed.map((h) => h.toJson()).toList());
      return await prefs.setString(AppConstants.wakeHistoryKey, jsonString);
    } catch (_) {
      return false;
    }
  }

  List<WakeHistoryModel> getAllWakeHistory() {
    try {
      final jsonString = prefs.getString(AppConstants.wakeHistoryKey);
      if (jsonString == null || jsonString.isEmpty) return [];

      final List<dynamic> jsonList = jsonDecode(jsonString) as List<dynamic>;
      return jsonList
          .map((item) {
            try {
              return WakeHistoryModel.fromJson(item as Map<String, dynamic>);
            } catch (_) {
              return null;
            }
          })
          .whereType<WakeHistoryModel>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> clearWakeHistory() async {
    return await prefs.remove(AppConstants.wakeHistoryKey);
  }

  // ============================================================
  // PRIVATE HELPERS
  // ============================================================

  Future<bool> _saveAllAlarms(List<AlarmModel> alarms) async {
    final jsonString = jsonEncode(alarms.map((a) => a.toJson()).toList());
    return await prefs.setString(AppConstants.alarmsKey, jsonString);
  }

  Future<void> clearAll() async {
    await prefs.remove(AppConstants.alarmsKey);
    await prefs.remove(AppConstants.wakeHistoryKey);
    await prefs.remove(AppConstants.languageKey);
  }
}
