package com.kashir.kashir_pos

import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.yomia.pos/feedback"
    private var toneGenerator: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        try {
            toneGenerator = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 100)
        } catch (_: Exception) {
            // Audio device unavailable or restricted
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "playSuccess", "scanSuccess" -> {
                    triggerVibration(120)
                    playBeep(ToneGenerator.TONE_PROP_BEEP, 120)
                    result.success(true)
                }
                "playError", "scanError" -> {
                    triggerErrorVibration()
                    playBeep(ToneGenerator.TONE_PROP_NACK, 250)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun playBeep(toneType: Int, durationMs: Int) {
        try {
            if (toneGenerator == null) {
                toneGenerator = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 100)
            }
            toneGenerator?.startTone(toneType, durationMs)
        } catch (_: Exception) {
            try {
                val fallbackGen = ToneGenerator(AudioManager.STREAM_MUSIC, 100)
                fallbackGen.startTone(toneType, durationMs)
            } catch (_: Exception) {}
        }
    }

    private fun triggerVibration(durationMs: Long) {
        try {
            val vibrator = getVibrator()
            vibrator?.let {
                if (it.hasVibrator()) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        it.vibrate(VibrationEffect.createOneShot(durationMs, VibrationEffect.DEFAULT_AMPLITUDE))
                    } else {
                        @Suppress("DEPRECATION")
                        it.vibrate(durationMs)
                    }
                }
            }
        } catch (_: Exception) {}
    }

    private fun triggerErrorVibration() {
        try {
            val vibrator = getVibrator()
            vibrator?.let {
                if (it.hasVibrator()) {
                    val timings = longArrayOf(0, 100, 80, 150)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        it.vibrate(VibrationEffect.createWaveform(timings, -1))
                    } else {
                        @Suppress("DEPRECATION")
                        it.vibrate(timings, -1)
                    }
                }
            }
        } catch (_: Exception) {}
    }

    private fun getVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vibratorManager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            vibratorManager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    override fun onDestroy() {
        toneGenerator?.release()
        toneGenerator = null
        super.onDestroy()
    }
}
