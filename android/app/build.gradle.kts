import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties().apply {
    val keystorePropertiesFile = rootProject.file("key.properties")
    if (keystorePropertiesFile.exists()) {
        load(FileInputStream(keystorePropertiesFile))
    }
}

android {
    namespace = "com.ratnakar.email_automation"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.ratnakar.email_automation"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file("${it}") }
            storePassword = keystoreProperties["storePassword"] as String?
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
            enableV4Signing = true
        }
    }

    buildTypes {
        release {
            signingConfig = if (rootProject.file("key.properties").exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
            }
        }
        debug {
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

    packaging {
        resources {
            excludes += setOf(
                "META-INF/AL2.0",
                "META-INF/LGPL2.1",
                "META-INF/*.kotlin_module",
                "META-INF/proguard/*",
                "META-INF/maven/**",
                "META-INF/*.version",
                "kotlin/**",
                "**/*.txt",
                "**/*.md"
            )
        }
    }

    bundle {
        language { enableSplit = true }
        density { enableSplit = true }
        abi { enableSplit = true }
    }

    lint {
        checkReleaseBuilds = true
        abortOnError = false
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// Strip dev-only plugin registrations (e.g. integration_test) from
// GeneratedPluginRegistrant.java for non-debug variants so release and
// profile builds compile without the dev_dependency AAR on the classpath.
val stripDevPluginsFromRegistrant by tasks.registering {
    doLast {
        val registrant = file("src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java")
        if (!registrant.exists()) return@doLast
        val original = registrant.readText()
        val sanitized = original.replace(
            Regex(
                "\\s*try \\{\\s*flutterEngine\\.getPlugins\\(\\)\\.add\\(new dev\\.flutter\\.plugins\\.integration_test\\.IntegrationTestPlugin\\(\\)\\);\\s*\\} catch \\(Exception e\\) \\{[^}]*\\}",
                RegexOption.DOT_MATCHES_ALL
            ),
            ""
        )
        if (sanitized != original) {
            registrant.writeText(sanitized)
        }
    }
}

afterEvaluate {
    listOf("compileReleaseJavaWithJavac", "compileProfileJavaWithJavac").forEach { name ->
        tasks.findByName(name)?.dependsOn(stripDevPluginsFromRegistrant)
    }
}

flutter {
    source = "../.."
}
