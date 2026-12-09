# 机器人端 App 教程：一台开车、一台遥控（AI 阅读版）

> 适用：`demos/03-robot-app/2-app`（`com.openbothci.robot_app`，0.1.0+1）
> 你要花的时间：**40–60 分钟**，第一次建议两个人一起弄，或者一个人来回换手。
> 读完这篇，你能做到：车上那台手机连上底盘，手里那台手机连上车上那台，推摇杆车会走。
>
> 想先看看界面长什么样、每一块是干什么的：打开 [界面图解（配真机截图）](ui-tour.zh-CN.md)。

## 这是什么

这个 App 一台设备能扮两个角色：

| 角色 | 装在哪 | 干什么 |
| --- | --- | --- |
| **Robot** | 车上那台手机 | 连底盘、开相机、跑自动和跟随，把画面发给遥控端 |
| **Controller** | 你手里那台手机或平板 | 当遥控器，通过蓝牙或 WiFi 连车上那台 |

它和 OpenBot 官方 App 的区别：官方 App 是一台手机又当遥控又当眼睛；这个是把"眼睛"和"手"分开，
所以你可以站在远处看实时画面开车，也能让车上那台自己跑跟随。

## 做完你会看到

1. Robot 那台的准备页，三行状态全是绿的。
2. 进相机页后，DRIVE 模式下推摇杆，架空的轮子会动。
3. Controller 那台显示已连接，推摇杆，车跟着动，画面同步。

## 开始之前

| 你要有的东西 | 说明 |
| --- | --- |
| 两台设备 | 手机或平板都行；只有一台也能用，但只能玩 Robot 单机 |
| 一根能传数据的 USB 线 | 底盘连车上那台手机 |
| 两台设备在同一 WiFi（用 WiFi 遥控时） | 蓝牙遥控不需要 |
| 小车电池有电 | 低于 6.8V 先充 |

第一次一定把**车轮架空**，车翻过来或垫高。

安装方式（开发者）：在仓库里 `cd demos/03-robot-app/2-app` 然后 `flutter run`，分别装到两台设备。
如果你拿到的是现成 APK，直接装即可。

## 第 1 步：车上那台，选 Robot

1. 打开 App。第一次会弹 **Quick Start Guide**，点 **Got it** 关掉。
2. 在角色选择里选 **Robot**（这是默认角色）。

**应该看到**：一个准备页，上面有三行状态，下面有三个按钮。

## 第 2 步：把底盘连到 Robot 这台

1. 小车通电，USB 线连到这台手机。
2. 点 **Use USB**（推荐）。没有线就点 **Use BLE**，先在系统蓝牙里配对底盘。
3. 看三行状态：

| 状态 | 含义 | 变绿说明 |
| --- | --- | --- |
| USB / BLE bridge | 底盘链路 | 手机真的连上底盘了 |
| Camera and telemetry | 相机和遥测 | 相机权限给了、能读到电压 |
| Network server | 给遥控端的服务 | 可以被另一台连进来 |

**应该看到**：三行都变绿，**Enter Robot Camera** 按钮亮起。

**如果不对**：

- 第一行不绿：换线；BLE 的话确认配对成功、给了"附近设备"权限。
- 第二行不绿：给相机权限，关掉其他用相机的 App。
- 第三行不绿：退出重进一次；确认没有别的程序占用端口。

## 第 3 步：进相机页，架空试 DRIVE

1. 点 **Enter Robot Camera**。
2. 顶部标签选 **DRIVE**。
3. 底部点 **START**。
4. 在设置抽屉里把 **Speed mode** 设成 Low，**Controller** 设成 Phone（先用屏幕）。
5. 屏幕上推摇杆，看轮子。

**应该看到**：轮子按你推的方向转；点 **STOP** 立刻停。

**如果方向反了**：先停车，检查电机线；不要靠软件硬掰。

## 第 4 步：手里那台，选 Controller

1. 在另一台设备上打开同一个 App。
2. 选 **Controller** 角色。
3. 点 **Choose Link Type**，二选一：

| 方式 | 适合 | 怎么连 |
| --- | --- | --- |
| Robot Phone via Bluetooth | 两台挨得近、不想依赖 WiFi | 先在系统蓝牙里把两台配对，再点 **Choose Robot Phone** 选车上那台 |
| WebSocket | 两台在同一 WiFi、距离远 | 填车上那台的地址，例如 `ws://192.168.1.23:8765`，或点 **Scan QR Code** 扫码 |

地址在 Robot 那台的准备页/状态里能看到；不确定就回车上那台看一眼。

## 第 5 步：连上并试车

1. 点 **Connect**。
2. 连上后，Robot 那台的 **Controller Links** 里会多出一条连接。
3. 在 Controller 上先确认 **STOP** 按下去真能停。
4. 再推摇杆，看轮子。

**应该看到**：画面同步、推杆车动、按 STOP 立刻停。

**如果连不上**：确认两台在同一 WiFi、地址和端口对、Robot 那台的 Network server 是绿的；
蓝牙方式确认系统里两台已经配对。

## 第 6 步：停车、换角色

- 要停：Controller 上按 **STOP**，或者 Robot 那台点 **STOP**。
- 要换角色：App 会提示先停止当前运行，点 **Stop and Switch**。
- 收工：先 STOP，再断开底盘、关 App。

## 第一次成功清单

- [ ] 车上那台 Robot，三行状态全绿
- [ ] 进相机页，DRIVE + START，架空轮子会转
- [ ] 另一台 Controller 连上（蓝牙或 WiFi）
- [ ] 按 STOP 真能停
- [ ] 推杆方向和轮子方向一致

## 之后再玩

**TRACK 跟随**：相机页顶部切 **TRACK** → 设置里选 **Target type**（Person / Dog / Cat / Bicycle / Car / Banana）→
点画面里的目标 → 底部 **START TRACK**。第一次一定架空，手放在 STOP 上。

**AUTO 自动驾驶**：切 **AUTO**，选模型和算力（CPU / GPU / NNAPI），点 **START AUTO**。车会自己开，先架空。

**藏掉 HUD**：右上角 **Hide / Info** 切换。注意它只隐藏文字读数，检测框和底部控件还在。

**录数据**：设置抽屉里的 **Collect data / Session**，只在 DRIVE 模式记录。

## 速查表

| 位置 | 控件 | 作用 |
| --- | --- | --- |
| 准备页 | Use USB / Use BLE | 连底盘 |
| 准备页 | Enter Robot Camera | 三行绿了才能进 |
| 相机页 | AUTO / DRIVE / TRACK | 三种模式 |
| 相机页 | START / STOP | 开始 / 停车 |
| 相机页 | Hide / Info | 隐藏读数 |
| 设置 | Car Connection | 底盘状态 |
| 设置 | Controller Links | 连着哪些遥控端 |
| 设置 | PC Status | 电脑是否连着 |
| 设置 | Controller | Gamepad / Phone / None |
| 设置 | Speed mode | Low / Normal / High |
| 设置 | Model / Device | 模型与 CPU / GPU / NNAPI |
| 控制器 | Driving Mode | 驾驶模式 |
| 控制器 | Layout / Control Position | 控件布局与位置 |
| 控制器 | Joystick | 摇杆样式与大小 |
| 控制器 | Reset Both Controls | 恢复默认 |
| 控制器 | STOP | 立即停车 |

## 卡住了

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 相机黑屏 | 权限或相机被占用 | 给权限、关其他相机 App |
| 底盘连不上 | 线不行 / 没配对 | 换数据线；BLE 重新配对 |
| 遥控端连不上 | 不同网 / 地址错 | 同一 WiFi、地址照抄、Network server 要绿 |
| 车自己动 | 误开了 AUTO 或 TRACK | 立刻 STOP，切回 DRIVE |
| 切角色被拦 | 还在运行 | 点 Stop and Switch |
| 画面卡 | WiFi 差 | 靠近路由器，或改用蓝牙链路 |
