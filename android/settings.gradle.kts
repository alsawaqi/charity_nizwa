pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    // ✅ IMPORTANT: force Gradle to use repos from HERE (settings), not from build.gradle
    repositoriesMode.set(RepositoriesMode.PREFER_SETTINGS)

    repositories {
        google()
        mavenCentral()

        // ✅ Flutter engine/artifacts repo (keep this)
        maven { url = uri("https://storage.googleapis.com/download.flutter.io") }

        // ✅ Bank SDK repo (THIS is the one in the guide)
        maven {
            url = uri("https://mymavenrepo.com/repo/H3C7WNcfz87ggHB2OMRU/")
            credentials {
                username = "myMavenRepo"
                password = "CredoPaySDK"
            }
        }
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

include(":app")
