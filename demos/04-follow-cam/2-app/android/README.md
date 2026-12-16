# FollowCam Android · 极简跟随拍摄版

> 版本 0.1.0 · Android 11+（minSdk 30）· 横屏单页，和 iOS 版同一套拍摄交互

全屏只显示相机画面，点一下屏幕底部出现控制条，5 秒后自动收起。
可跟随 **人 / 狗 / 猫**，三秒倒计时后开始，丢目标、切后台、相机中断或蓝牙断开都会停车。

## 和 iOS 版的关系

- 跟随内核按 `Sources/FollowSession.swift` 和
  `demos/06-indoor-nav/2-app/ios/OpenBotNavKit/Sources/OpenBotNavKit/Nav`
  里的 `FollowExecutor` / `PersonTargetTracker` / `ObjectFollowSteering` 逐条移植，
  状态机、阈值、倒计时、反向等待和急转策略保持一致。
- 蓝牙沿用同一套 UUID、`c<left>,<right>\n` 指令帧和心跳；自动扫描并连接名字里带
  `OpenBot` / `RTR_520` 的底盘。
- 检测模型改为随 App 打包的 **SSD MobileNet v1（COCO，300×300，uint8）**，
  直接复用 `demos/03-robot-app/2-app/android/app/src/main/assets/models/ssd_mobilenet_v1_1_metadata.tflite`。
  它是 TensorFlow 的 COCO 检测模型（Apache-2.0），自带 NMS，输出里取
  `person` / `dog` / `cat` 三类。

## 和 iOS 版不一样的地方

- **没有深度测距。** Camera2 不提供场景深度，这一版等同没有 LiDAR 的 iPhone：
  连续跟随，靠手动停车。跟随内核里保留了距离停车的逻辑，但 Android 上关闭且没有深度输入。
- 检测用 SSD MobileNet 300，不是 YOLO11n；速度更快、精度略低，适合极简版。
  Android 相机跑 CPU TFLite（XNNPACK，4 线程）。
- 只用后置相机，固定横屏。

## 构建

需要 JDK 17 和 Android SDK 35（`local.properties` 里的 `sdk.dir` 指向本机 SDK）。

```bash
cd demos/04-follow-cam/2-app/android
./gradlew assembleDebug
# Windows: .\gradlew.bat assembleDebug
```

APK 输出在 `app/build/outputs/apk/debug/app-debug.apk`，或者直接用 Android Studio
打开 `demos/04-follow-cam/2-app/android` 运行。

```bash
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

首次启动允许相机和蓝牙权限（Android 12+ 为「附近的设备」）。

## 用法

1. 手机横着固定在车头，和 V3 机位一致：离地 10–15 cm，镜头略向下压。
2. 打开 App，自动扫描并连接 OpenBot。
3. 点一下屏幕，底部出现控制条：选 **人 / 狗 / 猫**，再点 **开始**。
4. 三秒倒计时后开始跟随，控制条五秒后自动收起，画面恢复干净。
5. 要停车，点一下屏幕，再点 **停止**。切后台、相机中断、蓝牙断开或碰撞会自动停车。
6. **设置** 里可调前进 PWM、转向 PWM、置信度和「左右反向」；改动会先停车，需要重新点开始。
   设置保存在本机，重启 App 后保留。

## 代码结构

```
app/src/main/java/io/openbene/followcam/
  MainActivity.kt        全屏取景、控制条、设置弹窗、权限与生命周期
  FollowSession.kt       相机/检测/蓝牙的编排、3 秒倒计时、5 秒自动隐藏提示条
  FollowSettings.kt      目标类别、默认值与 SharedPreferences 持久化
  follow/FollowKernel.kt 跟随内核移植（执行器、目标关联、差速转向）
  vision/CameraFeed.kt   Camera2 预览 + YUV_420_888 分析流
  vision/VisionMath.kt   letterbox、屏幕裁切、旋转换算（纯函数）
  vision/Detector.kt     TFLite 推理与 SSD 输出解码
  ble/OpenBotBle.kt      OpenBot BLE 自动连接、写入队列、心跳与看门狗
app/src/main/assets/models/ssd_mobilenet_v1_1_metadata.tflite
```

## 验证

```bash
./gradlew testDebugUnitTest assembleDebug
```

单元测试覆盖跟随内核（倒计时、丢目标停车并恢复、断链停车、转向方向、无深度时禁止前进）、
letterbox/裁切/旋转换算和 BLE 指令分片。

模型说明：`ssd_mobilenet_v1_1_metadata.tflite` 来自本仓库 OpenBot 安卓 App 的打包资源，
是 TensorFlow 在 COCO 上训练的 SSD MobileNet v1 检测模型（Apache-2.0）。
输出的类别编号从 0 开始：`person=0`、`cat=16`、`dog=17`（与上游 labelmap 的
`???` 占位行对应，解码见 `Detector.kt`）。
