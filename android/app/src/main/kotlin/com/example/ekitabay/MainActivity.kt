package com.example.ekitabay

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity : nécessaire à la lecture en arrière-plan (just_audio_background).
class MainActivity : AudioServiceActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Ouvre les réglages du téléphone depuis l'application (module Arabe :
        // installer une voix arabe pour la synthèse vocale).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ekitabay/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Écran d'installation des voix du moteur de synthèse vocale,
                    // sinon les réglages de synthèse vocale, sinon les paramètres.
                    "installTtsVoice" -> result.success(
                        openFirst(
                            Intent("android.speech.tts.engine.INSTALL_TTS_DATA"),
                            Intent("com.android.settings.TTS_SETTINGS"),
                            Intent(Settings.ACTION_SETTINGS),
                        )
                    )
                    "openTtsSettings" -> result.success(
                        openFirst(
                            Intent("com.android.settings.TTS_SETTINGS"),
                            Intent(Settings.ACTION_SETTINGS),
                        )
                    )
                    // Vidéo de partage : image + son (récitation ou voix de l'utilisateur).
                    "makeVideo" -> {
                        val image = call.argument<String>("image")!!
                        val audio = call.argument<String>("audio")!!
                        val start = (call.argument<Number>("startMs") ?: 0).toLong()
                        val end = (call.argument<Number>("endMs") ?: 0).toLong()
                        val out = call.argument<String>("out")!!
                        Thread {
                            try {
                                val ms = VideoMaker.make(image, audio, start, end, out)
                                runOnUiThread { result.success(ms) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("video", e.message ?: e.toString(), null) }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openFirst(vararg intents: Intent): Boolean {
        for (intent in intents) {
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                // écran absent sur ce téléphone : on essaie le suivant
            } catch (e: SecurityException) {
            }
        }
        return false
    }
}
