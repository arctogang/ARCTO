package com.example.arcto_reader

import android.app.Activity
import android.content.Intent
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var export: Pair<File, MethodChannel.Result>? = null
    private val exportRequest = 6104

    private fun availableVoices(id: Int?): List<String> = SpeechService.voiceEngines.filter {
        SpeechService.hasVoice(this, it) ||
            (id != null && SpeechService.savedFile(this, id, it).isFile)
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "arcto/offline_speech_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    SpeechPlayer.listener = { events.success(it) }
                    events.success(SpeechPlayer.status)
                }

                override fun onCancel(arguments: Any?) {
                    SpeechPlayer.listener = null
                }
            })

        MethodChannel(messenger, "arcto/offline_speech").setMethodCallHandler { call, result ->
            when (call.method) {
                "voices" -> {
                    val installed = availableVoices(call.argument<Int>("id"))
                    result.success(mapOf("installed" to installed, "selected" to selectedVoice(installed)))
                }
                "selectVoice" -> {
                    val voice = call.argument<String>("engine")
                    if (voice == null || voice !in availableVoices(call.argument<Int>("id"))) {
                        result.error("voice_missing", null, null)
                    } else {
                        getSharedPreferences("arcto_speech", MODE_PRIVATE).edit().putString("engine", voice).apply()
                        result.success(null)
                    }
                }
                "status" -> result.success(SpeechPlayer.status)
                "saved" -> {
                    val id = call.argument<Int>("id")
                    val voice = selectedVoice(availableVoices(id))
                    result.success(id != null && voice != null && SpeechService.savedFile(this, id, voice).isFile)
                }
                "export" -> {
                    val id = call.argument<Int>("id")
                    val voice = selectedVoice(availableVoices(id))
                    val file = if (id == null || voice == null) null else SpeechService.savedFile(this, id, voice)
                    if (file?.isFile != true || export != null) {
                        result.error("audio_file", null, null)
                    } else {
                        export = file to result
                        val title = call.argument<String>("title").orEmpty()
                            .filterNot { it in listOf('/', '\\', ':', '*', '?', '"', '<', '>', '|') || it.isISOControl() }
                            .trim().take(100)
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT)
                                .addCategory(Intent.CATEGORY_OPENABLE).setType("audio/wav")
                                .putExtra(Intent.EXTRA_TITLE, "${title.ifEmpty { "Arcto" }}.wav"), exportRequest)
                        } catch (_: Exception) {
                            export = null
                            result.error("export_failed", null, null)
                        }
                    }
                }
                "start", "save" -> {
                    val id = call.argument<Int>("id")
                    val title = call.argument<String>("title").orEmpty()
                    val chunks = call.argument<List<String>>("chunks").orEmpty()
                    val installed = availableVoices(call.argument<Int>("id"))
                    val voice = selectedVoice(installed)
                    val saving = call.method == "save"
                    val file = if (id == null || voice == null) null else SpeechService.savedFile(this, id, voice)
                    if (id == null || (chunks.isEmpty() && file?.isFile != true)) {
                        result.error("invalid_text", null, null)
                    } else if (voice == null || (file?.isFile != true || saving) && !SpeechService.hasVoice(this, voice)) {
                        result.error("voice_missing", null, null)
                    } else {
                        // Keep article text in this process instead of placing it in an Intent.
                        SpeechPlayer.request = SpeechRequest(id, title, chunks, voice, saving, file?.takeIf { saving || it.isFile })
                        try {
                            val intent = Intent(this, SpeechService::class.java)
                                .setAction(SpeechService.START)
                            if (android.os.Build.VERSION.SDK_INT >= 26) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(null)
                        } catch (_: IllegalStateException) {
                            SpeechPlayer.request = null
                            result.error("start_failed", null, null)
                        }
                    }
                }
                "setSpeed" -> {
                    val speed = call.argument<Number>("speed")?.toFloat()
                    val service = SpeechPlayer.service
                    if (speed == null || !speed.isFinite() || speed !in 0.5f..2f) {
                        result.error("invalid_speed", null, null)
                    } else if (call.argument<Int>("id") != SpeechPlayer.status["id"] ||
                        service == null || !service.setPlaybackSpeed(speed)) {
                        result.error("speed_unavailable", null, null)
                    } else {
                        getSharedPreferences("arcto_speech", MODE_PRIVATE).edit()
                            .putFloat("recording_speed", speed).apply()
                        result.success(null)
                    }
                }
                "seek" -> {
                    call.argument<Int>("position")?.let { SpeechPlayer.service?.seek(it) }
                    result.success(null)
                }
                "pause", "resume", "stop", "back", "forward" -> {
                    SpeechPlayer.service?.control(call.method)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Uses the platform document picker for a single WAV export")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != exportRequest) return
        val (source, response) = export ?: return
        export = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            response.success(false)
            return
        }
        Thread {
            try {
                contentResolver.openOutputStream(uri, "w")?.use { output ->
                    source.inputStream().use { it.copyTo(output) }
                } ?: error("Unable to open output")
                runOnUiThread { response.success(true) }
            } catch (_: Exception) {
                runOnUiThread { response.error("export_failed", null, null) }
            }
        }.start()
    }

    private fun selectedVoice(installed: List<String>): String? {
        val preferred = getSharedPreferences("arcto_speech", MODE_PRIVATE).getString("engine", null)
        return installed.firstOrNull { it == preferred } ?: installed.firstOrNull()
    }
}
