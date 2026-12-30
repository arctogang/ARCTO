package com.example.arcto_reader

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.PlaybackParams
import java.io.File
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log

internal data class SpeechRequest(val id: Int, val title: String, val chunks: List<String>, val engine: String, val save: Boolean = false, val file: File? = null)

internal object SpeechPlayer {
    var request: SpeechRequest? = null
    var service: SpeechService? = null
    var status: Map<String, Any?> = mapOf("state" to "idle")
        private set
    var listener: ((Map<String, Any?>) -> Unit)? = null

    fun publish(id: Int?, state: String, error: String? = null, details: Map<String, Any?> = emptyMap()) {
        status = mapOf("id" to id, "state" to state, "error" to error) + details
        listener?.invoke(status)
    }
}

class SpeechService : Service() {
    companion object {
        internal const val START = "arcto.speech.START"
        private const val CHANNEL = "article_playback"
        private const val NOTIFICATION_ID = 320
        internal const val DMITRI = "com.k2fsa.sherpa.onnx.tts.engine"
        internal const val G_VOICE = "com.example.arcto.voice.g"
        internal val voiceEngines = listOf(G_VOICE, DMITRI)

        internal fun savedFile(context: Context, id: Int, engine: String): File {
            val dir = File(context.filesDir, "speech")
            dir.mkdirs()
            return File(dir, "${id}_${if (engine == G_VOICE) "g" else "dmitri"}.wav")
        }

        internal fun hasVoice(context: Context, engine: String): Boolean =
            context.packageManager.queryIntentServices(
                Intent(TextToSpeech.Engine.INTENT_ACTION_TTS_SERVICE).setPackage(engine), 0
            ).isNotEmpty()
    }

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var session: MediaSession
    private lateinit var audio: AudioManager
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) handler.post { pause() }
    }
    private val focusRequest by lazy {
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(attributes)
            .setWillPauseWhenDucked(true)
            .setOnAudioFocusChangeListener(focusListener, handler)
            .build()
    }

    private var current: SpeechRequest? = null
    private var position = 0
    private var generation = 0L
    private var paused = false
    private var engine: TextToSpeech? = null
    private var ready = false
    private var boundEngine: String? = null
    private var timeout: Runnable? = null
    private var player: MediaPlayer? = null
    private var duration = 0
    private var recordingSpeed = 1f
    private var wav: SpeechWav? = null
    private var segment: File? = null
    private var draft: File? = null

    private val progressTick = object : Runnable {
        override fun run() {
            val media = player ?: return
            if (duration > 0) publish(if (paused) "paused" else "playing")
            if (media.isPlaying) handler.postDelayed(this, 500)
        }
    }

    override fun onCreate() {
        super.onCreate()
        SpeechPlayer.service = this
        recordingSpeed = getSharedPreferences("arcto_speech", MODE_PRIVATE)
            .getFloat("recording_speed", 1f).takeIf { it.isFinite() && it in 0.5f..2f } ?: 1f
        audio = getSystemService(AudioManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, "Озвучка статей", NotificationManager.IMPORTANCE_LOW)
            )
        }
        session = MediaSession(this, "Arcto").apply {
            setSessionActivity(openApp())
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() = control("resume")
                override fun onPause() = control("pause")
                override fun onStop() = control("stop")
                override fun onSeekTo(pos: Long) = seek(pos.toInt())
                override fun onFastForward() = skip(1)
                override fun onRewind() = skip(-1)
            }, handler)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == START) {
            val request = SpeechPlayer.request.also { SpeechPlayer.request = null }
            if (request != null) {
                cancelUtterance()
                clearFilesAndPlayer()
                if (request.engine != boundEngine) {
                    engine?.shutdown()
                    engine = null
                    ready = false
                }
                current = request
                position = 0
                paused = false
                session.setMetadata(MediaMetadata.Builder()
                    .putString(MediaMetadata.METADATA_KEY_TITLE, request.title)
                    .putString(MediaMetadata.METADATA_KEY_ARTIST,
                        if (request.engine == G_VOICE) "Дугин · Синтезированный голос" else "Дмитрий · Офлайн-озвучка")
                    .build())
                session.isActive = true
                update(PlaybackState.STATE_BUFFERING)
                startForeground(NOTIFICATION_ID, notification())
                when {
                    request.save -> beginSave()
                    !requestFocus() -> finish("audio_focus")
                    request.file != null -> openRecording(request.file)
                    else -> playNext()
                }
            } else if (current == null) {
                stopSelf()
            }
        } else {
            intent?.action?.let(::control)
        }
        return START_NOT_STICKY
    }

    internal fun control(action: String) {
        when (action) {
            "pause" -> pause()
            "resume" -> resume()
            "stop" -> finish()
            "back" -> skip(-1)
            "forward" -> skip(1)
        }
    }

    private fun requestFocus(): Boolean {
        val result = if (Build.VERSION.SDK_INT >= 26) audio.requestAudioFocus(focusRequest) else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(focusListener, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
        return result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= 26) audio.abandonAudioFocusRequest(focusRequest) else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(focusListener)
        }
    }

    private fun pause() {
        if (current == null || paused || current?.save == true) return
        paused = true
        player?.let { if (it.isPlaying) it.pause() } ?: cancelUtterance()
        handler.removeCallbacks(progressTick)
        abandonFocus()
        update(PlaybackState.STATE_PAUSED)
    }

    private fun resume() {
        if (current == null || !paused || !requestFocus()) return
        paused = false
        if (player != null) {
            if (duration > 0) startRecording()
        } else {
            update(PlaybackState.STATE_BUFFERING)
            playNext()
        }
    }

    internal fun skip(direction: Int) {
        val request = current ?: return
        if (request.save) return
        val media = player
        if (media != null) {
            if (duration > 0) seek(media.currentPosition + direction * 10_000)
        } else if (request.chunks.isNotEmpty()) {
            val next = (position + direction).coerceIn(0, request.chunks.lastIndex)
            if (next == position) return
            cancelUtterance()
            position = next
            update(if (paused) PlaybackState.STATE_PAUSED else PlaybackState.STATE_BUFFERING)
            if (!paused) playNext()
        }
    }

    internal fun seek(milliseconds: Int) {
        if (duration <= 0) return
        val target = milliseconds.coerceIn(0, duration - 1)
        player?.let {
            if (Build.VERSION.SDK_INT >= 26) it.seekTo(target.toLong(), MediaPlayer.SEEK_CLOSEST)
            else {
                @Suppress("DEPRECATION")
                it.seekTo(target)
            }
            publish(if (paused) "paused" else "playing", target)
        }
    }

    internal fun setPlaybackSpeed(speed: Float): Boolean {
        val media = player ?: return false
        if (Build.VERSION.SDK_INT < 23 || duration <= 0 || current?.save == true ||
            !speed.isFinite() || speed !in 0.5f..2f) return false
        // setPlaybackParams starts a prepared player. Mute while applying on
        // pause, then explicitly restore pause so opening the picker cannot play.
        val wasPaused = paused
        try {
            if (wasPaused) media.setVolume(0f, 0f)
            media.playbackParams = PlaybackParams().allowDefaults().setPitch(1f).setSpeed(speed)
            recordingSpeed = speed
        } catch (_: Exception) {
            return false
        } finally {
            if (wasPaused) {
                runCatching { media.pause() }
                runCatching { media.setVolume(1f, 1f) }
            }
        }
        update(if (paused) PlaybackState.STATE_PAUSED else PlaybackState.STATE_PLAYING)
        return true
    }

    private fun openRecording(file: File) {
        val media = MediaPlayer()
        player = media
        try {
            media.setAudioAttributes(attributes)
            media.setDataSource(file.absolutePath)
            // In Initialized state setting speed does not auto-start playback.
            // Saving/exporting WAV and streaming TTS continue at their own rate.
            if (Build.VERSION.SDK_INT >= 23 && recordingSpeed != 1f) {
                try {
                    media.playbackParams = PlaybackParams().allowDefaults()
                        .setPitch(1f).setSpeed(recordingSpeed)
                } catch (_: Exception) {
                    recordingSpeed = 1f
                }
            }
            media.setOnPreparedListener {
                if (player !== media) return@setOnPreparedListener
                duration = it.duration
                session.controller.metadata?.let { metadata ->
                    session.setMetadata(MediaMetadata.Builder(metadata)
                        .putLong(MediaMetadata.METADATA_KEY_DURATION, duration.toLong()).build())
                }
                if (duration <= 0) finish("audio_file")
                else if (paused) update(PlaybackState.STATE_PAUSED)
                else startRecording()
            }
            media.setOnSeekCompleteListener {
                if (player === media && duration > 0) {
                    update(if (paused) PlaybackState.STATE_PAUSED else PlaybackState.STATE_PLAYING)
                }
            }
            media.setOnCompletionListener { if (player === media) finish() }
            media.setOnErrorListener { _, _, _ ->
                if (player === media) finish("audio_file")
                true
            }
            media.prepareAsync()
        } catch (_: Exception) {
            finish("audio_file")
        }
    }

    private fun startRecording() {
        player?.start()
        update(PlaybackState.STATE_PLAYING)
        handler.removeCallbacks(progressTick)
        handler.post(progressTick)
    }

    private fun beginSave() {
        try {
            segment = File.createTempFile("utterance-", ".wav", cacheDir)
            draft = File.createTempFile("article-", ".part", current?.file?.parentFile)
            wav = SpeechWav(requireNotNull(draft))
            playNext()
        } catch (_: Exception) {
            finish("save_failed")
        }
    }

    private fun clearFilesAndPlayer() {
        handler.removeCallbacks(progressTick)
        player?.release()
        player = null
        duration = 0
        draft?.delete()
        segment?.delete()
        draft = null
        segment = null
        wav = null
    }

    private fun playNext() {
        val request = current ?: return
        if (paused) return
        val text = request.chunks.getOrNull(position)
        if (text == null) {
            if (request.save) {
                try {
                    requireNotNull(wav).commit(requireNotNull(request.file))
                    finish(saved = true)
                } catch (_: Exception) {
                    finish("save_failed")
                }
            } else {
                Log.i("ArctoSpeech", "Article completed: $position fragments")
                finish()
            }
            return
        }
        val token = ++generation
        val watchdog = Runnable { if (token == generation) finish("timeout") }
        timeout = watchdog
        handler.postDelayed(watchdog, 120_000)
        if (ready) {
            speak(text, token)
            return
        }

        engine = TextToSpeech(this, { result ->
            handler.post {
                if (token != generation) return@post
                val tts = engine
                val voice = if (result == TextToSpeech.SUCCESS) tts?.voices?.firstOrNull {
                    it.locale.language == "ru" && !it.isNetworkConnectionRequired &&
                        TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
                } else null
                if (tts == null || voice == null || tts.setVoice(voice) != TextToSpeech.SUCCESS) {
                    finish("voice_unavailable")
                    return@post
                }
                ready = true
                boundEngine = request.engine
                Log.i("ArctoSpeech", "Offline engine: ${request.engine}, fragments: ${request.chunks.size}")
                tts.setAudioAttributes(attributes)
                tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(id: String) = callback(id) {
                        if (current?.save != true) {
                            update(PlaybackState.STATE_PLAYING)
                            Log.i("ArctoSpeech", "Playing fragment ${position + 1}")
                        }
                    }

                    override fun onDone(id: String) = callback(id) {
                        clearTimeout()
                        if (current?.save == true) {
                            try {
                                requireNotNull(wav).append(requireNotNull(segment))
                            } catch (_: Exception) {
                                finish("save_failed")
                                return@callback
                            }
                        }
                        position++
                        if (current?.save == true) publish("saving")
                        playNext()
                    }

                    @Deprecated("Required by Android TTS")
                    override fun onError(id: String) = callback(id) { finish("synthesis_failed") }

                    override fun onError(id: String, errorCode: Int) =
                        callback(id) { finish("synthesis_failed") }
                })
                speak(text, token)
            }
        }, request.engine)
    }

    private fun callback(id: String, block: () -> Unit) {
        handler.post { if (id.toLongOrNull() == generation && current != null) block() }
    }

    private fun speak(text: String, token: Long) {
        val status = if (current?.save == true) {
            val file = segment ?: return finish("save_failed")
            engine?.synthesizeToFile(text, null, file, token.toString())
        } else {
            engine?.speak(text, TextToSpeech.QUEUE_FLUSH, null, token.toString())
        }
        if (status != TextToSpeech.SUCCESS) finish("synthesis_failed")
    }

    private fun clearTimeout() {
        timeout?.let(handler::removeCallbacks)
        timeout = null
    }

    private fun cancelUtterance() {
        generation++
        clearTimeout()
        if (ready) engine?.stop() else {
            engine?.shutdown()
            engine = null
        }
    }

    private fun finish(error: String? = null, saved: Boolean = false) {
        val id = current?.id
        current = null
        cancelUtterance()
        clearFilesAndPlayer()
        abandonFocus()
        session.isActive = false
        SpeechPlayer.publish(id, "idle", error, mapOf("saved" to saved))
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
        Log.i("ArctoSpeech", "Playback stopped")
    }

    private fun update(state: Int) {
        val request = current ?: return
        val actions = if (request.save) PlaybackState.ACTION_STOP else PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP or
            PlaybackState.ACTION_REWIND or PlaybackState.ACTION_FAST_FORWARD or
            if (duration > 0) PlaybackState.ACTION_SEEK_TO else 0L
        session.setPlaybackState(PlaybackState.Builder()
            .setActions(actions)
            .setState(state, player?.takeIf { duration > 0 }?.currentPosition?.toLong()
                ?: PlaybackState.PLAYBACK_POSITION_UNKNOWN,
                if (state == PlaybackState.STATE_PLAYING) {
                    if (player != null) recordingSpeed else 1f
                } else 0f)
            .build())
        val label = when (state) {
            PlaybackState.STATE_PAUSED -> "paused"
            PlaybackState.STATE_PLAYING -> "playing"
            else -> "loading"
        }
        publish(if (request.save) "saving" else label)
        getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification())
    }

    private fun publish(label: String, seekTarget: Int? = null) {
        val request = current ?: return
        SpeechPlayer.publish(request.id, label, details = mapOf(
            "title" to request.title, "duration" to duration,
            "position" to (seekTarget ?: player?.takeIf { duration > 0 }?.currentPosition ?: 0),
            "fragment" to position, "fragments" to request.chunks.size,
            "recording" to (request.file != null && !request.save),
            "speed" to if (player != null) recordingSpeed else 1f,
            "speedAvailable" to (Build.VERSION.SDK_INT >= 23)
        ))
    }

    private fun openApp(): PendingIntent = PendingIntent.getActivity(
        this, 0, Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    )

    private fun button(action: String, icon: Int, title: String): Notification.Action =
        Notification.Action.Builder(android.graphics.drawable.Icon.createWithResource(this, icon),
            title, PendingIntent.getService(this, 0,
                Intent(this, SpeechService::class.java).setAction(action),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)).build()

    private fun notification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder.setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(current?.title.orEmpty())
            .setContentText(if (current?.save == true) "Arcto · Подготовка записи" else "Arcto · Офлайн-озвучка")
            .setContentIntent(openApp())
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
        if (current?.save != true) {
            builder.addAction(if (paused) button("resume", android.R.drawable.ic_media_play, "Продолжить")
                else button("pause", android.R.drawable.ic_media_pause, "Пауза"))
        }
        return builder.addAction(button("stop", android.R.drawable.ic_menu_close_clear_cancel, "Остановить"))
            .setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken)
                .setShowActionsInCompactView(*if (current?.save == true) intArrayOf(0) else intArrayOf(0, 1)))
            .build()
    }

    override fun onDestroy() {
        cancelUtterance()
        engine?.shutdown()
        clearFilesAndPlayer()
        abandonFocus()
        session.release()
        if (current != null) SpeechPlayer.publish(current?.id, "idle")
        SpeechPlayer.service = null
        super.onDestroy()
    }
}
