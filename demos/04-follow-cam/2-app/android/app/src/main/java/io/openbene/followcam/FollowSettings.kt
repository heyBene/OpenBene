package io.openbene.followcam

import android.content.Context

/** COCO class ids used by the bundled detector. */
enum class TargetClass(val label: String, val cocoId: Int) {
    PERSON("人", 0),
    DOG("狗", 17),
    CAT("猫", 16),
}

data class FollowSettings(
    val target: TargetClass = TargetClass.PERSON,
    val drivePwm: Int = 160,
    val turnPwm: Int = 160,
    val stopDistanceM: Double = 1.0,
    val mirrorSteering: Boolean = false,
    val confidence: Float = 0.35f,
)

object FollowSettingsStore {
    private const val PREFS = "followcam"
    private const val KEY_TARGET = "followcam.target.v1"
    private const val KEY_DRIVE = "followcam.drivePwm.v1"
    private const val KEY_TURN = "followcam.turnPwm.v1"
    private const val KEY_DISTANCE = "followcam.stopDistance.v1"
    private const val KEY_MIRROR = "followcam.mirror.v1"
    private const val KEY_CONFIDENCE = "followcam.confidence.v1"

    fun load(context: Context): FollowSettings {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val defaults = FollowSettings()
        val target = runCatching {
            TargetClass.valueOf(prefs.getString(KEY_TARGET, defaults.target.name).orEmpty())
        }.getOrDefault(defaults.target)
        return FollowSettings(
            target = target,
            drivePwm = prefs.getInt(KEY_DRIVE, defaults.drivePwm).coerceIn(0, 255),
            turnPwm = prefs.getInt(KEY_TURN, defaults.turnPwm).coerceIn(0, 255),
            stopDistanceM = prefs.getFloat(KEY_DISTANCE, defaults.stopDistanceM.toFloat())
                .toDouble().takeIf { it in 0.5..2.0 } ?: defaults.stopDistanceM,
            mirrorSteering = prefs.getBoolean(KEY_MIRROR, defaults.mirrorSteering),
            confidence = prefs.getFloat(KEY_CONFIDENCE, defaults.confidence)
                .takeIf { it in 0.1f..0.9f } ?: defaults.confidence,
        )
    }

    fun save(context: Context, settings: FollowSettings) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY_TARGET, settings.target.name)
            .putInt(KEY_DRIVE, settings.drivePwm)
            .putInt(KEY_TURN, settings.turnPwm)
            .putFloat(KEY_DISTANCE, settings.stopDistanceM.toFloat())
            .putBoolean(KEY_MIRROR, settings.mirrorSteering)
            .putFloat(KEY_CONFIDENCE, settings.confidence)
            .apply()
    }
}
