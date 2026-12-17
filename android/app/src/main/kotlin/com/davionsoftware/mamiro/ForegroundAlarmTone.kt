package com.davionsoftware.mamiro

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer

/** Flutter controls the two-second cadence. The system's alarm volume applies. */
internal class ForegroundAlarmTone(private val context: Context) {
    private var player: MediaPlayer? = null
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    fun play() {
        val chime = player ?: checkNotNull(
            MediaPlayer.create(
                context, R.raw.mamiro_chime, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE
            )
        ).also { media ->
            player = media
            media.setOnErrorListener { failed, _, _ ->
                if (player === failed) stop()
                true
            }
        }
        chime.start()
    }

    fun stop() {
        player?.release()
        player = null
    }
}
