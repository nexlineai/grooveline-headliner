// Grooveline Headliner for Android: a Trusted Web Activity around the web game at
// https://grooveline.org/headliner/ (Chrome draws it full screen, same audio and MIDI as Chrome).
// No Kotlin/Java sources: android-browser-helper's LauncherActivity does the work from the manifest.
plugins {
    id("com.android.application")
}

android {
    // The applicationId can never change once the app is on Google Play: same id as the iPhone app.
    namespace = "org.grooveline.headliner"
    compileSdk = 36

    defaultConfig {
        applicationId = "org.grooveline.headliner"
        minSdk = 24
        targetSdk = 36   // Google Play: new phone apps must target Android 16 (API 36) since 31 Aug 2026
        versionCode = 1
        versionName = "1.0.0"
        // The web game reads ?app= to know it runs in the app (web/src/app.ts).
        resValue("string", "launch_url", "https://grooveline.org/headliner/?app=android")
    }

    buildTypes {
        // The sideloaded test build cannot use Play Billing (only a Play install can), so the game
        // opens every chapter there instead of showing an offer that cannot work.
        getByName("debug") {
            resValue("string", "launch_url", "https://grooveline.org/headliner/?app=android-debug")
        }
    }

    buildFeatures {
        resValues = true
    }
}

dependencies {
    implementation("com.google.androidbrowserhelper:androidbrowserhelper:2.8.0")
    // Play Billing for the web game (Digital Goods API + Payment Request). 1.2.0 brings Play Billing Library 8.3.0.
    implementation("com.google.androidbrowserhelper:billing:1.2.0")
    // Play's in-app review sheet (ReviewActivity).
    implementation("com.google.android.play:review:2.0.2")
}
