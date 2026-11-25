import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 正式版的签名信息（P2-13，ADR-0012）：放在 android/key.properties，不提交、不同步到 AI 的镜像目录。
// 怎么生成见 docs/RELEASE.md。没有这个文件时调试版照常能编译，只有编译正式版会报错
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.mosaic.mosaic"
    // permission_handler_android 14 要求用 Android SDK 37 编译（ADR-0010）。
    // 只影响编译，不影响能装在哪些手机上（minSdk）和系统行为（targetSdk）
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.mosaic.mosaic"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 桌面上显示的名字（AndroidManifest 里的 ${appLabel}）
        manifestPlaceholders["appLabel"] = "Mosaic"
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        // 开发版（flutter run 装的调试版、profile 版）用另一个 ID 和名字「Mosaic Dev」，
        // 和日常用的正式版并排装在手机上、数据分开。用同一个 ID 的话，两种签名不一样，
        // flutter run 会先卸载正式版（数据跟着没了）。ADR-0012
        debug {
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appLabel"] = "Mosaic Dev"
        }
        // profile 是 Flutter 插件建的（照着当时的 debug 抄的，没有上面的设置），这里补上
        getByName("profile") {
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appLabel"] = "Mosaic Dev"
        }
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
