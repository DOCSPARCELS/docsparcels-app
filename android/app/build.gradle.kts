import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Nota 434 V28: firma vera per il Play Store. I dati della chiave stanno in android/key.properties
// (escluso da git, lo scrive Codemagic durante la compilazione). Se il file manca resta la firma di prova.
val chiaveProprieta = Properties()
val chiaveFile = rootProject.file("key.properties")
if (chiaveFile.exists()) {
    FileInputStream(chiaveFile).use { chiaveProprieta.load(it) }
}

android {
    namespace = "com.docsparcels.docsparcels_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.docsparcels.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (chiaveFile.exists()) {
            create("release") {
                keyAlias = chiaveProprieta.getProperty("keyAlias")
                keyPassword = chiaveProprieta.getProperty("keyPassword")
                storeFile = file(chiaveProprieta.getProperty("storeFile"))
                storePassword = chiaveProprieta.getProperty("storePassword")
            }
        }
    }

    // Nota 434 V36: un errore interno del controllo lint (non dell'app) fermava la versione per lo store
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    buildTypes {
        release {
            signingConfig = if (chiaveFile.exists()) signingConfigs.getByName("release")
                            else signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Nota 643: misura della scatola con la realta' aumentata
    implementation("com.google.ar:core:1.52.0")
}
