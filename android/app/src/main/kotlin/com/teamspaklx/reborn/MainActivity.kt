package com.teamspaklx.reborn

import android.app.UiModeManager
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.HapticFeedbackConstants
import androidx.appcompat.app.AppCompatDelegate
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// local_auth(Face ID·지문·기기 암호)가 FragmentActivity를 요구해서 FlutterFragmentActivity를 쓴다.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "reborn/theme_mode")
            .setMethodCallHandler { call, result ->
                if (call.method == "setThemeMode") {
                    val mode = call.arguments as? String
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        // 다음 실행에서 OS가 시작 화면을 그리기 전에 모드를 알 수 있도록 영속화한다.
                        // AUTO는 앱별 강제를 해제해 기기 설정을 따르게 한다.
                        val nightMode = when (mode) {
                            "dark" -> UiModeManager.MODE_NIGHT_YES
                            "light" -> UiModeManager.MODE_NIGHT_NO
                            else -> UiModeManager.MODE_NIGHT_AUTO
                        }
                        getSystemService(UiModeManager::class.java)
                            .setApplicationNightMode(nightMode)
                    } else {
                        AppCompatDelegate.setDefaultNightMode(
                            when (mode) {
                                "dark" -> AppCompatDelegate.MODE_NIGHT_YES
                                "light" -> AppCompatDelegate.MODE_NIGHT_NO
                                else -> AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM
                            },
                        )
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // 앱 잠금이 켜져 있으면 최근 앱(앱 전환) 화면에 기록 미리보기를 남기지 않는다(Android 13+).
        // 그보다 낮은 버전은 Flutter 쪽 로고 덮개로 가린다. Dart: lib/core/platform/device_auth_service.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "reborn/app_lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setRecentsPreviewHidden" -> {
                        val hidden = call.arguments as? Boolean ?: false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            setRecentsScreenshotEnabled(!hidden)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // 햅틱. Flutter 기본 HapticFeedback은 View.performHapticFeedback(CLOCK_TICK·VIRTUAL_KEY)을 써서
        // 기기에 따라(특히 삼성) 거의 느껴지지 않는다. 기기 제조사가 맞춰 둔 기본 효과(틱·클릭)를 직접 재생한다.
        // Dart: lib/core/platform/android_haptics.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "reborn/haptics")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "selection" -> { playHaptic(Haptic.SELECTION); result.success(null) }
                    "tap" -> { playHaptic(Haptic.TAP); result.success(null) }
                    "error" -> { playHaptic(Haptic.ERROR); result.success(null) }
                    "intensity" -> {
                        val level = (call.argument<Int>("level") ?: 1).coerceIn(1, 5)
                        playIntensity(level)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// 햅틱 종류: 선택이 바뀜(가벼운 틱), 버튼 누름(클릭), 막힌 동작(더블 클릭).
    private enum class Haptic { SELECTION, TAP, ERROR }

    /// 사용자가 시스템 설정에서 터치 진동을 끄면 따른다(Android 13+는 USAGE_TOUCH가 그 설정을 본다).
    private fun playHaptic(kind: Haptic) {
        val vibrator = vibrator()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && vibrator?.hasVibrator() == true) {
            val effect = VibrationEffect.createPredefined(
                when (kind) {
                    Haptic.SELECTION -> VibrationEffect.EFFECT_TICK
                    Haptic.TAP -> VibrationEffect.EFFECT_CLICK
                    Haptic.ERROR -> VibrationEffect.EFFECT_DOUBLE_CLICK
                },
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                vibrator.vibrate(
                    effect,
                    VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH),
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(
                    effect,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
            }
            return
        }
        // Android 9 이하이거나 진동 장치를 못 찾으면 화면(View)의 햅틱으로.
        window.decorView.performHapticFeedback(
            when (kind) {
                Haptic.SELECTION -> HapticFeedbackConstants.CLOCK_TICK
                Haptic.TAP -> HapticFeedbackConstants.VIRTUAL_KEY
                Haptic.ERROR -> HapticFeedbackConstants.LONG_PRESS
            },
        )
    }

    /// 감정 강도(1~5단계) 햅틱: 단계가 높을수록 세게. 5단계는 두 번 친다(압도됨).
    /// Android 11+에서 기기가 지원하면 클릭 원형(primitive)의 세기(scale)로 고르고,
    /// 아니면 진동 세기(amplitude) 조절, 그것도 안 되면 기기 기본 효과(틱·클릭·묵직한 클릭)로 고른다.
    private fun playIntensity(level: Int) {
        val vibrator = vibrator()
        if (vibrator == null || !vibrator.hasVibrator()) {
            window.decorView.performHapticFeedback(
                if (level <= 2) HapticFeedbackConstants.CLOCK_TICK
                else HapticFeedbackConstants.LONG_PRESS,
            )
            return
        }
        val hits = if (level == 5) 2 else 1
        val effect: VibrationEffect = when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                vibrator.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_CLICK) -> {
                val scale = floatArrayOf(0.25f, 0.45f, 0.65f, 0.85f, 1f)[level - 1]
                val composition = VibrationEffect.startComposition()
                repeat(hits) { i ->
                    composition.addPrimitive(
                        VibrationEffect.Composition.PRIMITIVE_CLICK,
                        scale,
                        if (i == 0) 0 else INTENSITY_SECOND_HIT_GAP_MS,
                    )
                }
                composition.compose()
            }
            vibrator.hasAmplitudeControl() -> {
                val amplitude = intArrayOf(60, 110, 160, 215, 255)[level - 1]
                val duration = intArrayOf(12, 16, 22, 28, 30)[level - 1].toLong()
                if (hits == 1) {
                    VibrationEffect.createOneShot(duration, amplitude)
                } else {
                    VibrationEffect.createWaveform(
                        longArrayOf(0, duration, INTENSITY_SECOND_HIT_GAP_MS.toLong(), duration),
                        intArrayOf(0, amplitude, 0, amplitude),
                        -1,
                    )
                }
            }
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> VibrationEffect.createPredefined(
                when (level) {
                    1, 2 -> VibrationEffect.EFFECT_TICK
                    3 -> VibrationEffect.EFFECT_CLICK
                    4 -> VibrationEffect.EFFECT_HEAVY_CLICK
                    else -> VibrationEffect.EFFECT_DOUBLE_CLICK
                },
            )
            else -> VibrationEffect.createOneShot(10L * level, VibrationEffect.DEFAULT_AMPLITUDE)
        }
        vibrateAsTouch(vibrator, effect)
    }

    /// 사용자가 시스템 설정에서 터치 진동을 끄면 따른다(Android 13+는 USAGE_TOUCH가 그 설정을 본다).
    private fun vibrateAsTouch(vibrator: Vibrator, effect: VibrationEffect) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH),
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(
                effect,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
    }

    private fun vibrator(): Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Vibrator::class.java)
        }

    private companion object {
        /// 5단계(압도됨)의 두 번째 진동까지 간격. Dart `AppHaptics._secondHitGap`과 같게.
        const val INTENSITY_SECOND_HIT_GAP_MS = 90
    }
}
