package com.mosaic.mosaic

import android.content.Context
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

// audio_service 要求主界面继承 AudioServiceActivity：通知栏、锁屏和界面共用同一个 Flutter 引擎（ADR-0009）
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        clipboard(this).attach(flutterEngine.dartExecutor.binaryMessenger)
    }

    // 安全剪贴板要知道 App 在不在前台，才能清剪贴板（ADR-0023）
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        clipboard(this).onFocusChanged(hasFocus)
    }

    companion object {
        // 整个进程一个：界面重建（引擎还在）时没清的剪贴板不丢
        private var secureClipboard: SecureClipboard? = null

        private fun clipboard(context: Context): SecureClipboard =
            secureClipboard
                ?: SecureClipboard(context.applicationContext).also { secureClipboard = it }
    }
}
