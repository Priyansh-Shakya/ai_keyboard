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
