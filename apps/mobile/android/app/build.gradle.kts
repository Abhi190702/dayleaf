plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.gms.google-services") version "4.4.4" apply false
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.dayleaf.dayleaf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {

        applicationId = "app.dayleaf.dayleaf"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        manifestPlaceholders["appAuthRedirectScheme"] = "https"
        manifestPlaceholders["siwcHost"] = System.getenv("SIWC_HOST") ?: "disabled.invalid"
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val preview = System.getenv("DAYLEAF_PREVIEW") == "true"
    val ownerStore = System.getenv("DAYLEAF_KEYSTORE")
    if (!ownerStore.isNullOrBlank()) {
        signingConfigs {
            create("owner") {
                storeFile = file(ownerStore)
                storePassword = requireNotNull(System.getenv("DAYLEAF_STORE_PASSWORD"))
                keyAlias = requireNotNull(System.getenv("DAYLEAF_KEY_ALIAS"))
                keyPassword = requireNotNull(System.getenv("DAYLEAF_KEY_PASSWORD"))
            }
        }
    }
    buildTypes {
        debug { applicationIdSuffix = ".dev" }
        release {
            if (preview) applicationIdSuffix = ".preview"
            isMinifyEnabled = System.getenv("DAYLEAF_UNSHRUNK") != "true"
            isShrinkResources = isMinifyEnabled
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            if (!ownerStore.isNullOrBlank()) signingConfig = signingConfigs.getByName("owner")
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

if (file("src/debug/google-services.json").exists() || file("src/release/google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
dependencies {
    // The app manifest directly declares AppAuth's HTTPS redirect activity.
    implementation("net.openid:appauth:0.11.1")
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.21.0")
    testImplementation("junit:junit:4.13.2")
    implementation("com.google.mlkit:genai-prompt:1.0.0")
    implementation("com.google.mlkit:text-recognition:16.0.1")
    implementation("com.google.mlkit:barcode-scanning:17.3.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.10.2")
}
