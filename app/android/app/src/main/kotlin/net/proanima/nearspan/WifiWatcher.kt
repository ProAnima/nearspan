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
import androidx.annotation.RequiresApi

/**
 * Tells the core which Wi-Fi network the phone is on, for the trusted
 * networks: the name on every change, "" when it leaves Wi-Fi. Android
 * gives the name only to an app with the location permission (asked when
 * the person adds the first trusted network); without it nothing is sent,
 * so the core never takes an unknown network for "not trusted". The name
 * goes to the core on this phone and nowhere else.
 */
class WifiWatcher(context: Context) {
    private val app = context.applicationContext
    private val cm = app.getSystemService(ConnectivityManager::class.java)
    private val names = mutableMapOf<Network, String>()
    private var last: String? = null
    private var callback: Callback? = null

    private inner class Callback : ConnectivityManager.NetworkCallback {
        constructor() : super()

        @RequiresApi(Build.VERSION_CODES.S)
        constructor(flags: Int) : super(flags)

        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
            val name = nameOf(caps) ?: return
            synchronized(this@WifiWatcher) { names[network] = name }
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

    private fun allowed(): Boolean =
        app.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** The network's name, or null when Android does not say it. */
    private fun nameOf(caps: NetworkCapabilities): String? {
        if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) return null
        val raw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            (caps.transportInfo as? WifiInfo)?.ssid
        } else {
            @Suppress("DEPRECATION")
            app.getSystemService(WifiManager::class.java)?.connectionInfo?.ssid
        }
        // "<unknown ssid>" without the permission; names come in quotes.
        if (raw == null || raw == WifiManager.UNKNOWN_SSID || raw.isBlank()) return null
        return raw.removeSurrounding("\"").take(32).ifEmpty { null }
    }

    private fun report() {
        if (!allowed()) return
        val now = synchronized(this) {
            val name = names.values.firstOrNull() ?: ""
            if (name == last) return
            last = name
            name
        }
        Thread { CoreApi.setWifi(app, now) }.start()
    }
}
