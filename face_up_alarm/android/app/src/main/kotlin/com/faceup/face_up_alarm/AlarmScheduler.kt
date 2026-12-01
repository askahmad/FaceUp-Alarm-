package com.faceup.face_up_alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * AlarmScheduler
 *
 * Shared helper for scheduling, rescheduling, and restoring alarms in Android OS,
 * plus resolving ringtone URIs consistently for previews and ringing playback.
 */
object AlarmScheduler {

    private const val PREFS_NAME = "FlutterSharedPreferences"
    private const val KEY_ALARMS = "flutter.alarms"
    private const val KEY_LANGUAGE = "flutter.app_language"

    fun getSavedLanguage(context: Context): String {
        return try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.getString(KEY_LANGUAGE, "en") ?: "en"
        } catch (_: Exception) {
            "en"
        }
    }

    fun resolveRingtoneUri(context: Context, ringtoneUriString: String): Uri? {
        return try {
            when (ringtoneUriString) {
                "", "type_alarm" ->
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)

                "type_ringtone" ->
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)

                "type_notification" ->
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)

                else -> Uri.parse(ringtoneUriString)
            }
        } catch (_: Exception) {
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        }
    }

    /**
     * Schedule a single alarm with AlarmManager
     */
    fun schedule(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        alarmIdString: String,
        ringtoneUri: String,
        faceMode: Boolean
    ): Boolean {
        if (triggerAtMillis <= System.currentTimeMillis()) {
            return false
        }

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val intent = Intent(context, AlarmBroadcastReceiver::class.java).apply {
            action = "FACEUP_ALARM_TRIGGER"
            putExtra(AlarmForegroundService.EXTRA_ALARM_ID, alarmIdString)
            putExtra(AlarmForegroundService.EXTRA_RINGTONE_URI, ringtoneUri)
            putExtra(AlarmForegroundService.EXTRA_FACE_MODE, faceMode)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val showIntent = Intent(context, MainActivity::class.java).apply {
            action = "FACEUP_ALARM_ACTION"
            putExtra("ALARM_ID", alarmIdString)
        }
        val showPendingIntent = PendingIntent.getActivity(
            context,
            id,
            showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return try {
            val clockInfo = AlarmManager.AlarmClockInfo(triggerAtMillis, showPendingIntent)
            alarmManager.setAlarmClock(clockInfo, pendingIntent)
            true
        } catch (_: SecurityException) {
            tryFallbackExactOrInexact(alarmManager, triggerAtMillis, pendingIntent)
        } catch (_: Exception) {
            tryFallbackExactOrInexact(alarmManager, triggerAtMillis, pendingIntent)
        }
    }

    private fun tryFallbackExactOrInexact(
        alarmManager: AlarmManager,
        triggerAtMillis: Long,
        pendingIntent: PendingIntent
    ): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                !alarmManager.canScheduleExactAlarms()
            ) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Cancel an alarm
     */
    fun cancel(context: Context, id: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmBroadcastReceiver::class.java).apply {
            action = "FACEUP_ALARM_TRIGGER"
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    /**
     * Reschedule the next occurrence if this triggered alarm is a repeating alarm.
     */
    fun rescheduleIfRepeating(context: Context, alarmIdString: String) {
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val alarmsJsonString = prefs.getString(KEY_ALARMS, null) ?: return
            val alarmsArray = JSONArray(alarmsJsonString)

            for (i in 0 until alarmsArray.length()) {
                val alarmObj = alarmsArray.getJSONObject(i)
                if (alarmObj.optString("id", "") == alarmIdString) {
                    val isEnabled = alarmObj.optBoolean("isEnabled", true)
                    if (!isEnabled) return
                    val daysArray = alarmObj.optJSONArray("repeatDays") ?: return
                    if (daysArray.length() == 0) return

                    scheduleAlarmFromJson(context, alarmObj)
                    return
                }
            }
        } catch (_: Exception) {}
    }

    /**
     * Restore all enabled alarms from SharedPreferences after reboot or time change
     */
    fun restoreAllAlarms(context: Context): Int {
        var restoredCount = 0
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val alarmsJsonString = prefs.getString(KEY_ALARMS, null) ?: return 0
            val alarmsArray = JSONArray(alarmsJsonString)

            for (i in 0 until alarmsArray.length()) {
                val alarmObj = alarmsArray.getJSONObject(i)
                val isEnabled = alarmObj.optBoolean("isEnabled", true)
                if (!isEnabled) continue
                if (scheduleAlarmFromJson(context, alarmObj)) {
                    restoredCount++
                }
            }
        } catch (_: Exception) {}
        return restoredCount
    }

    private fun scheduleAlarmFromJson(context: Context, alarmObj: JSONObject): Boolean {
        val now = System.currentTimeMillis()
        val idString = alarmObj.optString("id", "")
        val hour = alarmObj.optInt("hour", 7)
        val minute = alarmObj.optInt("minute", 0)
        val ringtoneUri = alarmObj.optString("ringtoneUri", "")
        val faceMode = alarmObj.optBoolean("faceMode", true)
        val createdAt = alarmObj.optLong("createdAt", now)

        val repeatDays = mutableListOf<Int>()
        val daysArray = alarmObj.optJSONArray("repeatDays")
        if (daysArray != null) {
            for (j in 0 until daysArray.length()) {
                repeatDays.add(daysArray.getInt(j))
            }
        }

        val nextMillis = calculateNextAlarmMillis(hour, minute, repeatDays) ?: return false
        if (nextMillis <= now) return false

        val intId = resolveAndroidAlarmId(idString, createdAt)
        return schedule(context, intId, nextMillis, idString, ringtoneUri, faceMode)
    }

    private fun resolveAndroidAlarmId(idString: String, createdAt: Long): Int {
        val parts = idString.split("_")
        if (parts.size >= 2) {
            val parsed = parts.last().toLongOrNull()
            if (parsed != null && parsed > 0) {
                return (parsed % 2147483647L).toInt()
            }
        }
        return if (createdAt > 0) {
            (createdAt % 2147483647L).toInt()
        } else {
            kotlin.math.abs(idString.hashCode()) % 2147483647
        }
    }

    private fun calculateNextAlarmMillis(hour: Int, minute: Int, repeatDays: List<Int>): Long? {
        val now = Calendar.getInstance()

        if (repeatDays.isEmpty()) {
            val target = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (target.after(now)) {
                return target.timeInMillis
            }
            target.add(Calendar.DAY_OF_YEAR, 1)
            return target.timeInMillis
        }

        for (i in 0..7) {
            val candidate = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, i)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val dayOfWeek = candidate.get(Calendar.DAY_OF_WEEK) // 1=Sun..7=Sat
            if (repeatDays.contains(dayOfWeek) && candidate.after(now)) {
                return candidate.timeInMillis
            }
        }

        return null
    }
}
