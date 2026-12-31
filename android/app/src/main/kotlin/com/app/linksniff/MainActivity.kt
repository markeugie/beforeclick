package com.app.linksniff

import android.app.StatusBarManager
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.textclassifier.TextClassifier
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val channelName = "linksniff/share"
    private val tipsChannelName = "linksniff/tips"
    private val prefsName = "linksniff_prefs"
    private val pasteShortcutAction = "com.app.linksniff.ACTION_PASTE_AND_SNIFF"
    private var shareChannel: MethodChannel? = null
    private var tipsChannel: MethodChannel? = null
    private var pendingUrl: String? = null
    private var pendingQuickAction: String? = null

    private fun prefs() = getSharedPreferences(prefsName, Context.MODE_PRIVATE)

    private fun currentYearMonth(): String {
        val formatter = SimpleDateFormat("yyyy-MM", Locale.US)
        return formatter.format(Date())
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingUrl = extractIncomingText(intent)
        pendingQuickAction = extractQuickAction(intent)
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
                "getInitialQuickAction" -> {
                    val action = pendingQuickAction
                    pendingQuickAction = null
                    result.success(action)
                }
                "openExternalBrowser" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        result.success(openInExternalBrowser(url))
                    }
                }
                "shareApp" -> {
                    val text = call.argument<String>("text")
                    val url = call.argument<String>("url")
                    result.success(openShareSheet(text, url))
                }
                "openShareSheetGuide" -> {
                    val url = call.argument<String>("url") ?: "https://example.com"
                    result.success(openShareSheet(null, url))
                }
                "getClipboardText" -> {
                    val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                    val clip = clipboard?.primaryClip
                    val parts = mutableListOf<String>()
                    if (clip != null) {
                        for (i in 0 until clip.itemCount) {
                            val item = clip.getItemAt(i)
                            val coerced = item?.coerceToText(this)?.toString()?.trim()
                            if (!coerced.isNullOrEmpty()) {
                                parts.add(coerced)
                            }
                            val uriStr = item?.uri?.toString()?.trim()
                            if (!uriStr.isNullOrEmpty()) {
                                parts.add(uriStr)
                            }
                        }
                    }
                    val combined = parts.joinToString("\n").trim()
                    result.success(if (combined.isEmpty()) null else combined)
                }
                "hasClipboardUrl" -> {
                    val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                    val desc = clipboard?.primaryClipDescription
                    val hasUrl = when {
                        desc == null -> false
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                            desc.classificationStatus == ClipDescription.CLASSIFICATION_COMPLETE -> {
                            desc.getConfidenceScore(TextClassifier.TYPE_URL) >= 0.5f
                        }
                        else -> desc.hasMimeType(ClipDescription.MIMETYPE_TEXT_PLAIN) ||
                            desc.hasMimeType(ClipDescription.MIMETYPE_TEXT_HTML)
                    }
                    result.success(hasUrl)
                }
                "getShareSheetPinned" -> {
                    result.success(prefs().getBoolean("shareSheetPinned", false))
                }
                "setShareSheetPinned" -> {
                    val pinned = call.arguments as? Boolean ?: false
                    prefs().edit().putBoolean("shareSheetPinned", pinned).apply()
                    result.success(null)
                }
                "getHasUsedShareSheet" -> {
                    result.success(prefs().getBoolean("hasUsedShareSheet", false))
                }
                "setHasUsedShareSheet" -> {
                    val used = call.arguments as? Boolean ?: false
                    prefs().edit().putBoolean("hasUsedShareSheet", used).apply()
                    result.success(null)
                }
                "getPinBannerDismissed" -> {
                    result.success(prefs().getBoolean("pinBannerDismissed", false))
                }
                "setPinBannerDismissed" -> {
                    val dismissed = call.arguments as? Boolean ?: false
                    prefs().edit().putBoolean("pinBannerDismissed", dismissed).apply()
                    result.success(null)
                }
                "getHasSeenOnboarding" -> {
                    result.success(prefs().getBoolean("hasSeenOnboarding", false))
                }
                "setHasSeenOnboarding" -> {
                    val seen = call.arguments as? Boolean ?: false
                    prefs().edit().putBoolean("hasSeenOnboarding", seen).apply()
                    result.success(null)
                }
                "getOnlineCheckEnabled" -> {
                    result.success(prefs().getBoolean("onlineCheckEnabled", true))
                }
                "setOnlineCheckEnabled" -> {
                    val enabled = call.arguments as? Boolean ?: true
                    prefs().edit().putBoolean("onlineCheckEnabled", enabled).apply()
                    result.success(null)
                }
                "getFreeOnlineChecksUsed" -> {
                    val currentMonth = currentYearMonth()
                    val storedMonth = prefs().getString("freeOnlineChecksMonth", null)
                    if (storedMonth != currentMonth) {
                        prefs().edit()
                            .putString("freeOnlineChecksMonth", currentMonth)
                            .putInt("freeOnlineChecksUsed", 0)
                            .apply()
                        result.success(0)
                    } else {
                        result.success(prefs().getInt("freeOnlineChecksUsed", 0))
                    }
                }
                "setFreeOnlineChecksUsed" -> {
                    val count = (call.arguments as? Number)?.toInt() ?: 0
                    prefs().edit()
                        .putString("freeOnlineChecksMonth", currentYearMonth())
                        .putInt("freeOnlineChecksUsed", count)
                        .apply()
                    result.success(null)
                }
                "getScanLogs" -> {
                    result.success(prefs().getString("scanLogs", null))
                }
                "saveScanLogs" -> {
                    val payload = call.arguments as? String ?: "[]"
                    prefs().edit().putString("scanLogs", payload).apply()
                    result.success(null)
                }
                "getDeviceId" -> {
                    val existing = prefs().getString("familyDeviceId", null)
                    if (!existing.isNullOrBlank()) {
                        result.success(existing)
                    } else {
                        val created = UUID.randomUUID().toString()
                        prefs().edit().putString("familyDeviceId", created).apply()
                        result.success(created)
                    }
                }
                "getFamilyState" -> {
                    result.success(prefs().getString("familyState", null))
                }
                "saveFamilyState" -> {
                    val payload = call.arguments as? String
                    if (payload.isNullOrBlank()) {
                        prefs().edit().remove("familyState").apply()
                    } else {
                        prefs().edit().putString("familyState", payload).apply()
                    }
                    result.success(null)
                }
                "getTrustedDomains" -> {
                    result.success(prefs().getString("trustedDomains", null))
                }
                "saveTrustedDomains" -> {
                    val payload = call.arguments as? String ?: "[]"
                    prefs().edit().putString("trustedDomains", payload).apply()
                    result.success(null)
                }
                "requestAddQuickTile" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                        result.success("unsupported")
                        return@setMethodCallHandler
                    }
                    try {
                        val sbm = getSystemService(StatusBarManager::class.java)
                        if (sbm == null) {
                            result.success("unsupported")
                            return@setMethodCallHandler
                        }
                        val component = ComponentName(this, SniffClipboardTileService::class.java)
                        val icon = Icon.createWithResource(this, R.drawable.ic_sniff_tile)
                        sbm.requestAddTileService(
                            component,
                            "Sniff Link",
                            icon,
                            mainExecutor,
                        ) { status ->
                            val reply = when (status) {
                                StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "added"
                                StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "already_added"
                                StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> "dismissed"
                                else -> "error"
                            }
                            result.success(reply)
                        }
                    } catch (_: Exception) {
                        result.success("error")
                    }
                }
                else -> result.notImplemented()
            }
        }

        val tips = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, tipsChannelName)
        tipsChannel = tips
        tips.setMethodCallHandler { call, result ->
            when (call.method) {
                "loadProducts", "loadProProducts" -> result.success(emptyList<Map<String, String>>())
                "purchaseTip", "purchasePro" -> result.success("unsupported")
                "getProStatus" -> result.success(mapOf("isPro" to false))
                "restorePurchases" -> result.success(mapOf("status" to "unsupported", "isPro" to false))
                else -> result.notImplemented()
            }
        }
    }

    private fun openShareSheet(customText: String?, customUrl: String?): Boolean {
        val shareText = when {
            !customText.isNullOrBlank() && !customUrl.isNullOrBlank() -> "$customText\n$customUrl"
            !customText.isNullOrBlank() -> customText
            !customUrl.isNullOrBlank() ->
                "Sniff out phishy links before you tap — keep yourself and your friends safe with LinkSniff!\n$customUrl"
            else ->
                "Sniff out phishy links before you tap — keep yourself and your friends safe with LinkSniff!\nhttps://linksniff.app"
        }
        return try {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, shareText)
            }
            val chooser = Intent.createChooser(sendIntent, "Share LinkSniff").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(chooser)
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = extractQuickAction(intent)
        if (action != null) {
            if (shareChannel != null) {
                shareChannel?.invokeMethod("onQuickAction", action)
            } else {
                pendingQuickAction = action
            }
            return
        }
        val url = extractIncomingText(intent) ?: return
        if (shareChannel != null) {
            shareChannel?.invokeMethod("onSharedUrl", url)
        } else {
            pendingUrl = url
        }
    }

    private fun extractQuickAction(intent: Intent?): String? {
        return if (intent?.action == pasteShortcutAction) "paste_and_sniff" else null
    }

    private val maxIncomingTextLength = 8192

    private fun extractIncomingText(intent: Intent?): String? {
        if (intent == null) return null
        val raw = when (intent.action) {
            Intent.ACTION_VIEW -> {
                val data = intent.data ?: return null
                val scheme = data.scheme?.lowercase() ?: return null
                if (scheme == "http" || scheme == "https") data.toString() else null
            }
            Intent.ACTION_SEND -> {
                if (intent.type?.startsWith("text/") == true) {
                    intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()?.takeIf { it.isNotEmpty() }
                } else {
                    null
                }
            }
            Intent.ACTION_PROCESS_TEXT -> {
                val text = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)
                    ?: intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT_READONLY)
                text?.toString()?.trim()?.takeIf { it.isNotEmpty() }
            }
            else -> null
        }
        return raw?.take(maxIncomingTextLength)
    }

    private fun openInExternalBrowser(url: String): Boolean {
        val uri = Uri.parse(url)
        val scheme = uri.scheme?.lowercase()
        if (scheme != "http" && scheme != "https") return false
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
