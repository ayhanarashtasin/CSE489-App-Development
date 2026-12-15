package com.example.hr_recruitment.secure_exam

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlin.math.min

/**
 * Encodes a compressed JPEG snapshot with red bounding-box overlay from the
 * exact analyzed camera frame when a visual proctoring violation confirms
 * (decision D031). Zero OpenCV dependency.
 */
object SnapshotEncoder {
    private const val MAX_WIDTH = 640
    private const val JPEG_QUALITY = 75
    private const val SUBDIR = "proctor"

    fun saveAnnotatedSnapshot(
        cacheDir: File,
        attemptId: String,
        sequence: Int,
        sourceBitmap: Bitmap,
        boxes: List<YoloxDecoder.DetectionBox>,
        label: String,
    ): String? {
        var scaled: Bitmap? = null
        try {
            val dir = File(cacheDir, SUBDIR).apply { mkdirs() }
            val safeAttempt = attemptId.replace(Regex("[^A-Za-z0-9_-]"), "_")
            val outFile = File(dir, "${safeAttempt}_$sequence.jpg")

            val srcW = sourceBitmap.width.coerceAtLeast(1)
            val srcH = sourceBitmap.height.coerceAtLeast(1)
            val scale = min(1.0f, MAX_WIDTH.toFloat() / srcW.toFloat())
            val outW = max(1, (srcW * scale).toInt())
            val outH = max(1, (srcH * scale).toInt())

            scaled = Bitmap.createScaledBitmap(sourceBitmap, outW, outH, true)
                .copy(Bitmap.Config.ARGB_8888, true)

            val canvas = Canvas(scaled)
            val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#EF4444")
                style = Paint.Style.STROKE
                strokeWidth = 4f
            }
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#CCEF4444")
                style = Paint.Style.FILL
            }
            val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = 20f
                isFakeBoldText = true
            }

            if (boxes.isNotEmpty()) {
                val tagPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.WHITE
                    textSize = 15f
                    isFakeBoldText = true
                }
                for (box in boxes) {
                    val rect = RectF(
                        (box.left * scale).coerceIn(0f, outW.toFloat()),
                        (box.top * scale).coerceIn(0f, outH.toFloat()),
                        (box.right * scale).coerceIn(0f, outW.toFloat()),
                        (box.bottom * scale).coerceIn(0f, outH.toFloat()),
                    )
                    canvas.drawRect(rect, strokePaint)
                    // Per-box tag so several phones or people are each identifiable.
                    val tag = boxTag(box)
                    val tagW = tagPaint.measureText(tag)
                    val tagLeft = rect.left.coerceIn(0f, max(0f, outW - tagW - 8f))
                    val tagTop = (rect.bottom - 22f).coerceIn(0f, max(0f, outH - 22f))
                    canvas.drawRect(RectF(tagLeft, tagTop, tagLeft + tagW + 8f, tagTop + 22f), fillPaint)
                    canvas.drawText(tag, tagLeft + 4f, tagTop + 16f, tagPaint)
                }
                val first = boxes.first()
                val textW = textPaint.measureText(label)
                val pillLeft = (first.left * scale).coerceIn(4f, max(4f, outW - textW - 20f))
                val pillTop = max(4f, first.top * scale - 30f)
                canvas.drawRoundRect(
                    RectF(pillLeft, pillTop, pillLeft + textW + 16f, pillTop + 28f),
                    6f,
                    6f,
                    fillPaint,
                )
                canvas.drawText(label, pillLeft + 8f, pillTop + 21f, textPaint)
            } else {
                // Banner label for `personNotVisible` where there is no bounding box.
                val textW = textPaint.measureText(label)
                canvas.drawRoundRect(RectF(8f, 8f, textW + 24f, 38f), 6f, 6f, fillPaint)
                canvas.drawText(label, 16f, 30f, textPaint)
            }

            FileOutputStream(outFile).use { fos ->
                scaled.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, fos)
            }
            return outFile.absolutePath
        } catch (_: Exception) {
            return null
        } finally {
            scaled?.recycle()
        }
    }

    private fun boxTag(box: YoloxDecoder.DetectionBox): String {
        val pct = (box.confidence * 100f).toInt().coerceIn(0, 100)
        val name = if (box.classId == YoloxDecoder.CELL_PHONE_CLASS_ID) "Phone" else "Person"
        return "$name $pct%"
    }

    fun clearCache(cacheDir: File) {
        try {
            val dir = File(cacheDir, SUBDIR)
            if (dir.exists()) {
                dir.listFiles()?.forEach { it.delete() }
            }
        } catch (_: Exception) {
        }
    }
}
