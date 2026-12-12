package net.proanima.nearspan

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.RemoteViews

/**
 * Turning the VPN on and off from outside the app: the Quick Settings tile
 * and the home screen widget. Both show the core's state and toggle it
 * through its local API (CoreApi); whatever needs the person - the VPN
 * permission, a first server - opens the app instead.
 */
object QuickControls {
    private val main = Handler(Looper.getMainLooper())

    /** Can the VPN be turned on without the app: permission given, a route there. */
    fun canToggle(context: Context, state: CoreApi.State?): Boolean =
        state != null && (state.on || (state.canConnect && VpnService.prepare(context) == null))

    /**
     * Turns the VPN off if it is on (or wanted), on otherwise. Off the main
     * thread. False when it could not be done here and the app should open.
     */
    fun toggle(context: Context): Boolean {
        val state = CoreApi.status(context)
        if (!canToggle(context, state)) return false
        if (state!!.on) {
            CoreApi.disconnect(context)
        } else {
            // The VPN service must reach the foreground while Android still
            // allows it (right after the person's tap); the core then opens
            // the interface in it.
            val started = runCatching {
                val intent = Intent(context, NearspanVpnService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent) else context.startService(intent)
            }.isSuccess
            if (!started) return false
            CoreApi.connect(context)
        }
        changed(context)
        // A start takes a few seconds: show where it got to.
        main.postDelayed({ changed(context) }, 2500)
        main.postDelayed({ changed(context) }, 6000)
        return true
    }

    /**
     * The core's state may have changed: the tile asks for it when it is
     * next shown, the widgets are drawn again. Called by the core's hold
     * reports (every few seconds) and after a toggle.
     */
    fun changed(context: Context) {
        val app = context.applicationContext
        runCatching { TileService.requestListeningState(app, ComponentName(app, VpnTileService::class.java)) }
        Thread {
            val state = CoreApi.status(app)
            VpnWidget.drawAll(app, state)
            main.post { NearspanVpnService.current?.showTrusted(state?.trustedNetwork.orEmpty()) }
        }.start()
    }

    fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
        context, 0,
        Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /** The words for the state, as the home screen says it. */
    fun describe(context: Context, state: CoreApi.State?): String = context.getString(
        when {
            state == null -> R.string.quick_unknown
            state.connected -> R.string.quick_on
            state.wanted -> R.string.quick_connecting
            state.trustedNetwork.isNotEmpty() -> R.string.quick_trusted
            else -> R.string.quick_off
        },
        state?.trustedNetwork ?: "",
    )
}

/**
 * The Quick Settings tile: active while the VPN is on (or connecting), a
 * tap toggles it. The system binds it only with BIND_QUICK_SETTINGS_TILE,
 * so no other app can use it.
 */
class VpnTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        Thread {
            val state = CoreApi.status(this)
            Handler(Looper.getMainLooper()).post { draw(state) }
        }.start()
    }

    override fun onClick() {
        super.onClick()
        qsTile?.apply {
            state = Tile.STATE_UNAVAILABLE
            updateTile()
        }
        Thread {
            val done = QuickControls.toggle(this)
            Handler(Looper.getMainLooper()).post {
                if (!done) openTheApp()
                onStartListening()
            }
        }.start()
    }

    private fun draw(state: CoreApi.State?) {
        val tile = qsTile ?: return
        tile.state = if (state?.on == true) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = getString(R.string.app_name)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = QuickControls.describe(this, state)
        tile.contentDescription = "${getString(R.string.app_name)}: ${QuickControls.describe(this, state)}"
        tile.updateTile()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun openTheApp() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(QuickControls.openApp(this))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }
}

/**
 * The home screen widget: the state and a button that toggles it. The
 * button goes to [VpnWidgetToggle], which is not exported: only this app's
 * own PendingIntent reaches it.
 */
class VpnWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val pending = goAsync()
        Thread {
            try {
                drawAll(context, CoreApi.status(context))
            } finally {
                pending.finish()
            }
        }.start()
    }

    companion object {
        fun drawAll(context: Context, state: CoreApi.State?) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, VpnWidget::class.java))
            if (ids.isEmpty()) return
            val views = RemoteViews(context.packageName, R.layout.widget_vpn)
            views.setTextViewText(R.id.widget_state, QuickControls.describe(context, state))
            views.setImageViewResource(R.id.widget_dot, if (state?.on == true) R.drawable.widget_dot_on else R.drawable.widget_dot_off)
            views.setTextViewText(
                R.id.widget_toggle,
                context.getString(if (state?.on == true) R.string.quick_turn_off else R.string.quick_turn_on),
            )
            val toggle = if (QuickControls.canToggle(context, state)) {
                PendingIntent.getBroadcast(
                    context, 0, Intent(context, VpnWidgetToggle::class.java),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
            } else {
                QuickControls.openApp(context)
            }
            views.setOnClickPendingIntent(R.id.widget_toggle, toggle)
            views.setOnClickPendingIntent(R.id.widget_root, QuickControls.openApp(context))
            manager.updateAppWidget(ids, views)
        }
    }
}

/** The widget's button (not exported). */
class VpnWidgetToggle : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        val app = context.applicationContext
        Thread {
            try {
                if (!QuickControls.toggle(app)) {
                    // Should not happen (the button opens the app then); drawn
                    // again so it does next time.
                    VpnWidget.drawAll(app, CoreApi.status(app))
                }
            } finally {
                pending.finish()
            }
        }.start()
    }
}
