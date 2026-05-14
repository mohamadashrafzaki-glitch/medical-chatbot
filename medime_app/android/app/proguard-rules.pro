# =============================================================================
# MediMe ProGuard/R8 Rules
# Flutter 3.41.9 | compileSdk 35 | minSdk 21 | targetSdk 34
# =============================================================================

# ---------------------------------------------------------------------------
# Flutter Engine
# ---------------------------------------------------------------------------
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.util.** { *; }
-dontwarn io.flutter.**

# ---------------------------------------------------------------------------
# Flutter plugins — general plugin registry pattern
# ---------------------------------------------------------------------------
-keep class ** implements io.flutter.embedding.engine.plugins.FlutterPlugin { *; }
-keep class ** implements io.flutter.plugin.common.MethodChannel$MethodCallHandler { *; }
-keep class ** implements io.flutter.plugin.common.EventChannel$StreamHandler { *; }

# ---------------------------------------------------------------------------
# Firebase / FCM
# ---------------------------------------------------------------------------
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.firebase.messaging.** { *; }
-keep class io.flutter.plugins.firebase.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Firebase must not strip ComponentRegistrar implementations
-keep class * extends com.google.firebase.components.ComponentRegistrar { *; }

# ---------------------------------------------------------------------------
# Socket.IO client (socket_io_client Dart plugin uses native Java bridge)
# ---------------------------------------------------------------------------
-keep class io.socket.** { *; }
-keep class io.socket.client.** { *; }
-keep class io.socket.engineio.** { *; }
-keep class io.socket.emitter.** { *; }
-keep class com.github.nkzawa.** { *; }
-dontwarn io.socket.**
-dontwarn com.github.nkzawa.**

# ---------------------------------------------------------------------------
# OkHttp / Okio (used by Dio and Socket.IO under the hood)
# ---------------------------------------------------------------------------
-keep class okhttp3.** { *; }
-keep class okhttp3.internal.** { *; }
-keep interface okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# OkHttp platform used only on JVM and when Conscrypt and other security
# providers are available — suppress reflection warnings
-dontwarn javax.annotation.**

# ---------------------------------------------------------------------------
# Dio (Flutter HTTP client — pure Dart, no native classes, but keep any
# generated serialisation stubs that may appear via dart2java bridging)
# ---------------------------------------------------------------------------
# Dio itself is pure Dart; rules above for OkHttp/Okio cover native layer.

# ---------------------------------------------------------------------------
# flutter_secure_storage
# ---------------------------------------------------------------------------
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }
-dontwarn com.it_nomads.fluttersecurestorage.**

# ---------------------------------------------------------------------------
# speech_to_text
# ---------------------------------------------------------------------------
-keep class com.csdcorp.speech_to_text.** { *; }
-dontwarn com.csdcorp.speech_to_text.**

# ---------------------------------------------------------------------------
# google_fonts (pure Dart — no native rules needed; keep any R classes)
# ---------------------------------------------------------------------------
-keep class io.flutter.plugins.googlefonts.** { *; }

# ---------------------------------------------------------------------------
# flutter_local_notifications
# ---------------------------------------------------------------------------
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-dontwarn com.dexterous.flutterlocalnotifications.**

# ---------------------------------------------------------------------------
# get_it / go_router / flutter_bloc (pure Dart — no native rules needed)
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Kotlin coroutines / stdlib (bundled with Kotlin Gradle plugin)
# ---------------------------------------------------------------------------
-keep class kotlin.** { *; }
-keep class kotlinx.coroutines.** { *; }
-dontwarn kotlin.**
-dontwarn kotlinx.coroutines.**
-keepclassmembers class kotlinx.coroutines.** {
    volatile <fields>;
}

# ---------------------------------------------------------------------------
# AndroidX / Jetpack
# ---------------------------------------------------------------------------
-keep class androidx.** { *; }
-dontwarn androidx.**

# ---------------------------------------------------------------------------
# Java reflection / serialisation safety
# ---------------------------------------------------------------------------
# Keep Parcelable implementations intact
-keepclassmembers class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator CREATOR;
}

# Keep enum values (accessed by name in some Flutter plugins)
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep @Keep annotated classes/members (AndroidX annotation)
-keep @androidx.annotation.Keep class * { *; }
-keepclasseswithmembers class * {
    @androidx.annotation.Keep <methods>;
}
-keepclasseswithmembers class * {
    @androidx.annotation.Keep <fields>;
}

# ---------------------------------------------------------------------------
# Desugar JDK libs (coreLibraryDesugaring)
# ---------------------------------------------------------------------------
-keep class com.android.tools.r8.** { *; }
-dontwarn com.android.tools.r8.**

# ---------------------------------------------------------------------------
# Suppress common noisy warnings from transitive dependencies
# ---------------------------------------------------------------------------
-dontwarn sun.misc.**
-dontwarn java.lang.invoke.**
-dontwarn org.slf4j.**
-dontwarn org.apache.**
