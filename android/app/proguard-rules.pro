# 正式版编译时 R8 会删掉「看起来没人用」的 Java 代码、改短名字（调试版和 profile 版不会）。
# Flutter 的 Gradle 插件会自动带上这个文件（P2-13，ADR-0012）。
#
# media_kit：libmediakitandroidhelper.so 从原生代码里按名字调用这个类的 Java 方法，
# R8 看不到这些调用，会把方法删掉或改名，正式版就会在打开文件时崩溃
-keep class com.alexmercerind.mediakitandroidhelper.** { *; }

# audio_service：通知栏、锁屏、耳机键通过系统回调进来，保险起见整个保留
-keep class com.ryanheise.audioservice.** { *; }
