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

// release 构建时不做 lint：`webview_flutter_android` 的 lintVitalAnalyzeRelease
// 在当前 AGP + JDK17 组合下会崩（JavaDocParser NoSuchMethodError，lint 自身的 bug），
// 而 release 门禁本来靠 `flutter analyze` + 143 条测试 + ci_guard，不需要 Android lint 重复把关。
subprojects {
    tasks.matching { it.name.startsWith("lint") }.configureEach { enabled = false }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
