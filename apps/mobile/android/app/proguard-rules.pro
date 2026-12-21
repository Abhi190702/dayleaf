# LiteRT-LM's native callback classes are resolved from JNI.
-keepclasseswithmembernames,includedescriptorclasses class com.google.ai.edge.litertlm.** { native <methods>; }
-keep class com.google.ai.edge.litertlm.LiteRtLmJni$* { *; }
-keep class com.google.ai.edge.litertlm.Conversation$JniMessageCallbackImpl { *; }
