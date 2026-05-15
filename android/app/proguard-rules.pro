# EmailAutomation — release ProGuard / R8 rules
# Aggressive shrink + obfuscation. Keep only what reflection / serialization need.

# ---------- Flutter ----------
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# ---------- Kotlin ----------
-keep class kotlin.Metadata { *; }
-keep class kotlin.coroutines.** { *; }
-keepclassmembers class kotlinx.coroutines.** { volatile <fields>; }

# ---------- google_sign_in ----------
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }
-keep class com.google.android.gms.tasks.** { *; }
-keep class com.google.android.gms.signin.** { *; }
-dontwarn com.google.android.gms.**

# ---------- googleapis (Dart side, but its underlying Android plugin) ----------
-keep class com.google.api.** { *; }
-keep class com.google.auth.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# ---------- flutter_secure_storage (uses encrypted shared prefs) ----------
-keep class androidx.security.crypto.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# ---------- workmanager (background tasks) ----------
-keep class androidx.work.** { *; }
-keep class dev.fluttercommunity.workmanager.** { *; }
-dontwarn androidx.work.**

# ---------- file_picker ----------
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# ---------- url_launcher ----------
-keep class io.flutter.plugins.urllauncher.** { *; }

# ---------- okhttp / okio (transitive) ----------
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-keepnames class okhttp3.internal.publicsuffix.PublicSuffixDatabase

# ---------- Conscrypt (TLS provider) ----------
-keepattributes RuntimeVisibleAnnotations,RuntimeVisibleParameterAnnotations
-keepattributes EnclosingMethod
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**

# ---------- Java reflection backed classes used by JSON ----------
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# ---------- Strip logs in release ----------
-assumenosideeffects class android.util.Log {
    public static *** v(...);
    public static *** d(...);
    public static *** i(...);
    public static *** w(...);
}

# ---------- Optimization passes ----------
-repackageclasses ''
-allowaccessmodification
-overloadaggressively
-optimizationpasses 5
-mergeinterfacesaggressively
-dontpreverify

# Don't strip Throwable subclass names — needed for crash reports
-keep public class * extends java.lang.Throwable

# ---------- Preserve native method names ----------
-keepclasseswithmembernames class * {
    native <methods>;
}

# ---------- Enums (bytecode round-trip preserves valueOf/values) ----------
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# ---------- Parcelable (Android serialization) ----------
-keepclassmembers class * implements android.os.Parcelable {
    public static final ** CREATOR;
}
