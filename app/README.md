# OpenBene App（统一跨平台 Flutter 客户端）

将原本分散在多个 Demo 中的已验证能力整合为单一 **Android (API 30+) / iOS (iOS 16+)** Flutter 项目：

- **纯 Zenoh 传输与控制**（不再保留 WebSocket / UDP 发现）：与 `demos/05-zenoh-capture/2-app/ios/pc/openbene_receiver` 完全线级兼容（`openbene/{robot_id}/{cmd,status,sensors,telemetry,video,frame,session}`、`ZPKD`、`ZFRM`）。
- **统一底盘仲裁（BLE + Android USB 串口）**：所有模式共享唯一 `ChassisController`；切换模式/切后台/1.5 s 超时/碰撞立即停机。**已完全移除声呐轮询与声呐避障逻辑**（Zenoh 遥测字段 `sonar_cm` 固定发 `null` 以兼容现有 PC 接收端）。
- **四大工作台**：
  1. **驾驶 (`Drive`)**：物理手柄（Android `InputDevice` / iOS `GCController`）、虚拟双摇杆、WASD/QE 触控方向键与蓝牙键盘。
  2. **跟随 (`Follow`)**：移植自 `OpenBotNavKit`（目标关联、水平平滑、速度前馈、弧线差速、急转制动、倒计时启动与多项可选安全门槛）；支持 **COCO 全部 80 类目标**（常用目标快捷切换 + 中英文/别名搜索）与一键进入横屏 **纯净拍摄** 模式。
     - **分层距离控制**：iOS LiDAR 机型支持真实深度测距停车（`sceneDepth` 9×9 ROI + IQR 抗噪）；Android 与非 LiDAR iOS 提供「视觉框高保持」与「连续跟随」切换。
  3. **导航 (`Navigate`)**：AR 室内锚点导航（兼容 `demo_floor.json` 与 4 张 200 mm 贴纸、Dijkstra 规划、ARCore/ARKit 图像锚点 + Android 二维码备用定位，支持无底盘 Mock 演练）。
  4. **设备与传输 (`Hub`)**：底盘 BLE/USB 连接、电压/轮速/碰撞遥测、架空电机自检、全局 PWM 校准、Zenoh PC 连接、采集参数、MCAP 录制起止与环回自测。

## 目录结构

```text
app/
  assets/maps/demo_floor.json         # 内置示例楼层地图
  assets/markers/openbene_mk_*.png    # 4 张 200 mm 锚点贴纸
  lib/
    app/                              # 主题与依赖装配
    core/
      chassis/                        # OpenBot 协议、BLE/USB 链路、唯一控车仲裁器
      drive/                          # 手柄桥接、混控算法与手动驾驶状态
      tracking/                       # 跟随状态机、目标关联、转向与分层距离控制
      nav/                            # 地图解析、Dijkstra、位姿估计与导航执行器
      vision/                         # 统一原生相机/AR 桥接与 PlatformView
      zenoh/                          # Zenoh 桥接、遥测与采集控制
    features/
      shell/                          # 顶部常驻状态条/急停 + 4 Tab 导航栏
      drive/                          # 驾驶页
      follow/                         # 跟随页 + 横屏纯净拍摄页
      navigate/                       # AR 室内导航页
      hub/                            # 底盘与 Zenoh 传输中枢
  android/                            # Kotlin 桥接（zenoh-kotlin-android 1.10.2, TFLite, ARCore, ML Kit QR）
  ios/
    LocalPods/COpenBeneZenohBridge/   # 本地 CocoaPod：zenoh-pico 1.1.0 xcframework + C 桥接
    LocalPods/OpenBeneNative/         # 本地 CocoaPod：Zenoh ARKit, GameController, YOLO11n + LiDAR 测距, ARKit 导航
```

## 测试与分析

```powershell
cd app
flutter pub get
flutter test
flutter analyze
```

## Android 构建

要求：JDK 17、Android SDK 35、minSdk 30。

```powershell
cd app
flutter build apk --debug
```

如果本机 Maven Central TLS 握手异常，可先把 Zenoh 四个 artifact 下载到本地 Maven 目录，再通过 Gradle 属性注入：

```powershell
flutter build apk --debug --android-project-arg openBeneMavenRepo=C:/obz-m2
```

## iOS 构建（在 macOS 上执行）

要求：macOS、Xcode 15+、CocoaPods、iOS 16+ 真机（LiDAR 测距需 iPhone 12 Pro 及以上）。

```bash
cd app
flutter pub get
cd ios
pod install
cd ..
flutter build ios --release
```

> 建议日常真机联调使用 **Release** 模式，否则 iOS ARKit 帧编码与 CoreML 推理耗时在 Debug 下会明显升高。

## 配合 PC 端控制台使用

沿用仓库现有 PC 端（无需改动）：

```powershell
demos/05-zenoh-capture/2-app/ios\scripts\run-pc.cmd
```

在 App 的「设备与传输」页填入控制台打印的 `<PC_IP>:7447` 与 `Robot ID`（默认 `rtr520`），点击「连接 PC」。
