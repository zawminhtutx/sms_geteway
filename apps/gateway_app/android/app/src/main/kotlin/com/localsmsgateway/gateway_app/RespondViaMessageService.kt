package com.localsmsgateway.gateway_app

import android.app.Service
import android.content.Intent
import android.os.IBinder

/** Required stub for Default SMS app eligibility. Quick-reply is not supported. */
class RespondViaMessageService : Service() {
    override fun onBind(intent: Intent): IBinder? = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        stopSelf(startId)
        return START_NOT_STICKY
    }
}
