package com.themis.argos.argos_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val soundAttributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    private var playing: Ringtone? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createChannels()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "argos/sound")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    play(call.arguments as? String ?: "argos")
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /**
     * Un canal por sonido: Android no deja cambiar el sonido de un canal ya
     * creado. El backend elige con channel_id según lo que configuró la empresa
     * (internal/core/sound). "argos_default" es el sonido del teléfono.
     */
    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        fun channel(id: String, name: String, edit: NotificationChannel.() -> Unit = {}) {
            if (manager.getNotificationChannel(id) != null) return
            manager.createNotificationChannel(
                NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Tareas, incidencias y alertas"
                    edit()
                },
            )
        }
        channel("argos_default", "Avisos de ARGOS")
        for ((key, name) in SOUNDS) {
            channel("argos_$key", "Avisos · sonido $name") { setSound(soundUri(key), soundAttributes) }
        }
        channel("argos_silent", "Avisos sin sonido") {
            setSound(null, null)
            enableVibration(false)
        }
    }

    /** Por nombre y no por número: el número puede cambiar en cada versión. */
    private fun soundUri(key: String): Uri = Uri.parse("android.resource://$packageName/raw/$key")

    /** Suena como un aviso: respeta el modo silencio y el volumen de avisos. */
    private fun play(key: String) {
        if (key == "silent") return
        val uri = if (SOUNDS.containsKey(key)) {
            soundUri(key)
        } else {
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        }
        playing?.stop()
        playing = RingtoneManager.getRingtone(applicationContext, uri)?.apply {
            audioAttributes = soundAttributes
            play()
        }
    }

    private companion object {
        /** Archivos de res/raw y cómo se llaman en los ajustes del teléfono. */
        val SOUNDS = linkedMapOf(
            "argos" to "ARGOS",
            "brisa" to "Brisa",
            "campana" to "Campana",
            "gota" to "Gota",
        )
    }
}
