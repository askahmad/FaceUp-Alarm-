// lib/widgets/verification_progress.dart
// FaceUp Alarm - 3-Stage Bilingual Verification Progress Card

import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/language_service.dart';
import '../utils/app_constants.dart';
import '../utils/app_theme.dart';

class VerificationProgress extends StatelessWidget {
  final int currentStage; // 1, 2, or 3
  final double holdProgress; // 0.0 to 1.0
  final String? activeChallengeLabel;
  final AppLanguage language;

  const VerificationProgress({
    super.key,
    required this.currentStage,
    this.holdProgress = 0.0,
    this.activeChallengeLabel,
    this.language = AppLanguage.english,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.forLanguage(language);
    final remaining = ((1.0 - holdProgress.clamp(0.0, 1.0)) *
            AppConstants.holdDurationSeconds)
        .clamp(0.0, AppConstants.holdDurationSeconds.toDouble());

    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(
          color: AppTheme.primaryBlueLight.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        children: [
          _buildStageRow(
            stageNum: 1,
            title: s.stage1Title,
            subtitle: s.stage1Subtitle,
            icon: Icons.face_retouching_natural_rounded,
            isPassed: currentStage > 1,
            isActive: currentStage == 1,
          ),
          const Divider(height: 16),
          _buildStageRow(
            stageNum: 2,
            title: s.stage2Title,
            subtitle: s.stage2Subtitle,
            icon: Icons.visibility_rounded,
            isPassed: currentStage > 2,
            isActive: currentStage == 2,
          ),
          const Divider(height: 16),
          _buildStageRow(
            stageNum: 3,
            title: s.stage3Title,
            subtitle: s.stage3Subtitle,
            icon: Icons.timer_rounded,
            isPassed: currentStage >= 3 && holdProgress >= 1.0,
            isActive: currentStage == 3,
          ),
          if (activeChallengeLabel != null &&
              activeChallengeLabel!.isNotEmpty &&
              currentStage >= 2) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant,
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
                border: Border.all(color: AppTheme.primaryBlueLight),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppTheme.primaryBlue,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    activeChallengeLabel!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryBlueDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (currentStage == 3) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
              child: LinearProgressIndicator(
                value: holdProgress.clamp(0.0, 1.0),
                backgroundColor: AppTheme.surfaceVariant,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppTheme.accentGreen),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              s.holdSecondsRemaining(remaining),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.accentGreenDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStageRow({
    required int stageNum,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isPassed,
    required bool isActive,
  }) {
    final Color color;
    if (isPassed) {
      color = AppTheme.accentGreen;
    } else if (isActive) {
      color = AppTheme.primaryBlue;
    } else {
      color = AppTheme.textLight;
    }

    return Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: isPassed
              ? AppTheme.accentGreenLight
              : isActive
                  ? AppTheme.primaryBlueLight
                  : const Color(0xFFE2E8F0),
          child: isPassed
              ? const Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: AppTheme.accentGreenDark,
                )
              : Text(
                  '$stageNum',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isActive || isPassed
                      ? AppTheme.textPrimary
                      : AppTheme.textLight,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: isPassed
                      ? AppTheme.accentGreenDark
                      : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (isPassed)
          const Icon(
            Icons.check_circle_rounded,
            color: AppTheme.accentGreen,
            size: 18,
          ),
      ],
    );
  }
}
