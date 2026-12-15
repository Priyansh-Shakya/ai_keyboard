package com.aikeyboard.scan

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.DisplayMetrics
import android.view.WindowManager

/**
 * Foreground service (type mediaProjection, required by Android) that grabs exactly ONE frame, reads it
 * with on-device OCR, and tears everything down. The bitmap lives only in memory and is recycled after use.
 */
class ScanService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var released = false
    private var gotFrame = false

    companion object {
        fun start(ctx: Context, resultCode: Int, data: Intent) {
            ctx.startForegroundService(
                Intent(ctx, ScanService::class.java).putExtra("code", resultCode).putExtra("data", data)
            )
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val code = intent?.getIntExtra("code", Activity.RESULT_CANCELED) ?: Activity.RESULT_CANCELED
        @Suppress("DEPRECATION")
        val data: Intent? = if (Build.VERSION.SDK_INT >= 33) intent?.getParcelableExtra("data", Intent::class.java)
                            else intent?.getParcelableExtra("data")
        goForeground()
        if (data == null || code != Activity.RESULT_OK) { fail("Scan cancelled."); return START_NOT_STICKY }
        // Let Android's consent sheet and the keyboard finish disappearing so they aren't in the picture.
        handler.postDelayed({ capture(code, data) }, 450)
        return START_NOT_STICKY
    }

    private fun goForeground() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel("scan", "Screen text scan", NotificationManager.IMPORTANCE_LOW))
        val n = Notification.Builder(this, "scan")
            .setContentTitle("Reading text on your screen")
            .setSmallIcon(android.R.drawable.ic_menu_search)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29) startForeground(1701, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        else startForeground(1701, n)
    }

    private fun capture(code: Int, data: Intent) {
        val mpm = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val p = try { mpm.getMediaProjection(code, data) } catch (e: Exception) { null }
        if (p == null) { fail("Couldn't start screen capture."); return }
        projection = p
        // Required on Android 14+ before creating a virtual display.
        p.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() { release() }
        }, handler)

        val (w, h, dpi) = screenSize()
        val r = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 2)
        reader = r
        display = p.createVirtualDisplay(
            "ai-keyboard-scan", w, h, dpi, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, r.surface, null, handler
        )
        r.setOnImageAvailableListener({ rd -> onFrame(rd) }, handler)
        handler.postDelayed({
            if (!gotFrame) fail("Couldn't capture the screen. Some apps block screen capture.")
        }, 4000)
    }

    private fun onFrame(rd: ImageReader) {
        if (gotFrame) return
        val img = rd.acquireLatestImage() ?: return
        gotFrame = true
        val bmp = try { toBitmap(img) } finally { img.close() }
        release()                                       // stop capturing the moment we have our one frame
        OcrEngine.read(bmp) { blocks, error ->
            bmp.recycle()
            when {
                error != null -> ScanBus.post(ScanResult(emptyList(), error))
                blocks.isNullOrEmpty() -> ScanBus.post(ScanResult(emptyList(),
                    "No text found. Banking and other protected apps show a black screen to scanners."))
                else -> ScanBus.post(ScanResult(blocks))
            }
            finishService()
        }
    }

    private fun toBitmap(img: Image): Bitmap {
        val plane = img.planes[0]
        val pixelStride = plane.pixelStride
        val rowPadding = plane.rowStride - pixelStride * img.width
        val padded = Bitmap.createBitmap(img.width + rowPadding / pixelStride, img.height, Bitmap.Config.ARGB_8888)
        padded.copyPixelsFromBuffer(plane.buffer)
        if (rowPadding == 0) return padded
        val exact = Bitmap.createBitmap(padded, 0, 0, img.width, img.height)
        padded.recycle()
        return exact
    }

    private fun screenSize(): Triple<Int, Int, Int> {
        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        val dpi = resources.configuration.densityDpi
        if (Build.VERSION.SDK_INT >= 30) {
            val b = wm.maximumWindowMetrics.bounds
            return Triple(b.width(), b.height(), dpi)
        }
        val m = DisplayMetrics()
        @Suppress("DEPRECATION") wm.defaultDisplay.getRealMetrics(m)
        return Triple(m.widthPixels, m.heightPixels, dpi)
    }

    private fun fail(message: String) {
        ScanBus.post(ScanResult(emptyList(), message))
        finishService()
    }

    private fun release() {
        if (released) return
        released = true
        try { display?.release() } catch (e: Exception) { }
        try { reader?.close() } catch (e: Exception) { }
        try { projection?.stop() } catch (e: Exception) { }
        display = null; reader = null; projection = null
    }

    private fun finishService() {
        handler.removeCallbacksAndMessages(null)
        release()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        release()
        super.onDestroy()
    }
}
