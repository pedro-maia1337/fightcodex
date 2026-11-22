# Preserve Flutter, audioplayers, and sqflite classes under R8 minification.
-keep class io.flutter.** { *; }
-keep class xyz.luan.audioplayers.** { *; }
-keep class com.tekartik.sqflite.** { *; }
-dontwarn xyz.luan.audioplayers.**
