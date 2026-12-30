package com.rb.pickfew

import android.content.Context
import android.os.Build
import android.os.CancellationSignal
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.StatFs
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class DeviceChannel(private val context: Context) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val library = MediaLibrary(context)
    private val libraryChanges = LibraryChanges(context)
    private val galleryExecutor = Executors.newSingleThreadExecutor()
    private val changesExecutor = Executors.newSingleThreadExecutor()
    private val sizesExecutor = Executors.newSingleThreadExecutor()
    private val thumbnailExecutor = Executors.newFixedThreadPool(4)
    private val sharpExecutor = Executors.newFixedThreadPool(2)
    private val imageJobs = ConcurrentHashMap<String, CancellationSignal>()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
    private var thermalListener: PowerManager.OnThermalStatusChangedListener? = null

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var libraryChannel: EventChannel? = null

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, "pickfew/device").also { it.setMethodCallHandler(this) }
        eventChannel = EventChannel(messenger, "pickfew/device/thermal").also { it.setStreamHandler(this) }
        libraryChannel = EventChannel(messenger, "pickfew/device/library").also { it.setStreamHandler(libraryChanges) }
    }

    fun dispose() {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        libraryChannel?.setStreamHandler(null)
        methodChannel = null
        eventChannel = null
        libraryChannel = null
        onCancel(null)
        libraryChanges.onCancel(null)
        imageJobs.values.forEach { it.cancel() }
        listOf(galleryExecutor, changesExecutor, sizesExecutor, thumbnailExecutor, sharpExecutor)
            .forEach { it.shutdownNow() }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "storage" -> result.success(storage())
            "thermalLevel" -> result.success(thermalLevel())
            "localFileSizes" -> {
                val ids = call.arguments<List<String>>() ?: emptyList()
                replyOffMain(result, sizesExecutor) { library.fileSizes(ids)["local"] ?: emptyMap<String, Long>() }
            }
            "fileSizes" -> {
                val ids = call.arguments<List<String>>() ?: emptyList()
                replyOffMain(result, sizesExecutor) { library.fileSizes(ids) }
            }
            "assetStamps" -> {
                val ids = call.arguments<List<String>>()
                replyOffMain(result, changesExecutor) { library.assetStamps(ids) }
            }
            "changesSince" -> {
                val token = call.arguments<ByteArray>()
                replyOffMain(result, changesExecutor) { library.changesSince(token) }
            }
            "galleryBytes" -> replyOffMain(result, galleryExecutor) { library.galleryBytes() }
            "thumbnail" -> thumbnail(call, result)
            "cancelThumbnail" -> {
                call.arguments<String>()?.let { imageJobs.remove(it)?.cancel() }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun thumbnail(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        val width = call.argument<Int>("width")
        val height = call.argument<Int>("height")
        if (id == null || width == null || height == null) {
            result.success(null)
            return
        }
        val token = call.argument<String>("token") ?: UUID.randomUUID().toString()
        val sharp = call.argument<Boolean>("allowNetwork") == true
        val signal = CancellationSignal()
        imageJobs[token] = signal
        replyOffMain(result, if (sharp) sharpExecutor else thumbnailExecutor) {
            val data = if (signal.isCanceled) null else library.thumbnail(id, width, height, sharp, signal)
            imageJobs.remove(token, signal)
            mapOf("data" to data, "degraded" to (data == null))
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

    private fun replyOffMain(result: MethodChannel.Result, executor: ExecutorService, work: () -> Any?) {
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
}
