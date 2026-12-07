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
    }
}

dependencies {
    implementation("com.google.androidbrowserhelper:androidbrowserhelper:2.8.0")
}
