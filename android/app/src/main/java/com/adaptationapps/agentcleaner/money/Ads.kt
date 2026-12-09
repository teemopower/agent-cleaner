package com.adaptationapps.agentcleaner.money

import android.app.Activity
import android.content.Context
import android.util.DisplayMetrics
import android.widget.FrameLayout
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import com.adaptationapps.agentcleaner.BuildConfig
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdListener
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Ads for the free version only: a banner on list screens and an optional watch-a-video
 * for extra deleting room. Nothing loads until the privacy-consent step allows it.
 */
object Ads {
    private val started = AtomicBoolean(false)
    private var reward: RewardedAd? = null
    private var loading = false

    fun consent(activity: Activity, onReady: () -> Unit) {
        val info = UserMessagingPlatform.getConsentInformation(activity)
        info.requestConsentInfoUpdate(
            activity, ConsentRequestParameters.Builder().build(),
            {
                UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) {
                    if (info.canRequestAds()) begin(activity, onReady)
                }
            },
            { if (info.canRequestAds()) begin(activity, onReady) },
        )
        if (info.canRequestAds()) begin(activity, onReady)
    }

    private fun begin(ctx: Context, onReady: () -> Unit) {
        if (started.compareAndSet(false, true)) {
            MobileAds.initialize(ctx.applicationContext) { preload(ctx) }
            onReady()
        }
    }

    val ready: Boolean get() = started.get()

    fun privacyChoicesNeeded(ctx: Context): Boolean =
        UserMessagingPlatform.getConsentInformation(ctx).privacyOptionsRequirementStatus ==
            ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED

    fun showPrivacyChoices(activity: Activity) { UserMessagingPlatform.showPrivacyOptionsForm(activity) { } }

    fun preload(ctx: Context) {
        if (!started.get() || loading || reward != null) return
        loading = true
        RewardedAd.load(ctx.applicationContext, BuildConfig.REWARD_UNIT, AdRequest.Builder().build(),
            object : RewardedAdLoadCallback() {
                override fun onAdLoaded(ad: RewardedAd) { reward = ad; loading = false }
                override fun onAdFailedToLoad(e: LoadAdError) { reward = null; loading = false }
            })
    }

    val rewardReady: Boolean get() = reward != null

    fun showReward(activity: Activity, onEarned: () -> Unit, onUnavailable: () -> Unit) {
        val ad = reward
        if (ad == null) { preload(activity); onUnavailable(); return }
        reward = null
        ad.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() { preload(activity) }
            override fun onAdFailedToShowFullScreenContent(e: AdError) { preload(activity) }
        }
        ad.show(activity) { onEarned() }
    }

    private fun bannerSize(ctx: Context, widthDp: Int): AdSize =
        AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(ctx, widthDp)
}

/** A banner pinned wherever it is placed. Draws nothing until ads are allowed. */
@Composable
fun BannerStrip(modifier: Modifier = Modifier, ready: Boolean) {
    if (!ready) return
    val ctx = LocalContext.current
    val widthDp = remember {
        val m: DisplayMetrics = ctx.resources.displayMetrics
        (m.widthPixels / m.density).toInt()
    }
    AndroidView(
        modifier = modifier,
        factory = { c ->
            AdView(c).apply {
                setAdSize(AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(c, widthDp))
                adUnitId = BuildConfig.BANNER_UNIT
                layoutParams = FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT)
                adListener = object : AdListener() {}
                loadAd(AdRequest.Builder().build())
            }
        },
    )
}
