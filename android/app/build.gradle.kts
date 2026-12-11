import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci rilis pribadi dari android/key.properties (di-.gitignore; keystore di luar project).
val keystorePropsFile = rootProject.file("key.properties")
val keystoreProps = Properties().apply {
    if (keystorePropsFile.exists()) keystorePropsFile.inputStream().use { load(it) }
}
// Keystore boleh belum dibuat walau key.properties sudah ada → pakai kunci debug dulu.
val useReleaseKey = keystorePropsFile.exists() &&
    keystoreProps.getProperty("storeFile")?.let { File(it).exists() } == true

android {
    namespace = "com.taufan.dompetku"
    compileSdk = 36 // ML Kit butuh SDK 36 untuk compile (minSdk tetap)
    // NDK 27: diminta plugin (file_picker, flutter_secure_storage, local_auth_android,
    // path_provider_android, share_plus, sqlite3_flutter_libs, dll); default Flutter masih 26.
    ndkVersion = "27.0.12077973"

    compileOptions {
        // flutter_local_notifications v10+ butuh core library desugaring (java.time di API < 26).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.taufan.dompetku"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // API 23: minimum PRD §3 & local_auth (isDeviceSupported false di bawah 23).
        minSdk = 23
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (useReleaseKey) {
            create("release") {
                fun prop(name: String): String = keystoreProps.getProperty(name)?.takeIf { it.isNotBlank() }
                    ?: throw GradleException("android/key.properties: '$name' belum diisi.")
                storeFile = file(prop("storeFile"))
                storePassword = prop("storePassword")
                keyAlias = prop("keyAlias")
                keyPassword = prop("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Pakai kunci rilis kalau key.properties DAN file keystore-nya ada; selain
            // itu jatuh ke kunci debug supaya `flutter run --release` tetap jalan.
            signingConfig = if (useReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("Keystore rilis belum ada (android/key.properties / storeFile): APK rilis ditandatangani kunci DEBUG.")
                signingConfigs.getByName("debug")
            }
            // Aturan R8 tambahan (ML Kit bahasa non-Latin tidak dibundel).
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Versi yang diminta flutter_local_notifications 20.1.0 (README & build.gradle plugin).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
