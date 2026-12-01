// lib/widgets/language_switch_pill.dart
// FaceUp Alarm - Clean Bilingual Switch (EN | اردو)

import 'package:flutter/material.dart';
import '../services/language_service.dart';
import '../utils/app_theme.dart';

class LanguageSwitchPill extends StatelessWidget {
  final AppLanguage currentLanguage;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final bool compact;

  const LanguageSwitchPill({
    super.key,
    required this.currentLanguage,
    required this.onLanguageChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
          border: Border.all(
            color: AppTheme.primaryBlueLight,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryBlue.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSegment(
              label: 'EN',
              selected: currentLanguage == AppLanguage.english,
              onTap: () => onLanguageChanged(AppLanguage.english),
            ),
            _buildSegment(
              label: 'اردو',
              selected: currentLanguage == AppLanguage.urdu,
              onTap: () => onLanguageChanged(AppLanguage.urdu),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegment({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.textSecondary,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
