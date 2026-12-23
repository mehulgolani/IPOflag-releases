plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.ipoflag"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.ipoflag"
        minSdk = 27 // Android 8.1
        targetSdk = flutter.targetSdkVersion
        // From pubspec.yaml
        versionCode = flutter.versionCode
        versionName = flutter.versionName.removeSuffix(".0") // 2.0.0 is called 2.0
    }

    signingConfigs {
        // Phones take an update only when it is signed with the same key as the app they have.
        // The key stays outside the repository; pass its place and password when building.
        create("own") {
            System.getenv("IPOFLAG_KEY")?.let {
                storeFile = file(it)
                storePassword = System.getenv("IPOFLAG_PASS")
                keyAlias = "ipoflag"
                keyPassword = System.getenv("IPOFLAG_PASS")
            }
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true // Half the download. The phone unpacks it once, when it installs.
            // Plugins bring parts for every kind of phone. Without the rest of the app those only make it fail there.
            project.findProperty("target-platform")?.toString()?.split(",")?.let { wanted ->
                mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64").forEach { (name, folder) ->
                    if (name !in wanted) excludes += "lib/$folder/**"
                }
            }
        }
    }

    buildTypes {
        release {
            // Without the key, fall back to this computer's own debug key. Such a build can not be an update.
            signingConfig = signingConfigs.getByName(if (System.getenv("IPOFLAG_KEY") != null) "own" else "debug")
        }
    }
}

dependencies {
    implementation("com.google.android.gms:play-services-auth:21.5.0") // the backup in the person's own Google Drive
    implementation("androidx.core:core:1.17.0") // FileProvider, for updates
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
