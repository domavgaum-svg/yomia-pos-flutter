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
            toneGenerator = ToneGenerator(AudioManager.STREAM_MUSIC, 85)
        } catch (_: Exception) {
            // Audio device unavailable or restricted
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "playSuccess", "scanSuccess" -> {
                    triggerVibration(longArrayOf(0, 100), intArrayOf(0, 255))
                    try {
                        if (toneGenerator == null) {
                            toneGenerator = ToneGenerator(AudioManager.STREAM_MUSIC, 95)
                        }
                        toneGenerator?.startTone(ToneGenerator.TONE_PROP_BEEP, 120)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "playError", "scanError" -> {
                    triggerVibration(longArrayOf(0, 100, 80, 150), intArrayOf(0, 255, 0, 255))
                    try {
                        if (toneGenerator == null) {
                            toneGenerator = ToneGenerator(AudioManager.STREAM_MUSIC, 95)
                        }
                        toneGenerator?.startTone(ToneGenerator.TONE_PROP_NACK, 220)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun triggerVibration(timings: LongArray, amplitudes: IntArray) {
        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vibratorManager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vibratorManager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }

            vibrator?.let {
                if (it.hasVibrator()) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        if (it.hasAmplitudeControl() && timings.size == amplitudes.size) {
                            it.vibrate(VibrationEffect.createWaveform(timings, amplitudes, -1))
                        } else {
                            it.vibrate(VibrationEffect.createWaveform(timings, -1))
                        }
                    } else {
                        @Suppress("DEPRECATION")
                        it.vibrate(timings, -1)
                    }
                }
            }
        } catch (_: Exception) {
            // Ignore vibration exceptions
        }
    }

    override fun onDestroy() {
        toneGenerator?.release()
        toneGenerator = null
        super.onDestroy()
    }
}
