// lib/services/face_detection_service.dart
// FaceUp Alarm - Google ML Kit On-Device Face Detection & Liveness Service

import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../l10n/app_strings.dart';
import '../models/alarm_model.dart';
import '../utils/app_constants.dart';

enum FaceChallengeType {
  blink,
  smile,
}

enum VerificationState {
  searchingFace,
  eyesClosed,
  challenging,
  holding,
  verified,
}

enum VerificationFeedback {
  searching,
  faceNotFound,
  alignStraight,
  improveLighting,
  eyesClosed,
  blinkOpenFirst,
  blinkNow,
  blinkReopen,
  smilePrompt,
  holdSteady,
  verified,
}

class VerificationResult {
  final VerificationState state;
  final VerificationFeedback feedback;
  final String messageUrdu;
  final String messageEng;
  final double holdProgress; // 0.0 to 1.0
  final double remainingSeconds;
  final bool isVerified;
  final double? leftEyeOpen;
  final double? rightEyeOpen;
  final double? smileProb;

  const VerificationResult({
    required this.state,
    this.feedback = VerificationFeedback.searching,
    required this.messageUrdu,
    required this.messageEng,
    this.holdProgress = 0.0,
    this.remainingSeconds = 3.0,
    this.isVerified = false,
    this.leftEyeOpen,
    this.rightEyeOpen,
    this.smileProb,
  });

  String localizedMessage(AppStrings strings) {
    switch (feedback) {
      case VerificationFeedback.searching:
        return strings.faceSearching;
      case VerificationFeedback.faceNotFound:
        return strings.faceNotFound;
      case VerificationFeedback.alignStraight:
        return strings.faceAlignStraight;
      case VerificationFeedback.improveLighting:
        return strings.faceImproveLighting;
      case VerificationFeedback.eyesClosed:
        return strings.eyesOpenPrompt;
      case VerificationFeedback.blinkOpenFirst:
        return strings.challengeBlinkOpenFirst;
      case VerificationFeedback.blinkNow:
        return strings.challengeBlinkNow;
      case VerificationFeedback.blinkReopen:
        return strings.challengeBlinkReopen;
      case VerificationFeedback.smilePrompt:
        return strings.challengeSmilePrompt;
      case VerificationFeedback.holdSteady:
        return strings.challengeHoldCountdown(
          remainingSeconds.toStringAsFixed(1),
        );
      case VerificationFeedback.verified:
        return strings.verificationPassed;
    }
  }
}

class FaceDetectionService {
  FaceDetector? _faceDetector;
  bool _isInitialized = false;

  FaceChallengeType _activeChallenge = FaceChallengeType.blink;
  FaceChallengeType get activeChallenge => _activeChallenge;

  String get activeChallengeUrdu {
    switch (_activeChallenge) {
      case FaceChallengeType.blink:
        return 'ایک بار پلک جھپکائیں';
      case FaceChallengeType.smile:
        return 'مسکرائیں';
    }
  }

  String get activeChallengeEng {
    switch (_activeChallenge) {
      case FaceChallengeType.blink:
        return 'Blink Once';
      case FaceChallengeType.smile:
        return 'Smile';
    }
  }

  String localizedChallengeLabel(AppStrings strings) {
    switch (_activeChallenge) {
      case FaceChallengeType.blink:
        return strings.challengeBlinkLabel;
      case FaceChallengeType.smile:
        return strings.challengeSmileLabel;
    }
  }

  // Blink detection state machine
  bool _blinkEyesWereOpen = false;
  bool _blinkEyesClosedDetected = false;
  DateTime? _blinkStartTime;
  bool _challengePassed = false;

  // Smile consecutive frames
  int _consecutiveSmileFrames = 0;

  // 3-second hold timer
  DateTime? _holdStartTime;
  double _holdProgress = 0.0;

  bool _isProcessing = false;
  bool get isProcessing => _isProcessing;
  bool get isChallengePassed => _challengePassed;

  static FaceChallengeType? challengeFromPreference(
    AlarmChallengePreference? preference,
  ) {
    switch (preference) {
      case AlarmChallengePreference.blink:
        return FaceChallengeType.blink;
      case AlarmChallengePreference.smile:
        return FaceChallengeType.smile;
      case AlarmChallengePreference.random:
      case null:
        return null;
    }
  }

  void init({FaceChallengeType? challenge}) {
    _activeChallenge = challenge ??
        (DateTime.now().millisecond % 2 == 0
            ? FaceChallengeType.blink
            : FaceChallengeType.smile);

    resetVerification();

    final options = FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      enableContours: false,
      enableTracking: true,
      minFaceSize: AppConstants.minimumFaceSizeRatio,
      performanceMode: FaceDetectorMode.fast,
    );

    _faceDetector = FaceDetector(options: options);
    _isInitialized = true;
  }

  /// Initialize state machine only (useful for pure unit testing without ML Kit channel)
  void initStateOnly({FaceChallengeType? challenge}) {
    _activeChallenge = challenge ?? FaceChallengeType.blink;
    resetVerification();
    _isInitialized = true;
  }

  void resetVerification() {
    _blinkEyesWereOpen = false;
    _blinkEyesClosedDetected = false;
    _blinkStartTime = null;
    _consecutiveSmileFrames = 0;
    _challengePassed = false;
    _holdStartTime = null;
    _holdProgress = 0.0;
  }

  Future<VerificationResult> processCameraImage({
    required CameraImage cameraImage,
    required CameraDescription cameraDescription,
    required DeviceOrientation deviceOrientation,
  }) async {
    if (!_isInitialized || _faceDetector == null || _isProcessing) {
      return VerificationResult(
        state: VerificationState.searchingFace,
        feedback: VerificationFeedback.searching,
        messageUrdu: 'چہرہ تلاش کر رہے ہیں...',
        messageEng: 'Searching for your face...',
        holdProgress: _holdProgress,
      );
    }

    _isProcessing = true;

    try {
      final inputImage = _convertCameraImageToInputImage(
        cameraImage: cameraImage,
        cameraDescription: cameraDescription,
        deviceOrientation: deviceOrientation,
      );

      if (inputImage == null) {
        _resetHold();
        return const VerificationResult(
          state: VerificationState.searchingFace,
          feedback: VerificationFeedback.searching,
          messageUrdu: 'چہرہ تلاش کر رہے ہیں...',
          messageEng: 'Searching for your face...',
          holdProgress: 0.0,
        );
      }

      final List<Face> faces = await _faceDetector!.processImage(inputImage);

      if (faces.isEmpty) {
        _resetHold();
        return const VerificationResult(
          state: VerificationState.searchingFace,
          feedback: VerificationFeedback.faceNotFound,
          messageUrdu: 'چہرہ نظر نہیں آ رہا',
          messageEng: 'Face not detected',
          holdProgress: 0.0,
        );
      }

      final Face face = faces.first;
      return evaluateFaceMetrics(
        headEulerAngleY: face.headEulerAngleY,
        headEulerAngleZ: face.headEulerAngleZ,
        leftEyeOpenProbability: face.leftEyeOpenProbability,
        rightEyeOpenProbability: face.rightEyeOpenProbability,
        smilingProbability: face.smilingProbability,
      );
    } catch (_) {
      return VerificationResult(
        state: VerificationState.searchingFace,
        feedback: VerificationFeedback.searching,
        messageUrdu: 'چہرہ تلاش کر رہے ہیں...',
        messageEng: 'Searching for your face...',
        holdProgress: _holdProgress,
      );
    } finally {
      _isProcessing = false;
    }
  }

  /// Pure state-machine evaluation from detected face metrics
  VerificationResult evaluateFaceMetrics({
    double? headEulerAngleY,
    double? headEulerAngleZ,
    double? leftEyeOpenProbability,
    double? rightEyeOpenProbability,
    double? smilingProbability,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();

    // 1. Head alignment check
    final rotY = headEulerAngleY ?? 0;
    final rotZ = headEulerAngleZ ?? 0;
    if (rotY.abs() > 35 || rotZ.abs() > 35) {
      _resetHold();
      return const VerificationResult(
        state: VerificationState.searchingFace,
        feedback: VerificationFeedback.alignStraight,
        messageUrdu: 'اپنا چہرہ سیدھا رکھیں',
        messageEng: 'Look straight at the camera',
        holdProgress: 0.0,
      );
    }

    // 2. Ensure eye classification probabilities are available
    if (leftEyeOpenProbability == null || rightEyeOpenProbability == null) {
      _resetHold();
      return const VerificationResult(
        state: VerificationState.searchingFace,
        feedback: VerificationFeedback.improveLighting,
        messageUrdu: 'آنکھیں واضح نہیں، روشنی بہتر کریں',
        messageEng: 'Eyes unclear — improve lighting',
        holdProgress: 0.0,
      );
    }

    final double leftEye = leftEyeOpenProbability;
    final double rightEye = rightEyeOpenProbability;
    final double smile = smilingProbability ?? 0.0;

    final bool bothEyesOpen = leftEye >= AppConstants.eyeOpenThreshold &&
        rightEye >= AppConstants.eyeOpenThreshold;

    // 3. Interactive live challenge (Blink or Smile)
    if (!_challengePassed) {
      if (_activeChallenge == FaceChallengeType.blink) {
        if (!_blinkEyesWereOpen) {
          if (bothEyesOpen) {
            _blinkEyesWereOpen = true;
            _blinkStartTime = now;
          }
        } else if (!_blinkEyesClosedDetected) {
          final bool bothClosed = leftEye <= AppConstants.eyeClosedThreshold &&
              rightEye <= AppConstants.eyeClosedThreshold;
          if (bothClosed) {
            _blinkEyesClosedDetected = true;
          } else if (_blinkStartTime != null &&
              now.difference(_blinkStartTime!).inMilliseconds >
                  AppConstants.blinkTimeWindowMs) {
            // Reset window so user can blink naturally anytime
            _blinkStartTime = now;
          }
        } else {
          if (bothEyesOpen) {
            _challengePassed = true;
          }
        }

        if (!_challengePassed) {
          _resetHold();
          final VerificationFeedback feedback;
          final String urdu;
          final String eng;
          if (!_blinkEyesWereOpen) {
            feedback = VerificationFeedback.blinkOpenFirst;
            urdu = 'آنکھیں کھولیں، پھر ایک بار پلک جھپکائیں';
            eng = 'Open eyes, then blink once';
          } else if (!_blinkEyesClosedDetected) {
            feedback = VerificationFeedback.blinkNow;
            urdu = 'اب ایک بار پلک جھپکائیں!';
            eng = 'Blink once now!';
          } else {
            feedback = VerificationFeedback.blinkReopen;
            urdu = 'شاباش! اب آنکھیں کھولیں';
            eng = 'Great! Now open your eyes';
          }

          return VerificationResult(
            state: VerificationState.challenging,
            feedback: feedback,
            messageUrdu: urdu,
            messageEng: eng,
            leftEyeOpen: leftEye,
            rightEyeOpen: rightEye,
            holdProgress: 0.0,
          );
        }
      } else {
        // Smile challenge
        if (smile >= AppConstants.smileThreshold) {
          _consecutiveSmileFrames++;
          if (_consecutiveSmileFrames >=
              AppConstants.smileConfirmationFrames) {
            _challengePassed = true;
          }
        } else {
          _consecutiveSmileFrames = 0;
        }

        if (!_challengePassed) {
          _resetHold();
          return VerificationResult(
            state: VerificationState.challenging,
            feedback: VerificationFeedback.smilePrompt,
            messageUrdu: 'تھوڑا سا مسکرائیں',
            messageEng: 'Please smile to verify',
            smileProb: smile,
            leftEyeOpen: leftEye,
            rightEyeOpen: rightEye,
            holdProgress: 0.0,
          );
        }
      }
    }

    // 4. Eyes must stay open for continuous 3-second hold
    if (!bothEyesOpen) {
      _resetHold();
      return VerificationResult(
        state: VerificationState.eyesClosed,
        feedback: VerificationFeedback.eyesClosed,
        messageUrdu: 'دونوں آنکھیں پوری کھولیں',
        messageEng: 'Keep both eyes open',
        leftEyeOpen: leftEye,
        rightEyeOpen: rightEye,
        holdProgress: 0.0,
      );
    }

    // 5. Continuous 3-second hold timer
    _holdStartTime ??= now;
    final elapsedMs = now.difference(_holdStartTime!).inMilliseconds;
    const totalHoldMs = AppConstants.holdDurationSeconds * 1000;
    _holdProgress = (elapsedMs / totalHoldMs).clamp(0.0, 1.0);

    if (_holdProgress >= 1.0) {
      return VerificationResult(
        state: VerificationState.verified,
        feedback: VerificationFeedback.verified,
        messageUrdu: 'شاباش! تصدیق مکمل',
        messageEng: 'Verified! You are awake',
        holdProgress: 1.0,
        remainingSeconds: 0.0,
        isVerified: true,
        leftEyeOpen: leftEye,
        rightEyeOpen: rightEye,
        smileProb: smile,
      );
    }

    final remaining =
        (AppConstants.holdDurationSeconds - (elapsedMs / 1000.0))
            .clamp(0.0, AppConstants.holdDurationSeconds.toDouble());

    return VerificationResult(
      state: VerificationState.holding,
      feedback: VerificationFeedback.holdSteady,
      messageUrdu: 'بالکل درست! ${remaining.toStringAsFixed(1)} سیکنڈ رکیں',
      messageEng: 'Hold steady for ${remaining.toStringAsFixed(1)}s',
      holdProgress: _holdProgress,
      remainingSeconds: remaining,
      leftEyeOpen: leftEye,
      rightEyeOpen: rightEye,
      smileProb: smile,
    );
  }

  void _resetHold() {
    _holdStartTime = null;
    _holdProgress = 0.0;
  }

  InputImage? _convertCameraImageToInputImage({
    required CameraImage cameraImage,
    required CameraDescription cameraDescription,
    required DeviceOrientation deviceOrientation,
  }) {
    try {
      final sensorOrientation = cameraDescription.sensorOrientation;
      InputImageRotation? rotation;

      if (Platform.isIOS) {
        rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
      } else if (Platform.isAndroid) {
        var rotationCompensation = _orientations[deviceOrientation];
        if (rotationCompensation == null) return null;
        if (cameraDescription.lensDirection == CameraLensDirection.front) {
          rotationCompensation =
              (sensorOrientation + rotationCompensation) % 360;
        } else {
          rotationCompensation =
              (sensorOrientation - rotationCompensation + 360) % 360;
        }
        rotation = InputImageRotationValue.fromRawValue(rotationCompensation);
      }

      if (rotation == null) return null;

      final rawFormat = InputImageFormatValue.fromRawValue(
        cameraImage.format.raw,
      );
      if (rawFormat == null) return null;

      // Fast path for single-plane NV21 (Android) or BGRA8888 (iOS)
      if (cameraImage.planes.length == 1 &&
          ((Platform.isAndroid && rawFormat == InputImageFormat.nv21) ||
              (Platform.isIOS && rawFormat == InputImageFormat.bgra8888))) {
        final plane = cameraImage.planes.first;
        return InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: InputImageMetadata(
            size: Size(
              cameraImage.width.toDouble(),
              cameraImage.height.toDouble(),
            ),
            rotation: rotation,
            format: rawFormat,
            bytesPerRow: plane.bytesPerRow,
          ),
        );
      }

      // Convert multi-plane Android YUV_420_888 to tight NV21 buffer for ML Kit
      if (Platform.isAndroid && cameraImage.planes.length >= 3) {
        final nv21Bytes = _yuv420ToNv21(cameraImage);
        return InputImage.fromBytes(
          bytes: nv21Bytes,
          metadata: InputImageMetadata(
            size: Size(
              cameraImage.width.toDouble(),
              cameraImage.height.toDouble(),
            ),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: cameraImage.width,
          ),
        );
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  /// Convert 3-plane YUV_420_888 (with arbitrary row/pixel strides) to NV21
  Uint8List _yuv420ToNv21(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final nv21 = Uint8List(width * height + (width * height ~/ 2));
    int destIndex = 0;

    // Copy Y plane
    for (int row = 0; row < height; row++) {
      final rowStart = row * yPlane.bytesPerRow;
      nv21.setRange(destIndex, destIndex + width, yPlane.bytes, rowStart);
      destIndex += width;
    }

    // Copy VU interleaved for NV21
    final int uvHeight = height ~/ 2;
    final int uvWidth = width ~/ 2;
    final int uPixelStride = uPlane.bytesPerPixel ?? 1;
    final int vPixelStride = vPlane.bytesPerPixel ?? 1;

    for (int row = 0; row < uvHeight; row++) {
      final int uRowStart = row * uPlane.bytesPerRow;
      final int vRowStart = row * vPlane.bytesPerRow;
      for (int col = 0; col < uvWidth; col++) {
        final int vIndex = vRowStart + col * vPixelStride;
        final int uIndex = uRowStart + col * uPixelStride;
        nv21[destIndex++] = vPlane.bytes[vIndex];
        nv21[destIndex++] = uPlane.bytes[uIndex];
      }
    }

    return nv21;
  }

  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  Future<void> dispose() async {
    try {
      await _faceDetector?.close();
    } catch (_) {}
    _faceDetector = null;
    _isInitialized = false;
  }
}
