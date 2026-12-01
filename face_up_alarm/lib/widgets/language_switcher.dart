// lib/widgets/language_switcher.dart
// FaceUp Alarm - Sleek Bilingual Toggle Pill (EN | اردو)

import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/language_service.dart';
import '../utils/app_theme.dart';

class LanguageSwitcher extends StatelessWidget {
  final AppLanguage currentLanguage;
  final ValueChanged<AppLanguage> onChanged;
  final bool compact;

  const LanguageSwitcher({
    super.key,
    required this.currentLanguage,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forLanguage(currentLanguage);

    return Tooltip(
      message: strings.languageTooltip,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppTheme.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
            border: Border.all(
              color: AppTheme.primaryBlueLight,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildOption(
                label: 'EN',
                selected: currentLanguage == AppLanguage.english,
                onTap: () => onChanged(AppLanguage.english),
                compact: compact,
              ),
              _buildOption(
                label: 'اردو',
                selected: currentLanguage == AppLanguage.urdu,
                onTap: () => onChanged(AppLanguage.urdu),
                compact: compact,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required bool compact,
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
            fontSize: compact ? 11 : 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.textSecondary,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
