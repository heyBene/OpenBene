# 机器人端 / 手柄 App 教程（AI 阅读版）

> **文档标注：AI 阅读版。** 根据 `apps/robot-app` 的界面代码整理，界面图为示意。
> 适用：`apps/robot-app`（`com.openbothci.robot_app`，0.1.0+1）

## 两种角色，先选对

这个 App 同时能做两件事，启动后先选用哪一项：

| 角色 | 装在哪 | 做什么 |
| --- | --- | --- |
| **Robot** | 装在**车上**的手机 | 开相机、连底盘、跑自动/跟随、把画面发给遥控端 |
| **Controller** | 另一台手机/平板 | 当遥控器，通过蓝牙或 WiFi 连车上那台 |

第一次启动会弹 **Quick Start Guide**，点 **Got it** 关闭即可，之后可以在设置里再看。

![界面示意图](images/robot-app.svg)

## 一、Robot 角色

### 1. 准备页

三行状态，全部变绿才能进相机：

| 状态 | 含义 |
| --- | --- |
| USB / BLE bridge | 底盘链路是否连上 |
| Camera and telemetry | 相机和遥测是否初始化 |
| Network server | 给遥控端用的服务是否起来 |

按钮：

| 按钮 | 作用 |
| --- | --- |
| **Use USB** | 用数据线连底盘（推荐，稳定） |
| **Use BLE** | 用蓝牙连底盘 |
| **Enter Robot Camera** | 进入主界面，链路好了才亮 |

### 2. 主界面

顶部三个模式标签：**AUTO / DRIVE / TRACK**。

| 模式 | 用途 |
| --- | --- |
| **DRIVE** | 手动/遥控驾驶，最常用 |
| **AUTO** | AI 自动驾驶 |
| **TRACK** | 先点选目标，再追踪 |

画面上的 HUD 读数：`PING` 延迟、`SPEED` 速度、`STEERING` 转向、`REC` 录制、`SESSION` 时段、`BACKEND` 后端、`INF` 推理耗时、`LEFT/RIGHT` 左右轮、`VOLTAGE` 电压、`CONFIDENCE` 置信度、`DISTANCE` 距离。

底部大按钮：**START** / **STOP**；自动和追踪模式下是 **START AUTO / STOP AUTO**、**START TRACK / STOP TRACK**。

右上角可以 **Hide / Info** 切换 HUD 显示。

### 3. 设置抽屉

| 分区 | 内容 |
| --- | --- |
| Car Connection | 底盘连接状态 |
| Controller Links | 有哪些遥控端连着 |
| PC Status | 电脑是否连着 |
| Collect data / Session | 数据采集与录制 |
| Controller | `Gamepad` / `Phone` / `None` |
| Speed mode | `Low` / `Normal` / `High` |
| Model / Device | 模型、CPU / GPU / NNAPI |
| Target type | Person / Dog / Cat / Bicycle / Car / Banana（仅追踪） |

## 二、Controller 角色（手柄/遥控）

### 1. 选链路

点 **Choose Link Type**：

| 方式 | 说明 |
| --- | --- |
| **Robot Phone via Bluetooth** | 蓝牙连车上那台手机，需要先在系统里配对 |
| WebSocket | 填车上手机的地址，例如 `ws://192.168.1.23:8765`，也可以 **Scan QR Code** 扫码 |

### 2. 连接

- 蓝牙：点 **Choose Robot Phone**，在列表里选车上那台。
- WiFi：输入地址后点 **Connect**。

### 3. 控制器设置

| 控件 | 作用 |
| --- | --- |
| **Driving Mode** | 驾驶模式 |
| **Layout** | 控件布局预设 |
| **Control Position** | 控件在屏幕上的位置 |
| **Joystick** | 摇杆样式/大小 |
| **Left Control / Right Control** | 左右控件分别设置 |
| **Reset Both Controls** | 恢复默认 |
| **STOP** | 立即停车 |

### 4. 手柄

实体手柄先和**这台手机**配对，再在 Controller 角色里选 `Gamepad`。手柄连的是手机，不是小车。

## 三、常见问题

| 现象 | 处理 |
| --- | --- |
| 摄像头黑屏 | 给相机权限；关掉其他占用相机的 App |
| 底盘连不上 | USB 线要能传数据；BLE 需要位置/附近设备权限 |
| 遥控端连不上 | 两台设备在同一 WiFi；地址和端口对；先确认 Robot 页 Network server 已启动 |
| 车子自己动 | 立刻点 STOP；检查是否误开了 AUTO 或 TRACK |
| 切换角色被拦 | App 会提示先停止当前运行，点 **Stop and Switch** |

## 上手清单

1. 车上那台选 Robot，另一台选 Controller。
2. Robot：Use USB（或 Use BLE）连底盘。
3. 三项状态都正常后点 Enter Robot Camera。
4. 选 DRIVE，架空，点 START 试方向。
5. Controller：选链路（蓝牙或 WebSocket）→ 连接。
6. 打开控制器设置，确认布局和位置，按 STOP 能停。

## 真机截图清单（可选）

1. 角色选择页
2. Robot 准备页（三项状态）
3. Robot 相机页（DRIVE）
4. Robot 设置抽屉
5. Controller 链路选择
6. 控制器设置页
