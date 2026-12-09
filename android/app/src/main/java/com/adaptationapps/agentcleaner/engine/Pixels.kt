package com.adaptationapps.agentcleaner.engine

import android.graphics.Bitmap
import kotlin.math.abs
import kotlin.math.max

/** Picture math: a 64-bit difference fingerprint and a crispness score. */
object Pixels {
    private fun grays(src: Bitmap, w: Int, h: Int): IntArray {
        val scaled = Bitmap.createScaledBitmap(src, w, h, true)
        val raw = IntArray(w * h)
        scaled.getPixels(raw, 0, w, 0, 0, w, h)
        if (scaled !== src) scaled.recycle()
        return IntArray(w * h) { i ->
            val c = raw[i]
            ((((c shr 16) and 0xFF) * 299 + ((c shr 8) and 0xFF) * 587 + (c and 0xFF) * 114) / 1000)
        }
    }

    /** 9x8 grey grid; each bit says whether a cell is brighter than its right neighbour. */
    fun fingerprint(src: Bitmap): Long {
        val g = grays(src, 9, 8)
        var code = 0L
        var bit = 0
        for (y in 0 until 8) for (x in 0 until 8) {
            if (g[y * 9 + x] > g[y * 9 + x + 1]) code = code or (1L shl bit)
            bit++
        }
        return code
    }

    private fun percentile(hist: IntArray, total: Int, q: Double): Int {
        val goal = total * q
        var run = 0
        for (i in hist.indices) { run += hist[i]; if (run >= goal) return i }
        return hist.lastIndex
    }

    /**
     * Peak edge steepness (99.5th percentile of the Sobel gradient) divided by the picture's
     * tone spread. Soft pictures score low. Null when the picture is too flat to judge.
     */
    fun crispness(src: Bitmap): Double? {
        val side = 512
        val g = grays(src, side, side)
        val tones = IntArray(256)
        for (v in g) tones[v]++
        val spread = percentile(tones, g.size, 0.95) - percentile(tones, g.size, 0.05)
        if (spread < 20) return null
        val bins = IntArray(1024)
        var seen = 0
        for (y in 1 until side - 1) for (x in 1 until side - 1) {
            val i = y * side + x
            val gx = -g[i - side - 1] - 2 * g[i - 1] - g[i + side - 1] + g[i - side + 1] + 2 * g[i + 1] + g[i + side + 1]
            val gy = -g[i - side - 1] - 2 * g[i - side] - g[i - side + 1] + g[i + side - 1] + 2 * g[i + side] + g[i + side + 1]
            val mag = max(abs(gx), abs(gy)) / 8.0
            bins[minOf(1023, (mag * 2).toInt())]++
            seen++
        }
        val peak = percentile(bins, seen, 0.995) / 2.0
        return peak / spread
    }

    const val SOFT_BELOW = 0.235
}
