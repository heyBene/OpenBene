# Demos

> 这里是可以直接跑起来的 Demo 入口。每个 Demo 都标了平台、代码位置、教程和启动方式。
> 第一次接触，先看 [新手从这里开始](guides/README.md)，按"你想做什么"选一条路线。
> 拍展示视频的分镜与素材要求见 [showcase/video-shooting-plan.zh-CN.md](showcase/video-shooting-plan.zh-CN.md)。

## 一览

| Demo | 你能看到什么 | 平台 | 代码 | 教程 |
| --- | --- | --- | --- | --- |
| 手柄遥控 | 手柄直连手机，手动开小车，车头第一视角 | Android（APK） | 独立 APK `org.openbot.app.robot` | [教程](guides/openbot-app-beginner-guide.zh-CN.md) |
| 手机控制 App | 手机连小车、推流、看传感器 | Flutter（Android / iOS） | [`apps/mobile-control/`](../apps/mobile-control/README.md) | [教程](guides/mobile-control-guide.zh-CN.md) |
| 机器人端 App | Drive / Auto / Track 三种模式，带 HUD 和录制 | Flutter（Android / iOS） | [`apps/robot-app/`](../apps/robot-app/README.md) | [教程](guides/robot-app-guide.zh-CN.md) |
| 纯净跟随拍摄版 | 横屏全屏只显示相机，跟人 / 狗 / 猫，无框无 HUD | iOS 16+ | [`apps/follow-cam/`](../apps/follow-cam/README.md) | [教程](guides/follow-cam-guide.zh-CN.md) |
| Zenoh 数据采集 | 手机采集画面与深度，推到电脑实时预览并落盘 | Android / iOS + PC | [`apps/zenoh-android/`](../apps/zenoh-android/README.md) · [`apps/zenoh-ios/`](../apps/zenoh-ios/README.md) | [Android](guides/zenoh-android-guide.zh-CN.md) · [iOS](guides/zenoh-ios-guide.zh-CN.md) |
| AR 室内导航（地图版） | 导入楼层地图，选房间，自主开到目的地 | Android + ARCore | [`apps/indoor-nav/android/`](../apps/indoor-nav/android/) | [教程](guides/indoor-nav-android-guide.zh-CN.md) |
| AR 节点链导航 | 现场录一条节点链，原路重放 | Android + ARCore | [`apps/indoor-nav/android-arindoornav/`](../apps/indoor-nav/android-arindoornav/) | [教程](guides/indoor-nav-android-arindoornav-guide.zh-CN.md) |
| AR 锚点导航（iOS） | ARKit 锚点定位、航线规划、跟随模式 | iOS + ARKit | [`apps/indoor-nav/ios/`](../apps/indoor-nav/ios/) | [教程](guides/indoor-nav-ios-guide.zh-CN.md) |
| 语音控制（暂停） | PC 侧语音到指令的原型，识别模块未实现 | Python（PC） | [`apps/voice-control/`](../apps/voice-control/README.md) | [架构](../apps/voice-control/docs/architecture.md) |

## 1. 手柄遥控

装机顺序最容易踩坑的是通道：手柄走蓝牙连手机，底盘走 USB 连手机，两条互不占用。

1. 安装 `v0.9.0-PWM.1` APK。
2. 手柄在系统蓝牙里配对。
3. USB 线把手机和底盘连起来，波特率 115200。
4. 先「控制器映射」确认按键，再进「自由漫游」。

逐按钮说明见 [OpenBot App 教程](guides/openbot-app-beginner-guide.zh-CN.md)。

## 2. 手机控制 App

```bash
cd apps/mobile-control
flutter run
```

## 3. 机器人端 App

```bash
cd apps/robot-app
flutter run
```

装在车上选 **Robot**，另一台手机或平板选 **Controller**。三种模式在相机页顶部切换：
DRIVE 手动、AUTO 自动驾驶、TRACK 选目标跟随。

## 4. 纯净跟随拍摄版（FollowCam）

需要 macOS + Xcode，手机要 iOS 16 及以上；LiDAR 机型（iPhone 12 Pro 起）才有「保持距离自动停」。

```bash
brew install xcodegen
cd apps/follow-cam
xcodegen generate
open OpenBeneFollowCam.xcodeproj
```

横屏装在车头，点屏幕选人 / 狗 / 猫，点开始，等控制条自动收起。画面里没有框，可以直接录屏当素材。

## 5. Zenoh 数据采集

电脑端一条命令拉起路由和网页控制台：

```bat
apps\zenoh-ios\scripts\run-pc.cmd
```

手机端装 [zenoh-android](../apps/zenoh-android/README.md) 或 [zenoh-ios](../apps/zenoh-ios/README.md)，
连同一个网段后开采集；网页里能看 RGB、帧率、带宽，点录制会写 MCAP。

## 6. AR 室内导航

三个版本共用一份楼层地图和一套打印锚点，区别只在手机怎么定位：

- [地图版（Android）](guides/indoor-nav-android-guide.zh-CN.md)：导入地图 JSON，选房间规划路线。
- [节点链（Android）](guides/indoor-nav-android-arindoornav-guide.zh-CN.md)：现场录节点，原路重放。
- [锚点版（iOS）](guides/indoor-nav-ios-guide.zh-CN.md)：ARKit 图像锚点 + 航线规划，带跟随模式。

打印锚点和地图在 [`apps/indoor-nav/shared/`](../apps/indoor-nav/shared/)。

## 7. 语音控制（暂停）

[apps/voice-control](../apps/voice-control/README.md) 是 PC 侧原型：指令映射、安全层、驱动桥接和干跑都完成了，
语音识别还没接。展示视频的语音片段暂时用第三方 App 拍。

