package com.adaptationapps.agentcleaner.engine

import kotlin.math.abs

/** Pure grouping rules, free of Android so they can be unit tested. */
object Sorter {
    fun gap(a: Long, b: Long): Int = java.lang.Long.bitCount(a xor b)

    /** Favorites first, then most pixels, then biggest file, then oldest. */
    fun keeper(shots: List<Shot>): Long? =
        shots.maxWithOrNull(
            compareBy<Shot> { if (it.starred) 1 else 0 }
                .thenBy { it.pixels }
                .thenBy { it.bytes }
                .thenBy { -it.takenMs }
        )?.id

    /** Runs of near-identical frames taken close together in time. */
    fun lookalikes(
        prints: List<Imprint>,
        skipping: Set<Long>,
        windowMs: Long = 120_000,
        tolerance: Int = 10,
        cap: Int = 20,
    ): List<Cluster> {
        val line = prints.filter { it.shot.id !in skipping }.sortedBy { it.shot.takenMs }
        val out = ArrayList<Cluster>()
        var run = ArrayList<Imprint>()
        fun close() {
            if (run.size > 1) {
                val shots = run.map { it.shot }
                out += Cluster(shots, keeper(shots))
            }
            run = ArrayList()
        }
        for (p in line) {
            val last = run.lastOrNull()
            if (last == null) { run.add(p); continue }
            val apart = abs(p.shot.takenMs - last.shot.takenMs)
            if (apart <= windowMs && gap(p.code, last.code) <= tolerance && run.size < cap) run.add(p)
            else { close(); run.add(p) }
        }
        close()
        return out.sortedByDescending { it.bytes }
    }
}
