package com.adaptationapps.agentcleaner

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.ViewList
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.adaptationapps.agentcleaner.engine.Keeper
import com.adaptationapps.agentcleaner.engine.Scout
import com.adaptationapps.agentcleaner.engine.Shelf
import com.adaptationapps.agentcleaner.engine.Shot
import com.adaptationapps.agentcleaner.engine.Stage
import com.adaptationapps.agentcleaner.engine.asSize
import com.adaptationapps.agentcleaner.money.Ads
import com.adaptationapps.agentcleaner.money.BannerStrip
import com.adaptationapps.agentcleaner.money.Till
import com.adaptationapps.agentcleaner.ui.AgentTheme
import com.adaptationapps.agentcleaner.ui.HomeScreen
import com.adaptationapps.agentcleaner.ui.Hue
import com.adaptationapps.agentcleaner.ui.SettingsScreen
import com.adaptationapps.agentcleaner.ui.ShelfScreen
import com.adaptationapps.agentcleaner.ui.ShelvesScreen
import com.adaptationapps.agentcleaner.ui.SweepingScreen
import com.adaptationapps.agentcleaner.ui.WelcomeScreen

private const val PRIVACY_URL = "https://teemopower.github.io/agent-cleaner/privacy.html"

private enum class Tab(val label: String, val icon: ImageVector) {
    Home("Agent", Icons.Filled.Home), Shelves("Shelves", Icons.Filled.ViewList), Settings("Settings", Icons.Filled.Settings)
}

class MainActivity : ComponentActivity() {
    private val scout: Scout by viewModels()
    private lateinit var till: Till
    private var adsReady by mutableStateOf(false)
    private var denied by mutableStateOf(false)

    private val wanted: Array<String>
        get() = if (Build.VERSION.SDK_INT >= 33) arrayOf(Manifest.permission.READ_MEDIA_IMAGES, Manifest.permission.READ_MEDIA_VIDEO)
        else arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)

    private fun hasAccess() = wanted.all { checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        till = Till(this).also { it.start() }
        if (hasAccess()) scout.begin() else scout.needAccess()
        if (!till.unlocked.value) Ads.consent(this) { adsReady = true }
        setContent { AgentTheme { Root() } }
    }

    @Composable
    private fun Root() {
        val f by scout.state.collectAsState()
        val pro by till.unlocked.collectAsState()
        val price by till.price.collectAsState()
        val note by till.note.collectAsState()
        var tab by remember { mutableStateOf(Tab.Home) }
        var open by remember { mutableStateOf<Shelf?>(null) }
        var paywall by remember { mutableStateOf(false) }
        var tick by remember { mutableIntStateOf(0) }
        var pending by remember { mutableStateOf<Pair<List<Shot>, Shelf>?>(null) }
        val owner = LocalLifecycleOwner.current

        DisposableEffect(owner) {
            val obs = LifecycleEventObserver { _, e ->
                if (e == Lifecycle.Event.ON_START) {
                    if (hasAccess()) { if (f.stage == Stage.NeedsAccess) scout.begin() else scout.sweepIfStale() }
                    tick++
                }
            }
            owner.lifecycle.addObserver(obs)
            onDispose { owner.lifecycle.removeObserver(obs) }
        }

        val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
            if (hasAccess()) { denied = false; scout.begin() } else denied = true
        }
        val confirm = rememberLauncherForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) { r ->
            val p = pending
            pending = null
            if (r.resultCode == RESULT_OK && p != null) {
                scout.afterDelete(p.first, p.second, pro)
                Toast.makeText(this, "Freed ${p.first.sumOf { it.bytes }.asSize()}", Toast.LENGTH_SHORT).show()
                tick++
                com.adaptationapps.agentcleaner.engine.Ovation.afterCleanup(this, scout.keeper.lifetimeFreed)
            }
        }

        fun startDelete(shelf: Shelf) {
            val going = scout.plan(shelf, pro)
            val marked = f.markedShots(shelf)
            if (going.isEmpty() && marked.isNotEmpty()) { paywall = true; return }
            if (going.size < marked.size) Toast.makeText(this, "Free limit reached. ${marked.size - going.size} items stay marked for later.", Toast.LENGTH_LONG).show()
            if (going.isEmpty()) return
            pending = going to shelf
            confirm.launch(IntentSenderRequest.Builder(scout.deleteIntent(going)).build())
        }

        fun watch() {
            Ads.showReward(this, onEarned = {
                if (scout.keeper.grantBonus()) Toast.makeText(this, "+500 MB of free deleting added", Toast.LENGTH_SHORT).show()
                tick++
            }, onUnavailable = { Toast.makeText(this, "No video is ready yet. Try again in a moment.", Toast.LENGTH_SHORT).show() })
        }

        BackHandler(enabled = open != null) { open = null }
        val showAds = !pro && adsReady

        Column(Modifier.fillMaxSize().background(Hue.paper).statusBarsPadding()) {
            when (f.stage) {
                Stage.NeedsAccess, Stage.Idle -> {
                    if (f.stage == Stage.NeedsAccess) WelcomeScreen(denied = denied, onAllow = {
                        if (denied && !shouldShowRationale()) startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
                        else ask.launch(wanted)
                    }) else SweepingScreen(f.progress)
                }
                Stage.Sweeping -> SweepingScreen(f.progress)
                Stage.Ready -> {
                    val shelf = open
                    Column(Modifier.weight(1f)) {
                        if (shelf != null) {
                            ShelfScreen(shelf, f, pro, scout.keeper.left, onBack = { open = null },
                                onToggle = { scout.toggle(it, shelf) }, onAll = { scout.setAll(it, shelf) }, onDelete = { startDelete(shelf) })
                        } else when (tab) {
                            Tab.Home -> {
                                tick.let { }
                                HomeScreen(f, pro, scout.keeper.left, scout.keeper.lifetimeFreed, onReview = { tab = Tab.Shelves }, onScan = { scout.begin() },
                                    onWatch = { watch() }, onPro = { paywall = true }, canWatch = Ads.ready,
                                    watchesLeft = Keeper.MAX_WATCHED - scout.keeper.adsWatched)
                            }
                            Tab.Shelves -> ShelvesScreen(f, onOpen = { open = it }, onScan = { scout.begin() })
                            Tab.Settings -> {
                                var starred by remember { mutableStateOf(scout.keeper.spareStarred) }
                                var recent by remember { mutableIntStateOf(scout.keeper.spareRecentDays) }
                                SettingsScreen(pro, price, note, Ads.privacyChoicesNeeded(this@MainActivity),
                                    onStarred = { starred = it; scout.keeper.spareStarred = it; scout.applyRules() },
                                    onRecent = { recent = it; scout.keeper.spareRecentDays = it; scout.applyRules() },
                                    onBuy = { till.buy(this@MainActivity) }, onRestore = { till.restore() },
                                    onChoices = { Ads.showPrivacyChoices(this@MainActivity) },
                                    onPrivacy = { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(PRIVACY_URL))) },
                                    starred = starred, recent = recent)
                            }
                        }
                    }
                    if (shelf == null) {
                        if (showAds) BannerStrip(Modifier.fillMaxWidth(), ready = true)
                        NavigationBar(containerColor = Hue.card) {
                            for (t in Tab.entries) NavigationBarItem(
                                selected = tab == t, onClick = { tab = t }, icon = { Icon(t.icon, t.label) }, label = { Text(t.label) },
                                colors = NavigationBarItemDefaults.colors(selectedIconColor = Color_White, indicatorColor = Hue.pine, selectedTextColor = Hue.pine),
                            )
                        }
                    }
                }
            }
        }

        if (paywall) AlertDialog(
            onDismissRequest = { paywall = false },
            title = { Text(if (pro) "You have Pro" else "Free limit reached") },
            text = {
                Text("This shelf uses your free ${(Keeper.MONTHLY).asSize()} a month. Pro removes the limit and the ads with one payment, no subscription. " +
                    "Or watch a short video for ${Keeper.BONUS.asSize()} more.")
            },
            confirmButton = {
                Button(onClick = { paywall = false; till.buy(this@MainActivity) }, colors = ButtonDefaults.buttonColors(containerColor = Hue.spark)) {
                    Text(price?.let { "Unlock Pro · $it" } ?: "Unlock Pro")
                }
            },
            dismissButton = {
                Column {
                    if (Keeper.MAX_WATCHED - scout.keeper.adsWatched > 0) OutlinedButton(onClick = { paywall = false; watch() }, enabled = Ads.ready) { Text("Watch a video") }
                    TextButton(onClick = { paywall = false }) { Text("Not now") }
                }
            },
        )
        LaunchedEffect(note) { }
    }

    private fun shouldShowRationale() = wanted.any { shouldShowRequestPermissionRationale(it) }
}

private val Color_White = androidx.compose.ui.graphics.Color.White
