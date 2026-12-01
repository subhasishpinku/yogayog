import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Play Core 1.10.3 block
configurations.all {
    exclude(group = "com.google.android.play", module = "core")
}
android {
    namespace = "com.yoga.yogayog"
    // compileSdk = flutter.compileSdkVersion
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
           // ✅ enable desugaring
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.yoga.yogayog"
          // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
       // minSdk = flutter.minSdkVersion
        //targetSdk = flutter.targetSdkVersion
       // versionCode = flutter.versionCode
        //versionName = flutter.versionName
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.0"
    }
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
     buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")

            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }

        debug {
        }
    }
    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
dependencies {
        // Add this for flutter_local_notifications Java 8+ APIs
        coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

        // ML Kit text recognition references these optional language recognizers
        // during release shrinking, even though PAN OCR uses the Latin script.
        implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
        implementation("com.google.mlkit:text-recognition-devanagari:16.0.1")
        implementation("com.google.mlkit:text-recognition-japanese:16.0.1")
        implementation("com.google.mlkit:text-recognition-korean:16.0.1")
    }
