# ONNX Runtime Android (libonnxruntime4j_jni.so) looks up Java classes,
# constructors, methods, and fields via JNI FindClass / GetMethodID at runtime.
# onnxruntime-android 1.32.0 only keeps telemetry classes in its consumer
# proguard.txt, so R8 otherwise strips/renames TensorInfo, OrtException,
# OnnxTensor, etc. and crashes release APKs on first ONNX inference.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
