package net.proanima.nearspan

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.RequiresApi

/**
 * Tells the core which Wi-Fi network the phone is on, for the trusted
 * networks: the name and how it was joined (with a password or open) on
 * every change, "" when it leaves Wi-Fi, and whether the system's always-on
 * VPN blocks connections without it. Android gives the name only to an app
 * with the location permission (asked when the person adds the first
 * trusted network); without it nothing is sent, so the core never takes an
 * unknown network for a trusted one. The name goes to the core on this
 * phone and nowhere else.
 */
class WifiWatcher(context: Context) {
    private val app = context.applicationContext
    private val cm = app.getSystemService(ConnectivityManager::class.java)
    private val wm = app.getSystemService(WifiManager::class.java)
    private val names = mutableMapOf<Network, Pair<String, String>>()

    /** What the core accepted last, and what is on its way to it. */
    private var last: Triple<String, String, Boolean>? = null
    private var sending: Triple<String, String, Boolean>? = null

    /** A report the core did not take, and how many times it was sent again. */
    private var failed: Triple<String, String, Boolean>? = null
    private var retries = 0
    private val main = Handler(Looper.getMainLooper())
    private val retry = Runnable { report() }
    private var callback: Callback? = null

    private inner class Callback : ConnectivityManager.NetworkCallback {
        constructor() : super()

        @RequiresApi(Build.VERSION_CODES.S)
        constructor(flags: Int) : super(flags)

        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
            val seen = networkOf(caps) ?: return
            synchronized(this@WifiWatcher) { names[network] = seen }
            report()
        }

        override fun onLost(network: Network) {
            synchronized(this@WifiWatcher) { names.remove(network) }
            report()
        }
    }

    @Synchronized
    fun start() {
        if (callback != null) return
        val request = NetworkRequest.Builder().addTransportType(NetworkCapabilities.TRANSPORT_WIFI).build()
        val cb = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // The name is part of what the callback hears only when asked for.
            Callback(ConnectivityManager.NetworkCallback.FLAG_INCLUDE_LOCATION_INFO)
        } else {
            Callback()
        }
        runCatching { cm.registerNetworkCallback(request, cb) }.onSuccess { callback = cb }
    }

    /** The permission was just given: listen again, so the name comes. */
    @Synchronized
    fun restart() {
        callback?.let { runCatching { cm.unregisterNetworkCallback(it) } }
        callback = null
        names.clear()
        last = null
        start()
    }

    /** The system's lockdown changed (NearspanVpnService): said again. */
    fun lockdownChanged() = report()

    private fun allowed(): Boolean =
        app.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** The network's name and security, or null when Android does not say the name. */
    private fun networkOf(caps: NetworkCapabilities): Pair<String, String>? {
        if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) return null
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            caps.transportInfo as? WifiInfo
        } else {
            @Suppress("DEPRECATION")
            wm?.connectionInfo
        }
        val name = ssidKey(info?.ssid) ?: return null
        return name to securityOf(info)
    }

    /**
     * How the phone joined the network: "secured" (a password or a sign-in),
     * "open" (none, WEP, or OWE, which anyone can join), "" when Android
     * cannot say. Android 12 says it; before, the scan result of the access
     * point does.
     */
    private fun securityOf(info: WifiInfo?): String {
        if (info == null) return ""
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return when (info.currentSecurityType) {
                WifiInfo.SECURITY_TYPE_OPEN, WifiInfo.SECURITY_TYPE_WEP, WifiInfo.SECURITY_TYPE_OWE -> "open"
                WifiInfo.SECURITY_TYPE_UNKNOWN -> ""
                else -> "secured"
            }
        }
        val bssid = info.bssid ?: return ""
        @Suppress("DEPRECATION")
        val caps = runCatching { wm?.scanResults?.firstOrNull { it.BSSID == bssid }?.capabilities }.getOrNull() ?: return ""
        return when {
            caps.contains("PSK") || caps.contains("SAE") || caps.contains("EAP") -> "secured"
            else -> "open"
        }
    }

    private fun report() {
        if (!allowed()) return
        val lockdown = NearspanVpnService.lockdownKnown(app)
        val now = synchronized(this) {
            val (name, security) = names.values.firstOrNull() ?: ("" to "")
            val next = Triple(name, security, lockdown)
            if (next == last || next == sending) return
            sending = next
            next
        }
        Thread { send(now) }.start()
    }

    /**
     * Sends one report. It counts as said only once the core accepted it:
     * a lost one goes again on the next change, or after RETRY_MS, at most
     * MAX_RETRIES times for the same report.
     */
    private fun send(now: Triple<String, String, Boolean>) {
        val ok = CoreApi.setWifi(app, now.first, now.second, now.third)
        val again = synchronized(this) {
            if (sending == now) sending = null
            if (ok) {
                last = now
                failed = null
                retries = 0
                false
            } else {
                if (failed != now) {
                    failed = now
                    retries = 0
                }
                retries++ < MAX_RETRIES
            }
        }
        if (ok) {
            // The network may have changed while this one was on its way.
            report()
        } else if (again) {
            main.removeCallbacks(retry)
            main.postDelayed(retry, RETRY_MS)
        }
    }

    companion object {
        private const val RETRY_MS = 3000L
        private const val MAX_RETRIES = 5

        /**
         * The name the core keeps for an SSID as Android gives it: the text
         * (Android puts it in quotes) when it is UTF-8 without control
         * characters, otherwise "hex:" and its bytes (Android gives hex
         * digits for a name that is not UTF-8), as the core's own
         * wifi.SSIDFromBytes. Null when there is no name.
         */
        fun ssidKey(raw: String?): String? {
            if (raw == null || raw == WifiManager.UNKNOWN_SSID || raw.isBlank()) return null
            val bytes = if (raw.length >= 2 && raw.startsWith("\"") && raw.endsWith("\"")) {
                raw.substring(1, raw.length - 1).toByteArray(Charsets.UTF_8)
            } else {
                val digits = raw.removePrefix("0x").lowercase()
                if (digits.length % 2 != 0 || !digits.all { it in '0'..'9' || it in 'a'..'f' }) return null
                digits.chunked(2).map { it.toInt(16).toByte() }.toByteArray()
            }
            if (bytes.isEmpty() || bytes.size > 32) return null
            val text = runCatching {
                Charsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(bytes)).toString()
            }.getOrNull()
            if (text != null && text.none { Character.isISOControl(it) } && !text.startsWith("hex:")) return text
            return "hex:" + bytes.joinToString("") { "%02x".format(it) }
        }
    }
}
