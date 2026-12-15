package net.proanima.nearspan

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import net.proanima.nearspan.core.mobile.Mobile
import net.proanima.nearspan.core.mobile.NetworkListener
import net.proanima.nearspan.core.mobile.Platform
import net.proanima.nearspan.core.mobile.TunOptions
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface

/**
 * Runs nearspan-core inside the app process and gives it what only Android
 * can: the VPN interface (from [NearspanVpnService]), socket protection, the
 * default network and its interfaces. The Flutter UI talks to the core over
 * its local API on 127.0.0.1, exactly as on Windows.
 */
object CoreBridge : Platform {
    private lateinit var app: Context

    // The running VPN service and whether the core holds (or wants) a
    // tunnel; both guarded by lock.
    private val lock = Object()
    private var vpn: NearspanVpnService? = null
    private var held = true
    private var monitor: NetworkMonitor? = null

    /** Reports the Wi-Fi network to the core (trusted networks). */
    var wifi: WifiWatcher? = null
        private set

    private val main = Handler(Looper.getMainLooper())

    /** When the tile, widget and notification were last told (hold). */
    @Volatile
    private var lastQuick = 0L

    /**
     * Stops the foreground service once the core has had nothing on for a
     * while: the VPN and the private network are both off, so the
     * "running" notification would be untrue.
     */
    private val stopIdle = Runnable {
        val service = synchronized(lock) { if (held) null else vpn.also { vpn = null } }
        service?.shutDown()
    }

    fun stateDir(context: Context): String = File(context.filesDir, "state").absolutePath

    /** Starts the core once per process; blocks until its API answers. */
    @Synchronized
    fun ensureStarted(context: Context) {
        app = context.applicationContext
        if (!Mobile.running()) {
            Mobile.start(stateDir(app), deviceName(), this)
        }
        if (wifi == null) wifi = WifiWatcher(app).also { it.start() }
    }

    /** "Samsung Galaxy S23" -> "samsung-galaxy-s23": a readable mesh name. */
    private fun deviceName(): String {
        val maker = Build.MANUFACTURER.orEmpty()
        val model = Build.MODEL.orEmpty()
        val full = if (model.startsWith(maker, ignoreCase = true)) model else "$maker $model"
        return full.lowercase().replace(Regex("[^a-z0-9]+"), "-").trim('-').take(40).ifEmpty { "android" }
    }

    fun attach(service: NearspanVpnService) = synchronized(lock) {
        vpn = service
        lock.notifyAll()
    }

    fun detach(service: NearspanVpnService) = synchronized(lock) {
        if (vpn === service) vpn = null
    }

    /**
     * Android took the VPN away (another VPN app, or "Disconnect" in the
     * system settings): the core turns the VPN off instead of staying
     * "connected" on a dead interface.
     */
    fun revoked(service: NearspanVpnService) {
        detach(service)
        if (Mobile.running()) Mobile.revoked()
    }

    // ---------------------------------------------------------------- Platform

    override fun openTun(options: TunOptions): Int {
        if (VpnService.prepare(app) != null) {
            throw Exception("VPN permission is not granted")
        }
        main.removeCallbacks(stopIdle)
        val service = synchronized(lock) {
            // An interface is being opened: the service stays.
            held = true
            if (vpn == null) {
                val intent = Intent(app, NearspanVpnService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) app.startForegroundService(intent) else app.startService(intent)
                val deadline = System.nanoTime() + 10_000_000_000L
                while (vpn == null) {
                    val left = (deadline - System.nanoTime()) / 1_000_000
                    if (left <= 0) throw Exception("the VPN service did not start")
                    lock.wait(left)
                }
            }
            vpn!!
        }
        return service.establish(options)
    }

    override fun protect(fd: Int) {
        // The app itself is excluded from the VPN, so its sockets already go
        // to the real network; protect anyway while the service runs.
        synchronized(lock) { vpn }?.protect(fd)
    }

    override fun hold(hold: Boolean) {
        val changed = synchronized(lock) {
            val was = held
            held = hold
            was != hold
        }
        // Said on every change and every few seconds: the tile, the widget
        // and the notification follow the core's state on a change, and at
        // most every QUICK_HEARTBEAT_MS otherwise (a pause on a trusted
        // network or a quick mode does not change the hold).
        val now = SystemClock.elapsedRealtime()
        if (changed || now - lastQuick >= QUICK_HEARTBEAT_MS) {
            lastQuick = now
            QuickControls.changed(app)
        }
        main.removeCallbacks(stopIdle)
        // A short grace: a restart closes the interface and opens it again.
        if (!hold) main.postDelayed(stopIdle, IDLE_GRACE_MS)
    }

    override fun startNetworkMonitor(listener: NetworkListener) {
        monitor?.stop()
        monitor = NetworkMonitor(app, listener).also { it.start() }
    }

    override fun closeNetworkMonitor() {
        monitor?.stop()
        monitor = null
    }

    override fun interfacesJSON(): String {
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val out = JSONArray()
        @Suppress("DEPRECATION")
        for (network in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(network) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
            val lp = cm.getLinkProperties(network) ?: continue
            val name = lp.interfaceName ?: continue
            val ni = try {
                NetworkInterface.getByName(name)
            } catch (e: Exception) {
                null
            } ?: continue
            var flags = 0
            if (ni.isUp) flags = flags or 0x1 or 0x40
            if (ni.isLoopback) flags = flags or 0x8
            if (ni.isPointToPoint) flags = flags or 0x10
            if (ni.supportsMulticast()) flags = flags or 0x1000
            val type = when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
                else -> "other"
            }
            out.put(JSONObject().apply {
                put("name", name)
                put("index", ni.index)
                // LinkProperties says the MTU from Android 10 only.
                val mtu = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) lp.mtu else 0
                put("mtu", if (mtu > 0) mtu else ni.mtu)
                put("flags", flags)
                put("type", type)
                put("addresses", JSONArray(lp.linkAddresses.map { "${it.address.hostAddress?.substringBefore('%')}/${it.prefixLength}" }))
                put("dns", JSONArray(lp.dnsServers.mapNotNull { it.hostAddress }))
                put("gateways", JSONArray(lp.routes.filter { it.isDefaultRoute }.mapNotNull { it.gateway?.hostAddress }))
                put("metered", !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED))
            })
        }
        return out.toString()
    }

    override fun findOwnerPackage(
        ipProtocol: Int, sourceAddress: String, sourcePort: Int,
        destinationAddress: String, destinationPort: Int,
    ): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return ""
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val uid = cm.getConnectionOwnerUid(
            ipProtocol,
            InetSocketAddress(InetAddress.getByName(sourceAddress), sourcePort),
            InetSocketAddress(InetAddress.getByName(destinationAddress), destinationPort),
        )
        if (uid == Process.INVALID_UID) return ""
        return app.packageManager.getPackagesForUid(uid)?.joinToString(",") ?: ""
    }

    private const val IDLE_GRACE_MS = 3000L
    private const val QUICK_HEARTBEAT_MS = 15_000L
}
