package com.localsmsgateway.gateway_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SubscriptionManager
import android.util.Log

/**
 * Receives SMS_DELIVER — only sent to the default SMS app.
 * Reuses the same PendingEventStore pipeline as SmsInboxReceiver.
 */
class SmsDeliverReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_DELIVER_ACTION) return

        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (e: Exception) {
            Log.w(TAG, "Could not read PDUs: ${e.message}")
            null
        } ?: return
        if (messages.isEmpty()) return

        val sender = messages.firstOrNull { it?.originatingAddress != null }
            ?.originatingAddress ?: return
        val body = messages.joinToString(separator = "") { it?.messageBody.orEmpty() }
        if (body.isEmpty()) return

        val timestamp = messages.firstOrNull()?.timestampMillis
            ?.takeIf { it > 0 } ?: System.currentTimeMillis()

        val subId = intent.getIntExtra(
            SubscriptionManager.EXTRA_SUBSCRIPTION_INDEX,
            SubscriptionManager.INVALID_SUBSCRIPTION_ID,
        ).toLong()

        PendingEventStore.addInbound(
            context,
            InboundSms(
                fromAddress = sender,
                body = body,
                timestampMs = timestamp,
                subscriptionId = subId,
            ),
        )
        SmsEventBridge.notifyDart()
    }

    private companion object {
        const val TAG = "SmsDeliverReceiver"
    }
}
