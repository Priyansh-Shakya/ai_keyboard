package com.aikeyboard.scan

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Bundle

/**
 * Invisible trampoline. An input method can't show Android's "start capturing?" prompt, so the keyboard
 * launches this see-through activity, which asks, then hands the consent to ScanService and disappears.
 * The app underneath stays visible and is never restarted.
 */
class ScanCaptureActivity : Activity() {

    private val requestCode = 4711

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences("scan_prefs", MODE_PRIVATE)
        if (prefs.getBoolean("disclosure_ok", false)) { askAndroid(); return }
        AlertDialog.Builder(this)
            .setTitle("Read text from your screen?")
            .setMessage(
                "To copy text you can't select, AI Keyboard takes ONE screenshot of what is on screen right now " +
                "and reads the words on your device. The screenshot is never saved or sent anywhere. " +
                "Android will ask you to confirm every time."
            )
            .setPositiveButton("Continue") { _, _ ->
                prefs.edit().putBoolean("disclosure_ok", true).apply()
                askAndroid()
            }
            .setNegativeButton("Cancel") { _, _ -> cancel() }
            .setOnCancelListener { cancel() }
            .show()
    }

    private fun askAndroid() {
        val mpm = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        @Suppress("DEPRECATION")
        startActivityForResult(mpm.createScreenCaptureIntent(), requestCode)
    }

    @Suppress("DEPRECATION", "OVERRIDE_DEPRECATION")
    override fun onActivityResult(req: Int, result: Int, data: Intent?) {
        super.onActivityResult(req, result, data)
        if (req == requestCode && result == RESULT_OK && data != null) {
            ScanService.start(this, result, data)
            finish()
            overridePendingTransition(0, 0)
        } else {
            cancel()
        }
    }

    private fun cancel() {
        ScanBus.post(ScanResult(emptyList(), "Scan cancelled."))
        finish()
        overridePendingTransition(0, 0)
    }
}
