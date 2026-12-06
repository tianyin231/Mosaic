package com.mosaic.mosaic

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.PersistableBundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/**
 * Clipboard for secrets (passwords, one-time codes). Dart calls it through the
 * "mosaic/secure_clipboard" method channel (lib/core/platform/secure_clipboard.dart):
 *
 * - copy({text: String, clear: Boolean}) -> String token
 *   Marks the clip as sensitive: Android 13+ hides it in the "copied" preview, keyboards that
 *   honour the flag keep it out of their clipboard history. The token goes into the clip's
 *   description extras.
 * - clearIfUnchanged({token: String}) -> Boolean
 *   Since Android 10 an app may only look at the clipboard while it has window focus. With focus,
 *   the clip is cleared now if it still carries the token. Without focus (the user is pasting in
 *   another app), the token is kept and checked when Mosaic gets focus back (the user chose this
 *   over clearing blindly, which could wipe what they copied elsewhere). Only the description is
 *   looked at, never the text.
 *
 * One instance per process (MainActivity.secureClipboard), so a pending clear survives the
 * activity being recreated while the engine lives on (audio_service keeps it). If the process is
 * killed first, the clip stays; Android 13+ clears it on its own after an hour.
 * See docs/decisions/0023-secure-clipboard.md.
 */
class SecureClipboard(context: Context) : MethodChannel.MethodCallHandler {
    private val manager = context.getSystemService(ClipboardManager::class.java)
    private var focused = false
    private var pendingToken: String? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    fun onFocusChanged(hasFocus: Boolean) {
        focused = hasFocus
        val token = pendingToken
        if (hasFocus && token != null) {
            pendingToken = null
            clearIfMine(token)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "copy" -> {
                val text = call.argument<String>("text")
                if (text == null) {
                    result.error("bad_arguments", "copy expects text", null)
                    return
                }
                val token = try {
                    copy(text)
                } catch (e: RuntimeException) {
                    // Never put the text in the error.
                    result.error("unavailable", e.javaClass.simpleName, null)
                    return
                }
                result.success(token)
            }
            "clearIfUnchanged" -> {
                val token = call.argument<String>("token")
                if (token == null) {
                    result.error("bad_arguments", "clearIfUnchanged expects token", null)
                    return
                }
                if (focused) {
                    result.success(clearIfMine(token))
                } else {
                    pendingToken = token
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun copy(text: String): String {
        pendingToken = null
        val token = UUID.randomUUID().toString()
        val clip = ClipData.newPlainText("", text)
        clip.description.extras = PersistableBundle().apply {
            putBoolean(SENSITIVE_KEY, true)
            putString(TOKEN_KEY, token)
        }
        manager.setPrimaryClip(clip)
        return token
    }

    private fun clearIfMine(token: String): Boolean {
        val description = manager.primaryClipDescription ?: return false
        if (description.extras?.getString(TOKEN_KEY) != token) {
            return false // Something else was copied since: leave it alone.
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                manager.clearPrimaryClip()
            } else {
                manager.setPrimaryClip(ClipData.newPlainText("", ""))
            }
        } catch (e: RuntimeException) {
            return false
        }
        return true
    }

    companion object {
        const val CHANNEL = "mosaic/secure_clipboard"

        // ClipDescription.EXTRA_IS_SENSITIVE is API 33; the same key also reaches keyboards on
        // older versions.
        private const val SENSITIVE_KEY = "android.content.extra.IS_SENSITIVE"
        private const val TOKEN_KEY = "com.mosaic.mosaic.CLIP_TOKEN"
    }
}
