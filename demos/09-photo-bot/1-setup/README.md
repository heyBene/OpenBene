# 09 PhotoBot 准备

本版使用固定机位合影，手机可固定在 OpenBot 支架上，底盘保持静止。需要 Android 11+ 手机、JDK 17、Android SDK 35 和 platform-tools。相机与检测模型共用 [04 FollowCam](../../04-follow-cam/2-app/android/README.md)，无需下载新模型。

设置 ANDROID_HOME 或在 04 Android 工程 local.properties 配置 sdk.dir，将 adb 加入 PATH。手机开启 USB 调试。在仓库根目录执行 PowerShell。

```powershell
Push-Location demos/04-follow-cam/2-app/android
try {
    .\gradlew.bat assembleDebug testDebugUnitTest "-PcameraDemo=09"
    if ($LASTEXITCODE -ne 0) { throw "构建或测试失败" }
    adb install -r app/build/outputs/apk/debug/app-debug.apk
    if ($LASTEXITCODE -ne 0) { throw "安装失败" }
} finally { Pop-Location }
```

首次构建需联网下载依赖。应用名 PhotoBot，包名 io.openbene.followcam.demo09，可与 04、08 共存。仅需相机权限，不需要 BLE 或相册读取权限。

[运行](../2-app/README.md) · [实现与验收](../3-docs/README.md)
