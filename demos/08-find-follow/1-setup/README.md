# 08 寻找与跟随 · 准备

[准备](../1-setup/README.md) · [运行](../2-app/README.md) · [文档](../3-docs/README.md)

本版共用 04 Android 工程，增加参考图识别与类别确认。需要 Android 11 及以上手机、OpenBot 底盘，以及一张主体清楚的人、猫或狗照片。硬件连接沿用 [04 安装说明](../../04-follow-cam/1-setup/README.md)。

电脑安装 JDK 17、Android SDK Platform 35 和 platform-tools。设置 ANDROID_HOME，或在 04 Android 工程的 local.properties 中设置 sdk.dir。将 adb 加入 PATH，手机启用 USB 调试。

在仓库根目录运行以下 PowerShell 命令。首次构建需要联网下载 Gradle 和依赖，模型已在 04 assets 中。

```powershell
Push-Location demos/04-follow-cam/2-app/android
try {
    .\gradlew.bat assembleDebug testDebugUnitTest "-PcameraDemo=08"
    if ($LASTEXITCODE -ne 0) { throw "构建或测试失败" }
    adb install -r app/build/outputs/apk/debug/app-debug.apk
    if ($LASTEXITCODE -ne 0) { throw "安装失败" }
} finally {
    Pop-Location
}
```

手机桌面应用名为 FindFollow，包名为 io.openbene.followcam.demo08，可与 04 共存。相机和蓝牙权限在首次打开时授权，相册使用系统文档选择器。

先架空车轮确认方向和停止有效，再在空旷地面低速测试。本版沿用 04 的运动控制，没有实测距离停车，操作者需随时手动停止。
