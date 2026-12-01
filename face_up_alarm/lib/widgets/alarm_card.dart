// lib/widgets/alarm_card.dart
// FaceUp Alarm - Modern Bilingual Alarm Card

import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/alarm_model.dart';
import '../services/language_service.dart';
import '../utils/app_theme.dart';
import '../utils/date_time_utils.dart';

class AlarmCard extends StatelessWidget {
  final AlarmModel alarm;
  final AppLanguage language;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const AlarmCard({
    super.key,
    required this.alarm,
    this.language = AppLanguage.english,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.forLanguage(language);
    final digits = DateTimeUtils.formatTimeDigits12Hour(
      alarm.hour,
      alarm.minute,
    );
    final period = DateTimeUtils.getPeriodLabel(
      alarm.hour,
      language: language,
    );
    final daysLabel = DateTimeUtils.getRepeatDaysLabel(
      alarm.repeatDays,
      language: language,
    );
    final ringtoneId = AlarmModel.inferRingtoneId(alarm.ringtoneUri);
    final ringtoneLabel = s.localizedRingtoneName(
      ringtoneId,
      alarm.ringtoneName,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingL,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: alarm.isEnabled
            ? AppTheme.alarmCardEnabled
            : AppTheme.alarmCardDisabled,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        boxShadow: alarm.isEnabled ? AppTheme.cardShadow : null,
        border: Border.all(
          color: alarm.isEnabled
              ? AppTheme.primaryBlueLight
              : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusL),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingM,
              vertical: 14,
            ),
            child: Row(
              children: [
                // Time, Label, Repeat & Mode Badges
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (alarm.label.isNotEmpty) ...[
                        Text(
                          alarm.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: alarm.isEnabled
                                ? AppTheme.primaryBlue
                                : AppTheme.textLight,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      // Keep clock digits strictly LTR inside both EN and UR layouts
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              digits,
                              style: AppTheme.alarmTimeStyle.copyWith(
                                color: alarm.isEnabled
                                    ? AppTheme.textPrimary
                                    : AppTheme.textLight,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            period,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: alarm.isEnabled
                                  ? AppTheme.primaryBlue
                                  : AppTheme.textLight,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        daysLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: alarm.isEnabled
                              ? AppTheme.textSecondary
                              : AppTheme.textLight,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildBadge(
                            icon: alarm.faceMode
                                ? Icons.face_retouching_natural_rounded
                                : Icons.alarm_rounded,
                            label: alarm.faceMode
                                ? s.faceModeBadge
                                : s.standardModeBadge,
                            bgColor: alarm.isEnabled
                                ? (alarm.faceMode
                                    ? AppTheme.accentGreenLight
                                    : AppTheme.surfaceVariant)
                                : const Color(0xFFE2E8F0),
                            fgColor: alarm.isEnabled
                                ? (alarm.faceMode
                                    ? AppTheme.accentGreenDark
                                    : AppTheme.primaryBlue)
                                : AppTheme.textLight,
                          ),
                          _buildBadge(
                            icon: Icons.music_note_rounded,
                            label: ringtoneLabel,
                            bgColor: alarm.isEnabled
                                ? AppTheme.surfaceVariant
                                : const Color(0xFFE2E8F0),
                            fgColor: alarm.isEnabled
                                ? AppTheme.textSecondary
                                : AppTheme.textLight,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Toggle Switch & Delete
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: alarm.isEnabled,
                      onChanged: onToggle,
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppTheme.errorRed,
                        size: 20,
                      ),
                      onPressed: onDelete,
                      tooltip: s.deleteTooltip,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadge({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color fgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusS),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}
