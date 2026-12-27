import com.google.firebase.crashlytics.buildtools.gradle.CrashlyticsExtension
import java.util.Properties

// The upload key for Google Play lives outside git: android/key.properties
// (storeFile, storePassword, keyAlias, keyPassword). Only the store's bundle
// is signed with it. APKs keep the debug key, so each test build installs
// over the last one and the saves on the phone stay.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val hasUploadKey = keyProps.containsKey("storeFile")
val forStore = gradle.startParameter.taskNames.any { it.contains("bundle", ignoreCase = true) }

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.majlisgame.majlis"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Can never change once the app is on Google Play.
        applicationId = "com.majlisgame.majlis"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (forStore && hasUploadKey) "upload" else "debug")
            // Keeps what reflection needs in the shrunk release build (ads SDK).
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            // Only real releases need their Java names readable in crash reports.
            configure<CrashlyticsExtension> { mappingFileUploadEnabled = forStore && hasUploadKey }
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

// A store bundle signed with the debug key looks fine here and is refused by
// Google Play, so stop before building one.
gradle.taskGraph.whenReady {
    if (!hasUploadKey && allTasks.any { it.project == project && it.name == "bundleRelease" }) {
        throw GradleException("No upload key: android/key.properties is missing. See docs/release-guide.md.")
    }
}
