// lib/services/notification_service.dart
// FaceUp Alarm - Local Notifications Service

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../utils/app_constants.dart';
import 'alarm_service.dart';

class NotificationService {
  static final NotificationService _instance =
      NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Initialize flutter_local_notifications & register high-priority alarm channel
  Future<void> init({
    void Function(String? payload)? onNotificationTap,
  }) async {
    if (_initialized || kIsWeb) return;

    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(android: androidSettings);

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          onNotificationTap?.call(response.payload);
        },
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        const channel = AndroidNotificationChannel(
          AppConstants.notificationChannelId,
          AppConstants.notificationChannelName,
          description: AppConstants.notificationChannelDesc,
          importance: Importance.max,
          playSound: false, // AlarmForegroundService handles looping alarm audio
          enableVibration: true,
        );
        await androidPlugin.createNotificationChannel(channel);
      }

      _initialized = true;
    } catch (_) {
      // Safe fallback in test or non-Android environments
    }
  }

  /// Request Android 13+ notification permission
  Future<bool> requestPermission() async {
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        final granted = await androidPlugin.requestNotificationsPermission();
        if (granted != null) return granted;
      }
    } catch (_) {}
    return await AlarmService().requestNotificationPermission();
  }

  Future<bool> requestExactAlarmPermission() async {
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        final granted = await androidPlugin.requestExactAlarmsPermission();
        if (granted != null) return granted;
      }
    } catch (_) {}
    return await AlarmService().requestExactAlarmPermission();
  }

  Future<bool> requestFullScreenIntentPermission() async {
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        final granted =
            await androidPlugin.requestFullScreenIntentPermission();
        if (granted != null) return granted;
      }
    } catch (_) {}
    return await AlarmService().requestFullScreenIntentPermission();
  }
}
