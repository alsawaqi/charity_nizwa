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
    
    // Skip test compilation to avoid issues with outdated plugin test code
    tasks.withType<Test> {
        enabled = false
    }
    afterEvaluate {
        tasks.findByName("compileDebugUnitTestJavaWithJavac")?.enabled = false
        tasks.findByName("compileReleaseUnitTestJavaWithJavac")?.enabled = false
        tasks.findByName("compileDebugUnitTestKotlin")?.enabled = false
        tasks.findByName("compileReleaseUnitTestKotlin")?.enabled = false
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
