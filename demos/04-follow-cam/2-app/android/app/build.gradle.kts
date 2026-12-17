plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val demo = providers.gradleProperty("cameraDemo").orNull
require(demo == null || demo == "08") { "cameraDemo currently supports 08 only" }

android {
    if (demo != null) {
        val folder = rootProject.file("../../../08-find-follow/2-app")
        sourceSets["main"].apply {
            java.srcDir(folder.resolve("src"))
            manifest.srcFile(folder.resolve("AndroidManifest.xml"))
        }
        sourceSets["test"].java.srcDir(folder.resolve("tests"))
    }
    namespace = "io.openbene.followcam"
    compileSdk = 35

    defaultConfig {
        applicationId = "io.openbene.followcam" + (demo?.let { ".demo$it" } ?: "")
        minSdk = 30
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    androidResources {
        noCompress += setOf("tflite")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = "11"
    }
}

dependencies {
    implementation("org.tensorflow:tensorflow-lite:2.14.0")
    testImplementation("junit:junit:4.13.2")
}
