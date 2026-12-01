package com.faceup.face_up_alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

/**
 * AlarmBroadcastReceiver
 *
 * Triggered by Android AlarmManager when an alarm reaches its scheduled time.
 * Starts AlarmForegroundService and schedules the next occurrence if repeating.
 */
class AlarmBroadcastReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val alarmId = intent.getStringExtra(AlarmForegroundService.EXTRA_ALARM_ID) ?: "unknown_alarm"
        val ringtoneUri = intent.getStringExtra(AlarmForegroundService.EXTRA_RINGTONE_URI) ?: ""
        val faceMode = intent.getBooleanExtra(AlarmForegroundService.EXTRA_FACE_MODE, true)

        val serviceIntent = Intent(context, AlarmForegroundService::class.java).apply {
            putExtra(AlarmForegroundService.EXTRA_ALARM_ID, alarmId)
            putExtra(AlarmForegroundService.EXTRA_RINGTONE_URI, ringtoneUri)
            putExtra(AlarmForegroundService.EXTRA_FACE_MODE, faceMode)
        }

        try {
            ContextCompat.startForegroundService(context, serviceIntent)
        } catch (_: Exception) {
            try {
                context.startService(serviceIntent)
            } catch (_: Exception) {}
        }

        // Schedule the next occurrence immediately if this is a repeating alarm
        AlarmScheduler.rescheduleIfRepeating(context, alarmId)
    }
}
