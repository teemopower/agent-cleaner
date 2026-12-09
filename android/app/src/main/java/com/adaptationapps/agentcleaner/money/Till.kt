package com.adaptationapps.agentcleaner.money

import android.app.Activity
import android.content.Context
import com.android.billingclient.api.AcknowledgePurchaseParams
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import com.android.billingclient.api.acknowledgePurchase
import com.android.billingclient.api.queryProductDetails
import com.android.billingclient.api.queryPurchasesAsync
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

/** One lifetime unlock through Google Play. No subscriptions anywhere in this app. */
class Till(ctx: Context) {
    private val prefs = ctx.getSharedPreferences("agent.till", Context.MODE_PRIVATE)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    private val _unlocked = MutableStateFlow(prefs.getBoolean("owned", false))
    val unlocked: StateFlow<Boolean> = _unlocked

    private val _price = MutableStateFlow<String?>(null)
    val price: StateFlow<String?> = _price

    private val _note = MutableStateFlow<String?>(null)
    val note: StateFlow<String?> = _note

    private var offer: ProductDetails? = null

    private val heard = PurchasesUpdatedListener { result, buys ->
        when (result.responseCode) {
            BillingClient.BillingResponseCode.OK -> buys?.forEach { handle(it) }
            BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> scope.launch { refresh() }
            BillingClient.BillingResponseCode.USER_CANCELED -> Unit
            else -> _note.value = "The purchase did not go through. You were not charged."
        }
    }

    private val client: BillingClient = BillingClient.newBuilder(ctx)
        .setListener(heard)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection()
        .build()

    fun start() {
        client.startConnection(object : com.android.billingclient.api.BillingClientStateListener {
            override fun onBillingSetupFinished(r: com.android.billingclient.api.BillingResult) {
                if (r.responseCode == BillingClient.BillingResponseCode.OK) scope.launch { load(); refresh() }
            }
            override fun onBillingServiceDisconnected() = Unit
        })
    }

    private suspend fun load() {
        val q = QueryProductDetailsParams.newBuilder().setProductList(
            listOf(QueryProductDetailsParams.Product.newBuilder().setProductId(PRO).setProductType(BillingClient.ProductType.INAPP).build())
        ).build()
        val got = client.queryProductDetails(q)
        offer = got.productDetailsList?.firstOrNull()
        _price.value = offer?.oneTimePurchaseOfferDetails?.formattedPrice
    }

    suspend fun refresh() {
        val res = client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build())
        if (res.billingResult.responseCode != BillingClient.BillingResponseCode.OK) return
        val owns = res.purchasesList.any { PRO in it.products && it.purchaseState == Purchase.PurchaseState.PURCHASED }
        res.purchasesList.filter { it.purchaseState == Purchase.PurchaseState.PURCHASED && !it.isAcknowledged }.forEach { handle(it) }
        setOwned(owns)
    }

    private fun setOwned(v: Boolean) {
        prefs.edit().putBoolean("owned", v).apply()
        _unlocked.value = v
    }

    private fun handle(p: Purchase) {
        if (PRO !in p.products) return
        when (p.purchaseState) {
            Purchase.PurchaseState.PURCHASED -> {
                setOwned(true)
                if (!p.isAcknowledged) scope.launch {
                    client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(p.purchaseToken).build())
                }
            }
            Purchase.PurchaseState.PENDING -> _note.value = "Your purchase is waiting for approval."
            else -> Unit
        }
    }

    fun buy(activity: Activity) {
        val d = offer
        if (d == null) { _note.value = "Google Play is not reachable right now. Please try again."; return }
        val params = BillingFlowParams.newBuilder().setProductDetailsParamsList(
            listOf(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).build())
        ).build()
        client.launchBillingFlow(activity, params)
    }

    fun restore() { scope.launch { refresh(); _note.value = if (_unlocked.value) "Pro is restored." else "No earlier purchase was found for this Google account." } }

    fun clearNote() { _note.value = null }

    companion object { const val PRO = "agent_cleaner_pro" }
}
