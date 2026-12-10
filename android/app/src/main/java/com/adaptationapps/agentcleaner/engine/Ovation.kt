package com.adaptationapps.agentcleaner.engine

import android.app.Activity
import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.play.core.review.ReviewManagerFactory

/**
 * Google Play's own rating sheet, shown after a cleanup that really helped:
 * 150 MB+ freed in total, or the second cleanup. Once per app version and at
 * least four days apart. Google may still choose not to show it.
 */
object Ovation {
    private const val BIG = 150_000_000L
    private const val QUIET_MS = 4L * 24 * 60 * 60 * 1000

    /** Pure rule, kept separate so it is easy to unit test. */
    fun due(cleanups: Int, lifetimeFreed: Long, askedFor: String?, lastAsk: Long, version: String, now: Long): Boolean {
        if (askedFor == version) return false
        if (lastAsk != 0L && now - lastAsk < QUIET_MS) return false
        return lifetimeFreed >= BIG || cleanups >= 2
    }

    fun afterCleanup(activity: Activity, lifetimeFreed: Long) {
        val p = activity.getSharedPreferences("ovation", Context.MODE_PRIVATE)
        val runs = p.getInt("runs", 0) + 1
        p.edit().putInt("runs", runs).apply()
        val version = runCatching { activity.packageManager.getPackageInfo(activity.packageName, 0).versionName }.getOrNull() ?: "?"
        val now = System.currentTimeMillis()
        if (!due(runs, lifetimeFreed, p.getString("asked", null), p.getLong("last", 0L), version, now)) return
        p.edit().putString("asked", version).putLong("last", now).apply()
        val manager = ReviewManagerFactory.create(activity)
        manager.requestReviewFlow().addOnCompleteListener { req ->
            if (!req.isSuccessful || activity.isFinishing) return@addOnCompleteListener
            // Let the "Freed …" toast land first.
            Handler(Looper.getMainLooper()).postDelayed({
                if (!activity.isFinishing) manager.launchReviewFlow(activity, req.result)
            }, 1500)
        }
    }
}
