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

    // Sauvegarde des données : fichier choisi par l'utilisateur (sélecteur
    // de documents du système), réponse rendue à Flutter au retour.
    private var pendingResult: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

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
                    // Sauvegarde : l'utilisateur choisit où enregistrer le fichier.
                    "saveDocument" -> {
                        if (pendingResult != null) {
                            result.error("busy", "Sélecteur déjà ouvert", null); return@setMethodCallHandler
                        }
                        pendingResult = result
                        pendingBytes = call.argument<ByteArray>("bytes")
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "ekitabay-sauvegarde.json")
                        startPicker(intent, REQUEST_SAVE)
                    }
                    // Restauration : l'utilisateur choisit le fichier de sauvegarde.
                    "openDocument" -> {
                        if (pendingResult != null) {
                            result.error("busy", "Sélecteur déjà ouvert", null); return@setMethodCallHandler
                        }
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        startPicker(intent, REQUEST_OPEN)
                    }
                    // Après une restauration : relance complète (le moteur Flutter
                    // est gardé par le service audio, il faut redémarrer le processus).
                    "restartApp" -> {
                        result.success(true)
                        val launch = packageManager.getLaunchIntentForPackage(packageName)
                        if (launch != null) {
                            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                            startActivity(launch)
                        }
                        Runtime.getRuntime().exit(0)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startPicker(intent: Intent, code: Int) {
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, code)
        } catch (e: ActivityNotFoundException) {
            pendingResult?.error("picker", "Aucun gestionnaire de fichiers", null)
            pendingResult = null
            pendingBytes = null
        }
    }

    @Deprecated("Deprecated in Java")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_SAVE && requestCode != REQUEST_OPEN) return
        val result = pendingResult ?: return
        val bytes = pendingBytes
        pendingResult = null
        pendingBytes = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            // annulé
            result.success(if (requestCode == REQUEST_SAVE) false else null)
            return
        }
        Thread {
            try {
                if (requestCode == REQUEST_SAVE) {
                    // « wt » vide le fichier s'il existait ; certains stockages
                    // (Drive…) ne le connaissent pas : écriture simple.
                    val out = (try { contentResolver.openOutputStream(uri, "wt") } catch (e: Exception) { null })
                        ?: contentResolver.openOutputStream(uri)!!
                    out.use { it.write(bytes ?: ByteArray(0)) }
                    runOnUiThread { result.success(true) }
                } else {
                    val read = contentResolver.openInputStream(uri)!!.use { it.readBytes() }
                    runOnUiThread { result.success(read) }
                }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message ?: e.toString(), null) }
            }
        }.start()
    }

    companion object {
        private const val REQUEST_SAVE = 7101
        private const val REQUEST_OPEN = 7102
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
