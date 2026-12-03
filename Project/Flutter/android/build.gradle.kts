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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

subprojects {
    plugins.withId("com.android.library") {
        configure<com.android.build.api.dsl.LibraryExtension> {
            val manifestFile = project.file("src/main/AndroidManifest.xml")
            if (manifestFile.exists()) {
                val manifestText = manifestFile.readText()
                val match = Regex("""package="([^"]+)"""").find(manifestText)
                if (match != null) {
                    val pkg = match.groupValues[1]
                    if (namespace == null) {
                        namespace = pkg
                    }
                    val updatedText = manifestText.replace(Regex("""\s*package="[^"]+""""), "")
                    manifestFile.writeText(updatedText)
                }
            }
            if (namespace == null) {
                namespace = "com.elmostawsaf.${project.name.replace("-", ".")}"
            }
        }
    }
}
