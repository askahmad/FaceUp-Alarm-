// lib/widgets/face_guide.dart
// FaceUp Alarm - Circular Face Guide with Smooth Hold Arc & Status Pill

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

enum FaceGuideStatus {
  searching,
  detected,
  error,
  success,
}

class FaceGuide extends StatelessWidget {
  final double circleDiameter;
  final FaceGuideStatus status;
  final double holdProgress; // 0.0 to 1.0
  final String statusMessage;
  final String? secondaryMessage;
  final Widget? child;

  const FaceGuide({
    super.key,
    this.circleDiameter = 246.0,
    this.status = FaceGuideStatus.searching,
    this.holdProgress = 0.0,
    this.statusMessage = '',
    this.secondaryMessage,
    this.child,
  });

  Color get _borderColor {
    switch (status) {
      case FaceGuideStatus.searching:
        return AppTheme.faceGuideInactive;
      case FaceGuideStatus.detected:
        return AppTheme.faceGuideActive;
      case FaceGuideStatus.error:
        return AppTheme.faceGuideError;
      case FaceGuideStatus.success:
        return AppTheme.accentGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final outerSize = circleDiameter + 18;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: outerSize,
            height: outerSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Circular 3s Hold Sweep Ring
                CustomPaint(
                  size: Size(outerSize, outerSize),
                  painter: _HoldRingPainter(
                    progress: holdProgress.clamp(0.0, 1.0),
                    trackColor: _borderColor.withValues(alpha: 0.2),
                    progressColor: AppTheme.accentGreen,
                  ),
                ),
                // Inner Circular Camera Preview
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: circleDiameter,
                  height: circleDiameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _borderColor,
                      width: 3.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _borderColor.withValues(alpha: 0.26),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: child ??
                        Container(
                          color: const Color(0xFF0F172A),
                          child: const Center(
                            child: Icon(
                              Icons.face_rounded,
                              size: 88,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Status Pill
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
              boxShadow: AppTheme.cardShadow,
              border: Border.all(
                color: _borderColor.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  statusMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _borderColor == AppTheme.faceGuideInactive
                        ? AppTheme.primaryBlueDark
                        : _borderColor,
                  ),
                ),
                if (secondaryMessage != null &&
                    secondaryMessage!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    secondaryMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HoldRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  const _HoldRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 5.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final progressPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HoldRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
