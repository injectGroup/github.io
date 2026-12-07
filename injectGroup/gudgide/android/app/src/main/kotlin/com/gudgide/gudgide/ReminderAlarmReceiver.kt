package com.gudgide.gudgide

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat

/**
 * Fires when a Workspace [AlarmManager.setAlarmClock] elapses.
 *
 * Posts a max-importance full-screen-intent notification and brings
 * [MainActivity] forward so Flutter can show the swipe-to-open alarm UI —
 * the Muslim Pro / Clock pattern on Android.
 */
class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != ReminderAlarmScheduler.ACTION) return
        val app = context.applicationContext
        val id = intent.getIntExtra(ReminderAlarmScheduler.EXTRA_ID, 1)
        val title = intent.getStringExtra(ReminderAlarmScheduler.EXTRA_TITLE)
            ?: "gudgide reminder"
        val body = intent.getStringExtra(ReminderAlarmScheduler.EXTRA_BODY) ?: ""
        val payload = intent.getStringExtra(ReminderAlarmScheduler.EXTRA_PAYLOAD)
            ?: return

        ReminderAlarmScheduler.storePending(app, title, body, payload)

        // Why: keep CPU awake long enough to show the activity + notification.
        val pm = app.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "gudgide:reminder_alarm",
        )
        wakeLock.acquire(15_000L)

        try {
            ensureChannel(app)
            val launch = Intent(app, MainActivity::class.java).apply {
                action = ReminderAlarmScheduler.ACTION
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                putExtra("gudgide_full_screen_alarm", true)
                putExtra(ReminderAlarmScheduler.EXTRA_ID, id)
                putExtra(ReminderAlarmScheduler.EXTRA_TITLE, title)
                putExtra(ReminderAlarmScheduler.EXTRA_BODY, body)
                putExtra(ReminderAlarmScheduler.EXTRA_PAYLOAD, payload)
            }
            val fullScreen = PendingIntent.getActivity(
                app,
                id,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val notification = NotificationCompat.Builder(app, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .setAutoCancel(false)
                .setContentIntent(fullScreen)
                .setFullScreenIntent(fullScreen, true)
                .build()

            val nm = app.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager
            nm.notify(NOTIFICATION_BASE + id, notification)

            // Why: when unlocked, FSI often only heads-up — still request the
            // activity; AlarmClock receivers are a privileged start path.
            try {
                app.startActivity(launch)
            } catch (_: Exception) {
                // FSI pending intent remains the fallback.
            }
        } finally {
            if (wakeLock.isHeld) wakeLock.release()
        }
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        val existing = nm.getNotificationChannel(CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Workspace reminder alarms",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Full-screen Workspace reminder alarms"
            setBypassDnd(true)
            enableVibration(true)
        }
        nm.createNotificationChannel(channel)
    }

    companion object {
        private const val CHANNEL_ID = "gudgide_native_alarms"
        private const val NOTIFICATION_BASE = 940000
    }
}
