# ML Kit: hanya pengenal teks Latin yang dipakai. Plugin google_mlkit_text_recognition
# mereferensikan pengenal bahasa lain (dependency opsional) -> abaikan agar R8 lulus.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
