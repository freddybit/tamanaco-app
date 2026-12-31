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

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
    id("com.google.gms.google-services") version "4.4.4" apply false
}

include(":app")

// Keep in sync with `com.android.application` and `org.jetbrains.kotlin.android` above.
// Several Flutter plugins (such as `flutter_image_compress_common`, which pins KGP 1.8.20)
// declare older AGP/KGP versions in their own `buildscript {}` blocks. Aligning plugin
// subprojects before `buildscript {}` resolution avoids downloading legacy Gradle 7/8
// plugin artifacts and reuses the app's already-cached toolchain.
val projectAgpVersion = "9.3.1"
val projectKotlinVersion = "2.4.20"

gradle.beforeProject {
    if (path != ":" && path != ":app") {
        buildscript.configurations.configureEach {
            resolutionStrategy.eachDependency {
                if (requested.group == "org.jetbrains.kotlin" &&
                    requested.name == "kotlin-gradle-plugin"
                ) {
                    useVersion(projectKotlinVersion)
                    because("Align Flutter plugin buildscript KGP with project Kotlin $projectKotlinVersion")
                } else if (requested.group == "com.android.tools.build" &&
                    requested.name == "gradle"
                ) {
                    useVersion(projectAgpVersion)
                    because("Align Flutter plugin buildscript AGP with project AGP $projectAgpVersion")
                }
            }
        }
    }
}
