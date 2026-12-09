package com.adaptationapps.agentcleaner.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.outlined.Circle
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.adaptationapps.agentcleaner.engine.Cluster
import com.adaptationapps.agentcleaner.engine.Findings
import com.adaptationapps.agentcleaner.engine.Keeper
import com.adaptationapps.agentcleaner.engine.Shelf
import com.adaptationapps.agentcleaner.engine.asSize

@Composable
fun WelcomeScreen(onAllow: () -> Unit, denied: Boolean) {
    Column(Modifier.fillMaxSize().padding(28.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        AgentFace(88.dp)
        Spacer(Modifier.height(24.dp))
        Text("Meet your Agent", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = Hue.ink)
        Spacer(Modifier.height(10.dp))
        Text(
            "I look through your photos and videos for duplicates, screenshots, blurry shots and heavy clips, then you choose what goes. " +
                "Everything is checked on this phone. Nothing is uploaded.",
            textAlign = TextAlign.Center, color = Hue.mist, fontSize = 16.sp,
        )
        Spacer(Modifier.height(28.dp))
        Button(onClick = onAllow, Modifier.fillMaxWidth().height(54.dp), colors = ButtonDefaults.buttonColors(containerColor = Hue.pine)) {
            Text(if (denied) "Open settings to allow access" else "Allow photo and video access", fontSize = 16.sp)
        }
        if (denied) {
            Spacer(Modifier.height(10.dp))
            Text("Agent Cleaner needs access to your photos and videos to find clutter.", color = Hue.mist, fontSize = 13.sp, textAlign = TextAlign.Center)
        }
    }
}

@Composable
fun SweepingScreen(progress: Float) {
    Column(Modifier.fillMaxSize().padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        AgentFace(80.dp)
        Spacer(Modifier.height(22.dp))
        Text("Looking through your library…", fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = Hue.ink)
        Spacer(Modifier.height(14.dp))
        LinearProgressIndicator(progress = { progress.coerceIn(0.03f, 1f) }, Modifier.fillMaxWidth(), color = Hue.pine, trackColor = Hue.line)
        Spacer(Modifier.height(10.dp))
        Text("The first scan takes a few minutes on a big library. Later scans are much faster.", color = Hue.mist, fontSize = 13.sp, textAlign = TextAlign.Center)
    }
}

@Composable
fun HomeScreen(
    f: Findings, pro: Boolean, keeper: Keeper, freedBefore: Long,
    onReview: () -> Unit, onScan: () -> Unit, onWatch: () -> Unit, onPro: () -> Unit, canWatch: Boolean, watchesLeft: Int,
) {
    LazyColumn(contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                AgentFace(44.dp)
                Spacer(Modifier.size(12.dp))
                Text("Agent Cleaner", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Hue.ink, modifier = Modifier.weight(1f))
                IconButton(onClick = onScan, enabled = !f.busy) { Icon(Icons.Filled.Refresh, "Scan again", tint = Hue.pine) }
            }
        }
        item {
            Slab {
                Column {
                    Text(if (f.busy) "Checking again…" else "I can free up", color = Hue.mist, fontSize = 14.sp)
                    Text(f.reclaimable.asSize(), fontSize = 44.sp, fontWeight = FontWeight.Bold, color = Hue.pine)
                    Text("already ticked using your house rules", color = Hue.mist, fontSize = 13.sp)
                    Spacer(Modifier.height(14.dp))
                    Button(onClick = onReview, Modifier.fillMaxWidth().height(52.dp), colors = ButtonDefaults.buttonColors(containerColor = Hue.pine)) {
                        Text("Review and delete", fontSize = 16.sp)
                    }
                }
            }
        }
        if (!pro) item {
            Slab {
                Column {
                    Text("Free deleting left this month", color = Hue.mist, fontSize = 13.sp)
                    Text(keeper.left.asSize(), fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Hue.ink)
                    Text("Duplicates and screenshots are always free to delete.", color = Hue.mist, fontSize = 12.sp)
                    Spacer(Modifier.height(12.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        if (watchesLeft > 0) OutlinedButton(onClick = onWatch, enabled = canWatch, modifier = Modifier.weight(1f)) {
                            Text("Watch a video for +500 MB", fontSize = 13.sp, textAlign = TextAlign.Center)
                        }
                        Button(onClick = onPro, modifier = Modifier.weight(1f), colors = ButtonDefaults.buttonColors(containerColor = Hue.spark)) {
                            Text("Get Pro", fontSize = 13.sp)
                        }
                    }
                }
            }
        }
        item {
            Slab {
                Column {
                    Text("Freed so far", color = Hue.mist, fontSize = 13.sp)
                    Text((keeper.lifetimeFreed).asSize(), fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Hue.ink)
                }
            }
        }
    }
}

@Composable
fun ShelvesScreen(f: Findings, onOpen: (Shelf) -> Unit, onScan: () -> Unit) {
    LazyColumn(contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Shelves", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = Hue.ink, modifier = Modifier.weight(1f))
                IconButton(onClick = onScan, enabled = !f.busy) { Icon(Icons.Filled.Refresh, "Scan again", tint = Hue.pine) }
            }
            if (f.busy) Text("Still looking, so some shelves may fill up.", color = Hue.mist, fontSize = 13.sp)
        }
        items(Shelf.entries.toList().size) { i ->
            val shelf = Shelf.entries[i]
            val n = f.shots(shelf).size
            Slab(Modifier.clickable { onOpen(shelf) }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(shelf.label, fontWeight = FontWeight.SemiBold, fontSize = 17.sp, color = Hue.ink)
                        Text(if (n == 0) (if (f.busy) "Looking…" else "Nothing here") else "$n items · ${f.weight(shelf).asSize()}", color = Hue.mist, fontSize = 13.sp)
                    }
                    if (shelf.alwaysFree) Pill("Free", Hue.pine)
                    Icon(Icons.Filled.ChevronRight, null, tint = Hue.mist)
                }
            }
        }
    }
}

@Composable
fun ShelfScreen(
    shelf: Shelf, f: Findings, pro: Boolean, keeper: Keeper,
    onBack: () -> Unit, onToggle: (Long) -> Unit, onAll: (Boolean) -> Unit, onDelete: () -> Unit,
) {
    val clusters: List<Cluster> = f.shelves[shelf].orEmpty()
    val picked = f.markedShots(shelf)
    val pickedBytes = picked.sumOf { it.bytes }
    Column(Modifier.fillMaxSize()) {
        Row(Modifier.padding(horizontal = 8.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back", tint = Hue.ink) }
            Text(shelf.label, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Hue.ink, modifier = Modifier.weight(1f))
            TextButton(onClick = { onAll(picked.isEmpty()) }) { Text(if (picked.isEmpty()) "Select all" else "Select none", color = Hue.pine) }
        }
        Text(shelf.reason, color = Hue.mist, fontSize = 13.sp, modifier = Modifier.padding(horizontal = 20.dp, vertical = 4.dp))
        if (clusters.isEmpty()) {
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                Text(if (f.busy) "Still looking…" else "Nothing here. Nice and tidy.", color = Hue.mist)
            }
        } else {
            LazyVerticalGrid(
                columns = GridCells.Fixed(3), modifier = Modifier.weight(1f),
                contentPadding = PaddingValues(12.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                for (c in clusters) {
                    if (shelf.inSets) item(span = { GridItemSpan(3) }) {
                        Text("${c.shots.size} copies · ${c.bytes.asSize()}", color = Hue.mist, fontSize = 12.sp, modifier = Modifier.padding(top = 10.dp, start = 4.dp))
                    }
                    items(c.shots, key = { it.id }) { s ->
                        val on = s.id in f.marked[shelf].orEmpty()
                        Box(Modifier.aspectRatio(1f).clip(RoundedCornerShape(10.dp)).clickable { onToggle(s.id) }) {
                            Thumb(s, Modifier.fillMaxSize())
                            if (on) Box(Modifier.fillMaxSize().background(Color(0x55000000)))
                            Icon(
                                if (on) Icons.Filled.CheckCircle else Icons.Outlined.Circle, null,
                                tint = if (on) Hue.spark else Color.White,
                                modifier = Modifier.align(Alignment.TopEnd).padding(6.dp).size(22.dp),
                            )
                            if (shelf.inSets && s.id == c.keeper) Pill("Keep", Hue.pine, Modifier.align(Alignment.TopStart).padding(6.dp))
                            Text(
                                s.caption(), color = Color.White, fontSize = 10.sp,
                                modifier = Modifier.align(Alignment.BottomStart).padding(6.dp).clip(RoundedCornerShape(6.dp)).background(Color(0x99000000)).padding(horizontal = 5.dp, vertical = 1.dp),
                            )
                        }
                    }
                }
            }
        }
        HorizontalDivider(color = Hue.line)
        Column(Modifier.background(Hue.card).padding(16.dp)) {
            if (!pro && !shelf.alwaysFree) Text("Free deleting left this month: ${keeper.left.asSize()}", color = Hue.mist, fontSize = 12.sp, modifier = Modifier.padding(bottom = 8.dp))
            Button(
                onClick = onDelete, enabled = picked.isNotEmpty(), modifier = Modifier.fillMaxWidth().height(52.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Hue.spark),
            ) { Text(if (picked.isEmpty()) "Pick what to delete" else "Delete ${picked.size} · ${pickedBytes.asSize()}", fontSize = 16.sp) }
        }
    }
}

@Composable
fun SettingsScreen(
    keeper: Keeper, pro: Boolean, price: String?, proNote: String?, canChoices: Boolean,
    onStarred: (Boolean) -> Unit, onRecent: (Int) -> Unit, onBuy: () -> Unit, onRestore: () -> Unit,
    onChoices: () -> Unit, onPrivacy: () -> Unit, starred: Boolean, recent: Int,
) {
    LazyColumn(contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        item { Text("Settings", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = Hue.ink) }
        item {
            Slab {
                Column {
                    Text("House rules", fontWeight = FontWeight.SemiBold, fontSize = 17.sp, color = Hue.ink)
                    Text("What I never tick on my own.", color = Hue.mist, fontSize = 13.sp)
                    Row(Modifier.fillMaxWidth().padding(top = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("Spare favorites", Modifier.weight(1f), color = Hue.ink)
                        Switch(checked = starred, onCheckedChange = onStarred)
                    }
                    Text("Spare photos newer than", color = Hue.ink, modifier = Modifier.padding(top = 8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 6.dp)) {
                        for (d in listOf(0, 7, 30)) {
                            val on = recent == d
                            OutlinedButton(
                                onClick = { onRecent(d) }, border = BorderStroke(1.dp, if (on) Hue.pine else Hue.line),
                                colors = ButtonDefaults.outlinedButtonColors(containerColor = if (on) Hue.pine else Color.Transparent, contentColor = if (on) Color.White else Hue.ink),
                            ) { Text(if (d == 0) "Off" else "$d days") }
                        }
                    }
                }
            }
        }
        item {
            Slab {
                Column {
                    Text(if (pro) "Agent Cleaner Pro is on" else "Agent Cleaner Pro", fontWeight = FontWeight.SemiBold, fontSize = 17.sp, color = Hue.ink)
                    Text(
                        if (pro) "Thank you. Unlimited deleting and no ads." else "One payment, no subscription. Unlimited deleting on every shelf and no ads.",
                        color = Hue.mist, fontSize = 13.sp,
                    )
                    if (!pro) {
                        Spacer(Modifier.height(12.dp))
                        Button(onClick = onBuy, Modifier.fillMaxWidth(), colors = ButtonDefaults.buttonColors(containerColor = Hue.spark)) {
                            Text(if (price != null) "Unlock Pro · $price" else "Unlock Pro")
                        }
                        TextButton(onClick = onRestore) { Text("Restore purchase", color = Hue.pine) }
                    }
                    proNote?.let { Text(it, color = Hue.mist, fontSize = 12.sp) }
                }
            }
        }
        item {
            Slab {
                Column {
                    Text("Privacy", fontWeight = FontWeight.SemiBold, fontSize = 17.sp, color = Hue.ink)
                    Text("Your photos are checked on this phone and never uploaded. The free version shows ads.", color = Hue.mist, fontSize = 13.sp)
                    TextButton(onClick = onPrivacy) { Text("Privacy policy", color = Hue.pine) }
                    if (canChoices) TextButton(onClick = onChoices) { Text("Ad privacy choices", color = Hue.pine) }
                }
            }
        }
    }
}
