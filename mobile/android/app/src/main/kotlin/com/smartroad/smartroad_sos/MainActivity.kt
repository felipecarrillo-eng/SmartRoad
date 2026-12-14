package com.smartroad.smartroad_sos

import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val alarmHandler = Handler(Looper.getMainLooper())
    private var toneGenerator: ToneGenerator? = null
    private var alarmRunning = false

    private val alarmTone = object : Runnable {
        override fun run() {
            val generator = toneGenerator ?: return
            generator.startTone(ToneGenerator.TONE_PROP_BEEP2, 650)
            if (alarmRunning) alarmHandler.postDelayed(this, 1000)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smartroad/alarm")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        startAlarm()
                        result.success(null)
                    }
                    "stop" -> {
                        stopAlarm()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startAlarm() {
        if (alarmRunning) return
        toneGenerator = ToneGenerator(AudioManager.STREAM_ALARM, ToneGenerator.MAX_VOLUME)
        alarmRunning = true
        alarmTone.run()
    }

    private fun stopAlarm() {
        alarmRunning = false
        alarmHandler.removeCallbacks(alarmTone)
        toneGenerator?.stopTone()
        toneGenerator?.release()
        toneGenerator = null
    }

    override fun onDestroy() {
        stopAlarm()
        super.onDestroy()
    }
}
