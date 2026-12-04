# OpenBene

<p align="center">
  <img alt="Python Version" src="https://img.shields.io/badge/python-3.8%2B-blue">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-green">
</p>

<p align="center"><strong>语言 / Languages:</strong> <a href="README.md">English</a> | 简体中文</p>

<p align="center">
  <a href="docs/demos.md"><strong>Demo 入口</strong></a> ·
  <a href="docs/guides/">教程</a> ·
  <a href="docs/showcase/video-shooting-plan.zh-CN.md">拍摄计划</a>
</p>

<p align="center"><strong>Phone as Body, PC as Brain</strong> - 面向 OpenBot 机器人工作流的公共平台层工具库。</p>

> 范围说明：
> `OpenBene` 是公开的平台层仓库。
> ROS2、建图、定位和其他内部 mobility 内容会在整理后按需下放。
> 参见 [docs/OPENBENE_SCOPE.md](docs/OPENBENE_SCOPE.md)。

## 概览

OpenBene 主要提供这些能力：

- 机器人控制用 Python SDK
- OpenBot 风格手机端工作流
- WebSocket 连接与自动发现
- 视频、传感器和录制支持
- 面向 ESP32 / OpenBot 的 BLE 手动控制工具
- Zenoh 传输预览：Android / iOS SDK 与 PC 控制台，面向高频画面、深度与位姿
- Android / iOS 的 AR 室内导航 Demo
- OpenBot 底盘的固件基线

## Demo 入口

想直接跑起来，从这里进。每个 Demo 都链到代码和教程；启动命令和平台要求在
**[docs/demos.md](docs/demos.md)** 里。

| Demo | 你能看到什么 | 平台 | 代码 |
| --- | --- | --- | --- |
| 手柄遥控 | 手柄直连手机，手动开小车，车头第一视角 | Android APK | [教程](docs/guides/openbot-app-beginner-guide.zh-CN.md) |
| 手机控制 App | 手机连小车、推流、看传感器 | Flutter | [apps/mobile-control/](apps/mobile-control/README.md) |
| 机器人端 App | Drive / Auto / Track 三种模式，带 HUD 和录制 | Flutter | [apps/robot-app/](apps/robot-app/README.md) |
| 纯净跟随拍摄版 | 横屏全屏跟人 / 狗 / 猫，无框无 HUD | iOS 16+ | [apps/follow-cam/](apps/follow-cam/README.md) |
| Zenoh 数据采集 | 手机画面与深度推到电脑实时预览并落盘 | Android / iOS + PC | [apps/zenoh-android/](apps/zenoh-android/README.md)、[apps/zenoh-ios/](apps/zenoh-ios/README.md) |
| AR 室内导航 | 地图规划、节点链重放、ARKit 锚点 | Android / iOS | [apps/indoor-nav/](apps/indoor-nav/README.md) |
| 语音控制（暂停） | PC 侧语音到指令原型，识别还没接 | Python | [apps/voice-control/](apps/voice-control/README.md) |

所有 App 的逐按钮教程：[docs/guides/](docs/guides/)。

## 应用展示

<p align="center">
  <img alt="OpenBene 应用展示" src="docs/showcase/robot_app-showcase.svg" width="100%">
</p>

这张预览展示了已经导入到 `apps/robot-app/` 的机器人侧界面：

- 连接状态与 `Server Address`
- 实时 `Camera Preview`
- `Sensor Data`，包括 `Frames Sent`、`Sensor Updates`、`Battery Level`、`Accelerometer` 和 `Gyroscope`
- WebSocket、UDP 自动发现，以及 BLE / USB 控制链路

## AR 室内导航

`apps/indoor-nav/` 里是三个手机端 Demo，让 OpenBot 底盘自主开到楼内的固定目的地。
它们共用同一份楼层地图、同一套打印锚点和同一套 BLE 协议，区别只在手机如何定位。

| 版本 | 位置 | 导航方式 | 技术栈 |
| --- | --- | --- | --- |
| 地图版 | `apps/indoor-nav/android/` | 导入楼层地图 JSON，选房间，Dijkstra 规划，每次识别到锚点就修正漂移 | Kotlin、ARCore、ML Kit |
| 节点链版 | `apps/indoor-nav/android-arindoornav/` | 现场采集一条节点链后复现，单锚点加 VIO，不需要地图 | Kotlin、ARCore、Flutter 外壳 |
| iOS 版 | `apps/indoor-nav/ios/` | 同样的地图格式与路线规划，ARKit 图像锚点，另有跟随模式 | Swift、ARKit、OpenBotNavKit |

公共资源在 `apps/indoor-nav/shared/`：Demo 楼层地图、4 张可打印的 200 mm 锚点，
以及 `navcore`——路由、位姿估计、执行状态机、跟随和仿真的 Python 参考实现。

地图格式、锚点约定和分平台构建说明见 [apps/indoor-nav/README.md](apps/indoor-nav/README.md)。

## Zenoh 传输（预览）

第二条面向高频机器人数据的数据面。上面的 WebSocket 链路原样保留，Zenoh 负责把同一时刻的
RGB、深度、置信度、位姿和元数据装进一条消息，并把整段会话录成 MCAP。

<p align="center">
  <img alt="OpenBene Zenoh 控制台" src="docs/showcase/zenoh-console.svg" width="100%">
</p>

| 组成 | 位置 | 技术栈 |
| --- | --- | --- |
| Android SDK 与验证 App | `apps/zenoh-android/` | Kotlin + 官方 `zenoh-kotlin-android` 1.10.2 JNI，Android 11+ |
| iOS SDK 与验证 App | `apps/zenoh-ios/` | Swift Package + SwiftUI + `zenoh-pico` 1.1.0，iOS 16+ |
| PC 控制台 | `apps/zenoh-ios/pc` | Python 3.10+、`eclipse-zenoh`、MCAP |

两端的 key 和二进制帧完全一致，一套控制台可以同时收 Android 手机和 iPhone：

```text
openbene/{robot}/cmd        PC -> 手机   drive / stop
openbene/{robot}/status     手机 -> PC   在线状态，2 秒心跳
openbene/{robot}/sensors    手机 -> PC   加速度、陀螺仪、电量
openbene/{robot}/telemetry  手机 -> PC   电压、轮速、声呐
openbene/{robot}/video      手机 -> PC   ZFRM：20 字节头 + JPEG
openbene/{robot}/frame      手机 -> PC   ZPKD：RGB + 深度 + 置信度 + 位姿 + 元数据
openbene/{robot}/session    手机 -> PC   录制开始 / 停止
```

手机端装好验证 App 后，把控制台打印的地址（例如 `10.160.3.246:7447`）填进 App。
PC 端一条命令同时拉起 router、控制台和预览页：

```powershell
apps/zenoh-ios\scripts\run-pc.cmd
```

```bash
python apps/zenoh-ios/scripts/run_pc.py
```

控制台在 <http://127.0.0.1:8080/>，可以看和做这些事：

- RGB 按到达帧率实时预览，旁边是深度和置信度平面
- `帧率`、`带宽`、已收帧数和 `frame_id` 跳号，链路质量一眼可见
- `W A S D` 控制前后左右，`Q E` 走弧线，`空格` 停车；屏幕上的方向键和速度 / 转向滑杆等价
- `开始录制` / `停止录制` 写出 MCAP 和 `*.mcap.meta.json` 汇总，文件在 `apps/zenoh-ios/runs`

要并进 Flutter App，用 platform channel 把原生传输包一层：命令走 `MethodChannel`，
画面走 `EventChannel`。

## 从这里开始

- PC 端 Python 控制：[openbene_sdk/README.md](openbene_sdk/README.md)
- 手机端 UI：[apps/mobile-control/README.md](apps/mobile-control/README.md)
- 导入的机器人 App：[apps/robot-app/README.md](apps/robot-app/README.md)
- AR 室内导航：[apps/indoor-nav/README.md](apps/indoor-nav/README.md)
- OpenBot App 新手图文教程（AI 阅读版）：[docs/guides/openbot-app-beginner-guide.zh-CN.md](docs/guides/openbot-app-beginner-guide.zh-CN.md)
- 全部 App 教程（AI 阅读版）：[docs/guides/README.md](docs/guides/README.md)
- 仓库地图与边界：[docs/architecture.md](docs/architecture.md)

## 工作区分层

- 主线公开内容：`openbene_sdk/`、`apps/`、`openbot/`、`docs/`
- 应用目录：`apps/`，放置所有可运行的 App 与传输原型（Flutter、Kotlin、Swift）
- 辅助本地工作区：`openbene_mobility/`、`openbene_local/`

## 结构图

```text
OpenBene/
- openbene_sdk/            # PC 端 Python SDK
- openbot/                 # 固件基线
- apps/                    # 所有 App 与传输原型
  - mobile-control/        #   Flutter 手机端 App（WebSocket 控制）
  - robot-app/             #   机器人侧 Flutter App
  - indoor-nav/            #   AR 室内导航 Demo
    - android/             #     Android + ARCore，地图规划
    - android-arindoornav/ #     Android 节点链版本
    - ios/                 #     iOS + ARKit，OpenBotNavKit
    - shared/              #     地图、可打印锚点、navcore 参考实现
    - docs/                #     Demo 专属说明
  - zenoh-android/         #   Zenoh 传输 SDK、Android 验证 App
  - zenoh-ios/             #   Zenoh 传输 SDK、iOS 验证 App、PC 控制台
- docs/                    # 仓库级文档与运行手册
```

## 文档

- [docs/architecture.md](docs/architecture.md) - 架构与新手入口
- [docs/demos.md](docs/demos.md) - 可直接运行的 Demo 清单、启动命令与平台要求
- [openbene_sdk/README.md](openbene_sdk/README.md) - SDK 文档
- [apps/robot-app/README.md](apps/robot-app/README.md) - 导入的机器人 App 文档
- [apps/mobile-control/releases/README.md](apps/mobile-control/releases/README.md) - Android 版本与发布说明
- [docs/WINDOWS_BLE_CONTROL_RUNBOOK.md](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md) - Windows BLE 控制流程
- [docs/OPENBENE_SCOPE.md](docs/OPENBENE_SCOPE.md) - 公共范围边界
- [apps/zenoh-android/README.md](apps/zenoh-android/README.md) - Android Zenoh SDK、验证 App 与 Windows 启动脚本
- [apps/zenoh-ios/README.md](apps/zenoh-ios/README.md) - iOS Zenoh SDK、验证 App 与 PC 控制台
- [docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md](docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md) - 为什么换、利弊与迁移步骤
- [apps/indoor-nav/README.md](apps/indoor-nav/README.md) - Android / iOS AR 室内导航 Demo
- [apps/follow-cam/README.md](apps/follow-cam/README.md) - 纯净跟随拍摄版（iOS），画面无框无 HUD
- [docs/guides/openbot-app-beginner-guide.zh-CN.md](docs/guides/openbot-app-beginner-guide.zh-CN.md) - OpenBot App 按钮逐个讲解，AI 阅读版
- [docs/guides/](docs/guides/) - 每个 App 与 Demo 的教程索引，AI 阅读版
- [docs/showcase/video-shooting-plan.zh-CN.md](docs/showcase/video-shooting-plan.zh-CN.md) - 四条展示视频的逐镜拍摄计划
- [apps/voice-control/README.md](apps/voice-control/README.md) - 独立的 PC 端语音控制项目
- [docs/product/](docs/product/) - RTR 产品简报、产品定位与车队路线图
- [docs/BRANCH_CONSOLIDATION_PLAN.md](docs/BRANCH_CONSOLIDATION_PLAN.md) - 分支如何合并成现在这套结构
- [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) - 兼容指路页

## 许可证

MIT License。详见 [LICENSE](LICENSE)。
