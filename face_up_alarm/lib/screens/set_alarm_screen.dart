// lib/screens/set_alarm_screen.dart
// FaceUp Alarm - Modern Bilingual Set / Edit Alarm Screen

import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/alarm_model.dart';
import '../services/alarm_service.dart';
import '../services/audio_service.dart';
import '../services/language_service.dart';
import '../utils/app_constants.dart';
import '../utils/app_theme.dart';
import '../utils/date_time_utils.dart';

class SetAlarmScreen extends StatefulWidget {
  final AlarmModel? existingAlarm;

  const SetAlarmScreen({super.key, this.existingAlarm});

  @override
  State<SetAlarmScreen> createState() => _SetAlarmScreenState();
}

class _SetAlarmScreenState extends State<SetAlarmScreen> {
  final AudioService _audio = AudioService();
  final LanguageService _languageService = LanguageService();
  late final TextEditingController _labelController;

  late int _selectedHour;
  late int _selectedMinute;
  late List<int> _selectedDays;
  late bool _faceMode;
  late AlarmChallengePreference _challengePreference;
  late String _selectedRingtoneId;
  late String _selectedRingtoneName;
  late String _selectedRingtoneUri;

  List<Map<String, String>> _availableRingtones = [];
  bool _isPlayingPreview = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingAlarm != null) {
      final a = widget.existingAlarm!;
      _selectedHour = a.hour;
      _selectedMinute = a.minute;
      _selectedDays = List<int>.from(a.repeatDays);
      _faceMode = a.faceMode;
      _challengePreference = a.challengePreference;
      _selectedRingtoneId = AlarmModel.inferRingtoneId(a.ringtoneUri);
      _selectedRingtoneName = a.ringtoneName;
      _selectedRingtoneUri = a.ringtoneUri;
      _labelController = TextEditingController(text: a.label);
    } else {
      _selectedHour = 7;
      _selectedMinute = 0;
      _selectedDays = [];
      _faceMode = true;
      _challengePreference = AlarmChallengePreference.random;
      _selectedRingtoneId = 'default_alarm';
      _selectedRingtoneName = 'Default Alarm';
      _selectedRingtoneUri = '';
      _labelController = TextEditingController();
    }

    _loadRingtones();
  }

  @override
  void dispose() {
    _labelController.dispose();
    _audio.stopRingtonePreview();
    super.dispose();
  }

  Future<void> _loadRingtones() async {
    final tones = await _audio.getAvailableRingtones();
    if (mounted) {
      setState(() => _availableRingtones = tones);
    }
  }

  Future<void> _toggleRingtonePreview(String uri) async {
    if (_isPlayingPreview) {
      await _audio.stopRingtonePreview();
      if (mounted) setState(() => _isPlayingPreview = false);
    } else {
      final success = await _audio.playRingtonePreview(uri);
      if (mounted) setState(() => _isPlayingPreview = success);
    }
  }

  Future<void> _pickTime() async {
    final initialTime = TimeOfDay(
      hour: _selectedHour,
      minute: _selectedMinute,
    );

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primaryBlue,
              onPrimary: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedHour = picked.hour;
        _selectedMinute = picked.minute;
      });
    }
  }

  void _nudgeMinutes(int deltaMinutes) {
    final total = (_selectedHour * 60 + _selectedMinute + deltaMinutes) % 1440;
    final normalized = total < 0 ? total + 1440 : total;
    setState(() {
      _selectedHour = normalized ~/ 60;
      _selectedMinute = normalized % 60;
    });
  }

  void _toggleDay(int androidDay) {
    setState(() {
      if (_selectedDays.contains(androidDay)) {
        _selectedDays.remove(androidDay);
      } else {
        _selectedDays.add(androidDay);
      }
    });
  }

  Future<void> _saveAlarm() async {
    final lang = _languageService.currentLanguage;
    final s = AppStrings.forLanguage(lang);

    if (_selectedHour < 0 ||
        _selectedHour > 23 ||
        _selectedMinute < 0 ||
        _selectedMinute > 59) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.invalidTimeError),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      return;
    }

    if (_isPlayingPreview) {
      await _audio.stopRingtonePreview();
    }

    final alarmService = AlarmService();
    final canExact = await alarmService.canScheduleExactAlarms();
    if (!canExact && mounted) {
      final request = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.exactAlarmDialogTitle),
          content: Text(s.exactAlarmDialogBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.openSettings),
            ),
          ],
        ),
      );

      if (request == true) {
        await alarmService.requestExactAlarmPermission();
      }
    }

    if (_faceMode) {
      final hasCam = await alarmService.hasCameraPermission();
      if (!hasCam) {
        await alarmService.requestCameraPermission();
      }
    }

    final AlarmModel alarmToSave;
    final localizedToneName = s.localizedRingtoneName(
      _selectedRingtoneId,
      _selectedRingtoneName,
    );

    if (widget.existingAlarm != null) {
      alarmToSave = widget.existingAlarm!.copyWith(
        hour: _selectedHour,
        minute: _selectedMinute,
        repeatDays: List<int>.from(_selectedDays),
        faceMode: _faceMode,
        challengePreference: _challengePreference,
        label: _labelController.text.trim(),
        ringtoneName: localizedToneName,
        ringtoneUri: _selectedRingtoneUri,
        isEnabled: true,
      );
    } else {
      alarmToSave = AlarmModel.create(
        hour: _selectedHour,
        minute: _selectedMinute,
        repeatDays: _selectedDays,
        faceMode: _faceMode,
        challengePreference: _challengePreference,
        label: _labelController.text.trim(),
        ringtoneName: localizedToneName,
        ringtoneUri: _selectedRingtoneUri,
      );
    }

    final success = await alarmService.scheduleAlarm(alarmToSave);

    if (mounted) {
      if (success) {
        final timeStr = DateTimeUtils.formatTime12Hour(
          _selectedHour,
          _selectedMinute,
          language: lang,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.alarmSavedSuccess(timeStr)),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.alarmSaveFailed),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    }
  }

  Future<void> _deleteExistingAlarm(AppStrings s) async {
    final nav = Navigator.of(context);
    final timeStr = DateTimeUtils.formatTime12Hour(
      _selectedHour,
      _selectedMinute,
      language: _languageService.currentLanguage,
    );
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteAlarmTitle),
        content: Text(s.deleteAlarmConfirm(timeStr)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await AlarmService().cancelAlarm(widget.existingAlarm!.id);
      nav.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _languageService,
      builder: (context, _) {
        final lang = _languageService.currentLanguage;
        final s = AppStrings.forLanguage(lang);
        final isEditing = widget.existingAlarm != null;

        final timeDigits = DateTimeUtils.formatTimeDigits12Hour(
          _selectedHour,
          _selectedMinute,
        );
        final timePeriod = DateTimeUtils.getPeriodLabel(
          _selectedHour,
          language: lang,
        );

        final dayLabels = lang.isUrdu
            ? const {
                2: 'پیر',
                3: 'منگل',
                4: 'بدھ',
                5: 'جمعرات',
                6: 'جمعہ',
                7: 'ہفتہ',
                1: 'اتوار',
              }
            : const {
                2: 'Mon',
                3: 'Tue',
                4: 'Wed',
                5: 'Thu',
                6: 'Fri',
                7: 'Sat',
                1: 'Sun',
              };

        return Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            title: Text(isEditing ? s.editAlarmTitle : s.setAlarmTitle),
            actions: [
              if (isEditing)
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.errorRed,
                  ),
                  onPressed: () => _deleteExistingAlarm(s),
                  tooltip: s.deleteTooltip,
                ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingL,
              vertical: AppTheme.spacingM,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. TIME SELECTION CARD
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: AppTheme.spacingL,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                    boxShadow: AppTheme.cardShadow,
                    border: Border.all(
                      color: AppTheme.primaryBlueLight,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _pickTime,
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 16,
                                  color: AppTheme.primaryBlue,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  s.tapToSelectTime,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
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
                                      fontSize: 62,
                                      color: AppTheme.primaryBlueDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryBlueLight,
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusS,
                                    ),
                                  ),
                                  child: Text(
                                    timePeriod,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryBlueDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGreenLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusCircle),
                        ),
                        child: Text(
                          DateTimeUtils.getNextAlarmDescription(
                            _selectedHour,
                            _selectedMinute,
                            _selectedDays,
                            language: lang,
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.accentGreenDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Quick Time Nudge Chips
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _nudgeChip('-30m', () => _nudgeMinutes(-30)),
                            const SizedBox(width: 8),
                            _nudgeChip('-5m', () => _nudgeMinutes(-5)),
                            const SizedBox(width: 8),
                            _nudgeChip('+5m', () => _nudgeMinutes(5)),
                            const SizedBox(width: 8),
                            _nudgeChip('+30m', () => _nudgeMinutes(30)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingM),

                // 2. ALARM LABEL CARD
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.alarmLabelTitle,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _labelController,
                        textInputAction: TextInputAction.done,
                        maxLength: 32,
                        decoration: InputDecoration(
                          hintText: s.alarmLabelHint,
                          counterText: '',
                          prefixIcon: const Icon(
                            Icons.label_outline_rounded,
                            color: AppTheme.primaryBlue,
                            size: 20,
                          ),
                          suffixIcon: _labelController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () =>
                                      setState(() => _labelController.clear()),
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingM),

                // 3. REPEAT DAYS CARD
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.repeatHeading,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            _selectedDays.isEmpty
                                ? s.onceLabel
                                : s.selectedDaysCount(_selectedDays.length),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.primaryBlue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: AppConstants.orderedDays.map((dayNumber) {
                          final isSelected = _selectedDays.contains(dayNumber);
                          final label = dayLabels[dayNumber] ?? '';

                          return Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2.5),
                              child: GestureDetector(
                                onTap: () => _toggleDay(dayNumber),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppTheme.primaryBlue
                                        : AppTheme.surfaceVariant,
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusM,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: lang.isUrdu ? 11.5 : 12,
                                        fontWeight: FontWeight.w700,
                                        color: isSelected
                                            ? Colors.white
                                            : AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          ActionChip(
                            label: Text(s.clearLabel),
                            onPressed: () =>
                                setState(() => _selectedDays = []),
                            backgroundColor: AppTheme.background,
                          ),
                          ActionChip(
                            label: Text(s.weekdaysLabel),
                            onPressed: () => setState(
                              () => _selectedDays =
                                  List<int>.from(AppConstants.weekdayDays),
                            ),
                            backgroundColor: AppTheme.surfaceVariant,
                          ),
                          ActionChip(
                            label: Text(s.everyDayLabel),
                            onPressed: () => setState(
                              () => _selectedDays =
                                  List<int>.from(AppConstants.allDays),
                            ),
                            backgroundColor: AppTheme.surfaceVariant,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingM),

                // 4. FACE MODE TOGGLE & CHALLENGE PREFERENCE
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                    boxShadow: AppTheme.cardShadow,
                    border: Border.all(
                      color: _faceMode
                          ? AppTheme.accentGreen.withValues(alpha: 0.45)
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _faceMode
                                  ? AppTheme.accentGreenLight
                                  : const Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.face_retouching_natural_rounded,
                              color: _faceMode
                                  ? AppTheme.accentGreenDark
                                  : AppTheme.textLight,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.faceModeTitle,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _faceMode
                                      ? s.faceModeEnabledDesc
                                      : s.faceModeDisabledDesc,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _faceMode,
                            onChanged: (val) => setState(() => _faceMode = val),
                          ),
                        ],
                      ),
                      if (_faceMode) ...[
                        const Divider(height: 22),
                        Text(
                          s.challengeModeHeading,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _buildChallengeChip(
                              label: s.challengeRandom,
                              icon: Icons.shuffle_rounded,
                              selected: _challengePreference ==
                                  AlarmChallengePreference.random,
                              onTap: () => setState(
                                () => _challengePreference =
                                    AlarmChallengePreference.random,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildChallengeChip(
                              label: s.challengeBlink,
                              icon: Icons.remove_red_eye_rounded,
                              selected: _challengePreference ==
                                  AlarmChallengePreference.blink,
                              onTap: () => setState(
                                () => _challengePreference =
                                    AlarmChallengePreference.blink,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildChallengeChip(
                              label: s.challengeSmile,
                              icon: Icons.sentiment_satisfied_alt_rounded,
                              selected: _challengePreference ==
                                  AlarmChallengePreference.smile,
                              onTap: () => setState(
                                () => _challengePreference =
                                    AlarmChallengePreference.smile,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingM),

                // 5. RINGTONE SELECTION
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.ringtoneHeading,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                if (_isPlayingPreview)
                                  Text(
                                    s.previewPlayingLabel,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.primaryBlue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              _isPlayingPreview
                                  ? Icons.stop_circle_rounded
                                  : Icons.play_circle_fill_rounded,
                              color: _isPlayingPreview
                                  ? AppTheme.errorRed
                                  : AppTheme.primaryBlue,
                              size: 32,
                            ),
                            onPressed: () =>
                                _toggleRingtonePreview(_selectedRingtoneUri),
                            tooltip: _isPlayingPreview
                                ? s.stopPreviewTooltip
                                : s.previewTooltip,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ..._availableRingtones.map((tone) {
                        final id = tone['id'] ?? 'default_alarm';
                        final uri = tone['uri'] ?? '';
                        final fallbackName = tone['name'] ?? '';
                        final displayName =
                            s.localizedRingtoneName(id, fallbackName);
                        final isSelected = id == _selectedRingtoneId ||
                            (uri.isNotEmpty && uri == _selectedRingtoneUri);

                        return InkWell(
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusM),
                          onTap: () {
                            setState(() {
                              _selectedRingtoneId = id;
                              _selectedRingtoneName = displayName;
                              _selectedRingtoneUri = uri;
                            });
                            if (_isPlayingPreview) {
                              _audio.playRingtonePreview(uri);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 4,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  color: isSelected
                                      ? AppTheme.primaryBlue
                                      : AppTheme.textLight,
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    displayName,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? AppTheme.primaryBlue
                                          : AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXL),

                // 6. SAVE BUTTON
                ElevatedButton(
                  onPressed: _saveAlarm,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 17),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                    ),
                  ),
                  child: Text(
                    isEditing ? s.updateAlarmButton : s.saveAlarmButton,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingL),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _nudgeChip(String text, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surfaceVariant,
          borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
          border: Border.all(color: AppTheme.primaryBlueLight),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.primaryBlueDark,
          ),
        ),
      ),
    );
  }

  Widget _buildChallengeChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryBlue : AppTheme.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTheme.radiusM),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? Colors.white : AppTheme.primaryBlueDark,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppTheme.primaryBlueDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
