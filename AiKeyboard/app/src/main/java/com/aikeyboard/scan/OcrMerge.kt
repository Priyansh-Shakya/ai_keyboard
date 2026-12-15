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
