package com.gudgide.gudgide

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val alarmChannel = "gudgide/reminder_alarm"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyLockScreenFlags()
        stashAlarmIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        applyLockScreenFlags()
        stashAlarmIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            alarmChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestAuthorization" -> {
                    // Why: Dart calls this after notification consent; Android
                    // exact/FSI are requested separately via the plugin.
                    result.success(true)
                }
                "authorizationState" -> {
                    result.success("authorized")
                }
                "schedule" -> {
                    val id = call.argument<Int>("id")
                    val triggerAtMillis = call.argument<Number>("triggerAtMillis")
                        ?.toLong()
                    val title = call.argument<String>("title") ?: "gudgide reminder"
                    val body = call.argument<String>("body") ?: ""
                    val payload = call.argument<String>("payload") ?: ""
                    if (id == null || triggerAtMillis == null) {
                        result.error("bad_args", "id and triggerAtMillis required", null)
                        return@setMethodCallHandler
                    }
                    ReminderAlarmScheduler.schedule(
                        this,
                        id,
                        triggerAtMillis,
                        title,
                        body,
                        payload,
                    )
                    result.success(true)
                }
                "cancel" -> {
                    val id = call.argument<Int>("id")
                    if (id == null) {
                        result.error("bad_args", "id required", null)
                        return@setMethodCallHandler
                    }
                    ReminderAlarmScheduler.cancel(this, id)
                    result.success(true)
                }
                "cancelRange" -> {
                    val fromId = call.argument<Int>("fromId") ?: 1
                    val toId = call.argument<Int>("toId") ?: 40
                    ReminderAlarmScheduler.cancelRange(this, fromId, toId)
                    result.success(true)
                }
                "takePending" -> {
                    // Why: FSI notification must clear as Flutter takes the swipe UI.
                    ReminderAlarmScheduler.dismissActiveChrome(this)
                    result.success(ReminderAlarmScheduler.takePending(this))
                }
                "stopActive" -> {
                    ReminderAlarmScheduler.dismissActiveChrome(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun applyLockScreenFlags() {
        // Why: Muslim Pro–style — show over lock screen and wake the display.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        @Suppress("DEPRECATION")
        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_ALLOW_LOCK_WHILE_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD,
        )
    }

    private fun stashAlarmIntent(intent: Intent?) {
        if (intent == null) return
        val isAlarm = intent.getBooleanExtra("gudgide_full_screen_alarm", false) ||
            intent.action == ReminderAlarmScheduler.ACTION
        if (!isAlarm) return
        val payload = intent.getStringExtra(ReminderAlarmScheduler.EXTRA_PAYLOAD)
            ?: return
        val title = intent.getStringExtra(ReminderAlarmScheduler.EXTRA_TITLE)
            ?: "gudgide reminder"
        val body = intent.getStringExtra(ReminderAlarmScheduler.EXTRA_BODY) ?: ""
        ReminderAlarmScheduler.storePending(this, title, body, payload)
    }
}
