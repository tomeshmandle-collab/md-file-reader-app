package com.tomeshmandle.md_editor

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.tomeshmandle.md_editor/incoming_intent"
        private const val INLINE_BYTE_LIMIT = 512 * 1024 // 512 KB inline over MethodChannel
        private const val MAX_FILE_BYTES = 20 * 1024 * 1024 // 20 MB hard cap
    }

    private var incomingChannel: MethodChannel? = null
    private var pendingIntentPayload: Map<String, Any?>? = null
    private var isDartListening = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingIntentPayload = extractIntentPayload(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        incomingChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialIntent" -> {
                    isDartListening = true
                    val payload = pendingIntentPayload
                    pendingIntentPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractIntentPayload(intent) ?: return
        if (isDartListening && incomingChannel != null) {
            incomingChannel?.invokeMethod("onNewIntent", payload)
        } else {
            pendingIntentPayload = payload
        }
    }

    override fun onDestroy() {
        incomingChannel?.setMethodCallHandler(null)
        incomingChannel = null
        isDartListening = false
        super.onDestroy()
    }

    private fun extractIntentPayload(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            return null
        }

        return when (intent.action) {
            Intent.ACTION_VIEW -> {
                val uri = intent.data ?: return null
                readUriPayload(uri)
            }
            Intent.ACTION_SEND -> {
                val streamUri = getStreamUri(intent)
                if (streamUri != null) {
                    return readUriPayload(streamUri)
                }
                val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)
                if (!sharedText.isNullOrEmpty()) {
                    val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim()
                    val fileName = if (!subject.isNullOrEmpty()) {
                        if (subject.contains('.')) subject else "$subject.md"
                    } else {
                        "shared_note.md"
                    }
                    return mapOf(
                        "fileName" to fileName,
                        "bytes" to sharedText.toByteArray(Charsets.UTF_8),
                        "tempFilePath" to null,
                        "uriString" to null,
                        "isReadOnly" to true,
                        "error" to null,
                    )
                }
                null
            }
            else -> null
        }
    }

    private fun getStreamUri(intent: Intent): Uri? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
    }

    private fun readUriPayload(uri: Uri): Map<String, Any?> {
        val fileName = resolveDisplayName(uri)
        return try {
            val stream = contentResolver.openInputStream(uri)
                ?: return mapOf(
                    "fileName" to fileName,
                    "bytes" to null,
                    "tempFilePath" to null,
                    "uriString" to uri.toString(),
                    "isReadOnly" to true,
                    "error" to "Could not open file stream.",
                )

            stream.use { input ->
                val buffer = ByteArray(8192)
                var totalRead = 0
                val memoryBuffer = ByteArrayOutputStream()
                var overflowFile: File? = null
                var overflowOut: FileOutputStream? = null

                try {
                    while (true) {
                        val read = input.read(buffer)
                        if (read == -1) break
                        totalRead += read
                        if (totalRead > MAX_FILE_BYTES) {
                            overflowOut?.close()
                            overflowFile?.delete()
                            return mapOf(
                                "fileName" to fileName,
                                "bytes" to null,
                                "tempFilePath" to null,
                                "uriString" to uri.toString(),
                                "isReadOnly" to true,
                                "error" to "File is too large to open (limit: 20 MB).",
                            )
                        }

                        if (overflowOut == null && totalRead <= INLINE_BYTE_LIMIT) {
                            memoryBuffer.write(buffer, 0, read)
                        } else {
                            if (overflowOut == null) {
                                val dir = File(cacheDir, "incoming_intents").apply { mkdirs() }
                                val target = File(dir, "incoming_${System.currentTimeMillis()}.md")
                                overflowFile = target
                                overflowOut = FileOutputStream(target)
                                val existing = memoryBuffer.toByteArray()
                                if (existing.isNotEmpty()) {
                                    overflowOut.write(existing)
                                }
                                memoryBuffer.reset()
                            }
                            overflowOut.write(buffer, 0, read)
                        }
                    }

                    overflowOut?.flush()
                } finally {
                    overflowOut?.close()
                }

                if (overflowFile != null) {
                    mapOf(
                        "fileName" to fileName,
                        "bytes" to null,
                        "tempFilePath" to overflowFile.absolutePath,
                        "uriString" to uri.toString(),
                        "isReadOnly" to true,
                        "error" to null,
                    )
                } else {
                    mapOf(
                        "fileName" to fileName,
                        "bytes" to memoryBuffer.toByteArray(),
                        "tempFilePath" to null,
                        "uriString" to uri.toString(),
                        "isReadOnly" to true,
                        "error" to null,
                    )
                }
            }
        } catch (se: SecurityException) {
            mapOf(
                "fileName" to fileName,
                "bytes" to null,
                "tempFilePath" to null,
                "uriString" to uri.toString(),
                "isReadOnly" to true,
                "error" to "Permission denied while reading shared file.",
            )
        } catch (e: Exception) {
            mapOf(
                "fileName" to fileName,
                "bytes" to null,
                "tempFilePath" to null,
                "uriString" to uri.toString(),
                "isReadOnly" to true,
                "error" to "Could not open file: ${e.localizedMessage ?: e.javaClass.simpleName}",
            )
        }
    }

    private fun resolveDisplayName(uri: Uri): String {
        if ("content".equals(uri.scheme, ignoreCase = true)) {
            try {
                contentResolver.query(
                    uri,
                    arrayOf(OpenableColumns.DISPLAY_NAME),
                    null,
                    null,
                    null,
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) {
                            val name = cursor.getString(idx)?.trim()
                            if (!name.isNullOrEmpty()) {
                                return name
                            }
                        }
                    }
                }
            } catch (_: Exception) {
                // Fall back to URI path segment below.
            }
        }

        val segment = uri.lastPathSegment?.trim().orEmpty()
        if (segment.isNotEmpty()) {
            val afterSlash = segment.substringAfterLast('/')
            val afterColon = afterSlash.substringAfterLast(':')
            if (afterColon.isNotEmpty()) {
                return afterColon
            }
        }
        return "shared.md"
    }
}
