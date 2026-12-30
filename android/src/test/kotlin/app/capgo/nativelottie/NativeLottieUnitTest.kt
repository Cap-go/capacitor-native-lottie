package app.capgo.nativelottie

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class NativeLottieUnitTest {
    @Test
    fun getPluginVersionReturnsNine() {
        assertEquals("9.0.0", NativeLottie().getPluginVersion())
    }

    @Test
    fun presetResolutionFallsBackToConfetti() {
        assertEquals(LottiePreset.SUCCESS_CHECK, LottiePreset.resolve("success-check"))
        assertEquals(LottiePreset.WAVEFORM_EQ, LottiePreset.resolve("waveform-eq"))
        assertEquals(LottiePreset.CONFETTI_BURST, LottiePreset.resolve("unknown"))
    }

    @Test
    fun lottieJsonParsesKeyframesAndInterpolates() {
        val json = """
            {
              "w": 200,
              "h": 200,
              "fr": 60,
              "ip": 0,
              "op": 120,
              "layers": [
                {
                  "ty": 4,
                  "ip": 0,
                  "op": 120,
                  "ks": {
                    "p": { "a": 0, "k": [100, 100] },
                    "r": { "a": 1, "k": [{ "t": 0, "s": [0], "e": [360] }, { "t": 120, "s": [360] }] }
                  },
                  "shapes": [
                    { "ty": "el", "p": { "k": [0, 0] }, "s": { "k": [80, 80] } },
                    { "ty": "fl", "c": { "k": [0.2, 0.8, 1.0] }, "o": { "k": 100 } }
                  ]
                }
              ]
            }
        """.trimIndent()

        val doc = LottieJsonDocument.parse(json)
        assertNotNull(doc)
        assertEquals(1, doc!!.layers.size)
        val angle = doc.layers.first().transform.rotation.evaluateScalar(60.0, -1.0)
        assertTrue("Expected midpoint rotation near 180, got $angle", angle in 150.0..210.0)
    }

    @Test
    fun producerHandlesPlaybackCommands() {
        val producer = NativeLottieProducer()
        val loaded = producer.handleCommand(
            "loadAnimation",
            mapOf("preset" to "orbital-rings", "speed" to "1.5", "loop" to "true")
        )
        assertEquals("orbital-rings", loaded?.get("preset"))

        val sought = producer.handleCommand("seek", mapOf("progress" to "0.4"))
        assertEquals(0.4, sought?.get("progress"))

        val paused = producer.handleCommand("pause", emptyMap())
        assertEquals(false, paused?.get("playing"))
    }
}
