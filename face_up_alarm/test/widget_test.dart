// test/widget_test.dart
// FaceUp Alarm - Comprehensive Unit & Bilingual Widget Tests

import 'package:face_up_alarm/l10n/app_strings.dart';
import 'package:face_up_alarm/main.dart';
import 'package:face_up_alarm/models/alarm_model.dart';
import 'package:face_up_alarm/models/wake_history_model.dart';
import 'package:face_up_alarm/screens/alarm_ringing_screen.dart';
import 'package:face_up_alarm/screens/set_alarm_screen.dart';
import 'package:face_up_alarm/services/alarm_service.dart';
import 'package:face_up_alarm/services/face_detection_service.dart';
import 'package:face_up_alarm/services/language_service.dart';
import 'package:face_up_alarm/services/storage_service.dart';
import 'package:face_up_alarm/utils/app_constants.dart';
import 'package:face_up_alarm/utils/date_time_utils.dart';
import 'package:face_up_alarm/widgets/alarm_card.dart';
import 'package:face_up_alarm/widgets/face_guide.dart';
import 'package:face_up_alarm/widgets/verification_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService().init();
    await LanguageService().setLanguage(AppLanguage.english);

    // Mock native method channels
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(
      const MethodChannel('google_mlkit_face_detector'),
      (MethodCall methodCall) async => null,
    );

    messenger.setMockMethodCallHandler(
      const MethodChannel(AppConstants.alarmMethodChannel),
      (MethodCall methodCall) async {
        switch (methodCall.method) {
          case 'scheduleAlarm':
          case 'cancelAlarm':
          case 'stopAlarm':
          case 'canScheduleExactAlarms':
          case 'hasCameraPermission':
          case 'areNotificationsEnabled':
          case 'canUseFullScreenIntent':
            return true;
          case 'getActiveRingingAlarmId':
            return null;
          default:
            return null;
        }
      },
    );

    messenger.setMockMethodCallHandler(
      const MethodChannel(AppConstants.ringtoneMethodChannel),
      (MethodCall methodCall) async {
        if (methodCall.method == 'getAvailableRingtones') {
          return [
            {'id': 'default_alarm', 'name': 'Default Alarm', 'uri': ''},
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
        return true;
      },
    );
  });

  group('AlarmModel Tests', () {
    test('Create AlarmModel and serialize/deserialize JSON cleanly', () {
      final alarm = AlarmModel.create(
        hour: 6,
        minute: 30,
        repeatDays: [2, 3, 4, 5, 6],
        faceMode: true,
        challengePreference: AlarmChallengePreference.smile,
        label: 'Fajr',
        ringtoneName: 'Phone Ringtone',
        ringtoneUri: 'type_ringtone',
      );

      final json = alarm.toJson();
      final fromJson = AlarmModel.fromJson(json);

      expect(fromJson.id, alarm.id);
      expect(fromJson.hour, 6);
      expect(fromJson.minute, 30);
      expect(fromJson.repeatDays, [2, 3, 4, 5, 6]);
      expect(fromJson.faceMode, true);
      expect(fromJson.challengePreference, AlarmChallengePreference.smile);
      expect(fromJson.label, 'Fajr');
      expect(fromJson.isEnabled, true);
      expect(fromJson.ringtoneUri, 'type_ringtone');
      expect(fromJson.androidAlarmId > 0, true);
    });

    test('AlarmModel copyWith updates fields properly', () {
      final alarm = AlarmModel.create(hour: 7, minute: 0);
      final updated = alarm.copyWith(
        hour: 8,
        isEnabled: false,
        label: 'Work',
      );

      expect(updated.hour, 8);
      expect(updated.minute, 0);
      expect(updated.isEnabled, false);
      expect(updated.label, 'Work');
      expect(updated.id, alarm.id);
    });
  });

  group('DateTimeUtils Bilingual Tests', () {
    test('formatTime12Hour formats properly for English and Urdu', () {
      expect(DateTimeUtils.formatTime12Hour(7, 5), '7:05 AM');
      expect(DateTimeUtils.formatTime12Hour(0, 0), '12:00 AM');
      expect(DateTimeUtils.formatTime12Hour(12, 0), '12:00 PM');
      expect(DateTimeUtils.formatTime12Hour(23, 45), '11:45 PM');

      expect(
        DateTimeUtils.formatTime12Hour(7, 5, language: AppLanguage.urdu),
        '7:05 صبح',
      );
      expect(
        DateTimeUtils.formatTime12Hour(14, 0, language: AppLanguage.urdu),
        '2:00 دوپہر',
      );
      expect(
        DateTimeUtils.formatTime12Hour(18, 0, language: AppLanguage.urdu),
        '6:00 شام',
      );
      expect(
        DateTimeUtils.formatTime12Hour(23, 0, language: AppLanguage.urdu),
        '11:00 رات',
      );
    });

    test('getRepeatDaysLabel localizes properly in English and Urdu', () {
      expect(
        DateTimeUtils.getRepeatDaysLabel([], language: AppLanguage.english),
        'Once',
      );
      expect(
        DateTimeUtils.getRepeatDaysLabel([], language: AppLanguage.urdu),
        'صرف ایک بار',
      );
      expect(
        DateTimeUtils.getRepeatDaysLabel(
          [2, 3, 4, 5, 6],
          language: AppLanguage.english,
        ),
        'Weekdays',
      );
      expect(
        DateTimeUtils.getRepeatDaysLabel(
          [2, 3, 4, 5, 6],
          language: AppLanguage.urdu,
        ),
        'پیر تا جمعہ',
      );
      expect(
        DateTimeUtils.getRepeatDaysLabel(
          [1, 2, 3, 4, 5, 6, 7],
          language: AppLanguage.english,
        ),
        'Every day',
      );
      expect(
        DateTimeUtils.getRepeatDaysLabel(
          [1, 2, 3, 4, 5, 6, 7],
          language: AppLanguage.urdu,
        ),
        'ہر روز',
      );
    });

    test('getNextAlarmTime never schedules in the past', () {
      final now = DateTime.now();
      final pastHour = (now.hour - 1 + 24) % 24;
      final nextTime = DateTimeUtils.getNextAlarmTime(pastHour, now.minute, []);

      expect(nextTime, isNotNull);
      expect(nextTime!.isAfter(now), true);
    });

    test('getNextAlarmDescription returns accurate localized countdowns', () {
      final ref = DateTime(2026, 12, 1, 7, 0);
      final enDesc = DateTimeUtils.getNextAlarmDescription(
        9,
        30,
        [],
        language: AppLanguage.english,
        referenceNow: ref,
      );
      final urDesc = DateTimeUtils.getNextAlarmDescription(
        9,
        30,
        [],
        language: AppLanguage.urdu,
        referenceNow: ref,
      );
      expect(enDesc, '9:30 AM • in 2h 30m');
      expect(urDesc, '9:30 صبح • 2 گھنٹے 30 منٹ بعد');
    });
  });

  group('StorageService & LanguageService Tests', () {
    test('saveAlarm, toggleAlarm, deleteAlarm and wakeHistory', () async {
      final storage = StorageService();
      final alarm = AlarmModel.create(hour: 7, minute: 15);

      expect(await storage.saveAlarm(alarm), true);
      expect(storage.getAllAlarms().length, 1);

      await storage.toggleAlarm(alarm.id, false);
      expect(storage.getAllAlarms().first.isEnabled, false);

      await storage.deleteAlarm(alarm.id);
      expect(storage.getAllAlarms().isEmpty, true);

      final now = DateTime.now().millisecondsSinceEpoch;
      final history = WakeHistoryModel(
        alarmId: 'alarm_test',
        wakeTime: now + 5 * 60000,
        scheduledTime: now,
      );
      expect(await storage.saveWakeHistory(history), true);
      expect(storage.getAllWakeHistory().last.minutesLate, 5);
    });

    test('LanguageService persists Urdu and English selection', () async {
      final langService = LanguageService();
      await langService.setLanguage(AppLanguage.urdu);
      expect(langService.isUrdu, true);
      expect(StorageService().getLanguageCode(), 'ur');

      await langService.toggleLanguage();
      expect(langService.isEnglish, true);
      expect(StorageService().getLanguageCode(), 'en');
    });

    test('AlarmService handleAlarmDismissed disables one-time alarm', () async {
      final oneTime = AlarmModel.create(hour: 6, minute: 0);
      await StorageService().saveAlarm(oneTime);

      await AlarmService().handleAlarmDismissed(oneTime.id);
      expect(StorageService().getAlarmById(oneTime.id)?.isEnabled, false);
    });
  });

  group('FaceDetectionService State Machine Tests', () {
    test('Blink challenge completes 3-second hold end-to-end', () {
      final service = FaceDetectionService();
      service.initStateOnly(challenge: FaceChallengeType.blink);
      final t0 = DateTime(2026, 12, 1, 7, 0, 0);

      // 1. Eyes open -> armed for blink
      var res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        nowOverride: t0,
      );
      expect(res.state, VerificationState.challenging);
      expect(res.feedback, VerificationFeedback.blinkNow);

      // 2. Blink closed
      res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: 0.1,
        rightEyeOpenProbability: 0.1,
        nowOverride: t0.add(const Duration(milliseconds: 200)),
      );
      expect(res.feedback, VerificationFeedback.blinkReopen);

      // 3. Re-open eyes -> blink passed, starts 3s hold
      res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: 0.92,
        rightEyeOpenProbability: 0.95,
        nowOverride: t0.add(const Duration(milliseconds: 400)),
      );
      expect(res.state, VerificationState.holding);
      expect(res.isVerified, false);

      // 4. Hold 1.5s -> 50% progress
      res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: 0.92,
        rightEyeOpenProbability: 0.95,
        nowOverride: t0.add(const Duration(milliseconds: 1900)),
      );
      expect(res.state, VerificationState.holding);
      expect(res.holdProgress, closeTo(0.5, 0.05));

      // 5. Hold 3.0s -> verified!
      res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: 0.92,
        rightEyeOpenProbability: 0.95,
        nowOverride: t0.add(const Duration(milliseconds: 3500)),
      );
      expect(res.state, VerificationState.verified);
      expect(res.isVerified, true);
      expect(res.holdProgress, 1.0);
    });

    test('Smile challenge resets hold if eyes close or head tilts', () {
      final service = FaceDetectionService();
      service.initStateOnly(challenge: FaceChallengeType.smile);
      final t0 = DateTime(2026, 12, 1, 7, 0, 0);

      for (int i = 0; i < AppConstants.smileConfirmationFrames; i++) {
        service.evaluateFaceMetrics(
          leftEyeOpenProbability: 0.9,
          rightEyeOpenProbability: 0.9,
          smilingProbability: 0.85,
          nowOverride: t0.add(Duration(milliseconds: i * 100)),
        );
      }
      expect(service.isChallengePassed, true);

      // Eyes close -> resets hold
      var res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: 0.2,
        rightEyeOpenProbability: 0.2,
        nowOverride: t0.add(const Duration(milliseconds: 600)),
      );
      expect(res.state, VerificationState.eyesClosed);
      expect(res.holdProgress, 0.0);

      // Head tilted -> align straight
      res = service.evaluateFaceMetrics(
        headEulerAngleY: 45,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        nowOverride: t0.add(const Duration(milliseconds: 700)),
      );
      expect(res.feedback, VerificationFeedback.alignStraight);
      expect(
        res.localizedMessage(AppStrings.forLanguage(AppLanguage.urdu)),
        'اپنا چہرہ سیدھا رکھیں',
      );
    });

    test('Null eye probabilities prompt user to improve lighting', () {
      final service = FaceDetectionService();
      service.initStateOnly(challenge: FaceChallengeType.blink);
      final res = service.evaluateFaceMetrics(
        leftEyeOpenProbability: null,
        rightEyeOpenProbability: 0.9,
      );
      expect(res.feedback, VerificationFeedback.improveLighting);
    });
  });

  group('Bilingual Widget & Full App Switch Tests', () {
    testWidgets('FaceGuide and VerificationProgress render cleanly in EN & UR',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FaceGuide(
                  circleDiameter: 180,
                  status: FaceGuideStatus.detected,
                  holdProgress: 0.5,
                  statusMessage: 'Hold steady for 1.5s',
                ),
                VerificationProgress(
                  currentStage: 3,
                  holdProgress: 0.5,
                  activeChallengeLabel: 'Blink Once',
                  language: AppLanguage.english,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Hold steady for 1.5s'), findsOneWidget);
      expect(find.text('Face Detection'), findsOneWidget);
      expect(find.text('Eyes & Challenge'), findsOneWidget);
      expect(find.text('Hold for 3 Seconds'), findsOneWidget);
      expect(find.text('1.5s remaining'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VerificationProgress(
              currentStage: 3,
              holdProgress: 0.5,
              activeChallengeLabel: 'مسکرائیں',
              language: AppLanguage.urdu,
            ),
          ),
        ),
      );

      expect(find.text('چہرہ تلاش کریں'), findsOneWidget);
      expect(find.text('آنکھیں اور چیلنج'), findsOneWidget);
      expect(find.text('3 سیکنڈ تک روکیں'), findsOneWidget);
      expect(find.text('1.5 سیکنڈ باقی'), findsOneWidget);
    });

    testWidgets(
        'HomeScreen switches seamlessly between English (LTR) and Urdu (RTL)',
        (WidgetTester tester) async {
      await tester.pumpWidget(const FaceUpAlarmApp());
      await tester.pumpAndSettle();

      // English initial state
      expect(find.text('FaceUp Alarm'), findsOneWidget);
      expect(find.text('No alarms set yet'), findsOneWidget);
      expect(find.text('Set Alarm'), findsOneWidget);
      expect(find.text('Your face image is never stored.'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('FaceUp Alarm'))),
        TextDirection.ltr,
      );

      // Tap Urdu toggle button
      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();

      // Entire app switched to Urdu RTL
      expect(find.text('چہرہ الارم'), findsOneWidget);
      expect(find.text('ابھی کوئی الارم نہیں لگا'), findsOneWidget);
      expect(find.text('الارم لگائیں'), findsOneWidget);
      expect(find.text('آپ کی تصویر کہیں محفوظ نہیں ہوتی۔'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('چہرہ الارم'))),
        TextDirection.rtl,
      );

      // Tap EN toggle button back
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('FaceUp Alarm'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('FaceUp Alarm'))),
        TextDirection.ltr,
      );
    });

    testWidgets('AlarmCard displays localized badges and label in both languages',
        (WidgetTester tester) async {
      final alarm = AlarmModel.create(
        hour: 5,
        minute: 30,
        repeatDays: [2, 3, 4, 5, 6],
        label: 'Morning Run',
        faceMode: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AlarmCard(
              alarm: alarm,
              language: AppLanguage.english,
              onToggle: (_) {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.text('5:30'), findsOneWidget);
      expect(find.text('AM'), findsOneWidget);
      expect(find.text('Weekdays'), findsOneWidget);
      expect(find.text('Face Mode'), findsOneWidget);
      expect(find.text('Morning Run'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: AlarmCard(
                alarm: alarm,
                language: AppLanguage.urdu,
                onToggle: (_) {},
                onTap: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('5:30'), findsOneWidget);
      expect(find.text('صبح'), findsOneWidget);
      expect(find.text('پیر تا جمعہ'), findsOneWidget);
      expect(find.text('چہرہ موڈ'), findsOneWidget);
    });

    testWidgets('SetAlarmScreen works completely in English and Urdu',
        (WidgetTester tester) async {
      await LanguageService().setLanguage(AppLanguage.english);
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          supportedLocales: [Locale('en'), Locale('ur')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SetAlarmScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Set Alarm'), findsOneWidget);
      expect(find.text('Face Verification Mode'), findsOneWidget);
      expect(find.text('Save Alarm'), findsOneWidget);
      expect(find.text('Default Alarm'), findsOneWidget);

      await LanguageService().setLanguage(AppLanguage.urdu);
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('ur'),
          supportedLocales: [Locale('en'), Locale('ur')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SetAlarmScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الارم لگائیں'), findsOneWidget);
      expect(find.text('چہرہ دکھا کر بند کریں'), findsOneWidget);
      expect(find.text('الارم محفوظ کریں'), findsOneWidget);
      expect(find.text('ڈیفالٹ الارم'), findsOneWidget);
    });

    testWidgets(
        'AlarmRingingScreen renders Face Mode & Standard Mode in EN and UR',
        (WidgetTester tester) async {
      final standardAlarm = AlarmModel.create(
        hour: 8,
        minute: 15,
        faceMode: false,
        label: 'Tea Break',
      );
      await StorageService().saveAlarm(standardAlarm);

      await LanguageService().setLanguage(AppLanguage.urdu);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ur'),
          supportedLocales: const [Locale('en'), Locale('ur')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AlarmRingingScreen(
            key: const ValueKey('standard_alarm'),
            alarmId: standardAlarm.id,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('الارم بج رہا ہے!'), findsOneWidget);
      expect(find.text('الارم بند کریں'), findsOneWidget);
      expect(find.text('چہرہ تلاش کریں'), findsNothing);

      await LanguageService().setLanguage(AppLanguage.english);
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          supportedLocales: [Locale('en'), Locale('ur')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AlarmRingingScreen(
            key: ValueKey('face_alarm'),
            alarmId: 'missing_defaults_to_face',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Wake Up! Show Your Face'), findsOneWidget);
      expect(find.text('Face Detection'), findsOneWidget);
      expect(find.text('Eyes & Challenge'), findsOneWidget);
      expect(find.text('Hold for 3 Seconds'), findsOneWidget);
    });

    testWidgets(
        'HomeScreen sheets and privacy dialog translate properly in EN & UR',
        (WidgetTester tester) async {
      final alarm = AlarmModel.create(
        hour: 6,
        minute: 45,
        repeatDays: [2, 3, 4, 5, 6],
        label: 'Fajr',
      );
      await StorageService().saveAlarm(alarm);

      await tester.pumpWidget(const FaceUpAlarmApp());
      await tester.pumpAndSettle();

      // Saved alarm visible in English
      expect(find.text('Saved Alarms'), findsOneWidget);
      expect(find.text('1 alarm'), findsOneWidget);
      expect(find.text('Weekdays'), findsOneWidget);

      // Open Wake-Up History sheet in English
      await tester.tap(find.byIcon(Icons.history_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Wake-Up History'), findsOneWidget);
      expect(find.text('No wake-up history yet'), findsOneWidget);

      // Dismiss bottom sheet
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Switch to Urdu
      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();

      expect(find.text('آپ کے الارم'), findsOneWidget);
      expect(find.text('1 الارم'), findsOneWidget);
      expect(find.text('پیر تا جمعہ'), findsOneWidget);

      // Open Wake-Up History sheet in Urdu
      await tester.tap(find.byIcon(Icons.history_rounded));
      await tester.pumpAndSettle();
      expect(find.text('جاگنے کا ریکارڈ'), findsOneWidget);
      expect(find.text('ابھی تک جاگنے کا کوئی ریکارڈ نہیں'), findsOneWidget);
    });
  });
}
