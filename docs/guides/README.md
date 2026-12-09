# 新手从这里开始

> 这份索引不是按钮清单，而是四张"路线图"：先选你现在想做的事，再照着那一条走。
> 每篇教程都是同一个结构：这是什么 → 要准备什么 → 第 1 步、第 2 步…… → 成功的样子 → 卡住了怎么办。

## 先花一分钟认识这套东西

你手里通常有三样东西：

| 东西 | 它负责什么 | 打个比方 |
| --- | --- | --- |
| OpenBot 小车 | 四个轮子、电机、电池，听指令走 | 身体 |
| 手机 | 摄像头、算力、蓝牙，负责看和想 | 眼睛和大脑 |
| 电脑 | 写代码、看数据、跑模型 | 书桌 |

所有 Demo 都是在决定：**谁来看路、谁来下指令**。手机自己看自己开，就是"跟随"；手机看锚点、按地图走，就是"室内导航"；手机只负责采集，电脑处理，就是"数据采集"。

几个会反复出现的词：

| 词 | 意思 |
| --- | --- |
| 底盘 | 小车本体（轮子、电机、主板） |
| 固件 | 烧在底盘主板里的程序，决定它听得懂什么指令 |
| PWM | 电机出力，0–255，数字越大越快越有力 |
| 锚点 | 打印出来贴在地上的图片，手机认出它就知道自己在哪 |
| 推流 | 手机把摄像头画面持续发给电脑 |
| Zenoh | 一种传输方式，用来把大量画面和传感器数据低延迟发出去 |
| Robot / Controller | robot-app 里的两个角色：车上那台、手里那台 |

## 你是哪种情况？

| 你想做的事 | 从这里开始 | 需要多久 | 难度 |
| --- | --- | --- | --- |
| 第一次接触，只想让车动起来 | [OpenBot App 新手教程](openbot-app-beginner-guide.zh-CN.md) | 20–30 分钟 | ★ |
| 用另一台手机当遥控器、看实时画面 | [机器人端 App 教程](robot-app-guide.zh-CN.md) | 40–60 分钟 | ★★ |
| 手机连车，电脑用代码控制 | [手机端控制 App 教程](mobile-control-guide.zh-CN.md) | 30–40 分钟 | ★★ |
| 拍"车跟着人/狗/猫走"的干净画面 | [FollowCam 教程](follow-cam-guide.zh-CN.md) | 需要先装好 App | ★★ |
| 让车自己开到房间里 | [Android 地图版](indoor-nav-android-guide.zh-CN.md) · [Android 节点链](indoor-nav-android-arindoornav-guide.zh-CN.md) · [iOS 锚点版](indoor-nav-ios-guide.zh-CN.md) | 1–2 小时 | ★★★ |
| 采集画面/深度，传到电脑存下来 | [Zenoh Android](zenoh-android-guide.zh-CN.md) · [Zenoh iOS](zenoh-ios-guide.zh-CN.md) | 1 小时 | ★★★ |
| 把机器人接进 ROS 2 | [ROS 2 接入流程](ros2-host-guide.zh-CN.md) | 半天以上 | ★★★★ |

## 每条路线大致长什么样

**只想让车动**

1. 装 App，给权限。
2. 架空车轮，USB 连底盘。
3. 在"机器人信息"页看到电压，说明真的连上了。
4. 进"自由漫游"，轻推摇杆，轮子转。
5. 落地，开出去一米。

**想用手机遥控**

1. 车上放一台手机，选 Robot 角色，连底盘。
2. 手里那台选 Controller，蓝牙或 WiFi 连过去。
3. 先在 DRIVE 模式架空试方向。
4. 再落地。

**想拍跟随**

1. 手机横着固定在车头。
2. 打开 FollowCam，等它连上底盘。
3. 点屏幕选人/狗/猫，点开始。
4. 让它跟着走，画面里没有框。

**想室内导航**

1. 打印锚点、贴在地上。
2. 让 App 认识锚点。
3. 采集一条路线（节点链）或直接用地图。
4. 放回起点，执行。

## 每篇教程怎么读

每篇都按这个节奏写，你不需要从头背按钮：

- **这是什么**：一句话讲清楚它解决什么问题。
- **开始之前**：东西齐不齐，怎么确认。
- **第 N 步**：做一件事，做完有一个"应该看到"的结果。看不到就别往下走。
- **第一次成功**：到这里就算入门，后面的可以以后再学。
- **速查表**：所有按钮的解释，用熟了再回来看。
- **卡住了**：按现象查原因。

## 全部教程

| App | 位置 | 平台 | 教程 |
| --- | --- | --- | --- |
| OpenBot 官方 App（PWM 版） | 独立 APK `org.openbot.app.robot` | Android | [openbot-app-beginner-guide.zh-CN.md](openbot-app-beginner-guide.zh-CN.md) |
| 手机端控制 App | `apps/mobile-control/` | Flutter（Android / iOS） | [mobile-control-guide.zh-CN.md](mobile-control-guide.zh-CN.md) |
| 机器人端 / 手柄 App | `apps/robot-app/` | Flutter（Android / iOS） | [robot-app-guide.zh-CN.md](robot-app-guide.zh-CN.md) |
| 纯净跟随拍摄版 | `apps/follow-cam/` | Swift + ARKit（iOS 16+） | [follow-cam-guide.zh-CN.md](follow-cam-guide.zh-CN.md) |
| AR 锚点导航（地图版） | `apps/indoor-nav/android/` | Kotlin + ARCore | [indoor-nav-android-guide.zh-CN.md](indoor-nav-android-guide.zh-CN.md) |
| AR 节点链导航（Android） | `apps/indoor-nav/android-arindoornav/` | Kotlin + ARCore | [indoor-nav-android-arindoornav-guide.zh-CN.md](indoor-nav-android-arindoornav-guide.zh-CN.md) |
| AR 锚点导航（iOS） | `apps/indoor-nav/ios/` | Swift + ARKit | [indoor-nav-ios-guide.zh-CN.md](indoor-nav-ios-guide.zh-CN.md) |
| Zenoh Android 验证 App | `apps/zenoh-android/` | Kotlin | [zenoh-android-guide.zh-CN.md](zenoh-android-guide.zh-CN.md) |
| Zenoh iOS 验证 App | `apps/zenoh-ios/` | SwiftUI | [zenoh-ios-guide.zh-CN.md](zenoh-ios-guide.zh-CN.md) |
| ROS 2 上位机接入 | `docs/ros2-host-guide.zh-CN.md` | Linux / Windows PC | [ros2-host-guide.zh-CN.md](ros2-host-guide.zh-CN.md) |

所有 Demo 的启动方式和代码位置：[docs/demos.md](../demos.md)。
