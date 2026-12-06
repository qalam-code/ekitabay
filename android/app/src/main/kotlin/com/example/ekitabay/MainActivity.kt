package com.example.ekitabay

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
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
                    // Image de partage en JPEG de haute qualité : le format que le
                    // statut WhatsApp recompresse le moins (testé : texte plus net).
                    "toJpeg" -> {
                        val src = call.argument<String>("src")!!
                        val out = call.argument<String>("out")!!
                        val quality = (call.argument<Number>("quality") ?: 92).toInt()
                        Thread {
                            try {
                                val bmp = android.graphics.BitmapFactory.decodeFile(src)
                                    ?: throw IllegalStateException("Image illisible")
                                java.io.FileOutputStream(out).use {
                                    bmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, quality, it)
                                }
                                bmp.recycle()
                                runOnUiThread { result.success(out) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("jpeg", e.message ?: e.toString(), null) }
                            }
                        }.start()
                    }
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
                    // Rappels appli fermée : l'économie de batterie limite-t-elle l'appli ?
                    // Le rappel n° id est-il encore confié au système ? Un « arrêt forcé »
                    // (balayage dans les applis récentes sur certains téléphones) les efface tous.
                    "alarmAlive" -> {
                        val id = call.argument<Int>("id") ?: 0
                        val intent = Intent(this, com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver::class.java)
                        // Avec ou sans FLAG_IMMUTABLE : la recherche doit reprendre les drapeaux du plugin.
                        // Simple recherche (FLAG_NO_CREATE) : rien n'est créé.
                        @SuppressLint("UnspecifiedImmutableFlag")
                        val plain = PendingIntent.getBroadcast(this, id, intent, PendingIntent.FLAG_NO_CREATE)
                        val immutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
                            PendingIntent.getBroadcast(this, id, intent, PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
                        else null
                        result.success(plain != null || immutable != null)
                    }
                    "batteryRestricted" -> {
                        var restricted = false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val pm: PowerManager = getSystemService(PowerManager::class.java)
                            restricted = pm.isIgnoringBatteryOptimizations(packageName).not()
                        }
                        result.success(restricted)
                    }
                    // Demande de ne plus limiter l'appli, sinon la liste des applis, sinon sa fiche.
                    "allowBackground" -> result.success(
                        openFirst(
                            Intent(
                                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName"),
                            ),
                            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
                            appDetails(),
                        )
                    )
                    // « Démarrage automatique » des marques qui coupent les applis fermées
                    // (Tecno, Infinix, itel, Xiaomi, Oppo, Vivo, Huawei…), sinon la fiche de l'appli.
                    "openAutostart" -> result.success(
                        openFirst(
                            component("com.transsion.phonemaster", "com.cyin.himgr.autostart.AutoStartActivity"),
                            component("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
                            component("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
                            component("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
                            component("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
                            component("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                            component("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
                            appDetails(),
                        )
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun component(pkg: String, cls: String) =
        Intent().setComponent(ComponentName(pkg, cls))

    private fun appDetails() =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))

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
