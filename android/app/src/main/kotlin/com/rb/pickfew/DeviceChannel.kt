package com.rb.pickfew

import android.content.Context
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.StatFs
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class DeviceChannel(private val context: Context) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val galleryExecutor = Executors.newSingleThreadExecutor()
    private val sizesExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
    private var thermalListener: PowerManager.OnThermalStatusChangedListener? = null

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, "pickfew/device").also { it.setMethodCallHandler(this) }
        eventChannel = EventChannel(messenger, "pickfew/device/thermal").also { it.setStreamHandler(this) }
    }

    fun dispose() {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        methodChannel = null
        eventChannel = null
        onCancel(null)
        galleryExecutor.shutdownNow()
        sizesExecutor.shutdownNow()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "storage" -> result.success(storage())
            "thermalLevel" -> result.success(thermalLevel())
            "localFileSizes" -> {
                val ids = call.arguments<List<String>>() ?: emptyList()
                replyOffMain(result, sizesExecutor) { localFileSizes(ids) }
            }
            "galleryBytes" -> replyOffMain(result, galleryExecutor) { galleryBytes() }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        events.success(thermalLevel())
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val listener = PowerManager.OnThermalStatusChangedListener { status ->
            events.success(thermalName(status))
        }
        powerManager.addThermalStatusListener(context.mainExecutor, listener)
        thermalListener = listener
    }

    override fun onCancel(arguments: Any?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            thermalListener?.let { powerManager.removeThermalStatusListener(it) }
        }
        thermalListener = null
    }

    private fun replyOffMain(result: MethodChannel.Result, executor: ExecutorService, work: () -> Any) {
        executor.execute {
            try {
                val value = work()
                mainHandler.post { result.success(value) }
            } catch (e: Exception) {
                mainHandler.post { result.error("device_error", e.message, null) }
            }
        }
    }

    private fun storage(): Map<String, Long> {
        val stat = StatFs(Environment.getDataDirectory().path)
        return mapOf("total" to stat.totalBytes, "free" to stat.availableBytes)
    }

    private fun thermalLevel(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return "nominal"
        return thermalName(powerManager.currentThermalStatus)
    }

    private fun thermalName(status: Int): String = when {
        status >= PowerManager.THERMAL_STATUS_CRITICAL -> "critical"
        status == PowerManager.THERMAL_STATUS_SEVERE -> "serious"
        status == PowerManager.THERMAL_STATUS_MODERATE -> "fair"
        else -> "nominal"
    }

    private fun localFileSizes(ids: List<String>): Map<String, Long> {
        val sizes = mutableMapOf<String, Long>()
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(MediaStore.Files.FileColumns._ID, MediaStore.Files.FileColumns.SIZE)
        ids.chunked(500).forEach { chunk ->
            val selection = "${MediaStore.Files.FileColumns._ID} IN (${chunk.joinToString(",") { "?" }})"
            context.contentResolver.query(uri, projection, selection, chunk.toTypedArray(), null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    val size = cursor.getLong(1)
                    if (size > 0) sizes[cursor.getLong(0).toString()] = size
                }
            }
        }
        return sizes
    }

    private fun galleryBytes(): Map<String, Long> {
        var photos = 0L
        var videos = 0L
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(MediaStore.Files.FileColumns.MEDIA_TYPE, MediaStore.Files.FileColumns.SIZE)
        val selection = "${MediaStore.Files.FileColumns.MEDIA_TYPE} IN (?, ?)"
        val args = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(),
            MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString(),
        )
        context.contentResolver.query(uri, projection, selection, args, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                when (cursor.getInt(0)) {
                    MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE -> photos += cursor.getLong(1)
                    MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO -> videos += cursor.getLong(1)
                }
            }
        }
        return mapOf("photos" to photos, "videos" to videos)
    }
}
