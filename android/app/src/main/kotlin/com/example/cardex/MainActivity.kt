package com.example.cardex

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var photoCamera: PhotoCamera? = null
    private val thumbnails = Executors.newFixedThreadPool(2)
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        photoCamera = PhotoCamera(this, flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cardex/thumbnails")
            .setMethodCallHandler { call, result ->
                if (call.method !in listOf("create", "frame", "optimize", "edit", "dimensions")) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val source = call.argument<String>("source")
                val target = call.argument<String>("target")
                if (source == null || (target == null && call.method in listOf("create", "optimize"))) {
                    result.error("arguments", "Missing image path", null)
                    return@setMethodCallHandler
                }
                thumbnails.execute {
                    try {
                        if (call.method == "dimensions") {
                            val size = photoDimensions(File(source))
                            mainHandler.post { result.success(mapOf("width" to size.first, "height" to size.second)) }
                            return@execute
                        }
                        val output = if (call.method == "edit") {
                            editPhoto(File(source), call.argument<Number>("turns")!!.toInt(), call.argument<Boolean>("flipped") == true,
                                call.argument<Number>("left")!!.toDouble(), call.argument<Number>("top")!!.toDouble(),
                                call.argument<Number>("width")!!.toDouble(), call.argument<Number>("height")!!.toDouble())
                        } else if (call.method == "frame") {
                            framePhoto(File(source), call.argument<Int>("widthUnits")!!,
                                call.argument<Int>("heightUnits")!!)
                        } else {
                            createThumbnail(File(source), File(target!!), call.argument<Number>("maxDimension")?.toInt() ?: 768, call.argument<Number>("quality")?.toInt() ?: 82)
                            target
                        }
                        mainHandler.post { result.success(output) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("thumbnail", e.message, null) }
                    } catch (_: OutOfMemoryError) {
                        mainHandler.post { result.error("memory", "Image too large for available memory", null) }
                    }
                }
            }
    }

    private fun photoDimensions(source: File): Pair<Int, Int> {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.path, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0)
        val orientation = try { ExifInterface(source.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1) } catch (_: Exception) { 1 }
        return if (orientation in 5..8) bounds.outHeight to bounds.outWidth else bounds.outWidth to bounds.outHeight
    }

    private fun editPhoto(source: File, turns: Int, flipped: Boolean,
        left: Double, top: Double, width: Double, height: Double): String? {
        if (Build.VERSION.SDK_INT < 28) return null
        require(listOf(left, top, width, height).all { it.isFinite() })
        require(left >= 0 && top >= 0 && width > 0 && height > 0 && left+width <= 1.0001 && top+height <= 1.0001)
        val rotation = ((turns % 4) + 4) % 4
        if (rotation == 0 && !flipped && left == 0.0 && top == 0.0 && width == 1.0 && height == 1.0) return source.path
        fun inverse(x0: Double, y: Double): Pair<Double, Double> {
            val x = if (flipped) 1-x0 else x0
            return when(rotation) { 1 -> y to 1-x; 2 -> 1-x to 1-y; 3 -> 1-y to x; else -> x to y }
        }
        val corners = listOf(inverse(left,top),inverse(left+width,top),inverse(left,top+height),inverse(left+width,top+height))
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(source)) { decoder, info, _ ->
            val x = (corners.minOf { it.first } * info.size.width).toInt().coerceIn(0, info.size.width-1)
            val y = (corners.minOf { it.second } * info.size.height).toInt().coerceIn(0, info.size.height-1)
            val right = (corners.maxOf { it.first } * info.size.width).toInt().coerceIn(x+1, info.size.width)
            val bottom = (corners.maxOf { it.second } * info.size.height).toInt().coerceIn(y+1, info.size.height)
            decoder.setCrop(android.graphics.Rect(x,y,right,bottom))
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
        var output = bitmap
        try {
            if (rotation != 0 || flipped) {
                val matrix = Matrix().apply { setRotate(rotation*90f); if (flipped) postScale(-1f,1f) }
                output = Bitmap.createBitmap(bitmap,0,0,bitmap.width,bitmap.height,matrix,true)
            }
            val target = File(cacheDir,"baked_${java.util.UUID.randomUUID()}.jpg")
            target.outputStream().use { check(output.compress(Bitmap.CompressFormat.JPEG,95,it)) }
            preservePhotoExif(source, target, output.width, output.height)
            return target.path
        } finally { if (output !== bitmap) output.recycle(); bitmap.recycle() }
    }

    private fun framePhoto(source: File, widthUnits: Int, heightUnits: Int): String? {
        require(widthUnits > 0 && heightUnits > 0)
        if (Build.VERSION.SDK_INT < 28) return null
        val (sourceWidth, sourceHeight) = photoDimensions(source)
        if (sourceWidth.toLong() * heightUnits == sourceHeight.toLong() * widthUnits) return source.path
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(source)) { decoder, info, _ ->
            val width = info.size.width
            val height = info.size.height
            val scale = minOf(width / widthUnits, height / heightUnits)
            require(scale > 0)
            val croppedWidth = scale * widthUnits
            val croppedHeight = scale * heightUnits
            val left = (width - croppedWidth) / 2
            val top = (height - croppedHeight) / 2
            decoder.setCrop(android.graphics.Rect(left, top, left + croppedWidth, top + croppedHeight))
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
        try {
            check(bitmap.width.toLong() * heightUnits == bitmap.height.toLong() * widthUnits)
            val target = File(cacheDir, "framed_${java.util.UUID.randomUUID()}.jpg")
            target.outputStream().use { check(bitmap.compress(Bitmap.CompressFormat.JPEG, 95, it)) }
            preservePhotoExif(source, target, bitmap.width, bitmap.height)
            return target.path
        } finally { bitmap.recycle() }
    }

    private fun preservePhotoExif(source: File, target: File, width: Int, height: Int) {
        val original = runCatching { ExifInterface(source.path) }.getOrNull()
        val edited = ExifInterface(target.path)
        val captureTags = listOf(
            ExifInterface.TAG_MAKE, ExifInterface.TAG_MODEL,
            ExifInterface.TAG_DATETIME, ExifInterface.TAG_DATETIME_ORIGINAL,
            ExifInterface.TAG_DATETIME_DIGITIZED, ExifInterface.TAG_ISO_SPEED_RATINGS,
            ExifInterface.TAG_EXPOSURE_TIME, ExifInterface.TAG_FOCAL_LENGTH,
            ExifInterface.TAG_F_NUMBER, ExifInterface.TAG_APERTURE_VALUE,
            ExifInterface.TAG_FLASH, ExifInterface.TAG_WHITE_BALANCE
        )
        for (tag in captureTags) {
            original?.getAttribute(tag)?.let { edited.setAttribute(tag, it) }
        }
        // Pixels already include the crop, rotation and mirror transforms.
        edited.setAttribute(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL.toString())
        edited.setAttribute(ExifInterface.TAG_IMAGE_WIDTH, width.toString())
        edited.setAttribute(ExifInterface.TAG_IMAGE_LENGTH, height.toString())
        edited.setAttribute(ExifInterface.TAG_PIXEL_X_DIMENSION, width.toString())
        edited.setAttribute(ExifInterface.TAG_PIXEL_Y_DIMENSION, height.toString())
        edited.saveAttributes()
    }

    // Decode at the requested size on worker threads. ImageDecoder also applies
    // EXIF orientation and supports the phone's HEIF decoder on Android 9+.
    private fun createThumbnail(source: File, target: File, dimension: Int = 768, quality: Int = 82) {
        require(dimension in 1..4096 && quality in 1..100)
        val bitmap = if (Build.VERSION.SDK_INT >= 28) {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(source)) { decoder, info, _ ->
                val scale = minOf(1.0, dimension.toDouble() / maxOf(info.size.width, info.size.height))
                decoder.setTargetSize(maxOf(1, (info.size.width * scale).toInt()),
                    maxOf(1, (info.size.height * scale).toInt()))
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }
        } else {
            decodeLegacy(source)
        }
        val temporary = File(target.path + ".partial")
        try {
            target.parentFile?.mkdirs()
            temporary.outputStream().use {
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, quality, it))
            }
            check(temporary.renameTo(target))
        } finally {
            bitmap.recycle()
            temporary.delete()
        }
    }

    private fun decodeLegacy(source: File): Bitmap {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.path, options)
        require(options.outWidth > 0 && options.outHeight > 0)
        var sample = 1
        while (maxOf(options.outWidth, options.outHeight) / (sample * 2) >= 768) sample *= 2
        options.inJustDecodeBounds = false
        options.inSampleSize = sample
        var bitmap = requireNotNull(BitmapFactory.decodeFile(source.path, options))
        val scale = minOf(1.0, 768.0 / maxOf(bitmap.width, bitmap.height))
        if (scale < 1) {
            val smaller = Bitmap.createScaledBitmap(bitmap,
                maxOf(1, (bitmap.width * scale).toInt()),
                maxOf(1, (bitmap.height * scale).toInt()), true)
            if (smaller !== bitmap) bitmap.recycle()
            bitmap = smaller
        }
        val orientation = try {
            ExifInterface(source.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)
        } catch (_: Exception) { 1 }
        val matrix = Matrix()
        when (orientation) {
            2 -> matrix.setScale(-1f, 1f)
            3 -> matrix.setRotate(180f)
            4 -> matrix.setScale(1f, -1f)
            5 -> { matrix.setRotate(90f); matrix.postScale(-1f, 1f) }
            6 -> matrix.setRotate(90f)
            7 -> { matrix.setRotate(270f); matrix.postScale(-1f, 1f) }
            8 -> matrix.setRotate(270f)
        }
        if (!matrix.isIdentity) {
            val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            if (rotated !== bitmap) bitmap.recycle()
            bitmap = rotated
        }
        return bitmap
    }

    override fun onDestroy() {
        photoCamera?.destroy()
        thumbnails.shutdown()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (photoCamera?.permissionResult(requestCode,
            grantResults.isNotEmpty() && grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
