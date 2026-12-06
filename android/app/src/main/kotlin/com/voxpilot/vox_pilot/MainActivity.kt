package com.voxpilot.vox_pilot

import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.view.inputmethod.InputMethodManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.voxpilot/platform"

    private val allowedPackages: Map<String, List<String>> = mapOf(
        "chrome" to listOf("com.android.chrome"),
        "youtube" to listOf("com.google.android.youtube"),
        "chatgpt" to listOf("com.openai.chatgpt"),
        "calculator" to listOf(
            "com.google.android.calculator",
            "com.android.calculator2",
        ),
        "notepad" to listOf("com.google.android.keep"),
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "launchAllowlistedApp" -> {
                    val appId = call.argument<String>("appId")?.trim()?.lowercase()
                    if (appId == null || !allowedPackages.containsKey(appId)) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(launchFirstInstalled(allowedPackages.getValue(appId)))
                }
                "openInputMethodSettings" -> {
                    val intent = Intent(Settings.ACTION_INPUT_METHOD_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "showInputMethodPicker" -> {
                    val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
                    imm.showInputMethodPicker()
                    result.success(true)
                }
                "isVoxPilotImeEnabled" -> {
                    val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
                    val enabled = imm.enabledInputMethodList.any {
                        it.packageName == packageName
                    }
                    result.success(enabled)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun launchFirstInstalled(packageNames: List<String>): Boolean {
        for (pkg in packageNames) {
            val intent = packageManager.getLaunchIntentForPackage(pkg)
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                return true
            }
        }
        return false
    }
}
