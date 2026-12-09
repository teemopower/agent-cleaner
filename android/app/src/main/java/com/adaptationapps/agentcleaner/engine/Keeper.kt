package com.adaptationapps.agentcleaner.engine

import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** House rules, the free monthly deleting allowance, and lifetime numbers, all kept on the phone. */
class Keeper(ctx: Context) {
    private val prefs = ctx.getSharedPreferences("agent.keeper", Context.MODE_PRIVATE)

    var spareStarred: Boolean
        get() = prefs.getBoolean("spareStarred", true)
        set(v) { prefs.edit().putBoolean("spareStarred", v).apply() }

    var spareRecentDays: Int
        get() = prefs.getInt("spareRecentDays", 7)
        set(v) { prefs.edit().putInt("spareRecentDays", v).apply() }

    fun protects(shot: Shot, now: Long = System.currentTimeMillis()): Boolean {
        if (spareStarred && shot.starred) return true
        if (spareRecentDays > 0 && now - shot.takenMs < spareRecentDays * 86_400_000L) return true
        return false
    }

    private fun month(): String = SimpleDateFormat("yyyy-MM", Locale.US).format(Date())

    private fun fresh(): Boolean = prefs.getString("month", null) == month()

    val used: Long get() = if (fresh()) prefs.getLong("used", 0) else 0
    val bonus: Long get() = if (fresh()) prefs.getLong("bonus", 0) else 0
    val adsWatched: Int get() = if (fresh()) prefs.getInt("watched", 0) else 0
    val left: Long get() = maxOf(0L, MONTHLY + bonus - used)

    fun spend(bytes: Long) {
        val u = used + bytes; val b = bonus; val w = adsWatched
        prefs.edit().putString("month", month()).putLong("used", u).putLong("bonus", b).putInt("watched", w).apply()
    }

    /** One watched video adds a slice, a few times a month at most. */
    fun grantBonus(): Boolean {
        if (adsWatched >= MAX_WATCHED) return false
        val u = used; val b = bonus + BONUS; val w = adsWatched + 1
        prefs.edit().putString("month", month()).putLong("used", u).putLong("bonus", b).putInt("watched", w).apply()
        return true
    }

    fun recordFreed(bytes: Long) { prefs.edit().putLong("freed", lifetimeFreed + bytes).apply() }
    val lifetimeFreed: Long get() = prefs.getLong("freed", 0)

    companion object {
        const val MONTHLY = 1_000_000_000L
        const val BONUS = 500_000_000L
        const val MAX_WATCHED = 4
    }
}
