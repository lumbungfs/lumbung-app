package io.github.lumbungfs.lumbung

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    // One thread: Android's PdfRenderer draws one page at a time.
    private val worker = Executors.newSingleThreadExecutor()
    private var pdf: PdfRenderer? = null
    private var pdfPath = ""

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lumbung/files").setMethodCallHandler { call, result ->
            worker.execute {
                try {
                    val answer = when (call.method) {
                        "info" -> info(Uri.parse(call.arguments as String))
                        "pdfSizes" -> pdfSizes(call.arguments as String)
                        "pdfPage" -> pdfPage(call)
                        else -> return@execute runOnUiThread { result.notImplemented() }
                    }
                    runOnUiThread { result.success(answer) }
                } catch (e: Throwable) { // a huge page can also run out of memory
                    runOnUiThread { result.error(call.method, e.message, null) }
                }
            }
        }
    }

    override fun onDestroy() {
        worker.execute { pdf?.close() }
        worker.shutdown()
        super.onDestroy()
    }

    /** Name and size of a picked file. Android only hands out an address without either. */
    private fun info(uri: Uri): Map<String, Any> = contentResolver.query(uri, null, null, null, null)!!.use {
        it.moveToFirst()
        val column = it.getColumnIndex(OpenableColumns.SIZE)
        mapOf(
            "name" to it.getString(it.getColumnIndexOrThrow(OpenableColumns.DISPLAY_NAME)),
            "size" to if (column >= 0 && !it.isNull(column)) it.getLong(column)
                else contentResolver.openAssetFileDescriptor(uri, "r")!!.use { file -> file.length },
        )
    }

    private fun open(path: String): PdfRenderer {
        pdf?.let { if (path == pdfPath) return it else it.close() }
        pdf = null
        return PdfRenderer(ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)).also {
            pdf = it
            pdfPath = path
        }
    }

    /** Width and height of every page, one after another. */
    private fun pdfSizes(path: String): List<Double> = open(path).let { doc ->
        (0 until doc.pageCount).flatMap { i -> doc.openPage(i).use { listOf(it.width.toDouble(), it.height.toDouble()) } }
    }

    private fun pdfPage(call: MethodCall): ByteArray = open(call.argument<String>("path")!!).openPage(call.argument<Int>("page")!!).use { page ->
        val width = call.argument<Int>("width")!!
        val picture = Bitmap.createBitmap(width, (width.toLong() * page.height / page.width).toInt().coerceIn(1, 8000), Bitmap.Config.ARGB_8888)
        try {
            picture.eraseColor(Color.WHITE)
            page.render(picture, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            ByteArrayOutputStream().also { picture.compress(Bitmap.CompressFormat.JPEG, 92, it) }.toByteArray()
        } finally {
            picture.recycle()
        }
    }
}
