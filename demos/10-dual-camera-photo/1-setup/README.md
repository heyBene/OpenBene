# 10 双机位拍照准备

准备两部 Android 11+ 手机、同一个可信 Wi-Fi 和两个固定机位。首版不控制底盘，也不需要 PC router。电脑构建环境沿用 [09 准备说明](../../09-photo-bot/1-setup/README.md)。

在仓库根目录运行 PowerShell，分别连接两部手机安装，或使用 adb -s 指定设备。

```powershell
Push-Location demos/04-follow-cam/2-app/android
try {
    .\gradlew.bat assembleDebug testDebugUnitTest "-PcameraDemo=10"
    if ($LASTEXITCODE -ne 0) { throw "构建或测试失败" }
    adb install -r app/build/outputs/apk/debug/app-debug.apk
    if ($LASTEXITCODE -ne 0) { throw "安装失败" }
} finally { Pop-Location }
```

应用名 DualPhoto，包名 io.openbene.followcam.demo10。两机授予相机权限。在副机 Wi-Fi 设置中找到局域网 IPv4，确保路由器允许客户端互访及 TCP 39810。访客 Wi-Fi 和开启 AP 隔离的网络可能无法配对。

六位码用于避免误配，不提供加密认证。仅在可信局域网使用。本版选择标准 TCP socket，采用设计稿中的直连路线，减少首版对 Zenoh router 与额外依赖的要求。

[运行](../2-app/README.md) · [实现与验收](../3-docs/README.md)
