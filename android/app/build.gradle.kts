import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("app.cash.paparazzi") version "2.0.0-alpha05"
}

// Release signing lives outside the repo: AGENT_CLEANER_KEYS or ~/agent-cleaner-keys/keystore.properties.
val keystoreProps = Properties().apply {
    val dir = System.getenv("AGENT_CLEANER_KEYS") ?: (System.getProperty("user.home") + "/agent-cleaner-keys")
    val f = file("$dir/keystore.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.adaptationapps.agentcleaner"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.adaptationapps.agentcleaner"
        minSdk = 30
        targetSdk = 36
        versionCode = 2
        versionName = "1.0.1"

        // Google's public test ad units for debug builds. Release swaps in the real ones below.
        manifestPlaceholders["admobAppId"] = "ca-app-pub-3940256099942544~3347511713"
        buildConfigField("String", "BANNER_UNIT", "\"ca-app-pub-3940256099942544/9214589741\"")
        buildConfigField("String", "REWARD_UNIT", "\"ca-app-pub-3940256099942544/5224354917\"")
    }

    signingConfigs {
        if (keystoreProps.isNotEmpty()) {
            create("release") {
                storeFile = file(keystoreProps["storeFile"] as String)
                storePassword = keystoreProps["storePassword"] as String
                keyAlias = keystoreProps["keyAlias"] as String
                keyPassword = keystoreProps["keyPassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Real AdMob IDs (account pub-7766668093195649, app "Agent Cleaner: Storage Cleaner" Android).
            manifestPlaceholders["admobAppId"] = "ca-app-pub-7766668093195649~3665874573"
            buildConfigField("String", "BANNER_UNIT", "\"ca-app-pub-7766668093195649/8220022241\"")
            buildConfigField("String", "REWARD_UNIT", "\"ca-app-pub-7766668093195649/1723730803\"")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            if (keystoreProps.isNotEmpty()) signingConfig = signingConfigs.getByName("release")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2025.06.01")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.core:core-ktx:1.16.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.9.1")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.9.1")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.9.1")
    implementation("com.android.billingclient:billing-ktx:8.0.0")
    implementation("com.google.android.gms:play-services-ads:24.4.0")
    implementation("com.google.android.ump:user-messaging-platform:3.2.0")
    implementation("com.google.android.play:review-ktx:2.0.2")

    testImplementation("junit:junit:4.13.2")
}
