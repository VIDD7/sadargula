# Abaikan modul aksara non-Latin ML Kit yang tidak digunakan (hanya Latin dipakai di Sadar Gula)
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Pertahankan kelas TensorFlow Lite / LiteRT untuk inferensi model YOLO11n on-device
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
-keep class com.google.ai.edge.litert.** { *; }
-dontwarn com.google.ai.edge.litert.**
