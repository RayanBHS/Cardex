/// compileSdk impose aux plugins. A garder aligne sur celui de l'application.
val kPluginCompileSdk = 36

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    val configureNamespace = {
        if (plugins.hasPlugin("com.android.application") || plugins.hasPlugin("com.android.library")) {
            val android = extensions.findByName("android")
            if (android != null) {
                // 1. Corriger le namespace manquant
                try {
                    val getNamespace = android.javaClass.getMethod("getNamespace")
                    val currentNamespace = getNamespace.invoke(android)
                    if (currentNamespace == null) {
                        val setNamespace = android.javaClass.getMethod("setNamespace", String::class.java)
                        setNamespace.invoke(android, "com.example.fallback.${project.name.replace("-", ".")}")
                    }
                } catch (e: Exception) {
                    // Ignorer si la méthode n'existe pas
                }

                // 2. Aligner le compileSdk des plugins sur celui de l'application.
                //
                //    Certains plugins declarent un compileSdk trop ancien pour
                //    les attributs qu'ils utilisent (erreur AAPT « lStar »).
                //    La valeur etait figee a 34, devenue trop basse a son tour :
                //    sqflite ne compilait plus. Elle suit desormais le SDK de
                //    l'application.
                try {
                    android.javaClass.methods.forEach { method ->
                        if ((method.name == "compileSdk" || method.name == "compileSdkVersion" || method.name == "setCompileSdkVersion") && method.parameterCount == 1) {
                            try {
                                method.invoke(android, kPluginCompileSdk)
                            } catch (e: Exception) {
                                // Ignorer
                            }
                        }
                    }
                } catch (e: Exception) {
                    // Ignorer
                }
            }
        }
    }

    if (state.executed) {
        configureNamespace()
    } else {
        afterEvaluate {
            configureNamespace()
        }
    }
}

// ── Correctif automatique pour isar_flutter_libs (AGP 8.0+ / 9.0+) ──
subprojects {
    if (name == "isar_flutter_libs") {
        val fixIsarManifest = tasks.register("fixIsarManifest") {
            doFirst {
                project.projectDir.walkTopDown().forEach { file ->
                    if (file.name == "AndroidManifest.xml") {
                        var content = file.readText()
                        if (content.contains("package=\"dev.isar.isar_flutter_libs\"")) {
                            content = content.replace("package=\"dev.isar.isar_flutter_libs\"", "")
                            file.writeText(content)
                            println("Automated Fix: Removed package attribute from ${file.absolutePath}")
                        }
                    }
                }
            }
        }
        tasks.matching { it.name.startsWith("preBuild") }.all {
            dependsOn(fixIsarManifest)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
