package com.rb.pickfew

import android.content.ContentUris
import android.content.Context
import android.database.ContentObserver
import android.database.Cursor
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import io.flutter.plugin.common.EventChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class MediaLibrary(private val context: Context) {
    private val resolver = context.contentResolver
    private val filesUri: Uri = MediaStore.Files.getContentUri("external")
    private val mediaTypes = ConcurrentHashMap<String, Int>()

    fun fileSizes(ids: List<String>): Map<String, Map<String, Long>> {
        val local = mutableMapOf<String, Long>()
        queryIds(ids, arrayOf(ID, SIZE)) { cursor ->
            val size = cursor.getLong(1)
            if (size > 0) local[cursor.getLong(0).toString()] = size
        }
        return mapOf("local" to local, "cloud" to emptyMap())
    }

    fun assetStamps(ids: List<String>?): Map<String, Any> {
        val identifiers = ArrayList<String>()
        val modified = ArrayList<Long>()
        val created = ArrayList<Long>()
        val width = ArrayList<Long>()
        val height = ArrayList<Long>()
        val duration = ArrayList<Long>()
        val kinds = ArrayList<Byte>()
        val flags = ArrayList<Byte>()
        val favorites = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        val projection = arrayOf(
            ID, MEDIA_TYPE, "date_modified", "datetaken", "date_added", "width", "height",
            "duration", "orientation", "_display_name", if (favorites) "is_favorite" else ID,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) "relative_path" else "_data",
        )
        val read: (Cursor) -> Unit = { cursor ->
            val id = cursor.getLong(0).toString()
            val type = cursor.getInt(1)
            mediaTypes[id] = type
            val taken = cursor.getLong(3)
            val rotated = cursor.getInt(8) % 180 != 0
            val path = "${cursor.getString(9).orEmpty()} ${cursor.getString(11).orEmpty()}"
            var flag = 0
            if (isScreenshot(path)) flag = flag or 1
            if (favorites && cursor.getInt(10) == 1) flag = flag or 2
            identifiers.add(id)
            modified.add(cursor.getLong(2) * 1000)
            created.add(if (taken > 0) taken else cursor.getLong(4) * 1000)
            width.add(cursor.getLong(if (rotated) 6 else 5))
            height.add(cursor.getLong(if (rotated) 5 else 6))
            duration.add(cursor.getLong(7))
            kinds.add(if (type == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO) 2 else 1)
            flags.add(flag.toByte())
        }
        if (ids == null) queryAll(projection, "datetaken DESC", read = read) else queryIds(ids, projection, read)
        return mapOf(
            "ids" to identifiers,
            "modified" to modified.toLongArray(),
            "created" to created.toLongArray(),
            "width" to width.toLongArray(),
            "height" to height.toLongArray(),
            "duration" to duration.toLongArray(),
            "kinds" to kinds.toByteArray(),
            "flags" to flags.toByteArray(),
        )
    }

    fun changesSince(token: ByteArray?): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return mapOf("full" to true)
        val version = MediaStore.getVersion(context)
        val generation = MediaStore.getGeneration(context, MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val count = count(null, null)
        val current = encode(version, generation, count)
        val previous = token?.let(::decode)
        if (previous == null || previous.version != version || previous.generation > generation) {
            return mapOf("full" to true, "token" to current)
        }
        val since = arrayOf(previous.generation.toString())
        val added = count("generation_added > ?", since)
        if (previous.count + added != count) return mapOf("full" to true, "token" to current)
        val changed = ArrayList<String>()
        queryAll(arrayOf(ID), null, "generation_modified > ?", since) { changed.add(it.getLong(0).toString()) }
        return mapOf(
            "inserted" to emptyList<String>(),
            "updated" to changed,
            "deleted" to emptyList<String>(),
            "token" to current,
        )
    }

    fun galleryBytes(): Map<String, Long> {
        var photos = 0L
        var videos = 0L
        queryAll(arrayOf(MEDIA_TYPE, SIZE), null) { cursor ->
            when (cursor.getInt(0)) {
                MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE -> photos += cursor.getLong(1)
                MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO -> videos += cursor.getLong(1)
            }
        }
        return mapOf("photos" to photos, "videos" to videos)
    }

    fun thumbnail(id: String, width: Int, height: Int, sharp: Boolean, signal: CancellationSignal): ByteArray? {
        if (width <= 0 || height <= 0) return null
        val numeric = id.toLongOrNull() ?: return null
        val type = mediaType(id) ?: return null
        val video = type == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
        val bitmap = try {
            when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && sharp && !video ->
                    decodeSharp(contentUri(numeric, false), width, height)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ->
                    resolver.loadThumbnail(contentUri(numeric, video), Size(width, height), signal)
                video -> @Suppress("DEPRECATION") MediaStore.Video.Thumbnails.getThumbnail(
                    resolver, numeric, MediaStore.Video.Thumbnails.MINI_KIND, null,
                )
                else -> @Suppress("DEPRECATION") MediaStore.Images.Thumbnails.getThumbnail(
                    resolver, numeric, MediaStore.Images.Thumbnails.MINI_KIND, null,
                )
            }
        } catch (e: Exception) {
            null
        } ?: return null
        if (signal.isCanceled) return null
        return ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, if (sharp) 85 else 80, out)
            bitmap.recycle()
            out.toByteArray()
        }
    }

    private fun decodeSharp(uri: Uri, width: Int, height: Int): Bitmap {
        val source = ImageDecoder.createSource(resolver, uri)
        return ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            val full = info.size
            val scale = min(1.0, max(width.toDouble() / full.width, height.toDouble() / full.height))
            decoder.setTargetSize(
                max(1, (full.width * scale).roundToInt()),
                max(1, (full.height * scale).roundToInt()),
            )
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
    }

    private fun contentUri(id: Long, video: Boolean): Uri = ContentUris.withAppendedId(
        if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
        id,
    )

    private fun mediaType(id: String): Int? {
        mediaTypes[id]?.let { return it }
        var type: Int? = null
        queryIds(listOf(id), arrayOf(ID, MEDIA_TYPE)) { type = it.getInt(1) }
        type?.let { mediaTypes[id] = it }
        return type
    }

    private fun isScreenshot(path: String): Boolean {
        val lower = path.lowercase()
        return screenshotPatterns.any { lower.contains(it) }
    }

    private fun count(extra: String?, args: Array<String>?): Int {
        val (selection, selectionArgs) = mediaSelection(extra, args)
        return resolver.query(filesUri, arrayOf(ID), selection, selectionArgs, null)?.use { it.count } ?: 0
    }

    private fun queryAll(
        projection: Array<String>,
        order: String?,
        extra: String? = null,
        args: Array<String>? = null,
        read: (Cursor) -> Unit,
    ) {
        val (selection, selectionArgs) = mediaSelection(extra, args)
        resolver.query(filesUri, projection, selection, selectionArgs, order)?.use { cursor ->
            while (cursor.moveToNext()) read(cursor)
        }
    }

    private fun queryIds(ids: List<String>, projection: Array<String>, read: (Cursor) -> Unit) {
        ids.mapNotNull { it.toLongOrNull()?.toString() }.chunked(500).forEach { chunk ->
            queryAll(projection, null, "$ID IN (${chunk.joinToString(",") { "?" }})", chunk.toTypedArray(), read)
        }
    }

    private fun mediaSelection(extra: String?, args: Array<String>?): Pair<String, Array<String>> {
        val base = "$MEDIA_TYPE IN (?, ?)"
        val baseArgs = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(),
            MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString(),
        )
        if (extra == null) return base to baseArgs
        return "$base AND $extra" to baseArgs + (args ?: emptyArray())
    }

    private data class Token(val version: String, val generation: Long, val count: Int)

    private fun encode(version: String, generation: Long, count: Int): ByteArray =
        "$version|$generation|$count".toByteArray()

    private fun decode(bytes: ByteArray): Token? {
        val parts = String(bytes).split("|")
        if (parts.size != 3) return null
        val generation = parts[1].toLongOrNull() ?: return null
        val count = parts[2].toIntOrNull() ?: return null
        return Token(parts[0], generation, count)
    }

    companion object {
        private const val ID = MediaStore.Files.FileColumns._ID
        private const val SIZE = MediaStore.Files.FileColumns.SIZE
        private const val MEDIA_TYPE = MediaStore.Files.FileColumns.MEDIA_TYPE
        private val screenshotPatterns = listOf("screenshot", "captura", "screen_", "screen-")
    }
}

class LibraryChanges(private val context: Context) : EventChannel.StreamHandler {
    private var observer: ContentObserver? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val handler = Handler(Looper.getMainLooper())
        val created = object : ContentObserver(handler) {
            override fun onChange(selfChange: Boolean) {
                events.success("changed")
            }
        }
        context.contentResolver.registerContentObserver(MediaStore.Files.getContentUri("external"), true, created)
        observer = created
    }

    override fun onCancel(arguments: Any?) {
        observer?.let { context.contentResolver.unregisterContentObserver(it) }
        observer = null
    }
}
