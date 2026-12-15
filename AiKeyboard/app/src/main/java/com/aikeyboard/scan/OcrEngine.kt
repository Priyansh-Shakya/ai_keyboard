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
