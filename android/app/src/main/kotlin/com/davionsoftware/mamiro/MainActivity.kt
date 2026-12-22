package com.davionsoftware.mamiro

import android.app.NotificationManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val tone by lazy { ForegroundAlarmTone(this) }
    private var resumed = false

    override fun onResume() {
        super.onResume()
        resumed = true
    }

    override fun onPause() {
        resumed = false
        tone.stop()
        super.onPause()
    }

    @Suppress("DEPRECATION")
    private fun setAlarmVisible(visible: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(visible)
            setTurnScreenOn(visible)
        } else {
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (visible) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "mamiro/alarm_tone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> if (resumed) {
                        try {
                            tone.play()
                        } catch (error: RuntimeException) {
                            tone.stop()
                            result.error("alarm_tone", error.message, null)
                            return@setMethodCallHandler
                        }
                    }
                    "stop" -> tone.stop()
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
        MethodChannel(messenger, "mamiro/alarm_access")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canUseFullScreenIntent" -> result.success(
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
                        } else null
                    )
                    "dismissDelivered" -> {
                        // Cancel only the notification, never its AlarmManager repeat.
                        val manager = getSystemService(NotificationManager::class.java)
                        call.arguments<List<Int>>()?.forEach { manager.cancel(it) }
                        result.success(null)
                    }
                    "setAlarmVisible" -> {
                        setAlarmVisible(call.arguments == true)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
