package com.adaptationapps.agentcleaner

import android.graphics.BitmapFactory
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.ViewList
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.adaptationapps.agentcleaner.engine.Cluster
import com.adaptationapps.agentcleaner.engine.Findings
import com.adaptationapps.agentcleaner.engine.Shelf
import com.adaptationapps.agentcleaner.engine.Shot
import com.adaptationapps.agentcleaner.engine.Stage
import com.adaptationapps.agentcleaner.ui.AgentTheme
import com.adaptationapps.agentcleaner.ui.HomeScreen
import com.adaptationapps.agentcleaner.ui.Hue
import com.adaptationapps.agentcleaner.ui.LookSource
import com.adaptationapps.agentcleaner.ui.SettingsScreen
import com.adaptationapps.agentcleaner.ui.ShelfScreen
import com.adaptationapps.agentcleaner.ui.ShelvesScreen
import org.junit.Rule
import org.junit.Test
import java.io.File

/** Renders the Play listing screens at 1080x2400 with made-up pictures. Run: ./gradlew recordPaparazziDebug */
class StoreShots {
    @get:Rule
    val paparazzi = Paparazzi(deviceConfig = DeviceConfig.PIXEL_6, useDeviceResolution = true, maxPercentDifference = 1.0)

    private val dir = File("src/test/resources/looks")
    private val pics = HashMap<Long, String>()
    private var next = 1L
    private val day = 86_400_000L
    private val now = 1_765_000_000_000L

    private fun shot(file: String, mb: Double, daysAgo: Int, clip: Boolean = false, secs: Double = 0.0, starred: Boolean = false): Shot {
        val id = next++
        pics[id] = file
        return Shot(id, Uri.parse("content://x/$id"), (mb * 1_000_000).toLong(), now - daysAgo * day - id * 1000, clip,
            4032, 3024, secs, "$file.jpg", "DCIM/Camera", starred, 0)
    }

    private val findings: Findings by lazy {
        val alike = (0 until 4).map { k ->
            val s = (0 until 3).map { j -> shot("alike${k}_$j", 3.1 + j * 0.4 + k * 0.2, 40 + k) }
            Cluster(s, s[2].id)
        }
        val twins = (0 until 3).map { k -> val a = shot("twin$k", 4.2 + k, 10); val b = shot("twin$k", 4.2 + k, 20); Cluster(listOf(a, b), a.id) }
        val grabs = (0 until 9).map { Cluster(listOf(shot("grab$it", 0.9 + it * 0.1, 60 + it)), null) }
        val soft = (0 until 6).map { Cluster(listOf(shot("soft$it", 2.8 + it * 0.3, 90 + it)), null) }
        val heavy = (0 until 4).map { Cluster(listOf(shot("clip$it", 640.0 - it * 120, 120 + it, clip = true, secs = 95.0 - it * 15)), null) }
        val shelves = mapOf(Shelf.Twins to twins, Shelf.Lookalikes to alike, Shelf.Grabs to grabs, Shelf.Soft to soft, Shelf.Heavy to heavy,
            Shelf.Recordings to listOf(Cluster(listOf(shot("grab3", 210.0, 30, clip = true, secs = 48.0)), null)))
        val marked = mapOf(
            Shelf.Twins to twins.flatMap { c -> c.shots.filter { it.id != c.keeper }.map { it.id } }.toSet(),
            Shelf.Lookalikes to alike.flatMap { c -> c.shots.filter { it.id != c.keeper }.map { it.id } }.toSet(),
            Shelf.Grabs to grabs.take(6).flatMap { c -> c.shots.map { it.id } }.toSet(),
            Shelf.Heavy to setOf(heavy[0].shots[0].id, heavy[1].shots[0].id),
        )
        Findings(stage = Stage.Ready, shelves = shelves, marked = marked, libraryCount = 8421)
    }

    private val cache = HashMap<String, ImageBitmap>()
    private fun look(s: Shot): ImageBitmap? = pics[s.id]?.let { name ->
        cache.getOrPut(name) {
            val raw = File(dir, "$name.rgb").readBytes()   // 360x360 RGB bytes
            val side = 360
            val px = IntArray(side * side) { i ->
                (0xFF shl 24) or ((raw[i * 3].toInt() and 0xFF) shl 16) or ((raw[i * 3 + 1].toInt() and 0xFF) shl 8) or (raw[i * 3 + 2].toInt() and 0xFF)
            }
            android.graphics.Bitmap.createBitmap(px, side, side, android.graphics.Bitmap.Config.ARGB_8888).asImageBitmap()
        }
    }

    @Composable
    private fun Frame(tab: Int, content: @Composable () -> Unit) {
        AgentTheme {
            Column(Modifier.fillMaxSize().background(Hue.paper)) {
                Column(Modifier.weight(1f)) { content() }
                if (tab >= 0) NavigationBar(containerColor = Hue.card) {
                    listOf("Agent" to Icons.Filled.Home, "Shelves" to Icons.Filled.ViewList, "Settings" to Icons.Filled.Settings).forEachIndexed { i, (l, ic) ->
                        NavigationBarItem(selected = i == tab, onClick = {}, icon = { Icon(ic, l) }, label = { Text(l) },
                            colors = NavigationBarItemDefaults.colors(selectedIconColor = Color.White, indicatorColor = Hue.pine, selectedTextColor = Hue.pine))
                    }
                }
            }
        }
    }

    private fun snap(name: String, tab: Int, body: @Composable () -> Unit) {
        LookSource.override = ::look
        paparazzi.snapshot(name) { Frame(tab, body) }
    }

    @Test fun agent() = snap("agent", 0) {
        HomeScreen(findings, false, 1_000_000_000L - 180_000_000L, 6_400_000_000L, {}, {}, {}, {}, true, 4)
    }
    @Test fun shelves() = snap("shelves", 1) { ShelvesScreen(findings, {}, {}) }
    @Test fun lookalikes() = snap("lookalikes", -1) { ShelfScreen(Shelf.Lookalikes, findings, false, 820_000_000L, {}, {}, {}, {}) }
    @Test fun twins() = snap("twins", -1) { ShelfScreen(Shelf.Twins, findings, false, 820_000_000L, {}, {}, {}, {}) }
    @Test fun heavy() = snap("heavy", -1) { ShelfScreen(Shelf.Heavy, findings, true, 0, {}, {}, {}, {}) }
    @Test fun settings() = snap("settings", 2) {
        SettingsScreen(false, "$1.99", null, false, {}, {}, {}, {}, {}, {}, starred = true, recent = 7)
    }
}
