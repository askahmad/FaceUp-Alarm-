package com.faceup.face_up_alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat

/**
 * In-process bridge so an active MainActivity immediately receives
 * alarm trigger events even when the app is already in the foreground.
 */
object AlarmEventBridge {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var listener: ((String) -> Unit)? = null

    fun setListener(callback: ((String) -> Unit)?) {
        listener = callback
    }

    fun notifyTriggered(alarmId: String) {
        mainHandler.post {
            listener?.invoke(alarmId)
        }
    }
}

/**
 * AlarmForegroundService
 *
 * Runs as a high-priority mediaPlayback foreground service when an alarm triggers:
 * 1. Acquires wake lock
 * 2. Shows localized full-screen intent notification (Urdu or English)
 * 3. Plays looping ringtone on STREAM_ALARM
 * 4. Starts alarm vibration pattern
 * 5. Notifies MainActivity immediately if running
 */
class AlarmForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "faceup_alarm_high_priority_channel"
        const val CHANNEL_NAME = "FaceUp Alarm Ringing"
        const val NOTIFICATION_ID = 1001

        const val EXTRA_ALARM_ID = "extra_alarm_id"
        const val EXTRA_RINGTONE_URI = "extra_ringtone_uri"
        const val EXTRA_FACE_MODE = "extra_face_mode"
        const val ACTION_STOP_ALARM = "STOP_ALARM"

        @Volatile
        var isRinging = false
            private set

        @Volatile
        var activeAlarmId: String? = null
            private set

        fun resolveRingtoneUri(toneTypeOrUri: String): Uri {
            return when (toneTypeOrUri) {
                "", "type_alarm", "default_alarm" ->
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                "type_ringtone", "system_ringtone" ->
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                "type_notification", "system_notification" ->
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                else -> try {
                    Uri.parse(toneTypeOrUri)
                } catch (_: Exception) {
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                }
            }
        }

        fun stopAlarmService(context: Context) {
            isRinging = false
            activeAlarmId = null
            try {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.cancel(NOTIFICATION_ID)
            } catch (_: Exception) {}

            try {
                val stopIntent = Intent(context, AlarmForegroundService::class.java).apply {
                    action = ACTION_STOP_ALARM
                }
                context.stopService(stopIntent)
            } catch (_: Exception) {}
        }
    }

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioFocusRequest: AudioFocusRequest? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action

        if (action == ACTION_STOP_ALARM) {
            stopSelfAndCleanup()
            return START_NOT_STICKY
        }

        val alarmId = intent?.getStringExtra(EXTRA_ALARM_ID) ?: "unknown_alarm"
        val ringtoneUriString = intent?.getStringExtra(EXTRA_RINGTONE_URI) ?: ""
        val faceMode = intent?.getBooleanExtra(EXTRA_FACE_MODE, true) ?: true

        // Clean up any previous playback if another alarm triggers back-to-back
        stopMediaAndVibration()

        activeAlarmId = alarmId
        isRinging = true

        acquireWakeLock()

        val notification = buildAlarmNotification(alarmId, faceMode)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        startRingtone(ringtoneUriString)
        startVibration()

        // Immediately notify Flutter UI if MainActivity is already alive
        AlarmEventBridge.notifyTriggered(alarmId)

        return START_STICKY
    }

    private fun isUrduLanguageSelected(): Boolean {
        return try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            prefs.getString("flutter.app_language", "en") == "ur"
        } catch (_: Exception) {
            false
        }
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            @Suppress("DEPRECATION")
            val flags = PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                PowerManager.ACQUIRE_CAUSES_WAKEUP or
                PowerManager.ON_AFTER_RELEASE

            wakeLock = powerManager.newWakeLock(flags, "FaceUpAlarm::AlarmWakeLock")
            wakeLock?.acquire(10 * 60 * 1000L)
        } catch (_: Exception) {}
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val audioAttributes = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_ALARM)
                .build()

            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "FaceUp Alarm ringing notification"
                enableLights(true)
                enableVibration(true)
                setSound(null, audioAttributes)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setBypassDnd(true)
            }

            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildAlarmNotification(alarmId: String, faceMode: Boolean): Notification {
        val fullScreenIntent = Intent(this, MainActivity::class.java).apply {
            action = "FACEUP_ALARM_ACTION"
            putExtra("ALARM_ID", alarmId)
            putExtra("FACE_MODE", faceMode)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            alarmId.hashCode(),
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val isUrdu = isUrduLanguageSelected()
        val title = if (isUrdu) {
            if (faceMode) "اٹھ جائیں! اپنا چہرہ دکھائیں" else "الارم بج رہا ہے!"
        } else {
            if (faceMode) "Wake Up! Show Your Face" else "Alarm Ringing!"
        }
        val body = if (isUrdu) {
            if (faceMode) {
                "الارم بند کرنے کے لیے چہرے کی تصدیق مکمل کریں"
            } else {
                "الارم بند کرنے کے لیے ٹیپ کریں"
            }
        } else {
            if (faceMode) {
                "Complete face verification to dismiss alarm"
            } else {
                "Tap to dismiss alarm"
            }
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun startRingtone(ringtoneUriString: String) {
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val currentVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            if (currentVol < (maxVol * 0.7).toInt()) {
                audioManager.setStreamVolume(
                    AudioManager.STREAM_ALARM,
                    (maxVol * 0.85).toInt(),
                    0
                )
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .build()
                audioFocusRequest = focusRequest
                audioManager.requestAudioFocus(focusRequest)
            }

            val uri = resolveRingtoneUri(ringtoneUriString)

            mediaPlayer = MediaPlayer().apply {
                setDataSource(this@AlarmForegroundService, uri)
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                isLooping = true
                prepare()
                start()
            }
        } catch (_: Exception) {
            try {
                val fallbackUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                mediaPlayer = MediaPlayer().apply {
                    setDataSource(this@AlarmForegroundService, fallbackUri)
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    isLooping = true
                    prepare()
                    start()
                }
            } catch (_: Exception) {}
        }
    }

    private fun startVibration() {
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }

            val pattern = longArrayOf(0, 800, 400, 800, 400, 800)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = VibrationEffect.createWaveform(pattern, 0)
                vibrator?.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(pattern, 0)
            }
        } catch (_: Exception) {}
    }

    private fun stopMediaAndVibration() {
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Exception) {}
        mediaPlayer = null

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest?.let { req ->
                    val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    audioManager.abandonAudioFocusRequest(req)
                }
            }
        } catch (_: Exception) {}
        audioFocusRequest = null

        try {
            vibrator?.cancel()
        } catch (_: Exception) {}
        vibrator = null
    }

    private fun stopSelfAndCleanup() {
        isRinging = false
        activeAlarmId = null

        stopMediaAndVibration()

        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}
        wakeLock = null

        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {}
        stopSelf()
    }

    override fun onDestroy() {
        isRinging = false
        activeAlarmId = null
        stopMediaAndVibration()
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}
        wakeLock = null
        super.onDestroy()
    }
}
