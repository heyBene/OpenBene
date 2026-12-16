# Demos

<p align="center"><strong>语言：</strong> <strong>简体中文</strong> · <a href="README.en.md">English</a></p>

<p align="center"><a href="../README.md">主页</a> · <a href="../docs/新手入门教程.md">新手教程</a> · <strong>Demos</strong> · <a href="../docs/guides/README.md">教程索引</a></p>

每个 Demo 一个文件夹，文件夹里固定四层，编号就是顺序：

| 编号 | 放什么 |
| --- | --- |
| `1-setup/` | 开始之前：要什么硬件、装什么软件、给什么权限、大概多久 |
| `2-app/` | 这个 Demo 的代码或安装包 |
| `3-docs/` | 手把手教程、配图、架构说明 |
| `4-video/` | 这条 Demo 的拍摄分镜、机位和口径 |

第一次接触，先看 [docs/guides/README.md](../docs/guides/README.md)，按"你想做什么"选一条路线。

## 全部 Demo

| Demo | 一句话 | 平台 | 准备 | 代码 | 教程 | 拍摄 |
| --- | --- | --- | --- | --- | --- | --- |
| 01 手柄遥控 | 手柄直连手机，手动开小车 | Android / iOS（官方 App） | [1-setup](01-gamepad/1-setup/README.md) | [2-app](01-gamepad/2-app/README.md) | [3-docs](01-gamepad/3-docs/README.md) | [4-video](01-gamepad/4-video/README.md) |
| 02 手机控制 | 手机当桥，电脑用代码开车 | Flutter | [1-setup](02-mobile-control/1-setup/README.md) | [2-app](02-mobile-control/2-app/README.md) | [3-docs](02-mobile-control/3-docs/README.md) | [4-video](02-mobile-control/4-video/README.md) |
| 03 机器人端 | Robot / Controller 双角色，Drive/Auto/Track | Flutter | [1-setup](03-robot-app/1-setup/README.md) | [2-app](03-robot-app/2-app/README.md) | [3-docs](03-robot-app/3-docs/README.md) | [4-video](03-robot-app/4-video/README.md) |
| 04 纯净跟随 | 横屏全屏跟人/狗/猫，无框无 HUD | iOS / Android | [1-setup](04-follow-cam/1-setup/README.md) | [2-app](04-follow-cam/2-app/README.md) | [3-docs](04-follow-cam/3-docs/README.md) | [4-video](04-follow-cam/4-video/README.md) |
| 05 Zenoh 采集 | 手机画面/深度推到电脑并落盘 | Android / iOS + PC | [1-setup](05-zenoh-capture/1-setup/README.md) | [2-app](05-zenoh-capture/2-app/) | [3-docs](05-zenoh-capture/3-docs/README.md) | [4-video](05-zenoh-capture/4-video/README.md) |
| 06 AR 导航 | 地图、节点链、ARKit 锚点三种走法 | Android / iOS | [1-setup](06-indoor-nav/1-setup/README.md) | [2-app](06-indoor-nav/2-app/) | [3-docs](06-indoor-nav/3-docs/README.md) | [4-video](06-indoor-nav/4-video/README.md) |
| 07 语音控制 | 语音到指令的原型（暂停中） | Python | [1-setup](07-voice-control/1-setup/README.md) | [2-app](07-voice-control/2-app/README.md) | [3-docs](07-voice-control/3-docs/README.md) | [4-video](07-voice-control/4-video/README.md) |

## 规划中的 Demo

下面四条已经完成详细设计，代码和拍摄素材还在开发中。设计文档里包含范围、架构、接口、里程碑、验收标准和拍摄脚本。

| Demo | 一句话 | 目标平台 | 设计文档 |
| --- | --- | --- | --- |
| 08 寻找跟随 | 导入或拍一张照片，找到照片里的猫/狗/人并保持安全距离跟随 | Android 先行，iPhone 增强 | [DESIGN.md](08-find-follow/3-docs/DESIGN.md) |
| 09 拍照小车 | 会走位、会等瞬间、会从连拍里挑片的摄影师 | Android 先行，iOS 后续 | [DESIGN.md](09-photo-bot/3-docs/DESIGN.md) |
| 10 双机位拍照 | 两台车一台广角一台特写，同步按下快门并成对展示 | Android 双机 | [DESIGN.md](10-dual-camera-photo/3-docs/DESIGN.md) |
| 11 3DGS 扫描 | 小车绕物体拍一圈，在电脑上重建可旋转的 3DGS 场景 | Android + Windows/NVIDIA PC | [DESIGN.md](11-3dgs-scan/3-docs/DESIGN.md) |

建议开发顺序是 **09 → 08 → 10 → 11**：09 单机、复用最多，最快能拍出“会选片”的视频；08 先做类别模式，再做实例匹配；10 依赖 09 的拍摄核心和双机时钟同步；11 依赖 PC、COLMAP 和训练时间，适合放在最后。

## 怎么选

| 你想做的事 | 去哪个 Demo |
| --- | --- |
| 第一次拿到车，先让它动起来 | 01 手柄遥控 |
| 用另一台手机当遥控、看画面 | 03 机器人端 |
| 电脑用 Python 控制 | 02 手机控制 |
| 拍跟随视频 | 04 纯净跟随 |
| 把画面和深度送到电脑 | 05 Zenoh 采集 |
| 让车自己开到房间 | 06 AR 导航 |
| 语音控制 | 07（暂停），拍摄暂用第三方 App |

## 说明

- 01 的 APK 不进仓库，放在 `01-gamepad/2-app/`，`*.apk` 已被忽略。
- 05 的电脑端在 `05-zenoh-capture/2-app/ios/pc`，一键脚本在 `2-app/ios/scripts/run-pc.cmd`。
- 06 的三个版本共用 `06-indoor-nav/2-app/shared/` 的锚点和地图。
- 四条展示视频的总分镜在 [docs/showcase/video-shooting-plan.zh-CN.md](../docs/showcase/video-shooting-plan.zh-CN.md)。
