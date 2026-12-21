package net.proanima.nearspan

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter UI and its channels to the Android side: "nearspan/core",
 * and "nearspan/links" for nearspan://enroll links from a relay's panel.
 */
class MainActivity : FlutterActivity() {
    private var pendingVpn: MethodChannel.Result? = null
    private var pendingExport: MethodChannel.Result? = null
    private var pendingNotifications: MethodChannel.Result? = null
    private var pendingScan: MethodChannel.Result? = null
    private var pendingLocation: MethodChannel.Result? = null
    private var exportFiles: List<Map<String, String>> = emptyList()
    private var pendingSave: MethodChannel.Result? = null
    private var saveContent = ""
    private var pendingPick: MethodChannel.Result? = null
    private var pickLimit = 0
    private val main = Handler(Looper.getMainLooper())

    // A link the app has not taken yet; once it has (linksReady), links go to
    // it at once.
    private var linksChannel: MethodChannel? = null
    private var pendingLink: String? = null
    private var linksReady = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // A link that started the app. Not again when the activity is
        // recreated, or reopened from the recent apps with its old intent.
        if (savedInstanceState == null) pendingLink = linkOf(intent)
        super.onCreate(savedInstanceState)
    }

    // A link while the app runs (singleTop: this activity gets it).
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val link = linkOf(intent) ?: return
        val channel = linksChannel
        if (linksReady && channel != null) {
            channel.invokeMethod("link", link)
        } else {
            pendingLink = link
        }
    }

    /** The nearspan: link of an intent, or null; the app reads it again. */
    private fun linkOf(intent: Intent?): String? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return null
        val link = intent.dataString ?: return null
        if (!intent.data?.scheme.equals("nearspan", ignoreCase = true) || link.length > MAX_LINK_LENGTH) return null
        return link
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        linksChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nearspan/links").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    linksReady = true
                    result.success(pendingLink)
                    pendingLink = null
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nearspan/core").setMethodCallHandler { call, result ->
            when (call.method) {
                // Start the core off the main thread: it waits for the API.
                "start" -> Thread {
                    val outcome = runCatching { CoreBridge.ensureStarted(this) }
                    main.post {
                        outcome.fold(
                            { result.success(CoreBridge.stateDir(this)) },
                            // The folder still goes back: the app opens and
                            // shows that the core is not running.
                            { result.error("core", it.message, CoreBridge.stateDir(this)) },
                        )
                    }
                }.start()

                "prepareVpn" -> {
                    val consent = VpnService.prepare(this)
                    if (consent == null) {
                        result.success(true)
                    } else {
                        pendingVpn?.success(false)
                        pendingVpn = result
                        @Suppress("DEPRECATION")
                        startActivityForResult(consent, REQUEST_VPN)
                    }
                }

                // Notifications (ProAnima Brand, sys-ntf-permission): asked
                // once, when the VPN first starts, after the app explained why.
                "notifications" -> result.success(notificationState())
                "requestNotifications" -> requestNotifications(result)
                "declineNotifications" -> {
                    markNotificationsAsked()
                    result.success(null)
                }
                // The app's notification settings, where Android keeps the
                // answer: the switch in Settings turns it on or off there once
                // the app has asked.
                "openNotificationSettings" -> {
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                    }
                    runCatching { startActivity(intent) }
                    result.success(null)
                }

                "openRdp" -> result.success(openRdp(call.argument<String>("address") ?: ""))
                // Apps with a launcher icon, for "apps outside the VPN".
                "installedApps" -> Thread {
                    val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                    val apps = runCatching {
                        packageManager.queryIntentActivities(launcher, 0)
                            .map { it.activityInfo.packageName to it.loadLabel(packageManager).toString() }
                            .filter { it.first != packageName }
                            .distinctBy { it.first }
                            .sortedBy { it.second.lowercase() }
                            .map { mapOf("package" to it.first, "label" to it.second) }
                    }.getOrDefault(emptyList())
                    runOnUiThread { result.success(apps) }
                }.start()
                "openUrl" -> {
                    // Web pages only: the sign-in address comes from the
                    // network's control server.
                    val uri = Uri.parse(call.argument<String>("url") ?: "")
                    if ((uri.scheme == "https" || uri.scheme == "http") && !uri.host.isNullOrEmpty()) {
                        runCatching { startActivity(Intent(Intent.ACTION_VIEW, uri)) }
                    }
                    result.success(null)
                }
                // Own rule sets to a folder the user picks (the app has no
                // other way to write outside its own storage).
                "exportFiles" -> {
                    pendingExport?.success(null)
                    pendingExport = result
                    exportFiles = call.argument<List<Map<String, String>>>("files") ?: emptyList()
                    try {
                        @Suppress("DEPRECATION")
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), REQUEST_EXPORT)
                    } catch (e: ActivityNotFoundException) {
                        pendingExport = null
                        result.error("export", e.message, null)
                    }
                }
                // One JSON file to save where the person picks, its name
                // offered (a single rule set, the copy of the data). With the
                // JSON type the provider keeps ".json" on the name, or adds
                // it to a name typed without one, where it knows the type.
                "saveFile" -> {
                    pendingSave?.success(false)
                    pendingSave = result
                    saveContent = call.argument<String>("content") ?: ""
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/json")
                        .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "nearspan.json")
                    try {
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_SAVE)
                    } catch (e: ActivityNotFoundException) {
                        pendingSave = null
                        saveContent = ""
                        result.error("save", e.message, null)
                    }
                }
                // Files to import, of any type: providers do not all give a
                // .json file the JSON type, and a MIME filter would grey
                // those out. The app checks what the files hold.
                "pickFiles" -> {
                    pendingPick?.success(null)
                    pendingPick = result
                    pickLimit = call.argument<Int>("maxBytes") ?: 0
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("*/*")
                        .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                    try {
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_PICK)
                    } catch (e: ActivityNotFoundException) {
                        pendingPick = null
                        result.error("pick", e.message, null)
                    }
                }
                // When the clipboard was last set, without reading it: the
                // app reads it only when this changed (Android shows a notice
                // on every read).
                "clipStamp" -> {
                    val clipboard = getSystemService(android.content.ClipboardManager::class.java)
                    val description = if (clipboard.hasPrimaryClip()) clipboard.primaryClipDescription else null
                    result.success(
                        when {
                            description == null -> null
                            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O -> description.timestamp
                            // Android 7: no timestamp; the app reads it each time.
                            else -> System.nanoTime()
                        },
                    )
                }
                // Trusted Wi-Fi: Android names the network only to an app with
                // the location permission. Asked when the person adds the
                // first trusted network, after the app explained why.
                "location" -> result.success(locationState())
                "requestLocation" -> requestLocation(result)
                "scanQr" -> {
                    pendingScan?.success(null)
                    pendingScan = result
                    val scan = Intent(this, QrScanActivity::class.java)
                        .putExtra(QrScanActivity.EXTRA_HINT, call.argument<String>("hint") ?: "")
                        .putExtra(QrScanActivity.EXTRA_DENIED, call.argument<String>("denied") ?: "")
                    @Suppress("DEPRECATION")
                    startActivityForResult(scan, REQUEST_SCAN)
                }
                "installUpdate" -> try {
                    result.success(UpdateInstaller.install(this, call.argument<String>("path") ?: ""))
                } catch (e: Exception) {
                    result.error("update", e.message, null)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("FlutterActivity has no Activity Result API for the channel")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_SCAN) {
            pendingScan?.success(if (resultCode == RESULT_OK) data?.getStringExtra(QrScanActivity.EXTRA_TEXT) else null)
            pendingScan = null
        }
        if (requestCode == REQUEST_VPN) {
            pendingVpn?.success(resultCode == RESULT_OK)
            pendingVpn = null
        }
        if (requestCode == REQUEST_EXPORT) {
            val result = pendingExport ?: return
            pendingExport = null
            val tree = data?.data
            if (resultCode != RESULT_OK || tree == null) {
                result.success(null)
                return
            }
            val files = exportFiles
            exportFiles = emptyList()
            Thread {
                val written = runCatching { writeToTree(tree, files) }
                main.post {
                    written.fold({ result.success(it) }, { result.error("export", it.message, null) })
                }
            }.start()
        }
        if (requestCode == REQUEST_SAVE) {
            val result = pendingSave ?: return
            pendingSave = null
            val content = saveContent
            saveContent = ""
            val doc = data?.data
            if (resultCode != RESULT_OK || doc == null) {
                result.success(false)
                return
            }
            Thread {
                val written = runCatching { writeDocument(doc, content) }
                main.post {
                    written.fold({ result.success(true) }, { result.error("save", it.message, null) })
                }
            }.start()
        }
        if (requestCode == REQUEST_PICK) {
            val result = pendingPick ?: return
            pendingPick = null
            val docs = pickedDocuments(data)
            if (resultCode != RESULT_OK || docs.isEmpty()) {
                result.success(null)
                return
            }
            val limit = pickLimit
            Thread {
                val files = docs.map { readPicked(it, limit) }
                main.post { result.success(files) }
            }.start()
        }
    }

    private val notificationPrefs by lazy { getSharedPreferences("notifications", MODE_PRIVATE) }

    private fun notificationsAllowed(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    /**
     * "granted" (also below Android 13, where no one asks), "ask" while the
     * app has not asked yet, "off" once it has and the answer was no: the
     * app does not ask again, the person can turn them on in the system's
     * settings.
     */
    private fun notificationState(): String = when {
        notificationsAllowed() -> "granted"
        notificationPrefs.getBoolean(PREF_ASKED, false) -> "off"
        else -> "ask"
    }

    private fun markNotificationsAsked() {
        notificationPrefs.edit().putBoolean(PREF_ASKED, true).apply()
    }

    /** The system's question; answers true when notifications are allowed. */
    private fun requestNotifications(result: MethodChannel.Result) {
        markNotificationsAsked()
        if (notificationsAllowed()) {
            result.success(true)
            return
        }
        pendingNotifications?.success(false)
        pendingNotifications = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    /** 'always' (also in the background), 'granted' (while in use) or 'denied'. */
    private fun locationState(): String = when {
        checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED -> "denied"
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) != PackageManager.PERMISSION_GRANTED -> "granted"
        else -> "always"
    }

    /**
     * The location permission, then (Android 10+) "all the time", so the
     * network's name comes while the app is closed too. Answers the state.
     */
    private fun requestLocation(result: MethodChannel.Result) {
        pendingLocation?.success(locationState())
        pendingLocation = result
        val wanted = when (locationState()) {
            "denied" -> arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
            "granted" -> arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
            else -> null
        }
        if (wanted == null) {
            pendingLocation = null
            result.success(locationState())
            return
        }
        requestPermissions(wanted, REQUEST_LOCATION)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_LOCATION) {
            val state = locationState()
            if (state == "granted" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                permissions.contains(Manifest.permission.ACCESS_FINE_LOCATION)
            ) {
                // The second step: "all the time" (Android 11+ shows it as
                // a page of the system's settings).
                requestPermissions(arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION), REQUEST_LOCATION)
                CoreBridge.wifi?.restart()
                return
            }
            if (state != "denied") CoreBridge.wifi?.restart()
            pendingLocation?.success(state)
            pendingLocation = null
        }
        if (requestCode == REQUEST_NOTIFICATIONS) {
            pendingNotifications?.success(notificationsAllowed())
            pendingNotifications = null
        }
    }

    /**
     * Creates each file in the chosen folder. The provider gives a name that
     * is taken a suffix of its own: no file there is replaced.
     */
    private fun writeToTree(tree: Uri, files: List<Map<String, String>>): Int {
        val folder = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        var written = 0
        for (file in files) {
            val name = file["name"] ?: continue
            val doc = DocumentsContract.createDocument(contentResolver, folder, "application/json", name) ?: continue
            contentResolver.openOutputStream(doc)?.use {
                it.write((file["content"] ?: "").toByteArray(Charsets.UTF_8))
                written++
            }
        }
        return written
    }

    /**
     * Writes a document the person just made with "save as". "wt" empties it
     * first, in case the picker handed back a file that was there; a provider
     * that does not take "wt" gets "w". A document left empty by a failed
     * write is removed.
     */
    private fun writeDocument(doc: Uri, content: String) {
        try {
            val stream = runCatching { contentResolver.openOutputStream(doc, "wt") }.getOrNull()
                ?: contentResolver.openOutputStream(doc, "w")
                ?: throw java.io.IOException("The provider gave no stream for $doc")
            stream.use { it.write(content.toByteArray(Charsets.UTF_8)) }
        } catch (e: Exception) {
            runCatching { DocumentsContract.deleteDocument(contentResolver, doc) }
            throw e
        }
    }

    /** The documents a picker returned: several in its clip, one in its data (some fill both). */
    private fun pickedDocuments(data: Intent?): List<Uri> {
        if (data == null) return emptyList()
        val docs = LinkedHashSet<Uri>()
        data.clipData?.let { clip ->
            for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let { docs.add(it) }
        }
        data.data?.let { docs.add(it) }
        return docs.toList()
    }

    /**
     * Reads one picked document, never more than [limit] + 1 bytes: the
     * provider may not know its size, or say a wrong one. Its name and
     * "bytes", or a "code": "too_large", "unreadable".
     */
    private fun readPicked(doc: Uri, limit: Int): Map<String, Any> {
        val name = displayName(doc)
        return try {
            val stream = contentResolver.openInputStream(doc)
                ?: return mapOf("name" to name, "code" to "unreadable")
            stream.use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    out.write(buffer, 0, n)
                    if (out.size() > limit) return mapOf("name" to name, "code" to "too_large")
                }
                mapOf("name" to name, "bytes" to out.toByteArray())
            }
        } catch (e: Exception) {
            // SecurityException, IOException, IllegalArgumentException: a
            // provider that went away or refuses.
            mapOf("name" to name, "code" to "unreadable")
        }
    }

    /** The name the provider shows for a document, else the end of its URI. */
    private fun displayName(doc: Uri): String {
        val name = runCatching {
            contentResolver.query(doc, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst() && !c.isNull(0)) c.getString(0) else null
            }
        }.getOrNull()
        return name?.takeIf { it.isNotBlank() } ?: doc.lastPathSegment?.substringAfterLast('/') ?: "file"
    }

    /**
     * Copies the PC's address and opens Microsoft's Windows App (the new
     * client ignores rdp:// links, and an old saved PC would open instead).
     * False when the app is missing: its store page opens.
     */
    private fun openRdp(address: String): Boolean {
        val clipboard = getSystemService(android.content.ClipboardManager::class.java)
        clipboard.setPrimaryClip(android.content.ClipData.newPlainText("Nearspan", address))
        val launch = packageManager.getLaunchIntentForPackage(RDP_PACKAGE)
        if (launch != null) {
            startActivity(launch)
            return true
        }
        val store = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$RDP_PACKAGE"))
        try {
            startActivity(store)
        } catch (e: ActivityNotFoundException) {
            runCatching {
                startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$RDP_PACKAGE")))
            }
        }
        return false
    }

    private companion object {
        const val REQUEST_VPN = 1001
        const val REQUEST_EXPORT = 1002
        const val REQUEST_NOTIFICATIONS = 1003
        const val REQUEST_SCAN = 1004
        const val REQUEST_LOCATION = 1005
        const val REQUEST_SAVE = 1006
        const val REQUEST_PICK = 1007
        const val PREF_ASKED = "asked"
        const val MAX_LINK_LENGTH = 8192
        const val RDP_PACKAGE = "com.microsoft.rdc.androidx"
    }
}
