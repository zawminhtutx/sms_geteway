package com.localsmsgateway.gateway_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Required stub for Default SMS app eligibility. WAP/MMS pushes are ignored. */
class WapPushReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Unit
}
