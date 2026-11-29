package com.localsmsgateway.gateway_app

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * Durable spool for telephony events.
 *
 * Send results and inbound messages arrive through manifest-declared broadcast
 * receivers, which the platform can start when no Flutter engine is attached
 * (after a process kill, or before the user first opens the app). Writing every
 * event here first makes the spool the single source of truth: Dart drains it on
 * startup and whenever it is pinged, so nothing is lost and nothing is delivered
 * twice.
 *
 * Access is synchronized on the class because receivers run on the main thread
 * while Dart may drain from a platform-channel thread.
 */
object PendingEventStore {
    private const val PREFS = "sms_gateway_pending_events"
    private const val KEY_PART_RESULTS = "part_results"
    private const val KEY_INBOUND = "inbound"
    private const val KEY_REQUEST_CODE = "next_request_code"

    /** Guard against unbounded growth if the app is never opened again. */
    private const val MAX_ENTRIES = 2000

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * Monotonic request code for PendingIntents. Distinct codes are what keep
     * the system from collapsing one part's intent onto another's, since
     * PendingIntent equality ignores extras.
     */
    fun nextRequestCode(context: Context): Int = synchronized(this) {
        val p = prefs(context)
        val next = p.getInt(KEY_REQUEST_CODE, 1)
        // Stay well inside Int range; wrap long before overflow.
        val wrapped = if (next >= 1_000_000_000) 1 else next + 1
        p.edit().putInt(KEY_REQUEST_CODE, wrapped).apply()
        next
    }

    fun addPartResult(context: Context, result: SmsPartResult) = synchronized(this) {
        val json = JSONObject().apply {
            put("messageId", result.messageId)
            put("partIndex", result.partIndex)
            put("kind", result.kind.raw)
            put("resultCode", result.resultCode)
            put("errorName", result.errorName ?: JSONObject.NULL)
            put("timestampMs", result.timestampMs)
        }
        append(context, KEY_PART_RESULTS, json)
    }

    fun addInbound(context: Context, sms: InboundSms) = synchronized(this) {
        val json = JSONObject().apply {
            put("fromAddress", sms.fromAddress)
            put("body", sms.body)
            put("timestampMs", sms.timestampMs)
            put("subscriptionId", sms.subscriptionId)
        }
        append(context, KEY_INBOUND, json)
    }

    fun drainPartResults(context: Context): List<SmsPartResult> = synchronized(this) {
        val raw = take(context, KEY_PART_RESULTS)
        raw.mapNotNull { o ->
            val kind = SmsResultKind.ofRaw(o.optInt("kind", -1)) ?: return@mapNotNull null
            SmsPartResult(
                messageId = o.optString("messageId"),
                partIndex = o.optLong("partIndex"),
                kind = kind,
                resultCode = o.optLong("resultCode"),
                errorName = if (o.isNull("errorName")) null else o.optString("errorName"),
                timestampMs = o.optLong("timestampMs"),
            )
        }
    }

    fun drainInbound(context: Context): List<InboundSms> = synchronized(this) {
        val raw = take(context, KEY_INBOUND)
        raw.map { o ->
            InboundSms(
                fromAddress = o.optString("fromAddress"),
                body = o.optString("body"),
                timestampMs = o.optLong("timestampMs"),
                subscriptionId = o.optLong("subscriptionId", -1L),
            )
        }
    }

    private fun append(context: Context, key: String, value: JSONObject) {
        val p = prefs(context)
        val array = parse(p.getString(key, null))
        array.put(value)
        // Drop the oldest entries rather than letting the spool grow forever.
        val trimmed = if (array.length() > MAX_ENTRIES) {
            JSONArray().also { out ->
                for (i in (array.length() - MAX_ENTRIES) until array.length()) {
                    out.put(array.get(i))
                }
            }
        } else {
            array
        }
        p.edit().putString(key, trimmed.toString()).apply()
    }

    /** Reads and clears [key] atomically with respect to other store calls. */
    private fun take(context: Context, key: String): List<JSONObject> {
        val p = prefs(context)
        val array = parse(p.getString(key, null))
        if (array.length() == 0) return emptyList()
        p.edit().remove(key).apply()
        return (0 until array.length()).mapNotNull { array.optJSONObject(it) }
    }

    private fun parse(raw: String?): JSONArray =
        if (raw.isNullOrEmpty()) JSONArray() else try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
}
