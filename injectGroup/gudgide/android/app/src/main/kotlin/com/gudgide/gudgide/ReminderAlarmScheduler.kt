package com.gudgide.gudgide

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Schedules Workspace reminder alarms with [AlarmManager.setAlarmClock].
 *
 * Why: setAlarmClock is the user-visible alarm API (same class as Clock /
 * Muslim Pro). Full-screen intent notifications alone often degrade to a
 * heads-up chip when the phone is unlocked; AlarmClock + FSI is the supported
 * path to take over the screen.
 */
object ReminderAlarmScheduler {
    const val ACTION = "com.gudgide.gudgide.ACTION_REMINDER_ALARM"
    const val EXTRA_ID = "alarm_id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"
    const val EXTRA_PAYLOAD = "payload"
    const val PREFS = "gudgide_reminder_alarms"
    const val PREF_PENDING_PAYLOAD = "pending_payload"
    const val PREF_PENDING_TITLE = "pending_title"
    const val PREF_PENDING_BODY = "pending_body"

    fun schedule(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        title: String,
        body: String,
        payload: String,
    ) {
        val app = context.applicationContext
        val am = app.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val operation = pendingBroadcast(app, id, title, body, payload)
        val show = PendingIntent.getActivity(
            app,
            id,
            Intent(app, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val info = AlarmManager.AlarmClockInfo(triggerAtMillis, show)
        am.setAlarmClock(info, operation)
    }

    fun cancel(context: Context, id: Int) {
        val app = context.applicationContext
        val am = app.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pendingBroadcast(app, id, "", "", ""))
    }

    fun cancelRange(context: Context, fromId: Int, toIdInclusive: Int) {
        for (id in fromId..toIdInclusive) {
            cancel(context, id)
        }
    }

    /**
     * Clears FSI / alarm notifications once the in-app swipe UI owns the ring.
     * Why: unlocked heads-up must not stay beside ReminderAlarmScreen.
     */
    fun dismissActiveChrome(context: Context, fromId: Int = 1, toId: Int = 40) {
        val app = context.applicationContext
        val nm = app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        for (id in fromId..toId) {
            nm.cancel(NOTIFICATION_BASE + id)
        }
    }

    // Keep in sync with ReminderAlarmReceiver.NOTIFICATION_BASE.
    private const val NOTIFICATION_BASE = 940000

    fun storePending(
        context: Context,
        title: String,
        body: String,
        payload: String,
    ) {
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(PREF_PENDING_PAYLOAD, payload)
            .putString(PREF_PENDING_TITLE, title)
            .putString(PREF_PENDING_BODY, body)
            .apply()
    }

    fun takePending(context: Context): Map<String, String>? {
        val prefs = context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val payload = prefs.getString(PREF_PENDING_PAYLOAD, null) ?: return null
        val title = prefs.getString(PREF_PENDING_TITLE, "") ?: ""
        val body = prefs.getString(PREF_PENDING_BODY, "") ?: ""
        prefs.edit()
            .remove(PREF_PENDING_PAYLOAD)
            .remove(PREF_PENDING_TITLE)
            .remove(PREF_PENDING_BODY)
            .apply()
        return mapOf(
            "payload" to payload,
            "title" to title,
            "body" to body,
        )
    }

    private fun pendingBroadcast(
        context: Context,
        id: Int,
        title: String,
        body: String,
        payload: String,
    ): PendingIntent {
        val intent = Intent(context, ReminderAlarmReceiver::class.java).apply {
            action = ACTION
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_PAYLOAD, payload)
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
