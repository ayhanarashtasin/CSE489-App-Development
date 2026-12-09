package com.example.hr_recruitment

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Renders pages of an app-private PDF file to PNG images with the platform
 * PdfRenderer. Rendering is image-only: links, forms and scripts never run.
 */
class PdfRendererBridge(messenger: BinaryMessenger, private val cacheDir: File) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val file = path?.let(::File)
        if (file == null || !file.canonicalPath.startsWith(cacheDir.canonicalPath) || !file.isFile) {
            result.error("invalid_path", "The document is unavailable.", null)
            return
        }
        when (call.method) {
            "pageCount" -> run(result) { open(file).use { it.pageCount } }
            "renderPage" -> {
                val index = call.argument<Int>("index") ?: 0
                val width = (call.argument<Int>("width") ?: 1080).coerceIn(200, 2400)
                run(result) { render(file, index, width) }
            }
            else -> result.notImplemented()
        }
    }

    private fun open(file: File): PdfRenderer =
        PdfRenderer(ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY))

    private fun render(file: File, index: Int, width: Int): ByteArray =
        open(file).use { renderer ->
            require(index in 0 until renderer.pageCount) { "page out of range" }
            renderer.openPage(index).use { page ->
                val height = (width.toFloat() * page.height / page.width).toInt().coerceIn(1, 4000)
                val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                try {
                    bitmap.eraseColor(Color.WHITE)
                    page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    ByteArrayOutputStream().use { out ->
                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                        out.toByteArray()
                    }
                } finally {
                    bitmap.recycle()
                }
            }
        }

    private fun <T> run(result: MethodChannel.Result, work: () -> T) {
        executor.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (error: Exception) {
                main.post { result.error("render_failed", "The PDF could not be displayed.", null) }
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }

    companion object {
        const val CHANNEL = "hr_recruitment/pdf_renderer"
    }
}
