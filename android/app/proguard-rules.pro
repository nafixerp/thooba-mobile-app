# ---- Razorpay checkout ----
# The SDK is reached reflectively; without these the release build crashes
# the moment the checkout sheet opens.
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** { *; }
-optimizations !method/inlining/*
-keepclasseswithmembers class * {
  public void onPayment*(...);
}

# ---- Flutter ----
-dontwarn io.flutter.embedding.**
