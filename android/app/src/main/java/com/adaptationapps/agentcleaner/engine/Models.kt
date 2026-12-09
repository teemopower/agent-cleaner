package com.adaptationapps.agentcleaner.engine

import android.net.Uri

/** A kind of clutter the agent knows how to find. */
enum class Shelf(
    val label: String,
    val reason: String,
    val inSets: Boolean,
    val alwaysFree: Boolean,
) {
    Twins("Exact duplicates", "These are byte-for-byte copies. I keep one of each and delete the rest.", true, true),
    Lookalikes("Lookalike photos", "Shots taken seconds apart. I keep the favorite, the biggest or the oldest one.", true, false),
    Grabs("Screenshots", "Screenshots pile up fast. Have a quick look and delete the stale ones.", false, true),
    Soft("Blurry photos", "These came out soft or shaky. Check them before they go.", false, false),
    Heavy("Heavy videos", "Each of these is over 100 MB. Check them and delete the ones you do not need.", false, false),
    Recordings("Screen recordings", "Screen recordings are big and rarely needed twice.", false, false),
}

data class Shot(
    val id: Long,
    val uri: Uri,
    val bytes: Long,
    val takenMs: Long,
    val isClip: Boolean,
    val width: Int,
    val height: Int,
    val seconds: Double,
    val name: String,
    val folder: String,
    val starred: Boolean,
    val modifiedSec: Long,
) {
    val pixels: Long get() = width.toLong() * height.toLong()
}

data class Cluster(val shots: List<Shot>, val keeper: Long?) {
    val bytes: Long get() = shots.sumOf { it.bytes }
}

data class Imprint(val shot: Shot, val code: Long)

fun Long.asSize(): String {
    if (this < 1_000) return "$this B"
    val units = arrayOf("KB", "MB", "GB", "TB")
    var v = this.toDouble()
    var i = -1
    while (v >= 1_000 && i < units.lastIndex) { v /= 1_000; i++ }
    return if (v >= 100 || i == 0) "%.0f %s".format(v, units[i]) else "%.1f %s".format(v, units[i])
}
