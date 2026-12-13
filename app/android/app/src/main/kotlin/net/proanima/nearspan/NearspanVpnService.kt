package net.proanima.nearspan

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import net.proanima.nearspan.core.mobile.Mobile
import net.proanima.nearspan.core.mobile.TunOptions

/**
 * Hosts the VPN interface the core asks for (the VPN with all routes, or
 * only the private network's ranges). It stays in the foreground while the
 * core has or wants a tunnel, so Android does not stop the VPN or the
 * private network in the background; with both off it stops and its
 * notification goes (CoreBridge.hold). Also started by the system for
 * "Always-on VPN", which starts the core.
 */
class NearspanVpnService : VpnService() {

    /** The list the current interface was built from (see [excludedApps]). */
    @Volatile
    private var excludeSpec = ""

    /**
     * The system's "Block connections without VPN" is on. Android then cuts
     * every app outside the VPN off the network altogether, so nothing is
     * left out of the interface: an app that sees a VPN is better than an
     * app with no network. Android only answers this while an interface of
     * ours is up, so it is asked after each one is built, remembered across
     * restarts, and a change rebuilds the interface once.
     */
    @Volatile
    private var lockdown = false
    @Volatile
    private var built = 0
    private val main = Handler(Looper.getMainLooper())

    /** The ongoing notification is up (main thread). */
    private var inForeground = false

    /** What the notification says (main thread). */
    private var shown = Shown.RUNNING
    private var trusted = ""

    private enum class Shown { RUNNING, TRUSTED, DIRECT }
    private val prefs by lazy { getSharedPreferences("vpn", Context.MODE_PRIVATE) }

    /**
     * An app the VPN leaves out was installed while the interface is up: it
     * names those apps when it is built, so the core rebuilds it.
     */
    private val appInstalled = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return
            val name = intent.data?.schemeSpecificPart ?: return
            if (!lockdown && name in excludedApps(excludeSpec, listOf(name)) && Mobile.running()) {
                Mobile.appsChanged()
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        current = this
        startInForeground()
        CoreBridge.attach(this)
        lockdown = prefs.getBoolean(PREF_LOCKDOWN, false)
        val added = IntentFilter(Intent.ACTION_PACKAGE_ADDED).apply { addDataScheme("package") }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(appInstalled, added, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(appInstalled, added)
        }
        // Started by the system (always-on VPN, after a reboot): bring the
        // core up too. Off the main thread: start waits for the API.
        Thread { runCatching { CoreBridge.ensureStarted(this) } }.start()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Every start must answer with startForeground, also one that reaches
        // a service that was already running.
        startInForeground()
        CoreBridge.attach(this)
        return START_STICKY
    }

    override fun onRevoke() {
        // Another VPN took over or the user turned it off in Settings: tell
        // the core, or it would go on saying "connected" on a dead interface.
        CoreBridge.revoked(this)
        shutDown()
    }

    /** Leaves the foreground and stops (main thread). */
    fun shutDown() {
        inForeground = false
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        if (current === this) current = null
        runCatching { unregisterReceiver(appInstalled) }
        main.removeCallbacksAndMessages(null)
        CoreBridge.detach(this)
        super.onDestroy()
    }

    /** Builds the interface from the core's options and hands over its fd. */
    fun establish(options: TunOptions): Int {
        val builder = Builder()
            .setSession(getString(R.string.app_name))
            .setMtu(if (options.mtu > 0) options.mtu else 1500)
        prefixes(options.inet4Address).forEach { (a, p) -> builder.addAddress(a, p) }
        prefixes(options.inet6Address).forEach { (a, p) -> builder.addAddress(a, p) }
        prefixes(options.inet4Routes).forEach { (a, p) -> builder.addRoute(a, p) }
        prefixes(options.inet6Routes).forEach { (a, p) -> builder.addRoute(a, p) }
        options.dnsServers.split(',').filter { it.isNotBlank() }.forEach { builder.addDnsServer(it) }
        // The app's own traffic (the core, the UI) uses the real network.
        builder.addDisallowedApplication(packageName)
        // Apps that must not see a VPN at all (banks, state services, shops,
        // the user's own choice): left out of the interface, they get the
        // real network and Android does not tell them a VPN is on.
        // Not under the system's "Block connections without VPN": Android
        // then cuts every app outside the VPN off the network altogether,
        // and an app that sees a VPN is better than an app with no network.
        excludeSpec = options.excludePackages
        val underLockdown = lockdown
        if (!underLockdown) {
            excludedApps(options.excludePackages).forEach {
                runCatching { builder.addDisallowedApplication(it) }
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) builder.setMetered(false)
        builder.setConfigureIntent(openAppIntent())
        val pfd = builder.establish() ?: throw Exception("VPN permission was revoked")
        val mine = ++built
        main.postDelayed({ checkLockdown(mine, underLockdown) }, LOCKDOWN_CHECK_MS)
        // The core owns the descriptor; closing its engine closes the VPN.
        return pfd.detachFd()
    }

    /**
     * Asks the system, now that interface number [mine] is up, whether it
     * runs under lockdown; if that differs from what the interface was
     * built for ([builtFor]), the core builds it again.
     */
    private fun checkLockdown(mine: Int, builtFor: Boolean) {
        if (mine != built || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val now = runCatching { isLockdownEnabled }.getOrNull() ?: return
        if (now != lockdown) {
            lockdown = now
            prefs.edit().putBoolean(PREF_LOCKDOWN, now).apply()
            // Trusted networks: no pause under lockdown (the phone would have
            // no internet); the core is told with the Wi-Fi network.
            CoreBridge.wifi?.lockdownChanged()
        }
        if (now != builtFor && excludeSpec.isNotBlank() && Mobile.running()) {
            Mobile.appsChanged()
            return
        }
        // The user may switch it in the system settings while the VPN is up.
        main.postDelayed({ checkLockdown(mine, builtFor) }, LOCKDOWN_RECHECK_MS)
    }

    /**
     * Expands the core's list (configgen.ExcludedPackages), in the order the
     * user's rules and sets apply: package names and prefixes ending in "*"
     * (matched against the installed apps), each with "!" in front for an app
     * that stays in the VPN. The first entry that names an app decides.
     */
    private fun excludedApps(csv: String, installedApps: List<String>? = null): Set<String> {
        val entries = csv.split(',').map { it.trim() }.filter { it.isNotEmpty() }
        if (entries.isEmpty()) return emptySet()
        val names = entries.map { it.removePrefix("!") }
        val candidates = names.filter { !it.endsWith("*") }.toMutableSet()
        if (names.any { it.endsWith("*") }) {
            candidates += installedApps
                ?: runCatching { packageManager.getInstalledPackages(0).map { it.packageName } }.getOrDefault(emptyList())
        }
        fun matches(app: String, entry: String): Boolean {
            val name = entry.removePrefix("!")
            return if (name.endsWith("*")) app.startsWith(name.dropLast(1)) else app == name
        }
        return candidates.filter { app ->
            val first = entries.firstOrNull { matches(app, it) }
            first != null && !first.startsWith("!") && app != packageName
        }.toSet()
    }

    private fun prefixes(csv: String): List<Pair<String, Int>> =
        csv.split(',').filter { it.isNotBlank() }.map {
            val (address, length) = it.trim().split('/')
            address to length.toInt()
        }

    private fun openAppIntent(): PendingIntent = PendingIntent.getActivity(
        this, 0, Intent(this, MainActivity::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun startInForeground() {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        inForeground = true
    }

    /**
     * The notification follows the core: paused on a trusted Wi-Fi network
     * (the service stays, so the VPN can come back on the next network), or
     * "all direct", where the VPN runs but protects nothing; "running"
     * otherwise. Main thread.
     */
    fun showState(state: CoreApi.State?) {
        val name = state?.trustedNetwork.orEmpty()
        val next = when {
            state?.allDirect == true -> Shown.DIRECT
            name.isNotEmpty() && state?.connected != true -> Shown.TRUSTED
            else -> Shown.RUNNING
        }
        if ((next == shown && name == trusted) || !inForeground) return
        shown = next
        trusted = name
        runCatching {
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, buildNotification())
        }
    }

    /**
     * The system switched between light and dark (or the language): the
     * notification takes the accent and the words for it.
     */
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        // Not once the service left the foreground: the notification would
        // come back on its own and stay.
        if (!inForeground) return
        runCatching {
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, buildNotification())
        }
    }

    /**
     * The ongoing notification, as ProAnima Brand has it: the brand's small
     * icon (sys-ntf-icon), tinted with the product accent of the system's
     * light or dark mode (R.color.pa_accent), in the "ongoing work" channel
     * of low importance and no sound (sys-ntf-channels).
     */
    private fun buildNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // The channel keeps its first id, "nearspan": a new id would
            // leave the old channel behind in the system settings, along
            // with whatever the person set for it. Its name follows the
            // brand and the language; created again, only the name changes.
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.channel_ongoing), NotificationManager.IMPORTANCE_LOW)
                    .apply {
                        setShowBadge(false)
                        setSound(null, null)
                        enableVibration(false)
                    },
            )
            Notification.Builder(this, CHANNEL)
        } else {
            // Android 7: no channels; the priority stands for the importance.
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_notify)
            .setColor(getColor(R.color.pa_accent))
            .setContentTitle(getString(R.string.app_name))
            .setContentText(
                when (shown) {
                    Shown.RUNNING -> getString(R.string.notification_running)
                    Shown.TRUSTED -> getString(R.string.notification_trusted, trusted)
                    Shown.DIRECT -> getString(R.string.notification_direct)
                },
            )
            .setContentIntent(openAppIntent())
            .setOngoing(true)
            .build()
    }

    companion object {
        /** The running service, for the notification's words (main thread). */
        @Volatile
        var current: NearspanVpnService? = null
            private set

        /** The system's lockdown as last seen with an interface up. */
        fun lockdownKnown(context: Context): Boolean =
            context.getSharedPreferences("vpn", Context.MODE_PRIVATE).getBoolean(PREF_LOCKDOWN, false)

        private const val PREF_LOCKDOWN = "lockdown"
        private const val LOCKDOWN_CHECK_MS = 1500L
        private const val LOCKDOWN_RECHECK_MS = 30_000L
        private const val CHANNEL = "nearspan"
        private const val NOTIFICATION_ID = 1
    }
}
