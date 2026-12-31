package app.capgo.nativelottie

import app.capgo.nativesurface.core.NativeSurfaceManager
import app.capgo.nativesurface.core.NativeSurfaceRegistry
import app.capgo.nativesurface.plugin.CapacitorNativeSurfacePlugin
import com.getcapacitor.JSObject
import com.getcapacitor.Plugin
import com.getcapacitor.PluginCall
import com.getcapacitor.PluginMethod
import com.getcapacitor.annotation.CapacitorPlugin

@CapacitorPlugin(name = "NativeLottie")
class NativeLottiePlugin : Plugin() {
    private val implementation = NativeLottie()

    override fun load() {
        super.load()
        // Apps never install Native Surface: register its bridge when the app does not list it.
        CapacitorNativeSurfacePlugin.ensureRegistered(bridge)
        NativeSurfaceRegistry.registerProducer("native-lottie") { NativeLottieProducer() }
    }

    @PluginMethod
    fun getPluginVersion(call: PluginCall) {
        val ret = JSObject().apply {
            put("version", implementation.getPluginVersion())
        }
        call.resolve(ret)
    }

    @PluginMethod
    fun loadAnimation(call: PluginCall) {
        val surfaceId = call.getString("surfaceId")
        if (surfaceId.isNullOrEmpty()) {
            call.reject("surfaceId is required")
            return
        }
        val payload = HashMap<String, String>()
        call.getString("preset")?.let { payload["preset"] = it }
        call.getString("animationJson")?.let { payload["animationJson"] = it }
        call.getBoolean("loop")?.let { payload["loop"] = if (it) "true" else "false" }
        call.getDouble("speed")?.let { payload["speed"] = it.toString() }
        call.getBoolean("autoplay")?.let { payload["autoplay"] = if (it) "true" else "false" }
        sendCommand(call, surfaceId, "loadAnimation", payload)
    }

    @PluginMethod
    fun play(call: PluginCall) {
        val surfaceId = call.getString("surfaceId")
        if (surfaceId.isNullOrEmpty()) {
            call.reject("surfaceId is required")
            return
        }
        sendCommand(call, surfaceId, "play", emptyMap())
    }

    @PluginMethod
    fun pause(call: PluginCall) {
        val surfaceId = call.getString("surfaceId")
        if (surfaceId.isNullOrEmpty()) {
            call.reject("surfaceId is required")
            return
        }
        sendCommand(call, surfaceId, "pause", emptyMap())
    }

    @PluginMethod
    fun seek(call: PluginCall) {
        val surfaceId = call.getString("surfaceId")
        if (surfaceId.isNullOrEmpty()) {
            call.reject("surfaceId is required")
            return
        }
        val progress = (call.getDouble("progress") ?: 0.0).coerceIn(0.0, 1.0)
        sendCommand(call, surfaceId, "seek", mapOf("progress" to progress.toString()))
    }

    @PluginMethod
    fun setSpeed(call: PluginCall) {
        val surfaceId = call.getString("surfaceId")
        if (surfaceId.isNullOrEmpty()) {
            call.reject("surfaceId is required")
            return
        }
        val speed = (call.getDouble("speed") ?: 1.0).coerceIn(-8.0, 8.0)
        sendCommand(call, surfaceId, "setSpeed", mapOf("speed" to speed.toString()))
    }

    private fun sendCommand(call: PluginCall, surfaceId: String, command: String, payload: Map<String, String>) {
        try {
            NativeSurfaceManager.sendCommand(surfaceId, command, payload)
            call.resolve()
        } catch (t: Throwable) {
            call.reject("Failed to execute '$command' on '$surfaceId': ${t.message}")
        }
    }
}
