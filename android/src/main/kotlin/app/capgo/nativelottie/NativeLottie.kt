package app.capgo.nativelottie

enum class LottiePreset(
    val id: String,
    val durationSeconds: Double
) {
    CONFETTI_BURST("confetti-burst", 2.6),
    PULSE_LOADER("pulse-loader", 2.0),
    SUCCESS_CHECK("success-check", 2.2),
    ORBITAL_RINGS("orbital-rings", 3.6),
    WAVEFORM_EQ("waveform-eq", 2.4);

    companion object {
        fun resolve(rawValue: String?): LottiePreset {
            if (rawValue == null) return CONFETTI_BURST
            return entries.firstOrNull { it.id == rawValue } ?: CONFETTI_BURST
        }
    }
}

class NativeLottie {
    fun getPluginVersion(): String = PLUGIN_VERSION

    companion object {
        const val PLUGIN_VERSION = "9.0.0"
    }
}
