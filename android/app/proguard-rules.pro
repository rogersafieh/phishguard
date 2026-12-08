# Feature 011 (PRD Amendment 008): on-device OCR with Tesseract4Android.
# Its native libraries look up these classes, fields and methods by name
# (JNI), so R8 must neither rename nor remove them.
-keep class com.googlecode.tesseract.android.** { *; }
-keep class com.googlecode.leptonica.android.** { *; }
