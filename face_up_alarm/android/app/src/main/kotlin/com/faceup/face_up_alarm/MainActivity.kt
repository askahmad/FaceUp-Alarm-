package com.faceup.face_up_alarm

import android.Manifest
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val RINGTONE_CHANNEL = "com.faceup/ringtone"
    private val ALARM_CHANNEL = "com.faceup/alarm_manager"

    private val CAMERA_PERMISSION_REQ = 2001
    private val NOTIFICATION_PERMISSION_REQ = 2002

    private var previewRingtone: Ringtone? = null
    private var alarmMethodChannel: MethodChannel? = null
    private var pendingAlarmId: String? = null
    private var pendingCameraPermissionResult: MethodChannel.Result? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleAlarmIntent(intent)
        if (AlarmForegroundService.isRinging) {
            applyLockScreenFlags(true)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleAlarmIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        val activeId = AlarmForegroundService.activeAlarmId
        if (AlarmForegroundService.isRinging && activeId != null) {
            applyLockScreenFlags(true)
            pendingAlarmId = activeId
            alarmMethodChannel?.invokeMethod("onAlarmTriggered", mapOf("alarmId" to activeId))
        }
    }

    private fun applyLockScreenFlags(enable: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(enable)
            setTurnScreenOn(enable)
            if (enable) {
                try {
                    val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    keyguardManager.requestDismissKeyguard(this, null)
                } catch (_: Exception) {}
            }
        }
        if (enable) {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        } else {
            @Suppress("DEPRECATION")
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
    }

    private fun handleAlarmIntent(intent: Intent?) {
        if (intent == null) return
        if (intent.action == "FACEUP_ALARM_ACTION") {
            val alarmId = intent.getStringExtra("ALARM_ID")
            if (!alarmId.isNullOrEmpty()) {
                pendingAlarmId = alarmId
                applyLockScreenFlags(true)
                alarmMethodChannel?.invokeMethod("onAlarmTriggered", mapOf("alarmId" to alarmId))
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. Ringtone Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, RINGTONE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAvailableRingtones" -> {
                    val tones = listOf(
                        mapOf("id" to "default_alarm", "name" to "Default Alarm", "uri" to ""),
                        mapOf("id" to "system_ringtone", "name" to "Phone Ringtone", "uri" to "type_ringtone"),
                        mapOf("id" to "system_notification", "name" to "Notification Sound", "uri" to "type_notification")
                    )
                    result.success(tones)
                }
                "playPreview" -> {
                    val toneType = call.argument<String>("uri") ?: ""
                    stopPreviewInternal()
                    try {
                        val uri = AlarmForegroundService.resolveRingtoneUri(toneType)
                        previewRingtone = RingtoneManager.getRingtone(this@MainActivity, uri)?.apply {
                            audioAttributes = AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                            play()
                        }
                        result.success(previewRingtone != null)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "stopPreview" -> {
                    stopPreviewInternal()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // 2. Alarm & System Permission Channel
        alarmMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager

                when (call.method) {
                    "scheduleAlarm" -> {
                        val id = call.argument<Int>("id") ?: 0
                        val triggerAtMillis = call.argument<Long>("triggerAtMillis") ?: 0L
                        val alarmIdString = call.argument<String>("alarmIdString") ?: ""
                        val ringtoneUri = call.argument<String>("ringtoneUri") ?: ""
                        val faceMode = call.argument<Boolean>("faceMode") ?: true

                        val success = AlarmScheduler.schedule(
                            this@MainActivity,
                            id,
                            triggerAtMillis,
                            alarmIdString,
                            ringtoneUri,
                            faceMode
                        )
                        result.success(success)
                    }

                    "cancelAlarm" -> {
                        val id = call.argument<Int>("id") ?: 0
                        AlarmScheduler.cancel(this@MainActivity, id)
                        result.success(true)
                    }

                    "stopAlarm" -> {
                        AlarmForegroundService.stopAlarmService(this@MainActivity)
                        pendingAlarmId = null
                        applyLockScreenFlags(false)
                        result.success(true)
                    }

                    "canScheduleExactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            result.success(alarmManager.canScheduleExactAlarms())
                        } else {
                            result.success(true)
                        }
                    }

                    "requestExactAlarmPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "hasCameraPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this@MainActivity,
                            Manifest.permission.CAMERA
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }

                    "requestCameraPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this@MainActivity,
                            Manifest.permission.CAMERA
                        ) == PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            result.success(true)
                        } else {
                            pendingCameraPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this@MainActivity,
                                arrayOf(Manifest.permission.CAMERA),
                                CAMERA_PERMISSION_REQ
                            )
                        }
                    }

                    "areNotificationsEnabled" -> {
                        result.success(NotificationManagerCompat.from(this@MainActivity).areNotificationsEnabled())
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            val granted = ContextCompat.checkSelfPermission(
                                this@MainActivity,
                                Manifest.permission.POST_NOTIFICATIONS
                            ) == PackageManager.PERMISSION_GRANTED
                            if (granted) {
                                result.success(true)
                            } else {
                                pendingNotificationPermissionResult = result
                                ActivityCompat.requestPermissions(
                                    this@MainActivity,
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    NOTIFICATION_PERMISSION_REQ
                                )
                            }
                        } else {
                            result.success(NotificationManagerCompat.from(this@MainActivity).areNotificationsEnabled())
                        }
                    }

                    "openNotificationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "canUseFullScreenIntent" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            result.success(nm.canUseFullScreenIntent())
                        } else {
                            result.success(true)
                        }
                    }

                    "requestFullScreenIntentPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            try {
                                val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "getActiveRingingAlarmId" -> {
                        val id = if (AlarmForegroundService.isRinging) {
                            AlarmForegroundService.activeAlarmId ?: pendingAlarmId
                        } else {
                            pendingAlarmId
                        }
                        result.success(id)
                    }

                    else -> result.notImplemented()
                }
            }
        }

        // Listen to live foreground alarm service events
        AlarmEventBridge.setListener { alarmId ->
            pendingAlarmId = alarmId
            applyLockScreenFlags(true)
            alarmMethodChannel?.invokeMethod("onAlarmTriggered", mapOf("alarmId" to alarmId))
        }

        // If cold-started from alarm intent or while alarm is ringing, inform Flutter
        val initialAlarmId = pendingAlarmId
            ?: if (AlarmForegroundService.isRinging) AlarmForegroundService.activeAlarmId else null
        initialAlarmId?.let { id ->
            pendingAlarmId = id
            applyLockScreenFlags(true)
            alarmMethodChannel?.invokeMethod("onAlarmTriggered", mapOf("alarmId" to id))
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            CAMERA_PERMISSION_REQ -> {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                pendingCameraPermissionResult?.success(granted)
                pendingCameraPermissionResult = null
            }
            NOTIFICATION_PERMISSION_REQ -> {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                pendingNotificationPermissionResult?.success(granted)
                pendingNotificationPermissionResult = null
            }
        }
    }

    private fun stopPreviewInternal() {
        try {
            previewRingtone?.let {
                if (it.isPlaying) it.stop()
            }
        } catch (_: Exception) {}
        previewRingtone = null
    }

    override fun onDestroy() {
        AlarmEventBridge.setListener(null)
        stopPreviewInternal()
        super.onDestroy()
    }
}
