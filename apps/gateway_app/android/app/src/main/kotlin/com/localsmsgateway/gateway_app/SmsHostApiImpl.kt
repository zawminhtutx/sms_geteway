package com.localsmsgateway.gateway_app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.telephony.SmsManager
import android.telephony.SubscriptionInfo
import android.telephony.SubscriptionManager
import android.util.Log

/**
 * Android side of [SmsHostApi]. Stateless apart from the activity reference it
 * needs to open system settings screens.
 */
class SmsHostApiImpl(
    private val context: Context,
    private val activityProvider: () -> Activity?,
) : SmsHostApi {

    override fun hasSmsPermissions(): Boolean =
        REQUIRED_PERMISSIONS.all { granted(it) }

    override fun listSims(): List<SimInfo> {
        if (!granted(Manifest.permission.READ_PHONE_STATE)) return emptyList()
        val manager = context.getSystemService(SubscriptionManager::class.java)
            ?: return emptyList()
        val active = try {
            manager.activeSubscriptionInfoList
        } catch (e: SecurityException) {
            Log.w(TAG, "No access to the subscription list: ${e.message}")
            null
        } ?: return emptyList()

        return active.map { info ->
            SimInfo(
                subscriptionId = info.subscriptionId.toLong(),
                slotIndex = info.simSlotIndex.toLong(),
                carrierName = info.carrierName?.toString(),
                displayName = info.displayName?.toString(),
                phoneNumber = phoneNumber(manager, info),
            )
        }.sortedBy { it.slotIndex }
    }

    override fun defaultSmsSubscriptionId(): Long {
        val id = try {
            SmsManager.getDefaultSmsSubscriptionId()
        } catch (e: Exception) {
            Log.w(TAG, "Default SMS subscription unavailable: ${e.message}")
            SubscriptionManager.INVALID_SUBSCRIPTION_ID
        }
        return id.toLong()
    }

    override fun sendSms(request: SendSmsRequest): SendSmsResult {
        if (!granted(Manifest.permission.SEND_SMS)) {
            throw FlutterError("PERMISSION_DENIED", "SEND_SMS has not been granted.")
        }
        if (request.address.isBlank()) {
            throw FlutterError("INVALID_ADDRESS", "The destination number is empty.")
        }
        if (request.body.isEmpty()) {
            throw FlutterError("INVALID_BODY", "The message body is empty.")
        }
        return try {
            val parts = SmsSender.send(
                context = context,
                messageId = request.messageId,
                subscriptionId = request.subscriptionId,
                address = request.address,
                body = request.body,
            )
            SendSmsResult(partCount = parts.toLong())
        } catch (e: FlutterError) {
            throw e
        } catch (e: Exception) {
            // An exception here means the radio never accepted the message, so
            // no sent-callback will ever arrive. Surfacing it keeps the queue
            // from waiting on a result that cannot come.
            throw FlutterError(
                "SEND_FAILED",
                e.message ?: e.javaClass.simpleName,
                Log.getStackTraceString(e),
            )
        }
    }

    override fun drainPartResults(): List<SmsPartResult> =
        PendingEventStore.drainPartResults(context)

    override fun drainInboundSms(): List<InboundSms> =
        PendingEventStore.drainInbound(context)

    override fun isIgnoringBatteryOptimizations(): Boolean {
        val power = context.getSystemService(PowerManager::class.java) ?: return false
        return power.isIgnoringBatteryOptimizations(context.packageName)
    }

    override fun requestIgnoreBatteryOptimizations() {
        val activity = activityProvider()
        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
            data = Uri.parse("package:${context.packageName}")
            if (activity == null) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            (activity ?: context).startActivity(intent)
        } catch (e: Exception) {
            // Some ROMs hide this dialog; fall back to the app settings page.
            Log.w(TAG, "Battery optimisation dialog unavailable: ${e.message}")
            openAppSettings()
        }
    }

    override fun openAutoStartSettings(): Boolean {
        val activity = activityProvider()
        for ((pkg, cls) in AUTO_START_SCREENS) {
            val intent = Intent().apply {
                setClassName(pkg, cls)
                if (activity == null) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val resolvable = context.packageManager
                .queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
                .isNotEmpty()
            if (!resolvable) continue
            return try {
                (activity ?: context).startActivity(intent)
                true
            } catch (e: Exception) {
                Log.w(TAG, "Auto-start screen $pkg/$cls refused: ${e.message}")
                false
            }
        }
        return false
    }

    override fun deviceName(): String = "${Build.MANUFACTURER} ${Build.MODEL}".trim()

    private fun openAppSettings() {
        val activity = activityProvider()
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:${context.packageName}")
            if (activity == null) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            (activity ?: context).startActivity(intent)
        } catch (e: Exception) {
            Log.w(TAG, "App settings unavailable: ${e.message}")
        }
    }

    private fun phoneNumber(manager: SubscriptionManager, info: SubscriptionInfo): String? =
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                manager.getPhoneNumber(info.subscriptionId).takeIf { it.isNotBlank() }
            } else {
                @Suppress("DEPRECATION")
                info.number?.takeIf { it.isNotBlank() }
            }
        } catch (e: Exception) {
            // The number is cosmetic; carriers often do not write it to the SIM.
            null
        }

    private fun granted(permission: String): Boolean =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private companion object {
        const val TAG = "SmsHostApiImpl"

        val REQUIRED_PERMISSIONS = listOf(
            Manifest.permission.SEND_SMS,
            Manifest.permission.RECEIVE_SMS,
            Manifest.permission.READ_PHONE_STATE,
        )

        /**
         * OEM auto-start whitelists, in the order we try them. Several Chinese
         * ROMs kill background processes regardless of the battery optimisation
         * exemption, and this screen is the only way back in.
         */
        val AUTO_START_SCREENS = listOf(
            "com.miui.securitycenter" to
                "com.miui.permcenter.autostart.AutoStartManagementActivity",
            "com.huawei.systemmanager" to
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            "com.huawei.systemmanager" to
                "com.huawei.systemmanager.optimize.process.ProtectActivity",
            "com.coloros.safecenter" to
                "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to
                "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.oppo.safe" to
                "com.oppo.safe.permission.startup.StartupAppListActivity",
            "com.iqoo.secure" to
                "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
            "com.iqoo.secure" to
                "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager",
            "com.vivo.permissionmanager" to
                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
            "com.oneplus.security" to
                "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
            "com.asus.mobilemanager" to
                "com.asus.mobilemanager.autostart.AutoStartActivity",
            "com.letv.android.letvsafe" to
                "com.letv.android.letvsafe.AutobootManageActivity",
            "com.samsung.android.lool" to
                "com.samsung.android.sm.battery.ui.BatteryActivity",
        )
    }
}
