package com.localsmsgateway.gateway_app

import android.os.Handler
import android.os.Looper
import android.util.Log

/**
 * Holds the live [SmsFlutterApi] so broadcast receivers can nudge Dart after
 * spooling an event. Receivers never pass payloads through here -- they go in
 * [PendingEventStore] -- so a missing engine only delays delivery, never loses it.
 */
object SmsEventBridge {
    private const val TAG = "SmsEventBridge"

    @Volatile
    private var flutterApi: SmsFlutterApi? = null

    private val mainHandler = Handler(Looper.getMainLooper())

    fun attach(api: SmsFlutterApi) {
        flutterApi = api
        // Flush whatever piled up while no engine was running.
        notifyDart()
    }

    fun detach() {
        flutterApi = null
    }

    /** Asks Dart to drain the spool. Safe to call from any thread, or with no engine. */
    fun notifyDart() {
        val api = flutterApi ?: return
        mainHandler.post {
            try {
                api.onEventsAvailable { result ->
                    result.exceptionOrNull()?.let {
                        Log.w(TAG, "Dart refused the event ping: ${it.message}")
                    }
                }
            } catch (e: Exception) {
                // The engine can be torn down between the null check and the call.
                Log.w(TAG, "Could not ping Dart: ${e.message}")
            }
        }
    }
}
