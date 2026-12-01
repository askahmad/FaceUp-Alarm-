// lib/main.dart
// FaceUp Alarm - App Entry Point with Full Bilingual Locale & RTL/LTR Support

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_strings.dart';
import 'screens/home_screen.dart';
import 'services/language_service.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'utils/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  await StorageService().init();
  await LanguageService().init();
  await NotificationService().init();

  runApp(const FaceUpAlarmApp());
}

class FaceUpAlarmApp extends StatelessWidget {
  const FaceUpAlarmApp({super.key});

  @override
  Widget build(BuildContext context) {
    final languageService = LanguageService();

    return AnimatedBuilder(
      animation: languageService,
      builder: (context, _) {
        final lang = languageService.currentLanguage;
        final strings = AppStrings.forLanguage(lang);

        return MaterialApp(
          title: strings.appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          locale: lang.locale,
          supportedLocales: const [
            Locale('en'),
            Locale('ur'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            return Directionality(
              textDirection: lang.textDirection,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const HomeScreen(),
        );
      },
    );
  }
}
