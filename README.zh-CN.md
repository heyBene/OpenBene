# OpenBene

<p align="center">
  <img alt="Python Version" src="https://img.shields.io/badge/python-3.8%2B-blue">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-green">
  <a href="https://github.com/HeyBene/OpenBene/discussions">
    <img alt="GitHub Discussions" src="https://img.shields.io/github/discussions/HeyBene/OpenBene">
  </a>
</p>

<p align="center"><strong>语言：</strong> <a href="README.md">English</a> · <strong>简体中文</strong></p>

<p align="center">
  <a href="#概览"><strong>概览</strong></a> ·
  <a href="#新手教程"><strong>新手教程</strong></a> ·
  <a href="demos/README.md"><strong>Demos</strong></a> ·
  <a href="docs/guides/README.md"><strong>教程与文档</strong></a>
</p>

<p align="center"><strong>Phone as Body, PC as Brain</strong> —— 面向 OpenBot 机器人工作流的公共平台层工具库。</p>

## 概览

OpenBene 把手机、电脑、OpenBot 底盘和多种 App 放进同一套可运行的工作流，主要提供：

| 方向 | 能做什么 | 入口 |
| --- | --- | --- |
| 新手入门 | 用官方 OpenBot App 从开箱、充电、连接做到手柄遥控 | [新手教程](docs/getting-started.zh-CN.md) |
| 手机遥控与 App | 手柄遥控、手机端控制、机器人端 App、全屏跟随拍摄 | [Demos](demos/README.md) |
| Python 控制 | 通过手机连接底盘，读取传感器、显示画面并录制数据 | [Python SDK](openbene_sdk/README.md) |
| 数据传输 | WebSocket 控制链路，以及面向高频 RGB、深度和位姿的 Zenoh 传输 | [Zenoh 采集](demos/05-zenoh-capture/2-app/) |
| 室内导航 | Android 地图版、Android 节点链版和 iOS ARKit 锚点版 | [AR 室内导航](demos/06-indoor-nav/2-app/README.md) |
| 底盘固件 | OpenBot 固件基线，驱动电机、传感器和 BLE / USB 通信 | [openbot/](openbot/) |

## 新手教程

第一次拿到车，先看 **[《OpenBene 新手入门教程》](docs/getting-started.zh-CN.md)**。

教程使用官方 OpenBot App，Android 和 iOS 都适用；中文页面顶部可以切换到英文。它会带你完成：

1. 开箱清点和电池充电
2. 确认或重烧官方固件
3. 安装官方 OpenBot App，并用 USB 或蓝牙连接手机和小车
4. 架空车轮测试前进、后退和停止
5. 配对游戏手柄并开始遥控

如果已经装好官方 App，也可以直接看更详细的 [官方 App 六步图文教程](demos/01-gamepad/3-docs/README.md) 或 [准备清单](demos/01-gamepad/1-setup/README.md)。

## Demos

想直接跑一个现成的 Demo，从下表按用途选。所有 Demo 的启动方式、平台要求和目录说明见 **[demos/README.md](demos/README.md)**。

| Demo | 你会得到什么 | 平台 | 教程 / 代码 |
| --- | --- | --- | --- |
| 手柄遥控 | 手柄连接手机，手动驾驶并查看车头视角 | Android / iOS（官方 App） | [教程](demos/01-gamepad/3-docs/README.md) |
| 手机控制 App | 手机连小车、推流、控制并读取传感器 | Flutter | [代码与说明](demos/02-mobile-control/2-app/README.md) |
| 机器人端 App | Drive / Auto / Track 三种模式，带 HUD 和录制 | Flutter | [代码与说明](demos/03-robot-app/2-app/README.md) |
| 纯净跟随拍摄版 | 横屏全屏跟人 / 狗 / 猫，无框无 HUD | iOS 16+ / Android 11+ | [iOS](demos/04-follow-cam/2-app/README.md) · [Android](demos/04-follow-cam/2-app/android/README.md) |
| Zenoh 数据采集 | 把手机 RGB、深度和位姿推到电脑预览并录制为 MCAP | Android / iOS + PC | [Android](demos/05-zenoh-capture/2-app/android/README.md) · [iOS](demos/05-zenoh-capture/2-app/ios/README.md) |
| AR 室内导航 | 地图规划、节点链重放、ARKit 锚点三种走法 | Android / iOS | [说明](demos/06-indoor-nav/2-app/README.md) |
| 统一 Flutter App | 集成驾驶、80 类跟随、AR 导航与 Zenoh 中枢 | Flutter (Android / iOS) | [app/](app/README.md) |
| 目标寻人 / PhotoBot / 3DGS | 分类寻人跟随、智能连拍与 3DGS 扫描 | Android / Python | [Demos 索引](demos/README.md) |

所有 App 的逐项教程和按目标选择的路线见 **[教程索引](docs/guides/README.md)**。

## 应用展示

<p align="center">
  <img alt="OpenBene 应用展示" src="docs/showcase/robot_app-showcase.svg" width="100%">
</p>

这张预览展示了位于 `demos/03-robot-app/2-app/` 的机器人端 App：

- 连接状态与 `Server Address`
- 实时 `Camera Preview`
- `Sensor Data`：`Frames Sent`、`Sensor Updates`、`Battery Level`、`Accelerometer`、`Gyroscope`
- WebSocket、UDP 自动发现以及 BLE / USB 控制链路

## AR 室内导航

`demos/06-indoor-nav/2-app/` 里有三个手机端 Demo，目标是让 OpenBot 底盘开到楼内固定位置。三者共用同一份楼层地图、同一套可打印锚点和同一套 BLE 协议，区别在于手机如何定位。

| 版本 | 位置 | 导航方式 | 技术栈 |
| --- | --- | --- | --- |
| 地图版 | `demos/06-indoor-nav/2-app/android/` | 导入楼层地图 JSON，选择房间，用 Dijkstra 规划，每次识别到锚点就修正漂移 | Kotlin、ARCore、ML Kit |
| 节点链版 | `demos/06-indoor-nav/2-app/android-arindoornav/` | 现场记录一条节点链再重放；单锚点加 VIO，不需要地图 | Kotlin、ARCore、Flutter 外壳 |
| iOS 版 | `demos/06-indoor-nav/2-app/ios/` | 使用相同的地图格式和路线规划，支持 ARKit 图像锚点及跟随模式 | Swift、ARKit、OpenBotNavKit |

公共资源位于 `demos/06-indoor-nav/2-app/shared/`，包括 Demo 楼层地图、4 张可打印的 200 mm 锚点，以及 `navcore`：路由、位姿估计、执行状态机、跟随与仿真的 Python 参考实现。

地图格式、锚点约定和分平台构建说明见 [demos/06-indoor-nav/2-app/README.md](demos/06-indoor-nav/2-app/README.md)。

## Zenoh 传输（预览）

Zenoh 是面向高频机器人数据的第二条数据面。WebSocket 链路保持可用；Zenoh 把同一时刻的 RGB、深度、置信度、位姿和元数据装进一条消息，并把整段会话录为 MCAP。

<p align="center">
  <img alt="OpenBene Zenoh 控制台" src="docs/showcase/zenoh-console.svg" width="100%">
</p>

| 组成 | 位置 | 技术栈 |
| --- | --- | --- |
| Android SDK 与验证 App | `demos/05-zenoh-capture/2-app/android/` | Kotlin、官方 `zenoh-kotlin-android` 1.10.2 JNI、Android 11+ |
| iOS SDK 与验证 App | `demos/05-zenoh-capture/2-app/ios/` | Swift Package、SwiftUI、`zenoh-pico` 1.1.0、iOS 16+ |
| PC 控制台 | `demos/05-zenoh-capture/2-app/ios/pc` | Python 3.10+、`eclipse-zenoh`、MCAP |

两端使用相同的 key 和二进制帧，所以一套控制台能同时接收 Android 手机和 iPhone：

```text
openbene/{robot}/cmd        PC -> 手机   drive / stop
openbene/{robot}/status     手机 -> PC   在线状态，2 秒心跳
openbene/{robot}/sensors    手机 -> PC   加速度、陀螺仪、电量
openbene/{robot}/telemetry  手机 -> PC   电压、轮速、声呐
openbene/{robot}/video      手机 -> PC   ZFRM：20 字节头 + JPEG
openbene/{robot}/frame      手机 -> PC   ZPKD：RGB + 深度 + 置信度 + 位姿 + 元数据
openbene/{robot}/session    手机 -> PC   录制开始 / 停止
```

在手机端安装验证 App，然后填入控制台打印的 PC 地址（例如 `10.160.3.246:7447`）。PC 端用一条命令启动 router、控制台和预览页：

```powershell
demos/05-zenoh-capture/2-app/ios\scripts\run-pc.cmd
```

```bash
python demos/05-zenoh-capture/2-app/ios/scripts/run_pc.py
```

控制台地址为 <http://127.0.0.1:8080/>，可以：

- 按到达帧率实时查看 RGB，并在旁边查看深度和置信度平面
- 查看 `FPS`、`MB/s`、已收帧数和 `frame_id` 跳号
- 用 `W A S D` 控制前后左右、`Q E` 走弧线、`Space` 停车；屏幕方向键和速度 / 转向滑杆等价
- 点击 `Start` / `Stop` 录制，把 MCAP 和 `*.mcap.meta.json` 摘要写入 `demos/05-zenoh-capture/2-app/ios/runs`

如果要并入 Flutter App，可用 platform channel 包装原生传输：命令走 `MethodChannel`，画面走 `EventChannel`。

## 快速开始：Python SDK

上面的新手教程是官方 App 路线。如果你要用 Python 控制小车，需要改用 `demos/02-mobile-control/2-app/` 里的手机端控制 App。

开始之前确认：

- Python `3.8+`
- 手机和电脑位于同一局域网
- 手机 App 已显示 `Waiting for PC...`
- 手机 App 已显示有效的 `Server Address`

### 1. 准备手机 App

从源码构建时，手机端控制 App 位于 `demos/02-mobile-control/2-app/`，机器人端 App 位于 `demos/03-robot-app/2-app/`。

如果发布版本附带 Android 构建，可先看 [demos/02-mobile-control/2-app/releases/README.md](demos/02-mobile-control/2-app/releases/README.md)。

注意：

- 始终使用 App 界面显示的 Server Address。
- iOS 需要开启 Local Network 权限。

### 2. 安装 Python SDK

```bash
cd openbene_sdk
pip install -e .
```

### 3. 运行完整 Demo

```bash
cd openbene_sdk/examples
python full_demo.py
```

它会依次演示手动输入手机 IP、自动发现、运动控制、视频预览、传感器读取和数据记录。

### 4. 运行基础示例

```bash
python basic_control.py
python interactive_control.py
python video_display.py
python video_recording_demo.py
python data_collection.py
python test_udp_discovery.py
python diagnose.py <phone_ip>
```

Windows 下通过 BLE 手动控制 ESP32 / OpenBot 固件见 [docs/WINDOWS_BLE_CONTROL_RUNBOOK.md](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md)。

### 5. 快速排查

1. 确认手机和电脑在同一网段。
2. 使用 App 显示的 `Server Address`，不要手动猜 IP。
3. Windows 上检查 WebSocket 端口：

```powershell
Test-NetConnection -ComputerName <phone_ip> -Port 8765
```

4. 如果 `PingSucceeded=True` 但 `TcpTestSucceeded=False`，关闭 VPN、代理或 TUN 后重试。
5. iOS 上检查 `Settings -> Privacy & Security -> Local Network -> OpenBene` 是否开启。

## 项目结构

```text
OpenBene/
- app/                     # 统一跨平台 Flutter App
- openbene_sdk/            # PC 端 Python SDK
  - src/                   #   核心 SDK 代码
  - examples/              #   示例脚本
  - tests/                 #   SDK 测试
- openbot/                 # 固件基线（openbot.ino）
- demos/                   # 每个 Demo 一个文件夹
  - 01-gamepad/            #   官方 App，手柄遥控
  - 02-mobile-control/     #   手机桥接，供 Python SDK 控制
  - 03-robot-app/          #   机器人端 / 遥控端 Flutter App
  - 04-follow-cam/         #   纯净跟随拍摄版（iOS / Android）
  - 05-zenoh-capture/      #   Zenoh 传输：Android、iOS、PC 控制台
  - 06-indoor-nav/         #   AR 室内导航 Demo
  - 08-find-follow/        #   目标分类寻找与跟随
  - 09-photo-bot/          #   智能连拍 PhotoBot
  - 11-3dgs-scan/          #   3DGS 场景扫描
                           # 每个 Demo 内：1-setup / 2-app / 3-docs / 4-video
- docs/                    # 仓库级文档、索引与运行手册
```

## 文档

- [新手入门教程](docs/getting-started.zh-CN.md) - 从开箱到用官方 App 手柄遥控
- [官方 App 六步图文教程](demos/01-gamepad/3-docs/README.md) - 每步的详细说明、配图和故障排查
- [Demos 索引](demos/README.md) - 全部可运行 Demo、平台与目录说明
- [教程索引](docs/guides/README.md) - 按目标选择学习路线
- [仓库结构与边界](docs/architecture.md) - 架构约定和新手地图
- [Python SDK](openbene_sdk/README.md) - PC 端控制、传感器、视频与录制
- [Windows BLE 控制流程](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md) - Windows 手动控制链路
- [Zenoh 传输评估与计划](docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md) - 为什么使用 Zenoh、取舍和迁移步骤
- [变更记录](CHANGELOG.md) - 版本变化

## 参与贡献

欢迎提交问题和改进：

- [报告 Bug](https://github.com/HeyBene/OpenBene/issues/new?template=bug_report.yml)
- [功能建议](https://github.com/HeyBene/OpenBene/issues/new?template=feature_request.yml)
- [贡献指南](CONTRIBUTING.md)
- [GitHub Discussions](https://github.com/HeyBene/OpenBene/discussions)

## 致谢

本项目基于 [OpenBot](https://github.com/isl-org/OpenBot) 构建，感谢 Intel ISL 的开源机器人平台。

## 许可证

MIT License。详见 [LICENSE](LICENSE) 与 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。
