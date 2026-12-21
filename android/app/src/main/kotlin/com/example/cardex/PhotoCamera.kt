package com.example.cardex

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.ImageFormat
import android.graphics.Rect
import android.hardware.camera2.*
import android.hardware.camera2.params.OutputConfiguration
import android.hardware.camera2.params.SessionConfiguration
import android.media.ImageReader
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.view.Surface
import android.util.Size
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.io.File
import java.util.concurrent.Executor
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit
import android.os.Looper
import android.os.SystemClock
import kotlin.math.*

/** Still-photo Camera2 backend. No video-profile resolution limits. */
class PhotoCamera(private val activity: Activity, private val engine: FlutterEngine) {
    private val manager = activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private val thread = HandlerThread("CardexPhotoCamera").apply { start() }
    private val handler = Handler(thread.looper)
    private val main = Handler(activity.mainLooper)
    private val executor = Executor { handler.post(it) }
    private var camera: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var texture: TextureRegistry.SurfaceTextureEntry? = null
    private val retiredTextures = linkedMapOf<Long, TextureRegistry.SurfaceTextureEntry>()
    private var textureHasFrame = false
    private var openingStarted = 0L
    private var openingReused = false
    private var openingInfo: Map<String, Any?>? = null
    private var previewAttempt = 0
    private var openingArgs: Map<*, *> = emptyMap<Any, Any>()
    private var preview: Surface? = null
    private var reader: ImageReader? = null
    private var settings: CameraCharacteristics? = null
    private var request: CaptureRequest.Builder? = null
    private var openResult: MethodChannel.Result? = null
    private var captureResult: MethodChannel.Result? = null
    private var pendingPermission: (() -> Unit)? = null
    private var generation = 0
    private var physical: String? = null
    private var maxPixel = false
    private var zoomRatioRange: android.util.Range<Float>? = null
    private var activePhysicalId: String? = null
    private var zoom = 1f
    private var flash = "off"
    private var exposure = 0
    private var focus: android.hardware.camera2.params.MeteringRectangle? = null
    private var focusLocked = false
    private var exposureLocked = false

    init {
        MethodChannel(engine.dartExecutor.binaryMessenger, "cardex/photo_camera")
            .setMethodCallHandler { call, result ->
                val args = (call.arguments as? Map<*, *>) ?: emptyMap<Any, Any>()
                if (call.method == "catalog") {
                    handler.post {
                        try { ok(result, catalog()) } catch (e: Exception) { fail(result, "catalog", e.message) }
                    }
                } else if (call.method == "open") {
                    val action = { handler.post { open(args, result) }; Unit }
                    if (activity.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                        pendingPermission = action
                        openResult = result
                        activity.requestPermissions(arrayOf(Manifest.permission.CAMERA), 5041)
                    } else action()
                } else handler.post {
                    try {
                        when (call.method) {
                            "close" -> { close(keepRetired = args["keepRetired"] == true); ok(result, null) }
                            "suspend" -> {
                                close(preserveTexture = true, keepRetired = true, keepDevice = true)
                                val suspended = generation
                                handler.postDelayed({
                                    if (suspended == generation) close(keepRetired = true)
                                }, 1000)
                                ok(result, null)
                            }
                            "releaseTexture" -> { val id = (args["texture"] as Number).toLong(); retiredTextures.remove(id)?.let { entry -> onMain { entry.release() } }; ok(result, null) }
                            "rotation" -> { @Suppress("DEPRECATION") val degrees = activity.windowManager.defaultDisplay.rotation * 90; ok(result, degrees) }
                            "capture" -> capture(result)
                            "zoom" -> {
                                val next = (args["value"] as Number).toFloat()
                                if (abs(zoom - next) >= 0.001f) {
                                    zoom = next
                                    repeat()
                                }
                                ok(result, null)
                            }
                            "flash" -> {
                                val next = args["value"] as String
                                if (next != flash) {
                                    val before = flash
                                    flash = next
                                    try { repeat() } catch (e: Exception) { flash = before; throw e }
                                }
                                ok(result, null)
                            }
                            "exposure" -> {
                                val step = settings?.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_STEP)?.toFloat() ?: 1f
                                val range = settings?.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_RANGE)
                                exposure = ((args["value"] as Number).toFloat() / step).roundToInt()
                                exposure = range?.clamp(exposure) ?: 0
                                repeat(); ok(result, exposure * step)
                            }
                            "focusPoint", "exposurePoint" -> {
                                val x = (args["x"] as? Number)?.toFloat()
                                val y = (args["y"] as? Number)?.toFloat()
                                val active = settings?.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
                                val rect = if (zoomRatioRange != null) active else active?.let { val w=(it.width()/zoom).toInt(); val h=(it.height()/zoom).toInt(); Rect(it.centerX()-w/2,it.centerY()-h/2,it.centerX()+w/2,it.centerY()+h/2) }
                                focus = if (x == null || y == null || rect == null) null else {
                                    // Flutter supplies sensor-normalized coordinates after preview rotation.
                                    val side = max(1, min(rect.width(), rect.height()) / 12)
                                    val cx = rect.left + (x * rect.width()).toInt()
                                    val cy = rect.top + (y * rect.height()).toInt()
                                    val left = (cx - side/2).coerceIn(rect.left, rect.right - side)
                                    val top = (cy - side/2).coerceIn(rect.top, rect.bottom - side)
                                    android.hardware.camera2.params.MeteringRectangle(left, top, side, side, 1000)
                                }
                                repeat(call.method == "focusPoint"); ok(result, null)
                            }
                            "focusMode" -> { focusLocked = args["value"] == "locked"; repeat(); ok(result, null) }
                            "exposureMode" -> { exposureLocked = args["value"] == "locked"; repeat(); ok(result, null) }
                            else -> main.post { result.notImplemented() }
                        }
                    } catch(e: Exception) { fail(result, "camera", e.message) }
                }
            }
    }

    fun permissionResult(code: Int, granted: Boolean): Boolean {
        if (code != 5041) return false
        val action = pendingPermission
        pendingPermission = null
        if (granted) { openResult = null; action?.invoke() }
        else { openResult?.let { fail(it, "CameraAccessDenied", "Camera permission denied") }; openResult = null }
        return true
    }

    private fun catalog(): List<Map<String, Any?>> {
        val ids = manager.cameraIdList.toSet()
        val entries = linkedMapOf<Pair<String, String?>, String>()
        for (id in ids) {
            val c = manager.getCameraCharacteristics(id)
            entries.putIfAbsent(id to null, id)
            if (Build.VERSION.SDK_INT >= 28 && c.physicalCameraIds.isNotEmpty()) {
                for (p in c.physicalCameraIds) entries.putIfAbsent(id to p, p)
            } else entries.putIfAbsent(id to null, id)
        }
        val reference = ids.firstOrNull { it == "0" && manager.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK }
            ?: ids.firstOrNull { manager.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK }
        fun fieldOfView(c: CameraCharacteristics): Double {
            val f = c.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)?.firstOrNull()?.toDouble() ?: 1.0
            val width = c.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)?.width?.toDouble() ?: 1.0
            return f / width
        }
        val referenceFov = reference?.let { fieldOfView(manager.getCameraCharacteristics(it)) } ?: 1.0
        return entries.mapNotNull { (route, id) ->
            try {
                val c = manager.getCameraCharacteristics(id)
                val sizes = linkedMapOf<String, Map<String, Any>>()
                fun add(map: android.hardware.camera2.params.StreamConfigurationMap?, maximum: Boolean) {
                    if (map == null) return
                    val output = (map.getOutputSizes(ImageFormat.JPEG)?.toList() ?: emptyList()) +
                        (map.getHighResolutionOutputSizes(ImageFormat.JPEG)?.toList() ?: emptyList())
                    for (size in output) {
                        val key = "${size.width}x${size.height}:$maximum"
                        sizes.putIfAbsent(key, mapOf("width" to size.width, "height" to size.height, "maximumPixelMode" to maximum))
                    }
                }
                add(c.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP), false)
                if (Build.VERSION.SDK_INT >= 31) add(c.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP_MAXIMUM_RESOLUTION), true)
                val zoomRatio = if (route.second == null) logicalZoomRange(c) else null
                if (sizes.isEmpty()) null else mapOf(
                    "id" to id, "openId" to route.first, "physicalId" to route.second,
                    "front" to (c.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_FRONT),
                    "orientation" to (c.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90),
                    "baseZoom" to fieldOfView(c) / referenceFov,
                    "maxZoom" to (c.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1f),
                    "logicalZoomMin" to zoomRatio?.lower, "logicalZoomMax" to zoomRatio?.upper,
                    "sizes" to sizes.values.sortedByDescending { (it["width"] as Int).toLong() * (it["height"] as Int) })
            } catch (_: Exception) { null }
        }
    }

    private fun logicalZoomRange(c: CameraCharacteristics): android.util.Range<Float>? {
        if (Build.VERSION.SDK_INT < 30 || c.get(CameraCharacteristics.LENS_FACING) != CameraCharacteristics.LENS_FACING_BACK) return null
        val capabilities = c.get(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES) ?: return null
        if (!capabilities.contains(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES_LOGICAL_MULTI_CAMERA)) return null
        return c.get(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE)
    }

    @Suppress("MissingPermission", "DEPRECATION")
    private fun open(args: Map<*, *>, result: MethodChannel.Result) {
        val id = args["openId"] as? String ?: return fail(result, "camera", "Missing camera ID")
        val reuseDevice = camera?.id == id && args["freshDevice"] != true
        close(preserveTexture = true, keepRetired = true, keepDevice = reuseDevice)
        openingStarted = SystemClock.elapsedRealtime()
        openingReused = reuseDevice
        openingArgs = args
        previewAttempt = (args["previewAttempt"] as? Number)?.toInt() ?: 0
        openResult = result
        val current = generation
        try {
            physical = args["physicalId"] as? String
            val selected = (physical ?: id)
            val c = manager.getCameraCharacteristics(selected)
            settings = c
            maxPixel = args["maximumPixelMode"] == true && Build.VERSION.SDK_INT >= 31
            val w = (args["width"] as Number).toInt()
            val h = (args["height"] as Number).toInt()
            zoomRatioRange = if (physical == null && !maxPixel && w.toLong() * h <= 13_500_000) logicalZoomRange(c) else null
            val initialZoom = (args["zoom"] as? Number)?.toFloat() ?: 1f
            zoom = zoomRatioRange?.clamp(initialZoom)
                ?: initialZoom.coerceIn(1f, c.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1f)
            val config = c.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)!!
            val sizes = config.getOutputSizes(android.graphics.SurfaceTexture::class.java).toList()
            val limit = when(previewAttempt) { 0 -> Size(1920,1080); 1 -> Size(1280,720); else -> Size(640,480) }
            val bounded = sizes.filter { max(it.width,it.height) <= limit.width && min(it.width,it.height) <= limit.height }
            val previewSize = (bounded.ifEmpty { listOf(sizes.minBy { it.width.toLong()*it.height }) }).minBy {
                abs(it.width.toDouble()/it.height - w.toDouble()/h) * 10000 - min(it.width, 1920)
            }
            val entry = onMain { engine.renderer.createSurfaceTexture() }
            texture = entry
            entry.surfaceTexture().setDefaultBufferSize(previewSize.width, previewSize.height)
            preview = Surface(entry.surfaceTexture())
            reader = ImageReader.newInstance(w, h, ImageFormat.JPEG, 2).apply {
                setOnImageAvailableListener({ images ->
                    val image = try { images.acquireNextImage() } catch (_: IllegalStateException) { null } ?: return@setOnImageAvailableListener
                    if (current != generation) { image.close(); return@setOnImageAvailableListener }
                    try {
                        val output = File(activity.cacheDir, "cardex_photo_capture_${java.util.UUID.randomUUID()}.jpg")
                        val buffer = image.planes[0].buffer
                        output.outputStream().use { stream ->
                            while (buffer.hasRemaining()) stream.channel.write(buffer)
                        }
                        captureResult?.let { ok(it, output.path) }; captureResult = null
                    } catch (e: Exception) {
                        captureResult?.let { fail(it, "capture", e.message) }; captureResult = null
                    } finally { image.close() }
                }, handler)
            }
            handler.postDelayed({ if (generation == current && openResult === result) reject("Camera initialization timed out") }, 15000)
            fun configure(device: CameraDevice) {
                try {
                    val previewOutput = OutputConfiguration(preview!!)
                    val jpegOutput = OutputConfiguration(reader!!.surface)
                    if (Build.VERSION.SDK_INT >= 28 && physical != null) {
                        previewOutput.setPhysicalCameraId(physical!!)
                        jpegOutput.setPhysicalCameraId(physical!!)
                    }
                    if (Build.VERSION.SDK_INT >= 31 && maxPixel) jpegOutput.addSensorPixelModeUsed(CameraMetadata.SENSOR_PIXEL_MODE_MAXIMUM_RESOLUTION)
                    val callback = object: CameraCaptureSession.StateCallback() {
                        override fun onConfigured(s: CameraCaptureSession) {
                            if (current != generation) { s.close(); return }
                            session = s
                            try {
                                request = cameraRequest(device, CameraDevice.TEMPLATE_PREVIEW, checkNotNull(preview))
                                val range = c.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_RANGE)
                                val step = c.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_STEP)?.toFloat() ?: 1f
                                openingInfo = mapOf("texture" to entry.id(), "previewWidth" to previewSize.width,
                                    "previewHeight" to previewSize.height, "minExposure" to (range?.lower ?: 0)*step,
                                    "maxExposure" to (range?.upper ?: 0)*step,
                                    "focusSupported" to ((c.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AF) ?: 0) > 0),
                                    "exposureSupported" to ((c.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AE) ?: 0) > 0))
                                repeat()
                            } catch(e: Exception) { reject(e.message) }
                        }
                        override fun onConfigureFailed(s: CameraCaptureSession) {
                            s.close(); if (current != generation) return
                            val pending = openResult
                            if (pending != null && (reuseDevice || previewAttempt < 2)) {
                                openResult = null
                                val retry = openingArgs.toMutableMap()
                                if (reuseDevice) retry["freshDevice"] = true
                                else retry["previewAttempt"] = previewAttempt + 1
                                open(retry,pending)
                            } else reject("This lens and resolution combination is unavailable")
                        }
                    }
                    if (Build.VERSION.SDK_INT >= 28) device.createCaptureSession(SessionConfiguration(SessionConfiguration.SESSION_REGULAR,
                        listOf(previewOutput, jpegOutput), executor, callback))
                    else device.createCaptureSession(listOf(preview!!, reader!!.surface), callback, handler)
                } catch(e: Exception) { reject(e.message) }
            }
            val retained = camera
            if (retained != null) {
                configure(retained)
            } else manager.openCamera(id, object: CameraDevice.StateCallback() {
                override fun onOpened(device: CameraDevice) {
                    if (current != generation) { device.close(); return }
                    camera = device
                    configure(device)
                }
                override fun onDisconnected(device: CameraDevice) { device.close(); if (camera === device || current == generation) reject("Camera disconnected") }
                override fun onError(device: CameraDevice, error: Int) { device.close(); if (camera === device || current == generation) reject("Camera error $error") }
            }, handler)
        } catch(e: Exception) { reject(e.message) }
    }

    private fun reject(message: String?) {
        android.util.Log.w("CardexPhotoCamera", "${openingArgs["openId"]}/${openingArgs["physicalId"]} ${openingArgs["width"]}x${openingArgs["height"]}, maxPixel=$maxPixel, previewAttempt=$previewAttempt: $message")
        val result = openResult
        openResult = null
        close(keepRetired = true)
        result?.let { fail(it, "cameraUnavailable", message) }
    }

    private fun cameraRequest(device: CameraDevice, template: Int, surface: Surface): CaptureRequest.Builder {
        // OutputConfiguration binds the stream. The request also needs the ID
        // before setPhysicalCameraKey can configure that sensor's crop region.
        val pinned = physical
        val builder = if (Build.VERSION.SDK_INT >= 28 && pinned != null) {
            device.createCaptureRequest(template, setOf(pinned))
        } else device.createCaptureRequest(template)
        builder.addTarget(surface)
        return builder
    }

    private fun apply(builder: CaptureRequest.Builder, maximum: Boolean = false) {
        val c = settings ?: return
        builder.set(CaptureRequest.CONTROL_MODE, CameraMetadata.CONTROL_MODE_AUTO)
        val active = if (maximum && Build.VERSION.SDK_INT >= 31) c.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE_MAXIMUM_RESOLUTION) else c.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
        val range = zoomRatioRange
        if (Build.VERSION.SDK_INT >= 30 && range != null) {
            builder.set(CaptureRequest.CONTROL_ZOOM_RATIO, range.clamp(zoom))
        } else if (active != null) {
            val factor = zoom.coerceIn(1f, c.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1f)
            val w = (active.width()/factor).toInt(); val h = (active.height()/factor).toInt()
            val left = active.centerX()-w/2; val top = active.centerY()-h/2
            val crop = Rect(left, top, left+w, top+h)
            if (physical != null && Build.VERSION.SDK_INT >= 28) {
                val logical = manager.getCameraCharacteristics(checkNotNull(camera).id)
                val keys = logical.availablePhysicalCameraRequestKeys ?: emptyList()
                if (keys.contains(CaptureRequest.SCALER_CROP_REGION)) {
                    builder.setPhysicalCameraKey(CaptureRequest.SCALER_CROP_REGION, crop, physical!!)
                } else if (factor > 1.001f) {
                    // Coordinates on a logical request refer to its own active array.
                    val logicalActive = logical.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
                    if (logicalActive != null) {
                        val lw = (logicalActive.width()/factor).toInt()
                        val lh = (logicalActive.height()/factor).toInt()
                        builder.set(CaptureRequest.SCALER_CROP_REGION, Rect(
                            logicalActive.centerX()-lw/2, logicalActive.centerY()-lh/2,
                            logicalActive.centerX()+lw/2, logicalActive.centerY()+lh/2))
                    }
                }
            } else builder.set(CaptureRequest.SCALER_CROP_REGION, crop)
        }
        val flashAvailable = c.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        if (flash != "off" && !flashAvailable) throw IllegalArgumentException("Flash unavailable on this lens")
        builder.set(CaptureRequest.CONTROL_AE_MODE, when(flash) {
            "auto" -> CaptureRequest.CONTROL_AE_MODE_ON_AUTO_FLASH
            "always" -> CaptureRequest.CONTROL_AE_MODE_ON_ALWAYS_FLASH
            else -> CaptureRequest.CONTROL_AE_MODE_ON
        })
        builder.set(CaptureRequest.FLASH_MODE, if (flash == "torch") CaptureRequest.FLASH_MODE_TORCH else CaptureRequest.FLASH_MODE_OFF)
        builder.set(CaptureRequest.CONTROL_AE_EXPOSURE_COMPENSATION, exposure)
        if (c.get(CameraCharacteristics.CONTROL_AE_LOCK_AVAILABLE) == true) builder.set(CaptureRequest.CONTROL_AE_LOCK, exposureLocked)
        val modes = c.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES) ?: intArrayOf()
        val af = if (focusLocked && modes.contains(CaptureRequest.CONTROL_AF_MODE_AUTO)) CaptureRequest.CONTROL_AF_MODE_AUTO
            else if (modes.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)) CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE else CaptureRequest.CONTROL_AF_MODE_OFF
        builder.set(CaptureRequest.CONTROL_AF_MODE, af)
        focus?.let {
            if ((c.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AF) ?: 0) > 0) builder.set(CaptureRequest.CONTROL_AF_REGIONS, arrayOf(it))
            if ((c.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AE) ?: 0) > 0) builder.set(CaptureRequest.CONTROL_AE_REGIONS, arrayOf(it))
        }
    }

    private fun repeat(trigger: Boolean = false) {
        val builder = request ?: return
        apply(builder)
        builder.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_IDLE)
        val current = generation
        val observer = if (openResult != null) object: CameraCaptureSession.CaptureCallback() {
            override fun onCaptureCompleted(s: CameraCaptureSession, r: CaptureRequest, capture: TotalCaptureResult) {
                if (current != generation) return
                textureHasFrame = true
                if (Build.VERSION.SDK_INT >= 29 && zoomRatioRange != null) {
                    val active = capture.get(CaptureResult.LOGICAL_MULTI_CAMERA_ACTIVE_PHYSICAL_ID)
                    if (active != activePhysicalId) {
                        activePhysicalId = active
                        android.util.Log.d("CardexPhotoCamera", "Zoom $zoom, active physical camera $active")
                    }
                }
                val pending = openResult ?: return
                val info = openingInfo ?: return
                val pinned = physical
                val focalLength = if (Build.VERSION.SDK_INT >= 28 && pinned != null) {
                    capture.physicalCameraResults[pinned]?.get(CaptureResult.LENS_FOCAL_LENGTH)
                } else capture.get(CaptureResult.LENS_FOCAL_LENGTH)
                val elapsed = SystemClock.elapsedRealtime() - openingStarted
                android.util.Log.d("CardexPhotoCamera", "Preview ready: camera ${camera?.id}, physical $pinned, focal length $focalLength mm, ${elapsed}ms, reused=$openingReused")
                openResult = null
                handler.postDelayed({
                    if (current == generation) {
                        // Once the first image is ready, keep preview streaming without
                        // posting every frame's capture metadata back to this thread.
                        runCatching { s.setRepeatingRequest(r, null, handler) }
                        ok(pending, info)
                    } else fail(pending, "cancelled", "Camera changed before first frame")
                },32)
            }
        } else null
        session?.setRepeatingRequest(builder.build(), observer, handler)
        if (trigger && (settings?.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AF) ?: 0) > 0) {
            builder.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_START)
            session?.capture(builder.build(), null, handler)
            builder.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_IDLE)
        }
    }

    @Suppress("DEPRECATION")
    private fun capture(result: MethodChannel.Result) {
        check(captureResult == null) { "Capture in progress" }
        val captureGeneration = generation
        val device = checkNotNull(camera)
        val builder = cameraRequest(device, CameraDevice.TEMPLATE_STILL_CAPTURE, checkNotNull(reader).surface)
        apply(builder, maxPixel)
        if (Build.VERSION.SDK_INT >= 31 && maxPixel) builder.set(CaptureRequest.SENSOR_PIXEL_MODE, CameraMetadata.SENSOR_PIXEL_MODE_MAXIMUM_RESOLUTION)
        val sensor = settings?.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90
        val rotation = activity.windowManager.defaultDisplay.rotation * 90
        val front = settings?.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_FRONT
        builder.set(CaptureRequest.JPEG_ORIENTATION, (sensor + (if (front) rotation else -rotation) + 360) % 360)
        builder.set(CaptureRequest.JPEG_QUALITY, 95.toByte())
        captureResult = result
        try {
            session!!.capture(builder.build(), object: CameraCaptureSession.CaptureCallback() {
                override fun onCaptureFailed(s: CameraCaptureSession, r: CaptureRequest, failure: CaptureFailure) {
                    if (captureGeneration != generation) return
                    captureResult?.let { fail(it, "capture", "Capture failed") }; captureResult = null
                }
            }, handler)
            handler.postDelayed({ if (captureResult === result) { captureResult = null; fail(result, "captureTimeout", "Capture timed out") } }, 20000)
        } catch(e: Exception) { captureResult = null; throw e }
    }

    private fun close(preserveTexture: Boolean = false, keepRetired: Boolean = false,
        keepDevice: Boolean = false) {
        generation++
        if (keepDevice) runCatching { session?.abortCaptures() }
        session?.close(); session = null
        if (!keepDevice) {
            camera?.close()
            camera = null
        }
        reader?.close(); reader = null
        preview?.release(); preview = null
        texture?.let { entry ->
            if (preserveTexture && textureHasFrame) retiredTextures[entry.id()] = entry
            else runCatching { onMain { entry.release() } }
        }; texture = null
        textureHasFrame = false; openingInfo = null
        if (!keepRetired) {
            retiredTextures.values.forEach { entry -> runCatching { onMain { entry.release() } } }
            retiredTextures.clear()
        }
        request = null; settings = null; zoomRatioRange = null; activePhysicalId = null
        captureResult?.let { fail(it, "cancelled", "Camera closed") }; captureResult = null
        openResult?.let { fail(it, "cancelled", "Camera opening cancelled") }; openResult = null
        zoom = 1f; flash = "off"; exposure = 0; focus = null; focusLocked = false; exposureLocked = false
    }
    private fun ok(result: MethodChannel.Result, data: Any?) { main.post { result.success(data) } }
    private fun fail(result: MethodChannel.Result, code: String, message: String?) { main.post { result.error(code, message, null) } }
    private fun <T> onMain(action: () -> T): T {
        if (Looper.myLooper() == main.looper) return action()
        val task = FutureTask<T> { action() }
        main.post(task)
        return task.get(5, TimeUnit.SECONDS)
    }
    fun destroy() { handler.post { close(); thread.quitSafely() } }
}
