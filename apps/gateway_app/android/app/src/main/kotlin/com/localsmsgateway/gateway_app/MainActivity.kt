package com.localsmsgateway.gateway_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val settingsChannel = "com.localsmsgateway.gateway_app/settings"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        SmsHostApi.setUp(
            messenger,
            SmsHostApiImpl(applicationContext) { this },
        )
        // Attaching also flushes any events the receivers spooled while no
        // engine was running.
        SmsEventBridge.attach(SmsFlutterApi(messenger))

        MethodChannel(messenger, settingsChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "setAutoStartOnBoot" -> {
                    val enabled = call.arguments as? Boolean ?: false
                    applicationContext
                        .getSharedPreferences(
                            BootReceiver.PREFS,
                            MODE_PRIVATE,
                        )
                        .edit()
                        .putBoolean(BootReceiver.KEY_AUTO_START, enabled)
                        .apply()
                    result.success(null)
                }
                "getAutoStartOnBoot" -> {
                    val value = applicationContext
                        .getSharedPreferences(BootReceiver.PREFS, MODE_PRIVATE)
                        .getBoolean(BootReceiver.KEY_AUTO_START, false)
                    result.success(value)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        SmsEventBridge.detach()
        SmsHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
