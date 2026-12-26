import org.gradle.kotlin.dsl.coreLibraryDesugaring
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties.file")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.sneg.hiemal"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.sneg.hiemal"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders.put(
            "appAuthRedirectScheme", "com.sneg.hiemal"
        )
    }

    buildTypes {
        getByName("release") {
            // Release-signed with the hiemal-release key (key.properties.file,
            // gitignored) so builds upgrade in place over installed releases.
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // For AGP 7.4+
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // For AGP 7.3
    // coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:1.2.3")
    // For AGP 4.0 to 7.2
    // coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:1.1.9")
}

// Songs we may not give away are fine on our own phones, never in a release.
gradle.taskGraph.whenReady {
    val music = rootProject.file("../assets/music")
    val songs = groovy.json.JsonSlurper().parse(music.resolve("songs.json")) as Map<*, *>
    val borrowed = songs.values.map { it as Map<*, *> }
        .filter { it["placeholder"] == true && music.resolve("${it["file"]}").exists() }
    val private = System.getenv("HIEMAL_PRIVATE") == "1"
    if (borrowed.isNotEmpty() && !private && allTasks.any { it.name == "packageRelease" || it.name == "bundleRelease" }) {
        throw GradleException(
            "${borrowed.map { it["file"] }} are only stand-ins and may not be released. " +
                "Put the real songs in assets/music (see the README there). " +
                "For a build that stays with you: set HIEMAL_PRIVATE to 1 first."
        )
    }
}
