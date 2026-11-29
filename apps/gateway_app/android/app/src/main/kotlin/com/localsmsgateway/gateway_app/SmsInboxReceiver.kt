package com.localsmsgateway.gateway_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SubscriptionManager
import android.util.Log

/**
 * Captures inbound SMS for the gateway inbox and webhook fan-out.
 *
 * Deliberately not a default-SMS-app receiver: SMS_RECEIVED is observe-only, so
 * the normal messaging app keeps working and this app avoids the restricted
 * READ_SMS permission entirely.
 */
class SmsInboxReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (e: Exception) {
            Log.w(TAG, "Could not read inbound PDUs: ${e.message}")
            null
        } ?: return
        if (messages.isEmpty()) return

        // A long inbound message arrives as several PDUs in one broadcast; they
        // belong to one logical message and must be concatenated in order.
        val sender = messages.firstOrNull { it?.originatingAddress != null }
            ?.originatingAddress ?: return
        val body = messages.joinToString(separator = "") { it?.messageBody.orEmpty() }
        if (body.isEmpty()) return

        val timestamp = messages.firstOrNull()?.timestampMillis
            ?.takeIf { it > 0 } ?: System.currentTimeMillis()

        PendingEventStore.addInbound(
            context,
            InboundSms(
                fromAddress = sender,
                body = body,
                timestampMs = timestamp,
                subscriptionId = subscriptionId(intent),
            ),
        )
        SmsEventBridge.notifyDart()
    }

    /** Which SIM took the message, so replies can go back out the same one. */
    private fun subscriptionId(intent: Intent): Long {
        val fromExtra = intent.getIntExtra(
            "subscription",
            SubscriptionManager.INVALID_SUBSCRIPTION_ID,
        )
        if (fromExtra != SubscriptionManager.INVALID_SUBSCRIPTION_ID) {
            return fromExtra.toLong()
        }
        return intent.getIntExtra(
            SubscriptionManager.EXTRA_SUBSCRIPTION_INDEX,
            SubscriptionManager.INVALID_SUBSCRIPTION_ID,
        ).toLong()
    }

    private companion object {
        const val TAG = "SmsInboxReceiver"
    }
}
