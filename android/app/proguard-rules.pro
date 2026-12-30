# Proguard rules for K MART Customer App

# Play Core & Split Compat warnings
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**

# Keep App MainActivity and native channels
-keep class com.kmart.kmart_customer.** { *; }

# Keep Razorpay SDK and callbacks
-keep class com.razorpay.** { *; }
-keepattributes *Annotation*
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-dontwarn com.razorpay.**

# Keep Supabase / Postgrest / Realtime
-keep class io.supabase.** { *; }
-dontwarn io.supabase.**

# Keep Flutter Wrapper & Embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }


# Keep Google Maps SDK classes
-keep class com.google.android.gms.maps.** { *; }
-dontwarn com.google.android.gms.maps.**
