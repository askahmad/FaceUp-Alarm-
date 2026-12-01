// lib/screens/home_screen.dart
// FaceUp Alarm - Home Screen (Modern Bilingual UI + Readiness Diagnostics)

import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/alarm_model.dart';
import '../services/alarm_service.dart';
import '../services/language_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../utils/app_theme.dart';
import '../utils/date_time_utils.dart';
import '../widgets/alarm_card.dart';
import '../widgets/language_switch_pill.dart';
import 'alarm_ringing_screen.dart';
import 'set_alarm_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final StorageService _storage = StorageService();
  final AlarmService _alarmService = AlarmService();
  final LanguageService _languageService = LanguageService();

  List<AlarmModel> _alarms = [];
  Timer? _clockTimer;
  StreamSubscription<String>? _alarmSubscription;
  DateTime _currentTime = DateTime.now();
  bool _isRingingScreenOpen = false;

  AlarmPermissionsStatus _permissions = const AlarmPermissionsStatus(
    cameraGranted: true,
    notificationsEnabled: true,
    exactAlarmsAllowed: true,
    fullScreenIntentAllowed: true,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAlarms();
    _refreshPermissions();

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _currentTime = DateTime.now());
      }
    });

    _alarmSubscription = _alarmService.onAlarmTriggered.listen((alarmId) {
      if (mounted) {
        _openAlarmRingingScreen(alarmId);
      }
    });

    _checkActiveAlarm();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
      _checkActiveAlarm();
      _loadAlarms();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _alarmSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refreshPermissions() async {
    final status = await _alarmService.getPermissionsStatus();
    if (mounted) {
      setState(() => _permissions = status);
    }
  }

  Future<void> _checkActiveAlarm() async {
    final activeId = await _alarmService.getActiveRingingAlarmId();
    if (activeId != null && mounted) {
      _openAlarmRingingScreen(activeId);
    }
  }

  Future<void> _openAlarmRingingScreen(
    String alarmId, {
    bool isPreview = false,
  }) async {
    if (_isRingingScreenOpen) return;
    _isRingingScreenOpen = true;
    try {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => AlarmRingingScreen(
            alarmId: alarmId,
            isPreview: isPreview,
          ),
        ),
      );
    } finally {
      _isRingingScreenOpen = false;
    }
    if (mounted) {
      _loadAlarms();
      _refreshPermissions();
    }
  }

  void _loadAlarms() {
    setState(() {
      _alarms = _storage.getAllAlarms();
      _alarms.sort((a, b) {
        if (a.hour != b.hour) return a.hour.compareTo(b.hour);
        return a.minute.compareTo(b.minute);
      });
    });
  }

  Future<void> _onToggleAlarm(AlarmModel alarm, bool isEnabled) async {
    await _alarmService.toggleAlarm(alarm.id, isEnabled);
    _loadAlarms();
  }

  Future<void> _onDeleteAlarm(AlarmModel alarm) async {
    final lang = _languageService.currentLanguage;
    final s = AppStrings.forLanguage(lang);
    final timeStr = DateTimeUtils.formatTime12Hour(
      alarm.hour,
      alarm.minute,
      language: lang,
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

    if (confirm == true) {
      await _alarmService.cancelAlarm(alarm.id);
      _loadAlarms();
    }
  }

  void _showPrivacyDialog(AppStrings s) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.shield_rounded, color: AppTheme.accentGreen),
            const SizedBox(width: 8),
            Expanded(child: Text(s.privacyDialogTitle)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.privacyDialogHeadline,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                s.privacyDialogBody,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.6,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.gotIt),
          ),
        ],
      ),
    );
  }

  void _showWakeHistorySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusXL),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final lang = _languageService.currentLanguage;
          final s = AppStrings.forLanguage(lang);
          final historyList = _storage.getAllWakeHistory().reversed.toList();

          return DraggableScrollableSheet(
            initialChildSize: 0.6,
            minChildSize: 0.4,
            maxChildSize: 0.85,
            expand: false,
            builder: (context, scrollController) => Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.wakeHistoryTitle,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              s.wakeHistorySubtitle,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGreenLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusS),
                        ),
                        child: Text(
                          s.recordsCountBadge(historyList.length),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.accentGreenDark,
                          ),
                        ),
                      ),
                      if (historyList.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () async {
                            await _storage.clearWakeHistory();
                            setSheetState(() {});
                          },
                          child: Text(
                            s.clearHistory,
                            style: const TextStyle(color: AppTheme.errorRed),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: historyList.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.history_toggle_off_rounded,
                                  size: 48,
                                  color: AppTheme.textLight,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  s.emptyHistoryTitle,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  s.emptyHistorySubtitle,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          itemCount: historyList.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = historyList[index];
                            final dt = item.wakeDateTime;
                            final timeStr = DateTimeUtils.formatTime12Hour(
                              dt.hour,
                              dt.minute,
                              language: lang,
                            );
                            final dateStr = DateTimeUtils.formatDateShort(
                              dt,
                              language: lang,
                            );
                            final isLate = item.minutesLate > 3;

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: isLate
                                          ? AppTheme.warningOrangeLight
                                          : AppTheme.accentGreenLight,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.verified_user_rounded,
                                      color: isLate
                                          ? AppTheme.warningOrange
                                          : AppTheme.accentGreenDark,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          timeStr,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          dateStr,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isLate
                                          ? AppTheme.warningOrangeLight
                                          : AppTheme.accentGreenLight,
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusS,
                                      ),
                                    ),
                                    child: Text(
                                      isLate
                                          ? s.lateMinutesLabel(item.minutesLate)
                                          : s.onTimeLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isLate
                                            ? const Color(0xFFB45309)
                                            : AppTheme.accentGreenDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showToolsAndPermissionsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusXL),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final s = AppStrings.forLanguage(_languageService.currentLanguage);

          Future<void> reload() async {
            await _refreshPermissions();
            if (mounted) setSheetState(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.toolsSheetTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.toolsSheetSubtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildPermissionTile(
                    s: s,
                    icon: Icons.camera_front_rounded,
                    title: s.permCameraTitle,
                    subtitle: s.permCameraDesc,
                    granted: _permissions.cameraGranted,
                    onFix: () async {
                      await _alarmService.requestCameraPermission();
                      await reload();
                    },
                  ),
                  _buildPermissionTile(
                    s: s,
                    icon: Icons.notifications_active_rounded,
                    title: s.permNotificationTitle,
                    subtitle: s.permNotificationDesc,
                    granted: _permissions.notificationsEnabled,
                    onFix: () async {
                      final ok =
                          await NotificationService().requestPermission();
                      if (!ok) {
                        await _alarmService.openNotificationSettings();
                      }
                      await reload();
                    },
                  ),
                  _buildPermissionTile(
                    s: s,
                    icon: Icons.alarm_on_rounded,
                    title: s.permExactAlarmTitle,
                    subtitle: s.permExactAlarmDesc,
                    granted: _permissions.exactAlarmsAllowed,
                    onFix: () async {
                      await _alarmService.requestExactAlarmPermission();
                      await reload();
                    },
                  ),
                  _buildPermissionTile(
                    s: s,
                    icon: Icons.fullscreen_rounded,
                    title: s.permFullScreenTitle,
                    subtitle: s.permFullScreenDesc,
                    granted: _permissions.fullScreenIntentAllowed,
                    onFix: () async {
                      await _alarmService.requestFullScreenIntentPermission();
                      await reload();
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.testToolsHeading,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openAlarmRingingScreen(
                              'preview_face_check',
                              isPreview: true,
                            );
                          },
                          icon: const Icon(Icons.face_rounded, size: 18),
                          label: Text(
                            s.testFacePreviewBtn,
                            textAlign: TextAlign.center,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusM),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final navigator = Navigator.of(ctx);
                            final messenger = ScaffoldMessenger.of(context);
                            final triggerAt = DateTime.now()
                                .add(const Duration(seconds: 5));
                            final testAlarm = AlarmModel.create(
                              hour: triggerAt.hour,
                              minute: triggerAt.minute,
                              label: s.testAlarmLabel,
                              faceMode: true,
                            );
                            final ok = await _alarmService.scheduleTestAlarm(
                              testAlarm,
                              triggerAt,
                            );
                            if (mounted) {
                              _loadAlarms();
                              navigator.pop();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? s.testAlarmScheduledMsg
                                        : s.alarmSaveFailed,
                                  ),
                                  backgroundColor: ok
                                      ? AppTheme.accentGreen
                                      : AppTheme.errorRed,
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.bolt_rounded, size: 18),
                          label: Text(
                            s.testAlarm5SecBtn,
                            textAlign: TextAlign.center,
                          ),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusM),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPermissionTile({
    required AppStrings s,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onFix,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        border: Border.all(
          color: granted
              ? AppTheme.accentGreenLight
              : AppTheme.warningOrange.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: granted
                  ? AppTheme.accentGreenLight
                  : AppTheme.warningOrangeLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 18,
              color: granted
                  ? AppTheme.accentGreenDark
                  : const Color(0xFFB45309),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (granted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.accentGreenLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
              ),
              child: Text(
                s.granted,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.accentGreenDark,
                ),
              ),
            )
          else
            ElevatedButton(
              onPressed: onFix,
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(s.fixPermission),
            ),
        ],
      ),
    );
  }

  Future<void> _navigateToAddAlarm() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const SetAlarmScreen()),
    );
    if (result == true) {
      _loadAlarms();
    }
  }

  Future<void> _navigateToEditAlarm(AlarmModel alarm) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => SetAlarmScreen(existingAlarm: alarm),
      ),
    );
    if (result == true) {
      _loadAlarms();
    }
  }

  AlarmModel? _getNextUpcomingAlarm() {
    final enabled = _alarms.where((a) => a.isEnabled).toList();
    if (enabled.isEmpty) return null;

    AlarmModel? nextAlarm;
    DateTime? earliestTime;

    for (final alarm in enabled) {
      final alarmTime = DateTimeUtils.getNextAlarmTime(
        alarm.hour,
        alarm.minute,
        alarm.repeatDays,
      );
      if (alarmTime != null &&
          (earliestTime == null || alarmTime.isBefore(earliestTime))) {
        earliestTime = alarmTime;
        nextAlarm = alarm;
      }
    }
    return nextAlarm;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _languageService,
      builder: (context, _) {
        final lang = _languageService.currentLanguage;
        final s = AppStrings.forLanguage(lang);
        final nextAlarm = _getNextUpcomingAlarm();

        final clockDigits = DateTimeUtils.formatTimeDigits12Hour(
          _currentTime.hour,
          _currentTime.minute,
        );
        final clockSeconds =
            _currentTime.second.toString().padLeft(2, '0');
        final clockPeriod = DateTimeUtils.getPeriodLabel(
          _currentTime.hour,
          language: lang,
        );

        return Scaffold(
          backgroundColor: AppTheme.background,
          body: SafeArea(
            child: Column(
              children: [
                // 1. TOP HEADER WITH BRANDING, TOOLS & LANGUAGE TOGGLE
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.spacingL,
                    AppTheme.spacingM,
                    AppTheme.spacingL,
                    AppTheme.spacingS,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          gradient: AppTheme.heroGradient,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusM),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AppTheme.primaryBlue.withValues(alpha: 0.25),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.alarm_on_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.appTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              s.appSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const Icon(
                              Icons.tune_rounded,
                              color: AppTheme.textPrimary,
                              size: 22,
                            ),
                            if (!_permissions.allGranted)
                              Positioned(
                                right: -2,
                                top: -2,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppTheme.warningOrange,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        onPressed: _showToolsAndPermissionsSheet,
                        tooltip: s.systemToolsTooltip,
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.history_rounded,
                          color: AppTheme.primaryBlue,
                          size: 22,
                        ),
                        onPressed: _showWakeHistorySheet,
                        tooltip: s.historyTooltip,
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 4),
                      LanguageSwitchPill(
                        compact: true,
                        currentLanguage: lang,
                        onLanguageChanged: _languageService.setLanguage,
                      ),
                    ],
                  ),
                ),

                // 2. HERO GRADIENT LIVE CLOCK CARD
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spacingL,
                    vertical: AppTheme.spacingS,
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 22,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                    boxShadow: AppTheme.buttonShadow,
                  ),
                  child: Column(
                    children: [
                      Text(
                        DateTimeUtils.getTodayLabel(
                          language: lang,
                          date: _currentTime,
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  clockDigits,
                                  style: AppTheme.clockStyle.copyWith(
                                    color: Colors.white,
                                    fontSize: 52,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  ':$clockSeconds',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusS,
                              ),
                            ),
                            child: Text(
                              clockPeriod,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: nextAlarm != null ? 0.2 : 0.12,
                          ),
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusCircle),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              nextAlarm != null
                                  ? Icons.notifications_active_rounded
                                  : Icons.bedtime_outlined,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                nextAlarm != null
                                    ? s.nextAlarmBanner(
                                        DateTimeUtils.getNextAlarmDescription(
                                          nextAlarm.hour,
                                          nextAlarm.minute,
                                          nextAlarm.repeatDays,
                                          language: lang,
                                          referenceNow: _currentTime,
                                        ),
                                      )
                                    : s.noActiveAlarms,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. PERMISSION HEALTH BANNER (IF ANY CRITICAL PERMISSION IS MISSING)
                if (!_permissions.allGranted)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.spacingL,
                      4,
                      AppTheme.spacingL,
                      4,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppTheme.radiusM),
                      onTap: _showToolsAndPermissionsSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.warningOrangeLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusM),
                          border: Border.all(
                            color: AppTheme.warningOrange.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: Color(0xFFB45309),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                s.permissionsBannerTitle,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                            Text(
                              s.permissionsBannerAction,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 8),

                // 4. SECTION HEADER
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spacingL,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.savedAlarmsHeading,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceVariant,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusCircle),
                        ),
                        child: Text(
                          s.alarmCountBadge(_alarms.length),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 5. ALARMS LIST OR EMPTY STATE
                Expanded(
                  child: _alarms.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTheme.spacingXL,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: const BoxDecoration(
                                    color: AppTheme.surfaceVariant,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.alarm_add_rounded,
                                    size: 42,
                                    color: AppTheme.primaryBlue,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  s.emptyAlarmsTitle,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  s.emptyAlarmsSubtitle,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          itemCount: _alarms.length,
                          itemBuilder: (context, index) {
                            final alarm = _alarms[index];
                            return AlarmCard(
                              alarm: alarm,
                              language: lang,
                              onToggle: (val) => _onToggleAlarm(alarm, val),
                              onTap: () => _navigateToEditAlarm(alarm),
                              onDelete: () => _onDeleteAlarm(alarm),
                            );
                          },
                        ),
                ),

                // 6. PRIVACY COMMITMENT PILL
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spacingL,
                    vertical: 2,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppTheme.radiusCircle),
                    onTap: () => _showPrivacyDialog(s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 12,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            size: 15,
                            color: AppTheme.accentGreenDark,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              s.privacyShort,
                              textAlign: TextAlign.center,
                              style: AppTheme.privacyStyle.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 7. MAIN ACTION BUTTON
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.spacingL,
                    8,
                    AppTheme.spacingL,
                    AppTheme.spacingL,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _navigateToAddAlarm,
                      icon: const Icon(Icons.add_rounded, size: 24),
                      label: Text(
                        s.setAlarmButton,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 17),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusXL),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
