import java.io.StringReader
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
    // 按 UTF-8 读：签名文件的路径里可能有中文。用记事本改过的话开头可能有 BOM，去掉
    val text = keystorePropertiesFile.readText(Charsets.UTF_8).removePrefix("\uFEFF")
    keystoreProperties.load(StringReader(text))
}

android {
    namespace = "com.mosaic.mosaic"
    // permission_handler_android 14 要求用 Android SDK 37 编译（ADR-0010）。
    // 只影响编译，不影响能装在哪些手机上（minSdk）和系统行为（targetSdk）
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications（系统通知，ADR-0019）要用：让 Java 8 以后的日期接口在老安卓上也能用
        isCoreLibraryDesugaringEnabled = true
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
        // 只打包 arm64 的原生库（近几年的安卓手机都是 arm64）。不写的话 Flutter 默认带上
        // armeabi-v7a、arm64-v8a、x86_64 三份，media_kit 的 libmpv 也跟着三份，APK 从 25 MB 涨到 42 MB。
        // Flutter 的 Gradle 插件说明：这里写了就以这里为准（ADR-0012）。要在模拟器上跑时加上 "x86_64"
        ndk {
            abiFilters.clear()
            abiFilters.add("arm64-v8a")
        }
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
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// 开发版（flutter run 装的调试版、profile 版）用另一个 ID 和名字「Mosaic Dev」，
// 和日常用的正式版并排装在手机上、数据分开。用同一个 ID 的话，两种签名不一样，
// flutter run 会先卸载正式版（数据跟着没了）。ADR-0012
//
// 不能在 buildTypes 里写 applicationIdSuffix：Flutter 会把 App 的 profile 构建类型
// 原样抄给每个插件（库），库不允许有 applicationIdSuffix，编译直接失败。
// 这里用变体接口，只改 App 自己
androidComponents {
    for (buildType in listOf("debug", "profile")) {
        onVariants(selector().withBuildType(buildType)) { variant ->
            variant.applicationId.set("com.mosaic.mosaic.dev")
            variant.manifestPlaceholders.put("appLabel", "Mosaic Dev")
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

dependencies {
    // 配合上面的 isCoreLibraryDesugaringEnabled（版本照 flutter_local_notifications 23 的说明）
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
