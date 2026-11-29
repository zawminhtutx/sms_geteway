package com.localsmsgateway.gateway_app

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.telephony.SmsManager
import android.telephony.SubscriptionManager

/**
 * Thin wrapper over [SmsManager] that keeps dual-SIM targeting and per-part
 * result tracking explicit.
 *
 * Why hand-rolled instead of a pub plugin: the maintained plugins either send
 * through the default subscription only, or surface a single success/failure
 * for the whole message. A gateway needs to say *which SIM* a message left on
 * and *which part* failed, so it talks to SmsManager directly.
 */
object SmsSender {
    const val ACTION_SENT = "com.localsmsgateway.gateway_app.SMS_SENT"
    const val ACTION_DELIVERED = "com.localsmsgateway.gateway_app.SMS_DELIVERED"

    const val EXTRA_MESSAGE_ID = "gateway_message_id"
    const val EXTRA_PART_INDEX = "gateway_part_index"

    /**
     * Splits [body] and hands every part to the radio.
     *
     * @return the number of parts the platform produced.
     * @throws IllegalStateException when the requested subscription is gone.
     */
    @SuppressLint("MissingPermission") // Dart checks permissions before calling.
    fun send(
        context: Context,
        messageId: String,
        subscriptionId: Long?,
        address: String,
        body: String,
    ): Int {
        val manager = managerFor(context, subscriptionId)
        val parts = manager.divideMessage(body) ?: arrayListOf(body)
        if (parts.isEmpty()) parts.add(body)

        val sentIntents = ArrayList<PendingIntent>(parts.size)
        val deliveredIntents = ArrayList<PendingIntent>(parts.size)
        for (index in parts.indices) {
            sentIntents.add(pendingIntent(context, ACTION_SENT, messageId, index))
            deliveredIntents.add(pendingIntent(context, ACTION_DELIVERED, messageId, index))
        }

        if (parts.size == 1) {
            manager.sendTextMessage(
                address,
                null,
                parts[0],
                sentIntents[0],
                deliveredIntents[0],
            )
        } else {
            manager.sendMultipartTextMessage(
                address,
                null,
                parts,
                sentIntents,
                deliveredIntents,
            )
        }
        return parts.size
    }

    /** Parts [body] would be split into, without sending. Used for cost preview. */
    fun countParts(context: Context, subscriptionId: Long?, body: String): Int =
        try {
            managerFor(context, subscriptionId).divideMessage(body)?.size ?: 1
        } catch (_: Exception) {
            1
        }

    private fun managerFor(context: Context, subscriptionId: Long?): SmsManager {
        val subId = subscriptionId?.toInt()
        if (subId == null || subId == SubscriptionManager.INVALID_SUBSCRIPTION_ID) {
            return defaultManager(context)
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
                .createForSubscriptionId(subId)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getSmsManagerForSubscriptionId(subId)
        }
    }

    private fun defaultManager(context: Context): SmsManager =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        }

    private fun pendingIntent(
        context: Context,
        action: String,
        messageId: String,
        partIndex: Int,
    ): PendingIntent {
        val intent = Intent(action).apply {
            setPackage(context.packageName)
            // Explicit component: an implicit broadcast would not reach a
            // manifest receiver reliably on API 26+.
            setClass(context, SmsStatusReceiver::class.java)
            putExtra(EXTRA_MESSAGE_ID, messageId)
            putExtra(EXTRA_PART_INDEX, partIndex)
        }
        // FLAG_MUTABLE matters: the platform writes the delivery PDU and error
        // code into this intent, which an immutable PendingIntent would forbid.
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            flags = flags or PendingIntent.FLAG_MUTABLE
        }
        return PendingIntent.getBroadcast(
            context,
            PendingEventStore.nextRequestCode(context),
            intent,
            flags,
        )
    }

    /** Maps an [SmsManager] result code to the constant name, or null on success. */
    fun sentResultName(resultCode: Int): String? = when (resultCode) {
        android.app.Activity.RESULT_OK -> null
        SmsManager.RESULT_ERROR_GENERIC_FAILURE -> "RESULT_ERROR_GENERIC_FAILURE"
        SmsManager.RESULT_ERROR_RADIO_OFF -> "RESULT_ERROR_RADIO_OFF"
        SmsManager.RESULT_ERROR_NULL_PDU -> "RESULT_ERROR_NULL_PDU"
        SmsManager.RESULT_ERROR_NO_SERVICE -> "RESULT_ERROR_NO_SERVICE"
        SmsManager.RESULT_ERROR_LIMIT_EXCEEDED -> "RESULT_ERROR_LIMIT_EXCEEDED"
        SmsManager.RESULT_ERROR_FDN_CHECK_FAILURE -> "RESULT_ERROR_FDN_CHECK_FAILURE"
        SmsManager.RESULT_ERROR_SHORT_CODE_NOT_ALLOWED -> "RESULT_ERROR_SHORT_CODE_NOT_ALLOWED"
        SmsManager.RESULT_ERROR_SHORT_CODE_NEVER_ALLOWED -> "RESULT_ERROR_SHORT_CODE_NEVER_ALLOWED"
        SmsManager.RESULT_RADIO_NOT_AVAILABLE -> "RESULT_RADIO_NOT_AVAILABLE"
        SmsManager.RESULT_NETWORK_REJECT -> "RESULT_NETWORK_REJECT"
        SmsManager.RESULT_INVALID_ARGUMENTS -> "RESULT_INVALID_ARGUMENTS"
        SmsManager.RESULT_INVALID_STATE -> "RESULT_INVALID_STATE"
        SmsManager.RESULT_NO_MEMORY -> "RESULT_NO_MEMORY"
        SmsManager.RESULT_INVALID_SMS_FORMAT -> "RESULT_INVALID_SMS_FORMAT"
        SmsManager.RESULT_SYSTEM_ERROR -> "RESULT_SYSTEM_ERROR"
        SmsManager.RESULT_MODEM_ERROR -> "RESULT_MODEM_ERROR"
        SmsManager.RESULT_NETWORK_ERROR -> "RESULT_NETWORK_ERROR"
        SmsManager.RESULT_ENCODING_ERROR -> "RESULT_ENCODING_ERROR"
        SmsManager.RESULT_INVALID_SMSC_ADDRESS -> "RESULT_INVALID_SMSC_ADDRESS"
        SmsManager.RESULT_OPERATION_NOT_ALLOWED -> "RESULT_OPERATION_NOT_ALLOWED"
        SmsManager.RESULT_NO_RESOURCES -> "RESULT_NO_RESOURCES"
        SmsManager.RESULT_CANCELLED -> "RESULT_CANCELLED"
        SmsManager.RESULT_REQUEST_NOT_SUPPORTED -> "RESULT_REQUEST_NOT_SUPPORTED"
        else -> "RESULT_UNKNOWN_$resultCode"
    }
}
