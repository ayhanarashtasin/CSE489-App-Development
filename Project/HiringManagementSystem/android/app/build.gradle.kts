plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.hr_recruitment"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.hr_recruitment"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android 10 (API 29) minimum per project.md NFR-01 and tech-stack.md.
        minSdk = 29
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val releaseStore = providers.environmentVariable("HIRING_RELEASE_KEYSTORE").orNull
    val releaseStorePassword = providers.environmentVariable("HIRING_RELEASE_STORE_PASSWORD").orNull
    val releaseKeyAlias = providers.environmentVariable("HIRING_RELEASE_KEY_ALIAS").orNull
    val releaseKeyPassword = providers.environmentVariable("HIRING_RELEASE_KEY_PASSWORD").orNull
    val releaseSigningInputs = listOf(releaseStore, releaseStorePassword, releaseKeyAlias, releaseKeyPassword)

    if (releaseSigningInputs.any { !it.isNullOrBlank() }) {
        check(releaseSigningInputs.none { it.isNullOrBlank() }) {
            "Set all four HIRING_RELEASE signing variables to sign a release build."
        }
        signingConfigs.create("hiringRelease") {
            storeFile = file(checkNotNull(releaseStore))
            storePassword = releaseStorePassword
            keyAlias = releaseKeyAlias
            keyPassword = releaseKeyPassword
        }
        buildTypes.getByName("release").signingConfig = signingConfigs.getByName("hiringRelease")
    }

    buildTypes.getByName("release").proguardFile("proguard-rules.pro")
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
    val cameraXVersion = "1.4.2"
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.camera:camera-core:$cameraXVersion")
    implementation("androidx.camera:camera-camera2:$cameraXVersion")
    implementation("androidx.camera:camera-lifecycle:$cameraXVersion")
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.32.0")

    testImplementation("junit:junit:4.13.2")
}
