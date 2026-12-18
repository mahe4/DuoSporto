import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signierschlüssel: lokal aus android/key.properties (nicht im Repo),
// in GitHub Actions aus Umgebungsvariablen (siehe RELEASING.md).
val keyProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) FileInputStream(f).use { load(it) }
}
fun signingValue(prop: String, env: String): String? =
    keyProperties.getProperty(prop) ?: System.getenv(env)
val releaseStoreFile = signingValue("storeFile", "DUOSPORTO_KEYSTORE_PATH")

android {
    namespace = "de.duosporto.duosporto"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "de.duosporto.duosporto"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = file(releaseStoreFile)
                storePassword = signingValue("storePassword", "DUOSPORTO_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "DUOSPORTO_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "DUOSPORTO_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = when {
                releaseStoreFile != null -> signingConfigs.getByName("release")
                // In der CI nie mit dem Debug-Schlüssel veröffentlichen.
                System.getenv("CI") != null ->
                    throw GradleException("Kein Signierschlüssel konfiguriert (DUOSPORTO_KEYSTORE_PATH fehlt).")
                // Lokal ohne key.properties: Debug-Schlüssel, damit `flutter run --release` geht.
                else -> signingConfigs.getByName("debug")
            }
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
