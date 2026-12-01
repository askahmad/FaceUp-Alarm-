// lib/services/language_service.dart
// FaceUp Alarm - Bilingual Language State Manager (Urdu & English)

import 'package:flutter/material.dart';
import 'storage_service.dart';

enum AppLanguage {
  english('en', 'English', 'EN', TextDirection.ltr),
  urdu('ur', 'اردو', 'اردو', TextDirection.rtl);

  final String code;
  final String nativeName;
  final String shortLabel;
  final TextDirection textDirection;

  const AppLanguage(
    this.code,
    this.nativeName,
    this.shortLabel,
    this.textDirection,
  );

  Locale get locale => Locale(code);
  bool get isUrdu => this == AppLanguage.urdu;
  bool get isEnglish => this == AppLanguage.english;

  static AppLanguage fromCode(String? code) {
    if (code == 'ur') return AppLanguage.urdu;
    return AppLanguage.english;
  }
}

class LanguageService extends ChangeNotifier {
  static final LanguageService _instance = LanguageService._internal();
  factory LanguageService() => _instance;
  LanguageService._internal();

  AppLanguage _currentLanguage = AppLanguage.english;
  AppLanguage get currentLanguage => _currentLanguage;
  bool _hasExplicitSelection = false;
  bool get hasExplicitSelection => _hasExplicitSelection;

  bool get isUrdu => _currentLanguage == AppLanguage.urdu;
  bool get isEnglish => _currentLanguage == AppLanguage.english;
  Locale get locale => _currentLanguage.locale;
  TextDirection get textDirection => _currentLanguage.textDirection;

  /// Initialize from persisted storage (call after StorageService.init)
  Future<void> init() async {
    final savedCode = StorageService().getLanguageCode();
    if (savedCode != null) {
      _currentLanguage = AppLanguage.fromCode(savedCode);
    } else {
      // Default to Urdu if device locale is Urdu, otherwise English
      final systemCode =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      _currentLanguage =
          systemCode == 'ur' ? AppLanguage.urdu : AppLanguage.english;
      await StorageService().saveLanguageCode(_currentLanguage.code);
    }
    _hasExplicitSelection = true;
    notifyListeners();
  }

  /// Switch language and persist to SharedPreferences
  Future<void> setLanguage(AppLanguage language) async {
    final changed = _currentLanguage != language || !_hasExplicitSelection;
    _currentLanguage = language;
    _hasExplicitSelection = true;
    await StorageService().saveLanguageCode(language.code);
    if (changed) {
      notifyListeners();
    }
  }

  /// Toggle between English and Urdu
  Future<void> toggleLanguage() async {
    final next = isUrdu ? AppLanguage.english : AppLanguage.urdu;
    await setLanguage(next);
  }
}
