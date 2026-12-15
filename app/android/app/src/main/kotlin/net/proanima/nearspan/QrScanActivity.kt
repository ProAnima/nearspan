package net.proanima.nearspan

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.TextView
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Reads one QR code with the camera and hands its text back (the extra
 * [EXTRA_TEXT]); RESULT_CANCELED when the person closes it. The picture is
 * read on the phone by ZXing: no frame is kept or sent anywhere, and the
 * app does nothing with the text but offer it (the Flutter side checks it
 * as it checks a pasted link).
 *
 * Not exported: only the app starts it. The camera is asked for here, when
 * the person pressed "Scan a QR code", and only for as long as it is open.
 */
class QrScanActivity : Activity(), LifecycleOwner {
    private val registry = LifecycleRegistry(this)
    override val lifecycle: Lifecycle get() = registry

    private lateinit var preview: PreviewView
    private lateinit var hint: TextView
    private var analysis: ExecutorService? = null
    private val done = AtomicBoolean(false)
    private val reader = QRCodeReader()
    private val hints = mapOf(
        DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE),
        DecodeHintType.TRY_HARDER to true,
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        registry.currentState = Lifecycle.State.CREATED
        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }
        preview = PreviewView(this).apply { scaleType = PreviewView.ScaleType.FILL_CENTER }
        root.addView(preview, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        // A square that shows where to hold the code.
        val side = (resources.displayMetrics.widthPixels * 0.66).toInt()
        val frame = FrameLayout(this).apply {
            background = GradientDrawable().apply {
                setStroke(dp(3), getColor(R.color.pa_accent))
                cornerRadius = dp(20).toFloat()
            }
        }
        root.addView(frame, FrameLayout.LayoutParams(side, side, Gravity.CENTER))
        hint = TextView(this).apply {
            text = intent.getStringExtra(EXTRA_HINT).orEmpty()
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            gravity = Gravity.CENTER
            setShadowLayer(6f, 0f, 0f, Color.BLACK)
            setPadding(dp(24), dp(24), dp(24), dp(48))
        }
        root.addView(
            hint,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.BOTTOM),
        )
        val close = ImageButton(this).apply {
            setImageResource(android.R.drawable.ic_menu_close_clear_cancel)
            setBackgroundColor(Color.TRANSPARENT)
            contentDescription = getString(android.R.string.cancel)
            setOnClickListener { finishWith(null) }
        }
        root.addView(close, FrameLayout.LayoutParams(dp(56), dp(56), Gravity.TOP or Gravity.END).apply {
            topMargin = dp(32)
            rightMargin = dp(8)
        })
        setContentView(root)

        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            startCamera()
        } else {
            requestPermissions(arrayOf(Manifest.permission.CAMERA), REQUEST_CAMERA)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_CAMERA) return
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            startCamera()
        } else {
            // Said on the screen; the person closes it.
            hint.text = intent.getStringExtra(EXTRA_DENIED).orEmpty()
        }
    }

    override fun onStart() {
        super.onStart()
        registry.currentState = Lifecycle.State.STARTED
    }

    override fun onResume() {
        super.onResume()
        registry.currentState = Lifecycle.State.RESUMED
    }

    override fun onPause() {
        registry.currentState = Lifecycle.State.STARTED
        super.onPause()
    }

    override fun onStop() {
        registry.currentState = Lifecycle.State.CREATED
        super.onStop()
    }

    override fun onDestroy() {
        registry.currentState = Lifecycle.State.DESTROYED
        analysis?.shutdown()
        super.onDestroy()
    }

    private fun startCamera() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener({
            val provider = runCatching { future.get() }.getOrNull() ?: return@addListener finishWith(null)
            if (isFinishing || isDestroyed) return@addListener
            val shown = Preview.Builder().build().also { it.surfaceProvider = preview.surfaceProvider }
            val executor = Executors.newSingleThreadExecutor().also { analysis = it }
            val frames = ImageAnalysis.Builder()
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build()
                .also { it.setAnalyzer(executor, ::read) }
            runCatching {
                provider.unbindAll()
                provider.bindToLifecycle(this, CameraSelector.DEFAULT_BACK_CAMERA, shown, frames)
            }.onFailure { finishWith(null) }
        }, ContextCompat.getMainExecutor(this))
    }

    /** Looks for a QR code in the brightness plane of one frame. */
    private fun read(image: ImageProxy) {
        image.use {
            if (done.get()) return
            val plane = it.planes[0]
            val buffer = plane.buffer
            val data = ByteArray(buffer.remaining()).also { bytes -> buffer.get(bytes) }
            val source = PlanarYUVLuminanceSource(data, plane.rowStride, it.height, 0, 0, it.width, it.height, false)
            val text = decode(BinaryBitmap(HybridBinarizer(source)))
                // A light code on a dark ground.
                ?: decode(BinaryBitmap(HybridBinarizer(source.invert())))
            if (text != null && text.length <= MAX_TEXT && done.compareAndSet(false, true)) {
                runOnUiThread { finishWith(text) }
            }
        }
    }

    private fun decode(bitmap: BinaryBitmap): String? = try {
        reader.decode(bitmap, hints).text
    } catch (e: ReaderException) {
        null
    } finally {
        reader.reset()
    }

    private fun finishWith(text: String?) {
        if (text == null) {
            setResult(RESULT_CANCELED)
        } else {
            setResult(RESULT_OK, Intent().putExtra(EXTRA_TEXT, text))
        }
        finish()
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    companion object {
        const val EXTRA_TEXT = "text"
        const val EXTRA_HINT = "hint"
        const val EXTRA_DENIED = "denied"
        private const val REQUEST_CAMERA = 2001

        /** As long as the app reads from the clipboard (link_offer.dart). */
        private const val MAX_TEXT = 8192
    }
}
