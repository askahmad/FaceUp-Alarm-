// lib/services/audio_service.dart
// FaceUp Alarm - Audio Ringtone Preview Service

import 'package:flutter/services.dart';
import '../utils/app_constants.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final MethodChannel _channel =
      const MethodChannel(AppConstants.ringtoneMethodChannel);

  bool _isPreviewPlaying = false;
  bool get isPreviewPlaying => _isPreviewPlaying;

  Future<List<Map<String, String>>> getAvailableRingtones() async {
    try {
      final List<dynamic>? result =
          await _channel.invokeMethod('getAvailableRingtones');
      if (result != null && result.isNotEmpty) {
        return result.map((item) {
          final map = item as Map<dynamic, dynamic>;
          return {
            'id': map['id']?.toString() ?? 'default_alarm',
            'name': map['name']?.toString() ?? 'Default Alarm',
            'uri': map['uri']?.toString() ?? '',
          };
        }).toList();
      }
    } catch (_) {
      // Fallback for tests or non-Android platforms
    }

    return const [
      {
        'id': 'default_alarm',
        'name': 'Default Alarm',
        'uri': '',
      },
      {
        'id': 'system_ringtone',
        'name': 'Phone Ringtone',
        'uri': 'type_ringtone',
      },
      {
        'id': 'system_notification',
        'name': 'Notification Sound',
        'uri': 'type_notification',
      },
    ];
  }

  Future<bool> playRingtonePreview(String uri) async {
    try {
      final bool? success =
          await _channel.invokeMethod('playPreview', {'uri': uri});
      _isPreviewPlaying = success ?? false;
      return _isPreviewPlaying;
    } catch (_) {
      _isPreviewPlaying = false;
      return false;
    }
  }

  Future<void> stopRingtonePreview() async {
    try {
      await _channel.invokeMethod('stopPreview');
    } catch (_) {}
    _isPreviewPlaying = false;
  }
}
