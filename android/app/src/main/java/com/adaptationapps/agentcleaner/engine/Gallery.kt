package com.adaptationapps.agentcleaner.engine

import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import android.provider.MediaStore
import android.util.Size
import java.security.MessageDigest

/** Everything that talks to the phone's media library. */
object Gallery {
    private val photoFiles: Uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
    private val clipFiles: Uri = MediaStore.Video.Media.EXTERNAL_CONTENT_URI

    fun count(ctx: Context): Int = tally(ctx.contentResolver, photoFiles) + tally(ctx.contentResolver, clipFiles)

    private fun tally(cr: ContentResolver, from: Uri): Int =
        cr.query(from, arrayOf(MediaStore.MediaColumns._ID), null, null, null)?.use { it.count } ?: 0

    fun everything(ctx: Context): List<Shot> = list(ctx, photoFiles, false) + list(ctx, clipFiles, true)

    private fun list(ctx: Context, from: Uri, clip: Boolean): List<Shot> {
        val cols = buildList {
            add(MediaStore.MediaColumns._ID)
            add(MediaStore.MediaColumns.SIZE)
            add(MediaStore.MediaColumns.DATE_TAKEN)
            add(MediaStore.MediaColumns.DATE_ADDED)
            add(MediaStore.MediaColumns.DATE_MODIFIED)
            add(MediaStore.MediaColumns.WIDTH)
            add(MediaStore.MediaColumns.HEIGHT)
            add(MediaStore.MediaColumns.DISPLAY_NAME)
            add(MediaStore.MediaColumns.RELATIVE_PATH)
            add(MediaStore.MediaColumns.IS_FAVORITE)
            if (clip) add(MediaStore.MediaColumns.DURATION)
        }.toTypedArray()
        val out = ArrayList<Shot>()
        ctx.contentResolver.query(from, cols, "${MediaStore.MediaColumns.IS_TRASHED}=0", null, null)?.use { c ->
            val iId = c.getColumnIndexOrThrow(cols[0])
            val iSize = c.getColumnIndexOrThrow(cols[1])
            val iTaken = c.getColumnIndexOrThrow(cols[2])
            val iAdded = c.getColumnIndexOrThrow(cols[3])
            val iMod = c.getColumnIndexOrThrow(cols[4])
            val iW = c.getColumnIndexOrThrow(cols[5])
            val iH = c.getColumnIndexOrThrow(cols[6])
            val iName = c.getColumnIndexOrThrow(cols[7])
            val iPath = c.getColumnIndexOrThrow(cols[8])
            val iFav = c.getColumnIndexOrThrow(cols[9])
            val iLen = if (clip) c.getColumnIndexOrThrow(cols[10]) else -1
            while (c.moveToNext()) {
                val id = c.getLong(iId)
                val added = c.getLong(iAdded) * 1000
                val taken = c.getLong(iTaken).takeIf { it > 0 } ?: added
                out += Shot(
                    id = if (clip) -id else id,   // clips use negative ids so the two tables never collide
                    uri = ContentUris.withAppendedId(from, id),
                    bytes = c.getLong(iSize),
                    takenMs = taken,
                    isClip = clip,
                    width = c.getInt(iW),
                    height = c.getInt(iH),
                    seconds = if (clip) c.getLong(iLen) / 1000.0 else 0.0,
                    name = c.getString(iName).orEmpty(),
                    folder = c.getString(iPath).orEmpty(),
                    starred = c.getInt(iFav) == 1,
                    modifiedSec = c.getLong(iMod),
                )
            }
        }
        return out
    }

    /** A small square look at a photo or clip, or null when the system cannot make one. */
    fun look(ctx: Context, shot: Shot, side: Int): Bitmap? =
        try { ctx.contentResolver.loadThumbnail(shot.uri, Size(side, side), null) } catch (_: Exception) { null }

    /** Fingerprint of a whole file, used to confirm two files are the same bytes. */
    fun digest(ctx: Context, shot: Shot): String? {
        return try {
            val sha = MessageDigest.getInstance("SHA-1")
            val stream = ctx.contentResolver.openInputStream(shot.uri) ?: return null
            stream.use { ins ->
                val buf = ByteArray(64 * 1024)
                while (true) { val n = ins.read(buf); if (n < 0) break; sha.update(buf, 0, n) }
            }
            sha.digest().joinToString("") { "%02x".format(it) }
        } catch (_: Exception) { null }
    }

    /** Asks Android to move these to its trash after the person confirms; they can be restored for about 30 days. */
    fun deleteRequest(ctx: Context, shots: List<Shot>) =
        MediaStore.createTrashRequest(ctx.contentResolver, shots.map { it.uri }, true).intentSender
}
