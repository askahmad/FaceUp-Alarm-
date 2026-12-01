// lib/models/alarm_model.dart
// FaceUp Alarm - Alarm Data Model

import 'dart:convert';

enum AlarmChallengePreference {
  random,
  blink,
  smile;

  static AlarmChallengePreference fromName(String? value) {
    switch (value) {
      case 'blink':
        return AlarmChallengePreference.blink;
      case 'smile':
        return AlarmChallengePreference.smile;
      default:
        return AlarmChallengePreference.random;
    }
  }
}

class AlarmModel {
  final String id;
  final int hour; // 0-23
  final int minute; // 0-59
  final List<int> repeatDays; // Android Calendar: 1=Sun, 2=Mon...7=Sat
  final String ringtoneUri; // '', 'type_ringtone', 'type_notification', or content URI
  final String ringtoneName;
  final String label;
  final bool faceMode;
  final AlarmChallengePreference challengePreference;
  final bool isEnabled;
  final int createdAt; // Milliseconds since epoch

  const AlarmModel({
    required this.id,
    required this.hour,
    required this.minute,
    this.repeatDays = const [],
    this.ringtoneUri = '',
    this.ringtoneName = 'Default Alarm',
    this.label = '',
    this.faceMode = true,
    this.challengePreference = AlarmChallengePreference.random,
    this.isEnabled = true,
    required this.createdAt,
  });

  /// Create a new AlarmModel with unique timestamp ID
  factory AlarmModel.create({
    required int hour,
    required int minute,
    List<int> repeatDays = const [],
    String ringtoneUri = '',
    String ringtoneName = 'Default Alarm',
    String label = '',
    bool faceMode = true,
    AlarmChallengePreference challengePreference =
        AlarmChallengePreference.random,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return AlarmModel(
      id: 'alarm_$now',
      hour: hour,
      minute: minute,
      repeatDays: List<int>.from(repeatDays),
      ringtoneUri: ringtoneUri,
      ringtoneName: ringtoneName,
      label: label.trim(),
      faceMode: faceMode,
      challengePreference: challengePreference,
      isEnabled: true,
      createdAt: now,
    );
  }

  /// Deserialize from JSON map
  factory AlarmModel.fromJson(Map<String, dynamic> json) {
    return AlarmModel(
      id: json['id'] as String? ?? 'alarm_unknown',
      hour: json['hour'] as int? ?? 7,
      minute: json['minute'] as int? ?? 0,
      repeatDays: (json['repeatDays'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      ringtoneUri: json['ringtoneUri'] as String? ?? '',
      ringtoneName: json['ringtoneName'] as String? ?? 'Default Alarm',
      label: json['label'] as String? ?? '',
      faceMode: json['faceMode'] as bool? ?? true,
      challengePreference: AlarmChallengePreference.fromName(
        json['challengePreference'] as String?,
      ),
      isEnabled: json['isEnabled'] as bool? ?? true,
      createdAt: json['createdAt'] as int? ?? 0,
    );
  }

  factory AlarmModel.fromJsonString(String jsonString) {
    return AlarmModel.fromJson(jsonDecode(jsonString) as Map<String, dynamic>);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'hour': hour,
      'minute': minute,
      'repeatDays': repeatDays,
      'ringtoneUri': ringtoneUri,
      'ringtoneName': ringtoneName,
      'label': label,
      'faceMode': faceMode,
      'challengePreference': challengePreference.name,
      'isEnabled': isEnabled,
      'createdAt': createdAt,
    };
  }

  String toJsonString() => jsonEncode(toJson());

  AlarmModel copyWith({
    String? id,
    int? hour,
    int? minute,
    List<int>? repeatDays,
    String? ringtoneUri,
    String? ringtoneName,
    String? label,
    bool? faceMode,
    AlarmChallengePreference? challengePreference,
    bool? isEnabled,
    int? createdAt,
  }) {
    return AlarmModel(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatDays: repeatDays ?? this.repeatDays,
      ringtoneUri: ringtoneUri ?? this.ringtoneUri,
      ringtoneName: ringtoneName ?? this.ringtoneName,
      label: label ?? this.label,
      faceMode: faceMode ?? this.faceMode,
      challengePreference: challengePreference ?? this.challengePreference,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isRepeating => repeatDays.isNotEmpty;

  static String inferRingtoneId(String uri) {
    switch (uri) {
      case '':
      case 'type_alarm':
      case 'default_alarm':
        return 'default_alarm';
      case 'type_ringtone':
      case 'system_ringtone':
        return 'system_ringtone';
      case 'type_notification':
      case 'system_notification':
        return 'system_notification';
      default:
        return 'custom';
    }
  }

  /// Integer ID for Android AlarmManager PendingIntent
  int get androidAlarmId {
    final parts = id.split('_');
    if (parts.length >= 2) {
      final ms = int.tryParse(parts.last);
      if (ms != null && ms > 0) {
        return ms % 2147483647;
      }
    }
    if (createdAt > 0) {
      return createdAt % 2147483647;
    }
    return id.hashCode.abs() % 2147483647;
  }

  @override
  String toString() {
    return 'AlarmModel(id: $id, time: $hour:$minute, enabled: $isEnabled, faceMode: $faceMode)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AlarmModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
