import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// release 서명 정보: android/key.properties (Git 제외, 비밀번호는 이 파일에만)
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // 소스 기준 패키지: MainActivity.kt의 package 선언·폴더 경로와 같아야 함
    namespace = "com.makeus.movielog"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 기기·스토어에서 앱을 구분하는 이름 (스토어 등록 뒤에는 바꾸기 어려움)
        applicationId = "com.makeus.movielog.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // pubspec.yaml의 version: 1.0.0+1 → versionName 1.0.0, versionCode 1
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // AGP 기본 규칙(".*")은 이름이 점으로 시작하는 에셋을 APK에서 뺍니다.
    // flutter_dotenv가 읽는 .env가 빠지면 main()의 dotenv.load()가 실패해 첫 화면이 뜨지 않으므로,
    // 기본 목록에서 ".*"만 제외합니다.
    androidResources {
        ignoreAssetsPattern = "!.svn:!.git:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            // key.properties가 있으면 upload 키로 서명.
            // 아직 키를 만들기 전(파일 없음)에는 debug 키로 서명해 로컬 release 실행만 가능하게 둠
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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
