pluginManagement {
    val flutterSdkPath =
        run {
            // local.properties is machine-local (gitignored) and only
            // created by `flutter pub get`, but CI runs
            // `gradle wrapper` before that. Fall back to FLUTTER_ROOT,
            // which subosito/flutter-action exports, so settings
            // evaluation does not fail on a fresh checkout.
            val localProperties = file("local.properties")
            val fromLocalProperties =
                if (localProperties.exists()) {
                    val properties = java.util.Properties()
                    localProperties.inputStream().use { properties.load(it) }
                    properties.getProperty("flutter.sdk")
                } else {
                    null
                }
            fromLocalProperties?.takeIf { it.isNotBlank() }
                ?: System.getenv("FLUTTER_ROOT")?.takeIf { it.isNotBlank() }
                ?: error(
                    "flutter.sdk not set in local.properties " +
                        "and FLUTTER_ROOT is not set"
                )
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")
