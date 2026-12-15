package net.proanima.nearspan

import android.content.Context
import android.util.Log
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * The few calls of the core's local API the Quick Settings tile and the
 * home screen widget need: the state, on and off. The same API on
 * 127.0.0.1 and the same token file the Flutter UI uses (sec-net-listen);
 * the core starts first if it is not running. Call off the main thread.
 */
object CoreApi {
    /** What the tile and the widget show. */
    data class State(
        val connected: Boolean,
        val wanted: Boolean,
        val canConnect: Boolean,
        /** The trusted Wi-Fi the VPN is paused on ("" when it is not). */
        val trustedNetwork: String,
        /** The quick mode: rules, global or direct. */
        val mode: String,
    ) {
        /** Paused on a trusted Wi-Fi: wanted, but not on; a tap connects. */
        val paused get() = trustedNetwork.isNotEmpty() && !connected
        val on get() = connected || (wanted && !paused)

        /** Connected "all direct": the VPN protects nothing. */
        val allDirect get() = connected && mode == "direct"
    }

    fun status(context: Context): State? = call(context, "GET", "/v1/status")?.let(::stateOf)

    fun connect(context: Context): State? = call(context, "POST", "/v1/connect")?.let(::stateOf)

    fun disconnect(context: Context): State? = call(context, "POST", "/v1/disconnect")?.let(::stateOf)

    /**
     * The Wi-Fi network the phone is on ("" for none), how it was joined
     * ("secured", "open", "" unknown) and whether the system's always-on VPN
     * blocks connections without it, for the trusted networks.
     */
    fun setWifi(context: Context, ssid: String, security: String, lockdown: Boolean): Boolean {
        val body = JSONObject().put("ssid", ssid).put("security", security).put("lockdown", lockdown)
        return call(context, "PUT", "/v1/wifi", body.toString()) != null
    }

    private fun stateOf(j: JSONObject) = State(
        connected = j.optBoolean("connected"),
        wanted = j.optBoolean("wanted"),
        canConnect = j.optBoolean("can_connect"),
        trustedNetwork = j.optString("trusted_network"),
        mode = j.optString("mode"),
    )

    private fun call(context: Context, method: String, path: String, body: String = "{}"): JSONObject? = runCatching {
        CoreBridge.ensureStarted(context)
        val token = File(CoreBridge.stateDir(context), "api.token").readText().trim()
        val conn = URL("http://127.0.0.1:47321$path").openConnection() as HttpURLConnection
        try {
            conn.requestMethod = method
            conn.connectTimeout = 3000
            // A connect answers within a few seconds (the start goes on).
            conn.readTimeout = 15000
            conn.setRequestProperty("Authorization", "Bearer $token")
            if (method != "GET") {
                conn.doOutput = true
                conn.setRequestProperty("Content-Type", "application/json")
                conn.outputStream.use { it.write(body.toByteArray()) }
            }
            if (conn.responseCode !in 200..299) return@runCatching null
            if (conn.responseCode == 204) return@runCatching JSONObject()
            // The status is small; anything larger is not read.
            val text = conn.inputStream.use { it.readBytes().take(1 shl 20).toByteArray().toString(Charsets.UTF_8) }
            JSONObject(text)
        } finally {
            conn.disconnect()
        }
    }.onSuccess {
        warned = false
    }.onFailure {
        // Said once until a call goes through again: the tile and the widget
        // ask every few seconds.
        if (!warned) {
            warned = true
            Log.w(TAG, "local API: $method $path failed", it)
        }
    }.getOrNull()

    /** A failed call was logged and none has gone through since. */
    @Volatile
    private var warned = false

    private const val TAG = "NearspanCoreApi"
}
