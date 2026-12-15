#!/usr/bin/env bash
# AI Keyboard: "Scan screen text" (OCR for English + Hindi, models bundled, nothing downloaded by users).
# Usage:  bash add_scan.sh [/path/to/AiKeyboard]
# Adds a new scan/ package and makes SMALL patches to build.gradle, AndroidManifest.xml, keyboard_view.xml and
# AiKeyboardService.kt. Backs up what it patches to .backup_scan/. All-or-nothing: if any file isn't what
# the script expects, it stops before changing anything.
set -euo pipefail
DEST="${1:-$HOME/Windows_Data/Code/apps/AI_keyboard/AiKeyboard}"
[ -f "$DEST/settings.gradle" ] || { echo "Project not found at: $DEST (pass the path as the first argument)"; exit 1; }
SCAN="$DEST/app/src/main/java/com/aikeyboard/scan"
VALUES="$DEST/app/src/main/res/values"

echo "1/3  Checking and patching existing files..."
python3 - "$DEST" << 'PY_EOF'
import os, re, sys, shutil
D = sys.argv[1]
GRADLE   = f"{D}/app/build.gradle"
MANIFEST = f"{D}/app/src/main/AndroidManifest.xml"
LAYOUT   = f"{D}/app/src/main/res/layout/keyboard_view.xml"
SERVICE  = f"{D}/app/src/main/java/com/aikeyboard/keyboard/AiKeyboardService.kt"
BK = f"{D}/.backup_scan"

def rd(p): return open(p, encoding="utf-8").read()
edits = {}   # path -> new text; nothing is written unless EVERY patch finds its anchor

def patch(path, label, anchor, new, mode="after", done_marker=None):
    s = edits.get(path, rd(path))
    if done_marker and done_marker in s: return
    if anchor not in s:
        sys.exit(f"PATCH FAILED ({label}): couldn't find this text in {os.path.basename(path)}:\n    {anchor.strip()[:90]}\n"
                 "Your file differs from what I expected. Nothing was changed. Send me that file.")
    s = s.replace(anchor, anchor + new if mode == "after" else new + anchor if mode == "before" else new, 1)
    edits[path] = s

# ── 1. gradle: bundled OCR models (Latin + Devanagari), no downloads for users ──
patch(GRADLE, "ML Kit deps", "implementation 'com.google.android.libraries.identity.googleid:googleid:1.1.0'",
"""

    // On-device OCR, models bundled in the app (English/Hinglish + Hindi). ~4 MB per script.
    implementation 'com.google.mlkit:text-recognition:16.0.1'
    implementation 'com.google.mlkit:text-recognition-devanagari:16.0.1'""", done_marker="text-recognition-devanagari")

# ── 2. manifest ──
patch(MANIFEST, "permissions", '<uses-permission android:name="android.permission.VIBRATE" />',
"""
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION" />""",
    done_marker="FOREGROUND_SERVICE_MEDIA_PROJECTION")
patch(MANIFEST, "components", "</application>",
"""    <!-- Screen-text scan: see-through consent screen + one-frame capture service -->
        <activity
            android:name=".scan.ScanCaptureActivity"
            android:exported="false"
            android:theme="@style/ScanTransparentTheme"
            android:taskAffinity=""
            android:excludeFromRecents="true" />

        <service
            android:name=".scan.ScanService"
            android:exported="false"
            android:foregroundServiceType="mediaProjection" />

    """, mode="before", done_marker=".scan.ScanService")

# ── 3. layout: Scan button in the toolbar + the results panel ──
patch(LAYOUT, "scan button", '<TextView android:id="@+id/btn_mode"',
"""<TextView android:id="@+id/btn_scan"
            android:layout_width="38dp" android:layout_height="30dp" android:layout_marginStart="6dp"
            android:text="📷" android:textSize="15sp" android:gravity="center"
            android:background="@drawable/bg_key_special" />
        """, mode="before", done_marker='id="@+id/btn_scan"')

def pill(i, t, bg="bg_key_special", color="@color/text_primary"):
    return (f'<TextView android:id="@+id/{i}" android:layout_width="wrap_content" android:layout_height="28dp" '
            f'android:layout_marginStart="4dp" android:paddingStart="10dp" android:paddingEnd="10dp" android:gravity="center" '
            f'android:text="{t}" android:textSize="11sp" android:textColor="{color}" android:background="@drawable/{bg}" />')
panel = f"""<!-- ── PANEL: TEXT READ FROM THE SCREEN ── -->
    <LinearLayout android:id="@+id/panel_scan"
        android:layout_width="match_parent" android:layout_height="260dp"
        android:orientation="vertical" android:visibility="gone" android:background="@color/panel_bg">
        <LinearLayout android:layout_width="match_parent" android:layout_height="40dp"
            android:orientation="horizontal" android:gravity="center_vertical"
            android:paddingStart="8dp" android:paddingEnd="8dp">
            <TextView android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
                android:text="Screen text" android:textColor="@color/text_secondary" android:textSize="11sp" />
            {pill("btn_scan_again", "Rescan")}
            {pill("btn_scan_copy", "Copy all")}
            {pill("btn_scan_insert", "Insert all", "bg_key_accent", "@color/white")}
            {pill("btn_scan_close", "✕")}
        </LinearLayout>
        <TextView android:id="@+id/scan_status"
            android:layout_width="match_parent" android:layout_height="wrap_content"
            android:paddingStart="12dp" android:paddingEnd="12dp" android:paddingBottom="4dp"
            android:textColor="@color/text_secondary" android:textSize="12sp" />
        <ScrollView android:layout_width="match_parent" android:layout_height="0dp" android:layout_weight="1"
            android:padding="8dp" android:clipToPadding="false">
            <LinearLayout android:id="@+id/scan_list"
                android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="vertical" />
        </ScrollView>
    </LinearLayout>

    """
patch(LAYOUT, "scan panel", "<!-- ── KEYS: one custom-drawn view (AOSP/Gboard-style) ── -->", panel, mode="before",
      done_marker='id="@+id/panel_scan"')

# ── 4. keyboard service: small hooks only ──
S = SERVICE
patch(S, "imports", "import com.aikeyboard.ui.SetupActivity",
      "\nimport com.aikeyboard.scan.ScanBus\nimport com.aikeyboard.scan.ScanCaptureActivity\nimport com.aikeyboard.scan.ScanResult",
      done_marker="import com.aikeyboard.scan.ScanBus")
patch(S, "Tab enum", "private enum class Tab { KEYBOARD, AI, NOTES, CLIPBOARD }",
      "private enum class Tab { KEYBOARD, AI, NOTES, CLIPBOARD, SCAN }", mode="replace", done_marker="CLIPBOARD, SCAN }")
patch(S, "fields", "    private lateinit var btnClearClip: TextView\n", """    private lateinit var btnScan: TextView
    private lateinit var panelScan: View
    private lateinit var scanList: LinearLayout
    private lateinit var scanStatus: TextView
    private lateinit var btnScanAgain: TextView
    private lateinit var btnScanCopy: TextView
    private lateinit var btnScanInsert: TextView
    private lateinit var btnScanClose: TextView
    private var scanBlocks: List<String> = emptyList()
""", done_marker="private lateinit var panelScan")
patch(S, "bindViews", "        btnClearClip = id(R.id.btn_clear_clip)\n", """        btnScan = id(R.id.btn_scan); panelScan = id(R.id.panel_scan)
        scanList = id(R.id.scan_list); scanStatus = id(R.id.scan_status)
        btnScanAgain = id(R.id.btn_scan_again); btnScanCopy = id(R.id.btn_scan_copy)
        btnScanInsert = id(R.id.btn_scan_insert); btnScanClose = id(R.id.btn_scan_close)
""", done_marker="btnScan = id(R.id.btn_scan)")
patch(S, "setup call", "        setupClipboardPanel()\n", "        setupScanPanel()\n", done_marker="        setupScanPanel()\n")
patch(S, "onStartInputView", "        if (!restarting) { keysView.reset(); showTab(Tab.KEYBOARD) }",
      "        if (ScanBus.hasPending()) showPendingScan()\n        else if (!restarting) { keysView.reset(); showTab(Tab.KEYBOARD) }",
      mode="replace", done_marker="ScanBus.hasPending()")
patch(S, "onDestroy", "        spellExec.shutdownNow()", "        ScanBus.listener = null\n", mode="before", done_marker="ScanBus.listener = null")
patch(S, "refreshLayout", "        setHeightDp(panelClipboard, if (typingLocally) 130 else 260)\n",
"""        panelScan.visibility = if (currentTab == Tab.SCAN) View.VISIBLE else View.GONE
        setHeightDp(panelScan, 260)
        btnScan.visibility = if (kb) View.VISIBLE else View.GONE
""", done_marker="panelScan.visibility")
patch(S, "scan functions", "    // ── clipboard panel ──", '''    // ── scan: read text from the screen (OCR) ──

    private fun setupScanPanel() {
        btnScan.setOnClickListener { startScan() }
        btnScanAgain.setOnClickListener { startScan() }
        btnScanClose.setOnClickListener { showTab(Tab.KEYBOARD) }
        btnScanCopy.setOnClickListener {
            if (scanBlocks.isNotEmpty()) copyToClipboard(scanBlocks.joinToString("\\n\\n"))
        }
        btnScanInsert.setOnClickListener {
            if (scanBlocks.isNotEmpty()) {
                currentInputConnection?.commitText(scanBlocks.joinToString("\\n\\n"), 1)
                showTab(Tab.KEYBOARD)
            }
        }
        ScanBus.listener = { scanArrived() }
    }

    /** Hide the keyboard (so it isn't in the picture), then open the see-through consent screen. */
    private fun startScan() {
        requestHideSelf(0)
        startActivity(
            Intent(this, ScanCaptureActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        )
    }

    private fun scanArrived() {
        try { requestShowSelf(0) } catch (e: Exception) { }
        if (::rootView.isInitialized && isInputViewShown) showPendingScan()
    }

    private fun showPendingScan() {
        val r = ScanBus.takePending() ?: return
        scanBlocks = r.blocks
        showTab(Tab.SCAN)
        renderScan(r)
    }

    private fun renderScan(r: ScanResult) {
        scanList.removeAllViews()
        scanStatus.text = r.error ?: "Tap a block to insert it. Long-press to copy."
        val d = resources.displayMetrics.density
        for (b in r.blocks) {
            val tv = TextView(this)
            tv.text = b
            tv.textSize = 14f
            tv.setTextColor(ContextCompat.getColor(this, R.color.text_primary))
            tv.background = ContextCompat.getDrawable(this, R.drawable.bg_note_card)
            tv.setPadding((10 * d).toInt(), (10 * d).toInt(), (10 * d).toInt(), (10 * d).toInt())
            val lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
            lp.bottomMargin = (6 * d).toInt()
            tv.layoutParams = lp
            tv.setOnClickListener { currentInputConnection?.commitText(b, 1); showTab(Tab.KEYBOARD) }
            tv.setOnLongClickListener { copyToClipboard(b); true }
            scanList.addView(tv)
        }
    }

''', mode="before", done_marker="private fun setupScanPanel")

# ── write everything (backups first) ──
os.makedirs(BK, exist_ok=True)
for p, text in edits.items():
    b = f"{BK}/{os.path.basename(p)}"
    if not os.path.exists(b): shutil.copy(p, b)
    open(p, "w", encoding="utf-8").write(text)
print(f"patched {len(edits)} file(s)" if edits else "already patched")
PY_EOF

echo "2/3  Writing scan package..."
mkdir -p "$SCAN"
cat > "$SCAN/OcrMerge.kt" << 'KT_EOF'
package com.aikeyboard.scan

/** One recognised line of text with its box (pixels) and the engine that produced it. */
data class OcrLine(
    val text: String,
    val l: Int, val t: Int, val r: Int, val b: Int,
    val conf: Float,
    val fromDeva: Boolean
) {
    val w get() = r - l
    val h get() = b - t
    val area get() = maxOf(0, w) * maxOf(0, h)
}

/**
 * Combines the Latin and Devanagari recognisers' output. Both are run on the same screenshot; each is
 * confidently wrong about the other's script, so for every region we keep the more trustworthy reading
 * (confidence, plus a bonus when the text's script matches the recogniser's), then group lines into
 * paragraphs in reading order.
 */
object OcrMerge {

    private const val SCRIPT_BONUS = 0.12f

    fun hasDevanagari(s: String) = s.any { it.code in 0x0900..0x097F }

    private fun score(x: OcrLine): Float {
        val scriptMatch = if (x.fromDeva) hasDevanagari(x.text) else !hasDevanagari(x.text)
        return x.conf + if (scriptMatch) SCRIPT_BONUS else 0f
    }

    private fun overlaps(a: OcrLine, b: OcrLine): Boolean {
        val iw = minOf(a.r, b.r) - maxOf(a.l, b.l)
        val ih = minOf(a.b, b.b) - maxOf(a.t, b.t)
        if (iw <= 0 || ih <= 0) return false
        val smaller = minOf(a.area, b.area)
        return smaller > 0 && iw.toLong() * ih > 0.4 * smaller
    }

    /** Did [prev] wrap into [next] (join with a space), or is it a separate line (list item, heading)? */
    private fun wrapped(prev: OcrLine, next: OcrLine, blockMaxW: Int): Boolean {
        val last = prev.text.trimEnd().lastOrNull() ?: return false
        if (last in ".!?।:;") return false
        val first = next.text.trimStart().firstOrNull() ?: return false
        return when {
            first.isLowerCase() -> prev.w >= 0.6 * blockMaxW
            first.code in 0x0900..0x097F -> prev.w >= 0.85 * blockMaxW      // Devanagari has no case: be stricter
            else -> false
        }
    }

    fun blocks(lines: List<OcrLine>): List<String> {
        val clean = lines.filter { it.text.isNotBlank() }
        val accepted = ArrayList<OcrLine>()
        for (c in clean.sortedByDescending { score(it) }) {
            if (accepted.none { overlaps(it, c) }) accepted.add(c)
        }
        val sorted = accepted.sortedWith(compareBy({ it.t / 8 }, { it.l }))   // tolerate a few px of jitter per row

        val out = ArrayList<String>()
        var cur = StringBuilder()
        var prev: OcrLine? = null
        var blockMaxW = 0
        for (ln in sorted) {
            val p = prev
            val sameBlock = p != null &&
                ln.t - p.b < 0.8 * maxOf(p.h, ln.h) &&
                minOf(p.r, ln.r) - maxOf(p.l, ln.l) > 0.25 * minOf(p.w, ln.w)
            if (!sameBlock) {
                if (cur.isNotEmpty()) out.add(cur.toString().trim())
                cur = StringBuilder(ln.text.trim())
                blockMaxW = ln.w
            } else {
                cur.append(if (wrapped(p!!, ln, maxOf(blockMaxW, ln.w))) " " else "\n").append(ln.text.trim())
                blockMaxW = maxOf(blockMaxW, ln.w)
            }
            prev = ln
        }
        if (cur.isNotEmpty()) out.add(cur.toString().trim())
        return out
    }
}
KT_EOF
cat > "$SCAN/OcrEngine.kt" << 'KT_EOF'
package com.aikeyboard.scan

import android.graphics.Bitmap
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/** On-device OCR for English/Hinglish (Latin) and Hindi (Devanagari). Models are bundled: no downloads. */
object OcrEngine {
    private val latin: TextRecognizer by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    private val deva: TextRecognizer by lazy { TextRecognition.getClient(DevanagariTextRecognizerOptions.Builder().build()) }

    /** Runs both recognisers on the same bitmap, then merges. [done] is called on the main thread. */
    fun read(bitmap: Bitmap, done: (blocks: List<String>?, error: String?) -> Unit) {
        val image = InputImage.fromBitmap(bitmap, 0)
        latin.process(image).addOnCompleteListener { t1 ->
            val a = if (t1.isSuccessful) lines(t1.result, false) else emptyList()
            deva.process(image).addOnCompleteListener { t2 ->
                val b = if (t2.isSuccessful) lines(t2.result, true) else emptyList()
                if (!t1.isSuccessful && !t2.isSuccessful) done(null, "Text recognition isn't available on this device.")
                else done(OcrMerge.blocks(a + b), null)
            }
        }
    }

    private fun lines(text: Text, deva: Boolean): List<OcrLine> =
        text.textBlocks.flatMap { it.lines }.mapNotNull { ln ->
            val box = ln.boundingBox ?: return@mapNotNull null
            OcrLine(ln.text, box.left, box.top, box.right, box.bottom, ln.confidence, deva)
        }
}
KT_EOF
cat > "$SCAN/ScanBus.kt" << 'KT_EOF'
package com.aikeyboard.scan

import android.os.Handler
import android.os.Looper

/** Result of one scan. [error] is a user-readable message when nothing could be read. */
data class ScanResult(val blocks: List<String>, val error: String? = null)

/**
 * Hand-off between the capture service and the keyboard. Both live in this app's process, so a plain
 * in-memory object is enough. Nothing is written to disk and the screenshot never leaves ScanService.
 */
object ScanBus {
    @Volatile var listener: ((ScanResult) -> Unit)? = null
    private var pending: ScanResult? = null

    fun post(result: ScanResult) {
        Handler(Looper.getMainLooper()).post {
            pending = result
            listener?.invoke(result)
        }
    }

    fun hasPending() = pending != null

    fun takePending(): ScanResult? { val r = pending; pending = null; return r }
}
KT_EOF
cat > "$SCAN/ScanCaptureActivity.kt" << 'KT_EOF'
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
KT_EOF
cat > "$SCAN/ScanService.kt" << 'KT_EOF'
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
KT_EOF
cat > "$VALUES/scan_theme.xml" << 'XML_EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- See-through window for the screen-scan consent step: the app underneath stays visible. -->
    <style name="ScanTransparentTheme" parent="android:Theme.DeviceDefault.NoActionBar">
        <item name="android:windowIsTranslucent">true</item>
        <item name="android:windowBackground">@android:color/transparent</item>
        <item name="android:windowContentOverlay">@null</item>
        <item name="android:windowNoTitle">true</item>
        <item name="android:backgroundDimEnabled">false</item>
        <item name="android:windowAnimationStyle">@null</item>
    </style>
</resources>
XML_EOF

echo "3/3  Done."
echo "In Android Studio: File > Sync Project with Gradle Files (it downloads the OCR libraries), then Run."
echo "Undo: copy the files in $DEST/.backup_scan back and delete app/src/main/java/com/aikeyboard/scan/"
