package com.localsmsgateway.gateway_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Relaunches the app after a reboot when the user turned on auto-start, so the
 * gateway comes back without someone having to tap the icon.
 *
 * Starting the activity (rather than a service directly) is what gets a Flutter
 * engine, and therefore the HTTP server, running again. Android 15+ also
 * forbids starting a dataSync foreground service straight from BOOT_COMPLETED,
 * which is a second reason to go through the activity.
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != "android.intent.action.QUICKBOOT_POWERON"
        ) {
            return
        }

        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_AUTO_START, false)) return

        try {
            val launch = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                putExtra(EXTRA_FROM_BOOT, true)
            }
            context.startActivity(launch)
        } catch (e: Exception) {
            Log.w(TAG, "Auto-start after boot failed: ${e.message}")
        }
    }

    companion object {
        /** Shared with Dart through the gateway settings store. */
        const val PREFS = "sms_gateway_settings"
        const val KEY_AUTO_START = "auto_start_on_boot"
        const val EXTRA_FROM_BOOT = "started_from_boot"
        private const val TAG = "BootReceiver"
    }
}
