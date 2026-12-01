// lib/screens/alarm_ringing_screen.dart
// FaceUp Alarm - Alarm Ringing & Live Face Verification Screen

import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/alarm_model.dart';
import '../models/wake_history_model.dart';
import '../services/alarm_service.dart';
import '../services/face_detection_service.dart';
import '../services/language_service.dart';
import '../services/storage_service.dart';
import '../utils/app_theme.dart';
import '../utils/date_time_utils.dart';
import '../widgets/face_guide.dart';
import '../widgets/verification_progress.dart';

class AlarmRingingScreen extends StatefulWidget {
  final String alarmId;
  final bool isPreview;

  const AlarmRingingScreen({
    super.key,
    required this.alarmId,
    this.isPreview = false,
  });

  @override
  State<AlarmRingingScreen> createState() => _AlarmRingingScreenState();
}

class _AlarmRingingScreenState extends State<AlarmRingingScreen>
    with SingleTickerProviderStateMixin {
  final AlarmService _alarmService = AlarmService();
  final StorageService _storage = StorageService();
  final FaceDetectionService _faceService = FaceDetectionService();
  final LanguageService _languageService = LanguageService();

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  AlarmModel? _alarm;
  bool _isSuccess = false;
  bool _isDismissing = false;
  String _successTime = '';

  // Camera state
  CameraController? _cameraController;
  CameraDescription? _cameraDescription;
  bool _isCameraInitialized = false;
  bool _isStreaming = false;
  String? _cameraErrorType; // 'none', 'no_camera', 'permission'

  // Verification State
  FaceGuideStatus _guideStatus = FaceGuideStatus.searching;
  VerificationFeedback _feedback = VerificationFeedback.searching;
  double _remainingSeconds = 3.0;
  int _currentStage = 1;
  double _holdProgress = 0.0;

  // Emergency safety unlock after 60s
  bool _showEmergencyDismiss = false;
  Timer? _emergencyTimer;

  @override
  void initState() {
    super.initState();
    _alarm = widget.isPreview ? null : _storage.getAlarmById(widget.alarmId);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.97, end: 1.03).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    final challengePref = FaceDetectionService.challengeFromPreference(
      _alarm?.challengePreference,
    );
    _faceService.init(challenge: challengePref);

    final isFaceMode = widget.isPreview || (_alarm?.faceMode ?? true);
    if (isFaceMode) {
      _initFrontCamera();
      if (!widget.isPreview) {
        _emergencyTimer = Timer(const Duration(seconds: 60), () {
          if (mounted) {
            setState(() => _showEmergencyDismiss = true);
          }
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant AlarmRingingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alarmId != widget.alarmId ||
        oldWidget.isPreview != widget.isPreview) {
      _alarm = widget.isPreview ? null : _storage.getAlarmById(widget.alarmId);
      final isFaceMode = widget.isPreview || (_alarm?.faceMode ?? true);
      if (isFaceMode && _cameraController == null && _cameraErrorType == null) {
        _initFrontCamera();
      }
    }
  }

  Future<void> _initFrontCamera() async {
    try {
      if (!widget.isPreview) {
        final hasPerm = await _alarmService.hasCameraPermission();
        if (!hasPerm) {
          await _alarmService.requestCameraPermission();
        }
      } else {
        await _alarmService.requestCameraPermission();
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _cameraErrorType = 'no_camera';
            _guideStatus = FaceGuideStatus.error;
            _showEmergencyDismiss = true;
          });
        }
        return;
      }

      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      _cameraDescription = frontCamera;

      final controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      _cameraController = controller;
      await controller.initialize();

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _cameraErrorType = null;
          _guideStatus = FaceGuideStatus.searching;
        });
        _startFaceDetectionStream(controller);
      } else {
        await controller.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _cameraErrorType = 'permission';
          _guideStatus = FaceGuideStatus.error;
          _showEmergencyDismiss = true;
        });
      }
    }
  }

  void _startFaceDetectionStream(CameraController controller) async {
    if (_isStreaming || !controller.value.isInitialized) return;
    _isStreaming = true;

    try {
      await controller.startImageStream((CameraImage cameraImage) async {
        if (!_isStreaming || !mounted || _isSuccess || _isDismissing) return;

        final result = await _faceService.processCameraImage(
          cameraImage: cameraImage,
          cameraDescription: _cameraDescription!,
          deviceOrientation: controller.value.deviceOrientation,
        );

        if (!mounted || _isSuccess || _isDismissing) return;

        setState(() {
          _feedback = result.feedback;
          _holdProgress = result.holdProgress;
          _remainingSeconds = result.remainingSeconds;

          switch (result.state) {
            case VerificationState.searchingFace:
              _currentStage = 1;
              _guideStatus = FaceGuideStatus.searching;
              break;
            case VerificationState.eyesClosed:
              _currentStage = 2;
              _guideStatus = FaceGuideStatus.error;
              break;
            case VerificationState.challenging:
              _currentStage = 2;
              _guideStatus = FaceGuideStatus.detected;
              break;
            case VerificationState.holding:
              _currentStage = 3;
              _guideStatus = FaceGuideStatus.detected;
              break;
            case VerificationState.verified:
              _currentStage = 3;
              _guideStatus = FaceGuideStatus.success;
              break;
          }
        });

        if (result.isVerified) {
          _isStreaming = false;
          try {
            await controller.stopImageStream();
          } catch (_) {}
          _dismissAlarm();
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _emergencyTimer?.cancel();
    _isStreaming = false;

    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          controller.stopImageStream();
        }
      } catch (_) {}
      controller.dispose();
    }

    _faceService.dispose();
    super.dispose();
  }

  Future<void> _dismissAlarm() async {
    if (_isDismissing) return;
    _isDismissing = true;
    _isStreaming = false;

    final controllerToDispose = _cameraController;
    if (mounted) {
      setState(() {
        _isCameraInitialized = false;
        _cameraController = null;
      });
    } else {
      _cameraController = null;
    }

    if (controllerToDispose != null) {
      try {
        if (controllerToDispose.value.isStreamingImages) {
          await controllerToDispose.stopImageStream();
        }
      } catch (_) {}
      try {
        await controllerToDispose.dispose();
      } catch (_) {}
    }

    await _faceService.dispose();

    final now = DateTime.now();

    if (!widget.isPreview) {
      await _alarmService.stopAlarm();
      await _alarmService.handleAlarmDismissed(widget.alarmId);

      int scheduledMs = now.millisecondsSinceEpoch;
      if (_alarm != null) {
        var scheduled = DateTime(
          now.year,
          now.month,
          now.day,
          _alarm!.hour,
          _alarm!.minute,
        );
        // Handle midnight crossover (e.g. 11:59 PM alarm dismissed at 12:02 AM)
        if (scheduled.difference(now).inHours > 12) {
          scheduled = scheduled.subtract(const Duration(days: 1));
        }
        scheduledMs = scheduled.millisecondsSinceEpoch;
      }

      await _storage.saveWakeHistory(
        WakeHistoryModel(
          alarmId: widget.alarmId,
          wakeTime: now.millisecondsSinceEpoch,
          scheduledTime: scheduledMs,
        ),
      );
    }

    if (mounted) {
      final lang = _languageService.currentLanguage;
      setState(() {
        _isSuccess = true;
        _successTime = DateTimeUtils.formatTime12Hour(
          now.hour,
          now.minute,
          language: lang,
        );
      });

      Future.delayed(const Duration(milliseconds: 2200), () {
        if (mounted) {
          Navigator.pop(context, true);
        }
      });
    }
  }

  String _localizedLiveStatus(AppStrings s) {
    if (_cameraErrorType == 'no_camera') return s.noCameraError;
    if (_cameraErrorType == 'permission') return s.cameraFailedShort;

    final result = VerificationResult(
      state: VerificationState.searchingFace,
      feedback: _feedback,
      messageUrdu: '',
      messageEng: '',
      holdProgress: _holdProgress,
      remainingSeconds: _remainingSeconds,
    );
    return result.localizedMessage(s);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _languageService,
      builder: (context, _) {
        final lang = _languageService.currentLanguage;
        final s = AppStrings.forLanguage(lang);
        final now = DateTime.now();

        final displayHour = _alarm?.hour ?? now.hour;
        final displayMinute = _alarm?.minute ?? now.minute;
        final timeDigits = DateTimeUtils.formatTimeDigits12Hour(
          displayHour,
          displayMinute,
        );
        final timePeriod = DateTimeUtils.getPeriodLabel(
          displayHour,
          language: lang,
        );

        final canPop = widget.isPreview || _isSuccess || !(_alarm?.faceMode ?? true);

        return PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    s.backBlockedWarning,
                    textAlign: TextAlign.center,
                  ),
                  duration: const Duration(seconds: 2),
                  backgroundColor: AppTheme.errorRed,
                ),
              );
            }
          },
          child: Scaffold(
            backgroundColor:
                _isSuccess ? AppTheme.accentGreen : AppTheme.background,
            body: SafeArea(
              child: _isSuccess
                  ? _buildSuccessView(s)
                  : _buildRingingView(
                      s: s,
                      lang: lang,
                      timeDigits: timeDigits,
                      timePeriod: timePeriod,
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRingingView({
    required AppStrings s,
    required AppLanguage lang,
    required String timeDigits,
    required String timePeriod,
  }) {
    final bool isFaceMode = widget.isPreview || (_alarm?.faceMode ?? true);
    final activeChallengeLabel = _faceService.localizedChallengeLabel(s);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingL,
        vertical: AppTheme.spacingM,
      ),
      child: Column(
        children: [
          if (widget.isPreview)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlueLight,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
                  ),
                  child: Text(
                    s.previewModeBadge,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryBlueDark,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, false),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: Text(s.closePreviewButton),
                ),
              ],
            ),

          const SizedBox(height: 6),
          Text(
            isFaceMode ? s.ringingHeadline : s.ringingHeadlineStandard,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          if (_alarm != null && _alarm!.label.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _alarm!.label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryBlue,
              ),
            ),
          ],
          const SizedBox(height: 8),

          // Ringing Time Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  timeDigits,
                  style: AppTheme.clockStyle.copyWith(
                    fontSize: 44,
                    color: AppTheme.primaryBlueDark,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                timePeriod,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryBlue,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Center Section: Face Verification Camera or Standard Alarm Badge
          if (isFaceMode) ...[
            ScaleTransition(
              scale: _pulseAnimation,
              child: FaceGuide(
                circleDiameter: 244,
                status: _guideStatus,
                holdProgress: _holdProgress,
                statusMessage: _localizedLiveStatus(s),
                secondaryMessage: _currentStage == 2 ? activeChallengeLabel : null,
                child: _isCameraInitialized && _cameraController != null
                    ? SizedBox(
                        width: 244,
                        height: 244,
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: _cameraController!
                                    .value.previewSize?.height ??
                                1,
                            height: _cameraController!
                                    .value.previewSize?.width ??
                                1,
                            child: CameraPreview(_cameraController!),
                          ),
                        ),
                      )
                    : Container(
                        color: const Color(0xFF0F172A),
                        child: Center(
                          child: _cameraErrorType != null
                              ? Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.videocam_off_rounded,
                                        size: 44,
                                        color: AppTheme.errorRed,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _cameraErrorType == 'no_camera'
                                            ? s.noCameraError
                                            : s.cameraPermissionError,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ElevatedButton(
                                        onPressed: _initFrontCamera,
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          minimumSize: Size.zero,
                                        ),
                                        child: Text(s.retryButton),
                                      ),
                                    ],
                                  ),
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const CircularProgressIndicator(
                                      color: Colors.white,
                                    ),
                                    const SizedBox(height: 12),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Text(
                                        s.cameraStarting,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 18),
            VerificationProgress(
              currentStage: _currentStage,
              holdProgress: _holdProgress,
              activeChallengeLabel: activeChallengeLabel,
              language: lang,
            ),
          ] else ...[
            // Standard Alarm Visual
            const SizedBox(height: 18),
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.heroGradient,
                  boxShadow: AppTheme.buttonShadow,
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  size: 76,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(AppTheme.spacingM),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(AppTheme.radiusL),
                boxShadow: AppTheme.cardShadow,
              ),
              child: Text(
                s.standardRingingNote,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],

          const SizedBox(height: AppTheme.spacingL),

          if (!isFaceMode || (_showEmergencyDismiss && !widget.isPreview)) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _dismissAlarm,
                icon: const Icon(Icons.stop_circle_rounded, size: 26),
                label: Text(
                  _showEmergencyDismiss && isFaceMode
                      ? s.emergencyStopButton
                      : s.stopAlarmButton,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.errorRed,
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spacingM),
          ],

          if (isFaceMode)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.shield_outlined,
                  size: 14,
                  color: AppTheme.accentGreenDark,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    s.privacyShort,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

          const SizedBox(height: AppTheme.spacingS),
        ],
      ),
    );
  }

  Widget _buildSuccessView(AppStrings s) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: AppTheme.successGradient),
      padding: const EdgeInsets.all(AppTheme.spacingL),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppTheme.accentGreenDark,
              size: 72,
            ),
          ),
          const SizedBox(height: AppTheme.spacingL),
          Text(
            widget.isPreview ? s.successPreviewHeadline : s.successHeadline,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.isPreview
                ? s.successPreviewSubtitle
                : s.successTimeSubtitle(_successTime),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
