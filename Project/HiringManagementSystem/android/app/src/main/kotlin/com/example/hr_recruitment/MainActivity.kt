package com.example.hr_recruitment

import android.content.res.Configuration
import com.example.hr_recruitment.secure_exam.SecureExamBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var secureExamBridge: SecureExamBridge? = null
    private var pdfRendererBridge: PdfRendererBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        secureExamBridge?.dispose()
        secureExamBridge = SecureExamBridge(
            activity = this,
            lifecycleOwner = this,
            messenger = flutterEngine.dartExecutor.binaryMessenger,
            textureRegistry = flutterEngine.renderer,
        )
        pdfRendererBridge?.dispose()
        pdfRendererBridge = PdfRendererBridge(flutterEngine.dartExecutor.binaryMessenger, cacheDir)
    }

    override fun onPause() {
        secureExamBridge?.onActivityPaused()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        secureExamBridge?.onActivityResumed()
    }

    override fun onMultiWindowModeChanged(isInMultiWindowMode: Boolean, newConfig: Configuration) {
        super.onMultiWindowModeChanged(isInMultiWindowMode, newConfig)
        secureExamBridge?.onMultiWindowChanged(isInMultiWindowMode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (secureExamBridge?.onRequestPermissionsResult(requestCode) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        secureExamBridge?.dispose()
        secureExamBridge = null
        pdfRendererBridge?.dispose()
        pdfRendererBridge = null
        super.onDestroy()
    }
}
