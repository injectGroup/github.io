package com.gudgide.gudgide

import android.app.ActivityOptions
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.util.Log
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
        Log.i(TAG, "AlarmClock fired id=$id")

        // Why: keep CPU awake long enough to show the activity + notification.
        val pm = app.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "gudgide:reminder_alarm",
        )
        wakeLock.acquire(30_000L)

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

            val fullScreen = activityPendingIntent(app, id, launch)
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
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                if (!nm.canUseFullScreenIntent()) {
                    Log.w(TAG, "USE_FULL_SCREEN_INTENT not granted — heads-up only")
                }
            }
            nm.notify(NOTIFICATION_BASE + id, notification)

            // Why: AlarmClock receivers are a privileged start path; still ask
            // Android 14+ for explicit background-activity allowance.
            try {
                startAlarmActivity(app, launch)
            } catch (e: Exception) {
                Log.w(TAG, "startActivity failed: ${e.message}")
            }
        } finally {
            if (wakeLock.isHeld) wakeLock.release()
        }
    }

    private fun activityPendingIntent(
        app: Context,
        id: Int,
        launch: Intent,
    ): PendingIntent {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val options = ActivityOptions.makeBasic().apply {
                pendingIntentBackgroundActivityStartMode =
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
            }
            PendingIntent.getActivity(
                app,
                id,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                options.toBundle(),
            )
        } else {
            PendingIntent.getActivity(
                app,
                id,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }

    private fun startAlarmActivity(app: Context, launch: Intent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val options = ActivityOptions.makeBasic().apply {
                pendingIntentBackgroundActivityStartMode =
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
            }
            app.startActivity(launch, options.toBundle())
        } else {
            app.startActivity(launch)
        }
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        // Why: recreate if an older HIGH channel exists — FSI needs MAX.
        val existing = nm.getNotificationChannel(CHANNEL_ID)
        if (existing != null &&
            existing.importance >= NotificationManager.IMPORTANCE_HIGH
        ) {
            return
        }
        if (existing != null) {
            nm.deleteNotificationChannel(CHANNEL_ID)
        }
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Workspace reminder alarms",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Full-screen Workspace reminder alarms"
            setBypassDnd(true)
            enableVibration(true)
            setSound(null, null)
        }
        nm.createNotificationChannel(channel)
    }

    companion object {
        private const val TAG = "GudgideReminderAlarm"
        private const val CHANNEL_ID = "gudgide_native_alarms_v2"
        private const val NOTIFICATION_BASE = 940000
    }
}
