import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Clave de subida a Play Store. Vive en android/key.properties, que git ignora
// (docs/PLAY_STORE.md explica cómo crearla).
val keyProperties =
    Properties().apply {
        val file = rootProject.file("key.properties")
        if (file.exists()) file.reader(Charsets.UTF_8).use { load(it) }
    }
val hasUploadKey = keyProperties.getProperty("storeFile") != null

android {
    namespace = "com.themis.argos.argos_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // Identidad de la app en Play Store: no se puede cambiar después de la primera subida.
        applicationId = "com.themis.argos.argos_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Firebase Messaging pide Android 7 (API 24) o más nuevo.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Sin la clave de subida se firma con la de debug, para que
            // `flutter run --release` funcione en cualquier computadora.
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "release" else "debug")
        }
    }
}

// Play Store rechaza un .aab firmado con la clave de debug: mejor avisar aquí.
if (!hasUploadKey) {
    tasks.matching { it.name == "bundleRelease" }.configureEach {
        doFirst {
            throw GradleException(
                "Falta android/key.properties con la clave de subida. " +
                    "Sigue el paso 2 de docs/PLAY_STORE.md.",
            )
        }
    }
}

flutter {
    source = "../.."
}
