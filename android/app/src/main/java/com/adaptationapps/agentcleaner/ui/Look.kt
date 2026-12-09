package com.adaptationapps.agentcleaner.ui

import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.adaptationapps.agentcleaner.engine.Gallery
import com.adaptationapps.agentcleaner.engine.Shot
import com.adaptationapps.agentcleaner.engine.asSize
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Workshop palette: warm paper, pine and a tangerine spark. */
object Hue {
    val paper = Color(0xFFF6F2E9)
    val card = Color(0xFFFFFDF8)
    val ink = Color(0xFF1A221F)
    val pine = Color(0xFF167255)
    val spark = Color(0xFFF4852E)
    val mist = Color(0x8C1A221F)
    val line = Color(0x141A221F)
}

@Composable
fun AgentTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = Hue.pine, onPrimary = Color.White, secondary = Hue.spark,
            background = Hue.paper, surface = Hue.card, onSurface = Hue.ink, onBackground = Hue.ink,
        ),
        content = content,
    )
}

/** The little helper drawn from plain shapes. */
@Composable
fun AgentFace(size: Dp = 64.dp) {
    Box(Modifier.size(size).clip(RoundedCornerShape(size * 0.3f)).background(Hue.pine), contentAlignment = Alignment.Center) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Row(horizontalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(size * 0.16f)) {
                Box(Modifier.size(size * 0.17f).clip(CircleShape).background(Color.White))
                Box(Modifier.size(size * 0.17f).clip(CircleShape).background(Color.White))
            }
            Box(Modifier.padding(top = size * 0.18f).size(size * 0.34f, size * 0.08f).clip(CircleShape).background(Hue.spark))
        }
    }
}

@Composable
fun Slab(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Box(
        modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Hue.card)
            .border(1.dp, Hue.line, RoundedCornerShape(22.dp)).padding(18.dp)
    ) { content() }
}

private object LookCache : LruCache<Long, ImageBitmap>(160)

/** Lets store-screenshot renders supply pictures without a media library. */
object LookSource { var override: ((Shot) -> ImageBitmap?)? = null }

@Composable
fun Thumb(shot: Shot, modifier: Modifier = Modifier) {
    val ctx = LocalContext.current
    val picture by produceState(LookSource.override?.invoke(shot) ?: LookCache.get(shot.id), shot.id) {
        if (value == null) {
            value = withContext(Dispatchers.IO) { Gallery.look(ctx, shot, 256)?.asImageBitmap() }
            value?.let { LookCache.put(shot.id, it) }
        }
    }
    Box(modifier.background(Hue.line)) {
        picture?.let { Image(it, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) }
    }
}

@Composable
fun Pill(text: String, tint: Color = Hue.pine, modifier: Modifier = Modifier) {
    Text(
        text, color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
        modifier = modifier.clip(RoundedCornerShape(50)).background(tint).padding(horizontal = 8.dp, vertical = 3.dp),
    )
}

fun Shot.caption(): String = if (isClip) "${seconds.toInt()}s · ${bytes.asSize()}" else bytes.asSize()
