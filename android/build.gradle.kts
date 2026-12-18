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

    // android_alarm_manager_plus 5.1.2 declares appcompat only for its build
    // script and never references AppCompat classes. Excluding the unused
    // dependency keeps the APK smaller and allows offline builds when the
    // AndroidX artifact is not already in the Gradle cache.
    if (project.name == "android_alarm_manager_plus") {
        project.configurations.configureEach {
            exclude(group = "androidx.appcompat", module = "appcompat")
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
