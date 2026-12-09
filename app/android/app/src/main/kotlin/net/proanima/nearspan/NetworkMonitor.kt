package net.proanima.nearspan

import android.content.Context
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.os.Handler
import android.os.Looper
import net.proanima.nearspan.core.mobile.NetworkListener
import java.net.NetworkInterface

/**
 * Tells the core which real network carries the traffic (Wi-Fi, mobile data
 * or none), now and on every change, so it rebinds and re-checks routes.
 *
 * It asks for the best network that is not a VPN. The app's "default
 * network" is not that: once our own VPN is up Android reports the VPN
 * (tun0) as the default even though the app is excluded from it, and from
 * then on a switch between Wi-Fi and mobile data never reached the core.
 */
class NetworkMonitor(context: Context, private val listener: NetworkListener) {
    private val cm = context.getSystemService(ConnectivityManager::class.java)
    private var lastKey: String? = null

    /** The network last reported as the one in use. */
    private var current: Network? = null

    // NOT_VPN is part of a new request by default: the VPN never matches.
    private val request = NetworkRequest.Builder()
        .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
        .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_RESTRICTED)
        .build()

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) = report(network)
        override fun onLinkPropertiesChanged(network: Network, lp: LinkProperties) = report(network)
        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) = report(network)
        override fun onLost(network: Network) = synchronized(this@NetworkMonitor) {
            // Switching Wi-Fi <-> mobile data, Android may report the new
            // network before it reports the old one lost: losing a network
            // that is no longer the one in use changes nothing (clearing
            // here left the core with no network and the VPN dead until the
            // next change).
            if (network != current) return@synchronized
            val next = bestNetwork()
            if (next != null && next != network) {
                report(next)
                return@synchronized
            }
            current = null
            lastKey = null
            listener.updateDefaultInterface("", -1, false)
        }
    }

    fun start() {
        // The core asks for the network as soon as it starts: tell it now
        // rather than when the first callback arrives. This is a guess (with
        // the VPN up the system's active network is the VPN, and the pick
        // among the others may be wrong), so it comes before the callback is
        // registered: what the system then reports is later and wins.
        val now = bestNetwork()
        if (now != null) report(now) else listener.updateDefaultInterface("", -1, false)
        val handler = Handler(Looper.getMainLooper())
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                cm.registerBestMatchingNetworkCallback(request, callback, handler)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.P -> cm.requestNetwork(request, callback, handler)
            // Android 7-8.1: only the default-network callback is safe to
            // use here; under our own VPN it may go quiet (see report).
            else -> cm.registerDefaultNetworkCallback(callback)
        }
    }

    fun stop() {
        runCatching { cm.unregisterNetworkCallback(callback) }
    }

    /**
     * The system's active network; when that is the VPN, the likeliest of
     * the others: one that is validated before one that is not, Wi-Fi or
     * cable before mobile data (mobile often stays up next to Wi-Fi without
     * being the one in use). Never a VPN.
     */
    private fun bestNetwork(): Network? {
        cm.activeNetwork?.let { if (usable(it)) return it }
        @Suppress("DEPRECATION")
        return cm.allNetworks.filter { usable(it) }.maxByOrNull { rank(it) }
    }

    private fun rank(network: Network): Int {
        val caps = cm.getNetworkCapabilities(network) ?: return 0
        var rank = 0
        if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) rank += 2
        if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) rank += 1
        return rank
    }

    private fun usable(network: Network): Boolean {
        val caps = cm.getNetworkCapabilities(network) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            !caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)
    }

    // Callbacks arrive on the main thread, start() on the caller's.
    @Synchronized
    private fun report(network: Network) {
        val caps = cm.getNetworkCapabilities(network)
        // Never the VPN itself (the old Android versions' default-network
        // callback can deliver it).
        if (caps?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true) return
        val lp = cm.getLinkProperties(network) ?: return
        val name = lp.interfaceName ?: return
        val index = runCatching { NetworkInterface.getByName(name)?.index }.getOrNull() ?: return
        val expensive = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) != true
        current = network
        val key = "$name/$index/$expensive"
        if (key == lastKey) return
        lastKey = key
        listener.updateDefaultInterface(name, index, expensive)
    }
}
