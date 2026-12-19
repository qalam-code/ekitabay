import java.io.FileInputStream
import java.util.Properties

// Clé de signature de release : android/key.properties (jamais dans Git).
// Sur ton PC, il pointe vers ton fichier .jks ; sur GitHub, le workflow de
// release l'écrit à partir des secrets. Sans ce fichier (workflow d'analyse,
// autre machine), l'APK est signée avec la clé de debug.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) FileInputStream(f).use { load(it) }
}
val hasReleaseKey = !keyProps.getProperty("storeFile").isNullOrBlank()

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.ekitabay"
    compileSdk = flutter.compileSdkVersion
    // La plus haute version exigée par les extensions (jni : 28.2) ; les NDK
    // sont rétrocompatibles, elle convient donc aussi aux autres.
    ndkVersion = "28.2.13676358"

    compileOptions {
        // Requis par flutter_local_notifications (dates java.time sur Android anciens)
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        // Identifiant définitif (Play Store). Le namespace et le paquet Kotlin
        // restent com.example.ekitabay : internes, invisibles pour Android.
        applicationId = "com.qalamcode.ekitabay"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android 7 au minimum : reconnaissance de la récitation (whisper.cpp).
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // APK plus légère à télécharger : bibliothèques natives (moteur Flutter,
    // code de l'application, reconnaissance de la récitation) compressées
    // dans l'APK ; Android les décompresse une fois à l'installation.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    signingConfigs {
        create("release") {
            if (hasReleaseKey) {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
