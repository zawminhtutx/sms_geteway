package com.localsmsgateway.gateway_app

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.SmsMessage
import android.util.Log

/**
 * Receives the sent/delivered PendingIntent results fired by [SmsSender].
 *
 * These can arrive long after the send, and after a process restart, so each
 * one is spooled in [PendingEventStore] before Dart is nudged.
 */
class SmsStatusReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val messageId = intent.getStringExtra(SmsSender.EXTRA_MESSAGE_ID) ?: return
        val partIndex = intent.getIntExtra(SmsSender.EXTRA_PART_INDEX, 0)

        val result = when (intent.action) {
            SmsSender.ACTION_SENT -> sentResult(messageId, partIndex, resultCode)
            SmsSender.ACTION_DELIVERED -> deliveredResult(messageId, partIndex, intent)
            else -> {
                Log.w(TAG, "Ignoring unexpected action ${intent.action}")
                return
            }
        }

        PendingEventStore.addPartResult(context, result)
        SmsEventBridge.notifyDart()
    }

    private fun sentResult(messageId: String, partIndex: Int, code: Int) = SmsPartResult(
        messageId = messageId,
        partIndex = partIndex.toLong(),
        kind = SmsResultKind.SENT,
        resultCode = code.toLong(),
        errorName = SmsSender.sentResultName(code),
        timestampMs = System.currentTimeMillis(),
    )

    /**
     * Delivery reports carry their real outcome in the TP-Status octet of the
     * report PDU, not in the broadcast result code. Per 3GPP TS 23.040:
     * 0x00-0x1F completed, 0x20-0x3F still trying, 0x40+ permanently failed.
     */
    private fun deliveredResult(
        messageId: String,
        partIndex: Int,
        intent: Intent,
    ): SmsPartResult {
        val status = readStatus(intent)
        val errorName = when {
            status == null -> if (resultCode == Activity.RESULT_OK) {
                null
            } else {
                "DELIVERY_REPORT_UNPARSEABLE"
            }
            status < 0x20 -> null
            status < 0x40 -> "DELIVERY_PENDING"
            else -> "DELIVERY_FAILED"
        }
        val normalised = when {
            errorName == null -> Activity.RESULT_OK.toLong()
            status != null -> status.toLong()
            else -> resultCode.toLong()
        }
        return SmsPartResult(
            messageId = messageId,
            partIndex = partIndex.toLong(),
            kind = SmsResultKind.DELIVERED,
            resultCode = normalised,
            errorName = errorName,
            timestampMs = System.currentTimeMillis(),
        )
    }

    private fun readStatus(intent: Intent): Int? {
        val pdu = intent.getByteArrayExtra("pdu") ?: return null
        val format = intent.getStringExtra("format")
        return try {
            SmsMessage.createFromPdu(pdu, format)?.status
        } catch (e: Exception) {
            Log.w(TAG, "Could not parse delivery PDU: ${e.message}")
            null
        }
    }

    private companion object {
        const val TAG = "SmsStatusReceiver"
    }
}
