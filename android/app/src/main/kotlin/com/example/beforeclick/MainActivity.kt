package com.example.beforeclick

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "beforeclick/share"
    private var shareChannel: MethodChannel? = null
    private var pendingUrl: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingUrl = extractViewUrl(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        shareChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedUrl" -> {
                    val url = pendingUrl
                    pendingUrl = null
                    result.success(url)
                }
                "openExternalBrowser" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        result.success(openInExternalBrowser(url))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val url = extractViewUrl(intent) ?: return
        if (shareChannel != null) {
            shareChannel?.invokeMethod("onSharedUrl", url)
        } else {
            pendingUrl = url
        }
    }

    private fun extractViewUrl(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return null
        val scheme = data.scheme?.lowercase() ?: return null
        if (scheme != "http" && scheme != "https") return null
        return data.toString()
    }

    private fun openInExternalBrowser(url: String): Boolean {
        val uri = Uri.parse(url)
        val probeIntent = Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE)

        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                probeIntent,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_ALL.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(probeIntent, PackageManager.MATCH_ALL)
        }

        val otherPackages = resolved
            .mapNotNull { it.activityInfo?.packageName }
            .distinct()
            .filter { it != packageName }

        if (otherPackages.isEmpty()) return false

        return try {
            if (otherPackages.size == 1) {
                val directIntent = Intent(Intent.ACTION_VIEW, uri)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .setPackage(otherPackages.first())
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(directIntent)
            } else {
                val targetIntents = otherPackages.map { pkg ->
                    Intent(Intent.ACTION_VIEW, uri)
                        .addCategory(Intent.CATEGORY_BROWSABLE)
                        .setPackage(pkg)
                }
                val chooser = Intent.createChooser(targetIntents.first(), "Open link with")
                if (targetIntents.size > 1) {
                    chooser.putExtra(
                        Intent.EXTRA_INITIAL_INTENTS,
                        targetIntents.drop(1).toTypedArray()
                    )
                }
                chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(chooser)
            }
            true
        } catch (_: Exception) {
            false
        }
    }
}
