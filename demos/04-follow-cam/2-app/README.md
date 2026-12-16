# FollowCam · 纯净跟随拍摄版

> 版本 0.1.0 · iOS 16+ / Android 11+ · 独立 App，不改动 `demos/06-indoor-nav/2-app` 和 `demos/03-robot-app/2-app`

给拍摄用的一版跟随界面：横屏全屏只显示相机画面，**不画跟随框，不显示遥测和按钮**。
点一下屏幕叫出底部控制条，五秒后自动消失。

## 它和另外两个 App 的关系

- 跟随算法直接编译 `demos/06-indoor-nav/2-app/ios/OpenBotNavKit/Sources` 的同一份源码：
  `FollowExecutor`（起步、丢目标停车、急转制动、近处停车）、`PersonTargetTracker`（框关联与平滑）、
  `ObjectFollowSteering`（差速转向）、`OpenBotProtocol`（底盘指令帧）。
- 检测权重用 `demos/06-indoor-nav/2-app/ios/OpenBotAnchorNav/Resources/Models/yolo11n.mlpackage`，
  也就是 ARIndoorNav 现在用的 YOLO11n；原代码只保留 `person` 类，这一版按设置取
  `person` / `dog` / `cat`。
- 蓝牙链路按 `OpenBotBleLink.swift` 裁剪：同样的 UUID、`c` 指令帧和 250 ms 心跳。

所以它不需要跟着导航功能一起编译，也不会把改动带进原 App。

## 构建

```bash
brew install xcodegen
cd demos/04-follow-cam/2-app
xcodegen generate
open OpenBeneFollowCam.xcodeproj
```

在 Xcode 里选自己的 Team，真机运行。首次启动允许相机和蓝牙权限。

Android 版在 [`android/`](android/README.md)，用 Camera2 + TFLite（SSD MobileNet）实现同样的交互：

```bash
cd demos/04-follow-cam/2-app/android
./gradlew assembleDebug
# Windows: .\gradlew.bat assembleDebug
```

APK 输出在 `android/app/build/outputs/apk/debug/app-debug.apk`，或直接用 Android Studio
打开 `android/` 运行。首次启动允许相机和蓝牙（附近的设备）权限。

## 用法

1. 手机横着固定在车头，和 V3 的机位一致：离地 10–15 cm，镜头略向下压。
2. 打开 App。它会自动扫描并连接名字里带 `OpenBot` / `RTR_520` 的底盘。
3. 点一下屏幕，底部出现控制条：选 **人 / 狗 / 猫**，再点 **开始**。
4. 三秒倒计时后开始跟随；控制条五秒后自动收起，画面恢复干净。
5. 要停车，点一下屏幕，再点 **停止**。切到后台或相机中断会自动停车。

## 拍摄时要注意

- 只有 iPhone 12 Pro 及以上的 LiDAR 机型能测距离，`距离停车` 才生效；其它机型会连续跟随，
  靠手动停车。设置页会显示当前是否支持。
- Android 版没有场景深度，同样连续跟随、靠手动停车；检测模型是随 App 打包的 SSD MobileNet
  300（人 / 狗 / 猫），与 iOS 版共用同一套跟随内核逻辑和蓝牙协议。
- 画面里没有框，是因为程序不绘制它；跟随仍依赖检测结果。
- 取景是全屏裁切，横屏时上下会有少量裁边。
- 如果车往反方向转，打开设置里的「左右反向」；那是横竖屏映射反了，不是算法问题。
- YOLO11n 权重沿用上游许可（AGPL-3.0），说明见
  `demos/06-indoor-nav/2-app/ios/OpenBotAnchorNav/Resources/Models/README.md`。

