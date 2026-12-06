package app.ownwing.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.MotionDurationScale

/**
 * Animations for the whole app: the person's choice (Settings › Animations, one setting for every OwnWing app,
 * kept by OwnWing) and the phone's own animator scale ("Remove animations"). It is the composition's
 * [MotionDurationScale] (MainActivity installs it in the window's recomposer), so every Compose animation
 * follows it: with animations off the factor is 0, each one lands on its end value at once and the
 * repeating ones wait. Both values are snapshot state: a change shows without a restart.
 */
class AppMotion : MotionDurationScale {
    /** the person turned animations off ("reduced") */
    var reduced by mutableStateOf(false)
    /** the phone's `ANIMATOR_DURATION_SCALE`: 1 by default, 0 with animations removed */
    var system by mutableFloatStateOf(1f)

    /** nothing moves */
    val off: Boolean get() = reduced || system == 0f

    override val scaleFactor: Float get() = factor(reduced, system)

    companion object {
        fun factor(reduced: Boolean, system: Float): Float = if (reduced) 0f else system.coerceAtLeast(0f)
    }
}

/** True when animations are off (the person's choice or the phone's): what draws its own motion asks this. */
val LocalReducedMotion = staticCompositionLocalOf { false }
