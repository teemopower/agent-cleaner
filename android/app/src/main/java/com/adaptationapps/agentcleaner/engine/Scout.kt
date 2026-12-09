package com.adaptationapps.agentcleaner.engine

import android.app.Application
import android.content.IntentSender
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

enum class Stage { Idle, NeedsAccess, Sweeping, Ready }

data class Findings(
    val stage: Stage = Stage.Idle,
    val progress: Float = 0f,
    val refreshing: Boolean = false,
    val shelves: Map<Shelf, List<Cluster>> = emptyMap(),
    val marked: Map<Shelf, Set<Long>> = emptyMap(),
    val libraryCount: Int = 0,
) {
    fun shots(on: Shelf): List<Shot> = shelves[on].orEmpty().flatMap { it.shots }
    fun weight(on: Shelf): Long = shots(on).sumOf { it.bytes }
    fun markedShots(on: Shelf): List<Shot> { val ids = marked[on].orEmpty(); return shots(on).filter { it.id in ids } }
    fun markedWeight(on: Shelf): Long = markedShots(on).sumOf { it.bytes }
    val reclaimable: Long get() = Shelf.entries.sumOf { markedWeight(it) }
    val busy: Boolean get() = stage == Stage.Sweeping || stage == Stage.Idle || refreshing
}

/** Runs the library sweep and holds what it found and what is marked to go. */
class Scout(private val app: Application) : AndroidViewModel(app) {
    val keeper = Keeper(app)
    private val _state = MutableStateFlow(Findings())
    val state: StateFlow<Findings> = _state

    private var lastSweep = 0L
    private var sweeping = false
    private val pool: CoroutineDispatcher = Dispatchers.Default.limitedParallelism(4)
    private val cacheFile = File(app.filesDir, "looks.cache")

    fun needAccess() { _state.update { it.copy(stage = Stage.NeedsAccess) } }

    fun begin() { if (_state.value.stage != Stage.Sweeping) viewModelScope.launch { sweep() } }

    /** Called when the app comes back to the front. */
    fun sweepIfStale() {
        val s = _state.value
        if (s.stage != Stage.Ready || s.refreshing || sweeping) return
        val changed = Gallery.count(app) != s.libraryCount
        if (changed || System.currentTimeMillis() - lastSweep > 300_000) viewModelScope.launch { sweep() }
    }

    suspend fun sweep() {
        if (sweeping) return
        sweeping = true
        val had = _state.value
        _state.update {
            if (it.stage == Stage.Ready) it.copy(refreshing = true, progress = 0f)
            else it.copy(stage = Stage.Sweeping, progress = 0f)
        }
        try {
            val found = withContext(Dispatchers.IO) { walk() }
            val count = found.second
            _state.update { it.copy(shelves = found.first, libraryCount = count) }
            remark(keepFrom = had)
            _state.update { it.copy(stage = Stage.Ready, refreshing = false, progress = 1f) }
            lastSweep = System.currentTimeMillis()
        } catch (e: SecurityException) {
            _state.update { it.copy(stage = Stage.NeedsAccess, refreshing = false) }
        } finally {
            sweeping = false
        }
    }

    private fun push(p: Float) { _state.update { it.copy(progress = p) } }

    private fun isGrab(s: Shot) = !s.isClip &&
        (s.folder.contains("Screenshot", true) || s.name.startsWith("Screenshot", true) || s.name.startsWith("Screen_", true))

    private fun isRecording(s: Shot) = s.isClip &&
        (s.folder.contains("Screen record", true) || s.folder.contains("ScreenRecord", true) ||
            s.name.startsWith("Screenrecord", true) || s.name.startsWith("Screen_Recording", true) ||
            s.name.startsWith("Screen Recording", true) || s.name.startsWith("Record_", true))

    private suspend fun walk(): Pair<Map<Shelf, List<Cluster>>, Int> {
        val all = Gallery.everything(app).filter { it.bytes > 0 }
        val out = LinkedHashMap<Shelf, List<Cluster>>()

        // Exact duplicates: same size first, then the same bytes.
        val twinSets = ArrayList<Cluster>()
        val sameSize = all.groupBy { it.bytes to it.isClip }.values.filter { it.size > 1 }
        val hashJobs = sameSize.flatten()
        var done = 0
        val digests = withContext(pool) {
            hashJobs.map { s -> async { s.id to Gallery.digest(app, s) } }.awaitAll()
        }.toMap()
        done = hashJobs.size
        for (group in sameSize) {
            val byHash = group.groupBy { digests[it.id] }.filterKeys { it != null }.values.filter { it.size > 1 }
            for (same in byHash) {
                twinSets += Cluster(same.sortedBy { it.takenMs }, Sorter.keeper(same))
            }
        }
        out[Shelf.Twins] = twinSets.sortedByDescending { it.bytes }
        val inTwins = twinSets.flatMap { c -> c.shots.map { it.id } }.toSet()
        push(0.2f)

        // Shelves found from names, folders and sizes alone.
        out[Shelf.Grabs] = all.filter { isGrab(it) }.sortedByDescending { it.takenMs }.map { Cluster(listOf(it), null) }
        out[Shelf.Recordings] = all.filter { isRecording(it) }.sortedByDescending { it.bytes }.map { Cluster(listOf(it), null) }
        out[Shelf.Heavy] = all.filter { it.isClip && it.bytes >= HEAVY && !isRecording(it) }
            .sortedByDescending { it.bytes }.map { Cluster(listOf(it), null) }

        // Photos: one 512 px look gives both the fingerprint and the crispness.
        val photos = all.filter { !it.isClip && !isGrab(it) }
        val looks = readCache()
        val todo = photos.filter { looks[it.id]?.mod != it.modifiedSec }
        val total = maxOf(1, todo.size)
        var finished = 0
        val fresh = withContext(pool) {
            todo.chunked(64).flatMap { chunk ->
                val part = chunk.map { s ->
                    async {
                        val bmp = Gallery.look(app, s, 512)
                        val r = bmp?.let { Look(s.modifiedSec, Pixels.fingerprint(it), Pixels.crispness(it)) }
                        bmp?.recycle()
                        s.id to r
                    }
                }.awaitAll()
                finished += chunk.size
                push(0.2f + 0.78f * finished / total)
                part
            }
        }
        for ((id, r) in fresh) if (r != null) looks[id] = r
        writeCache(looks, photos.map { it.id }.toSet())

        val prints = photos.mapNotNull { s -> looks[s.id]?.let { Imprint(s, it.code) } }
        val skip = inTwins
        val alike = Sorter.lookalikes(prints, skipping = skip)
        out[Shelf.Lookalikes] = alike
        out[Shelf.Soft] = photos.filter { s ->
            val c = looks[s.id]?.crisp
            s.id !in skip && c != null && c < Pixels.SOFT_BELOW
        }.sortedByDescending { it.bytes }.map { Cluster(listOf(it), null) }

        return out to all.size
    }

    // ---- small on-disk cache so a re-scan only looks at new or changed photos ----
    private data class Look(val mod: Long, val code: Long, val crisp: Double?)

    private fun readCache(): HashMap<Long, Look> {
        val m = HashMap<Long, Look>()
        try {
            if (cacheFile.exists()) cacheFile.forEachLine { line ->
                val p = line.split('|')
                if (p.size == 4) m[p[0].toLong()] = Look(p[1].toLong(), p[2].toLong(), p[3].toDoubleOrNull())
            }
        } catch (_: Exception) { m.clear() }
        return m
    }

    private fun writeCache(m: Map<Long, Look>, keep: Set<Long>) {
        try {
            cacheFile.bufferedWriter().use { w ->
                for ((id, l) in m) if (id in keep) w.write("$id|${l.mod}|${l.code}|${l.crisp ?: "x"}\n")
            }
        } catch (_: Exception) { }
    }

    // ---- marking ----
    private fun remark(keepFrom: Findings) {
        _state.update { cur ->
            val next = HashMap<Shelf, Set<Long>>()
            for (shelf in Shelf.entries) {
                val known = keepFrom.shots(shelf).map { it.id }.toSet()
                val present = cur.shots(shelf).map { it.id }.toSet()
                val byRules: Set<Long> = if (shelf.inSets) cur.shelves[shelf].orEmpty().flatMap { c ->
                    c.shots.filter { it.id != c.keeper && !keeper.protects(it) }.map { it.id }
                }.toSet() else emptySet()
                next[shelf] = if (known.isEmpty()) byRules
                else (keepFrom.marked[shelf].orEmpty() intersect present) union (byRules - known)
            }
            cur.copy(marked = next)
        }
    }

    fun applyRules() { remark(keepFrom = Findings()) }

    fun toggle(id: Long, shelf: Shelf) {
        _state.update { cur ->
            val now = cur.marked[shelf].orEmpty()
            cur.copy(marked = cur.marked + (shelf to if (id in now) now - id else now + id))
        }
    }

    fun setAll(on: Boolean, shelf: Shelf) {
        _state.update { cur ->
            val ids: Set<Long> = when {
                !on -> emptySet()
                shelf.inSets -> cur.shelves[shelf].orEmpty().flatMap { c -> c.shots.filter { it.id != c.keeper }.map { it.id } }.toSet()
                else -> cur.shots(shelf).map { it.id }.toSet()
            }
            cur.copy(marked = cur.marked + (shelf to ids))
        }
    }

    // ---- deleting ----
    /** What would go now on this shelf, trimmed to the free allowance when it applies. */
    fun plan(shelf: Shelf, pro: Boolean): List<Shot> {
        val picked = _state.value.markedShots(shelf)
        if (pro || shelf.alwaysFree) return picked
        var room = keeper.left
        return picked.filter { if (it.bytes <= room) { room -= it.bytes; true } else false }
    }

    fun deleteIntent(shots: List<Shot>): IntentSender = Gallery.deleteRequest(app, shots)

    /** Call once Android confirms the files are gone. */
    fun afterDelete(gone: List<Shot>, shelf: Shelf, pro: Boolean) {
        val ids = gone.map { it.id }.toSet()
        val bytes = gone.sumOf { it.bytes }
        keeper.recordFreed(bytes)
        if (!pro && !shelf.alwaysFree) keeper.spend(bytes)
        _state.update { cur ->
            val shelves = cur.shelves.mapValues { (s, clusters) ->
                clusters.mapNotNull { c ->
                    val left = c.shots.filter { it.id !in ids }
                    if (s.inSets && left.size < 2) null
                    else if (left.isEmpty()) null
                    else c.copy(shots = left, keeper = if (c.keeper in ids) Sorter.keeper(left) else c.keeper)
                }
            }
            cur.copy(shelves = shelves, marked = cur.marked.mapValues { (_, v) -> v - ids })
        }
    }

    companion object { const val HEAVY = 100_000_000L }
}
