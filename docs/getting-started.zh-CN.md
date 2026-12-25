# 🤖 OpenBene 新手入门教程

<p align="center"><strong>语言：</strong> <strong>简体中文</strong> · <a href="getting-started.md">English</a></p>

<p align="center"><a href="../README.zh-CN.md">主页</a> · <strong>新手教程</strong> · <a href="../demos/README.md">Demos</a> · <a href="guides/README.md">教程索引</a></p>

> 适合：第一次拿到 OpenBot，完全没有基础的新手  
> 目标：使用官方 OpenBot App，从开箱到用手柄把车开动

这份教程使用 **官方 OpenBot App**，Android 和 iOS 都适用。底盘是 RTR_TT 还是 RTR_520，差别写在对应步骤里。按顺序做下面六步；第 3 步出厂已烧好固件时可以先跳过。

| 步骤 | 你要做的事 | 大约 |
| --- | --- | --- |
| [1. 开箱清点](#step-1) | 对一下箱里少了什么 | 2 分钟 |
| [2. 电池充电](#step-2) | 打开电池开关，插上充电器 | 10 分钟起 |
| [3. 烧录固件](#step-3) | 出厂已烧好，只有出问题才重烧 | 可选 |
| [4. 安装并连接手机和小车](#step-4) | 安装官方 App，再用 USB 或蓝牙连接底盘 | 5 分钟起 |
| [5. 运动测试](#step-5) | 车轮架空，点前进后退 | 3 分钟 |
| [6. 手柄控制](#step-6) | 手柄连手机，用摇杆开 | 5 分钟 |

> **全程只记一件事：测试运动的时候把车翻过来，让四个轮子悬空。** 方向和速度都确认对了，再放到地上开。

<a id="step-1"></a>

## 第 1 步：开箱清点

### 箱子里应该有三样

| 东西 | 用途 |
| --- | --- |
| OpenBot 小车 | 四轮底盘，上面一块驱动板 |
| 充电器 | 给车上的电池充电 |
| 游戏手柄 | 配对手机后用来遥控 |

![箱子里的小车](images/beginner-openbot-car.jpg)

小车装在防震泡沫里，拿出来的时候连着电池线和开关线，别扯断。

![手柄和配件](images/beginner-unboxing-contents.jpg)

红色的盒子里是无线手柄，旁边的黑色小盒是电池和接线。

### 拿出来先看这几处

1. 四个轮子都能自由转，不卡。
2. 电源开关在“O”档（断开），等充电时再拨到“—”。
3. 电池的接线插在板上，没有松动。

清点没问题后，先给电池充电。

<a id="step-2"></a>

## 第 2 步：电池充电

### 怎么做

1. 找到车上的电源开关，它有两个档位：“—”和“O”。
2. 把开关拨到 **“—”**，这是接通状态，充电时要接通。
3. 充电器插到车上的充电口，另一头插插座。
4. 看充电器上的指示灯：**亮红灯表示正在充电**。

![电池接线和电源开关](images/beginner-battery-switch.jpg)

图里两根黑线是电池接线，右边带“— / O”的小开关就是电源开关。

### 充多久

- 指示灯从红变绿（或熄灭），就是充满了。
- **520 版本需要多充一会儿电，至 10 分钟。**

### 出问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 灯不亮 | 开关还在“O” | 拨到“—”再插 |
| 开关也对，灯还是不亮 | 插头没插到底 | 拔下来重插 |
| 充很久还是红灯 | 电池接线松或电池老化 | 检查接线，必要时换电池 |

充好电后，先连接手机测试。出厂的车一般已经烧好固件，可以跳过下一步直接去装官方 App；如果后续出现“连上了但轮子不转”或“运动指令没反应”，再回来重烧固件。

<a id="step-3"></a>

## 第 3 步：烧录固件（可选）

出厂的车一般已经烧好固件，**先跳过这一步去连手机测试**。只有出现“连上了但轮子不转”“运动指令没反应”这类问题，再回来重烧。

### 怎么做

1. 用数据线把小车和**电脑**连起来。
2. 打开 Arduino，按官网的步骤烧写官方固件：<https://tools.openbot.org/firmware/>
3. 选型号的时候按你的车来：

   | 型号 | 对应底盘 |
   | --- | --- |
   | RTR_TT | TT 电机那款 |
   | RTR_520 | 520 电机那款 |

4. 烧完拔线，重新上电。

### 不确定自己是哪个型号

App 连上之后，Robot Info 页顶部会写 Robot Type，例如 `RTR_520`。

固件确认无误后，就可以安装官方 App 并连接手机和小车。

<a id="step-4"></a>

## 第 4 步：安装并连接手机和小车

### 先安装官方 OpenBot App

本教程使用官方仓库 <https://github.com/isl-org/OpenBot> 里的 OpenBot App（Android 包名 `org.openbot.app.robot`）。安装细节以仓库 README 和本项目的 [官方 App 安装说明](../demos/01-gamepad/2-app/README.md) 为准；如果手机里已经装好官方 OpenBot App，可以直接看下一节。

- **Android**：电脑安装 Android Studio，打开官方仓库里的 `android/` 并构建，通过 USB 把 App 安装到手机。
- **iOS**：在 Mac 上用 Xcode 打开官方仓库里的 `ios/`，连接真机后运行安装。

第一次打开 App 时，按提示允许相机、存储、位置、附近设备和麦克风权限。

### 两种底盘，能用的连接方式不一样

| 底盘 | USB 串口 | 蓝牙 | 蓝牙名 |
| --- | --- | --- | --- |
| RTR_520 | 可以 | 可以 | `OpenBot_520` |
| RTR_TT | 可以 | 不行 | — |

第一次建议先用 USB，稳定，不用配对。

### 先选连接方式

打开 App，右上角齿轮进 Settings，找到 **Connection Type → Connectivity Mode**，点开选 Bluetooth 或 USB。

![Settings 里的 Connection Type](images/beginner-settings-connection-type.jpg)

![选择 Bluetooth 还是 USB](images/beginner-connection-mode-dialog.jpg)

选完回主页，顶部右侧会显示当前的连接状态，蓝牙或 USB 的图标亮着就说明链路是通的。

### 用蓝牙连（只有 520）

1. 小车开机，开关拨到“—”。
2. 手机系统设置 → 蓝牙，打开蓝牙，等列表里出现 `OpenBot_520` 或 `OpenBot: RTR_520`。
3. 回到 App，在设备列表里点右边的 **Connect**。

![蓝牙设备列表](images/beginner-bluetooth-device-list.jpg)

### 用 USB 连

1. 数据线一头插手机，一头插车上的 USB 口。手机如果弹“允许访问 USB 设备”，点允许。
2. 进 Settings → USB，确认 **USB Serial** 是打开的，Baud Rate 是 **115200**。

![USB 设置](images/beginner-usb-settings.jpg)

3. 回主页，等顶部右侧的 USB 图标亮起来。

### 520 还要多看一眼电池线

RTR_520 上有两根电池接线，**两根都插好**车才能正常工作，只插一根会出现“有电但不动”。

![520 的两根电池线](images/beginner-battery-switch.jpg)

### 确认真的连上了

主页点 **Robot Info**，就是图上红框那张卡片。

![主页上的 Robot Info](images/beginner-home-robot-info.png)

进去之后，Sensors 里 Voltage Divider、Sonar、Bumpers 都打勾，Readings 里有电压、轮速、声呐数字，说明已经连上了。

![Robot Info 的传感器和读数](images/beginner-robot-info-sensors.jpg)

### 出问题

| 现象 | 先查 | 处理 |
| --- | --- | --- |
| 蓝牙列表里没有车 | 车没开机，或开关还在“O” | 拨到“—”，重启 App 再搜 |
| 点 Connect 没反应 | 距离太远，或别的手机占着 | 靠近一点，关掉其他已连接的设备 |
| USB 连不上 | 线只能充电 | 换一根能传数据的线 |
| 有电压但没有轮速 | 520 的电池线只插了一根 | 两根都插好 |

连接确认后，就可以测试小车的运动。测试前先看下一节的安全提醒。

<a id="step-5"></a>

## 第 5 步：运动测试

### 先把车翻过来

运动测试全程四个轮子凌空。放在桌面上测，车会冲出去掉下来。

### 怎么测

1. 进 Robot Info 页。
2. 在 **Send Commands → Motors** 里点 **Forward**，轮子往前转。
3. 点 **Backward**，轮子反向转。
4. 点 **Stop**，轮子立刻停。

![Robot Info 里的运动指令](images/beginner-robot-info-sensors.jpg)

### 再测碰撞传感器

用手拨一下车头或车尾的碰撞挡板，对应的红色指示灯会亮。灯亮说明传感器是好的。

### 应该看到

| 操作 | 正常的样子 |
| --- | --- |
| Forward | 四个轮子同时往前转 |
| Backward | 四个轮子同时往后转 |
| Stop | 立刻停住 |
| 拨碰撞挡板 | 指示灯亮 |

### 出问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 点指令没反应 | 连接断了 | 回[第 4 步](#step-4)重连 |
| 只有一个轮子转 | 那个电机的线松了 | 检查接线 |
| 方向反了 | 电机线接反 | 对调那个电机的两根线 |
| 转起来没力气 | 电量低 | 充电 |

运动测试通过后，接下来连接手柄控制小车。

<a id="step-6"></a>

## 第 6 步：手柄控制

手柄连的是**手机**，不是小车。链路是：手柄 → 手机 → USB 或蓝牙 → 小车。

### 手柄怎么开机配对

| 手机 | 开机组合键 | 蓝牙名 |
| --- | --- | --- |
| 安卓 | 按住 **X + Home** | `X3` |
| 苹果 | 按住 **B + Home** | `X3` |

按住组合键等到指示灯闪，然后在手机系统设置 → 蓝牙里配对 `X3`。

### 在 App 里切到手柄

1. 进 Controller 页面，主页的 Controller Mapping 或底部的 Controller 按钮都能进。
2. 控制方式选**手柄**，摇杆模式，速度选**高速**。
3. 推摇杆，看车动不动。

![Controller 页面右下角的轮速](images/beginner-controller-wheel-speed.jpg)

页面右下角那两个数字是左右轮速，正常情况下会跟着摇杆变化。

### 手柄没反应，先看右下角有没有轮速

| 右下角 | 说明 | 怎么修 |
| --- | --- | --- |
| **有轮速，车不动** | 手柄和手机是通的，断在手机到小车这一段 | 重连 USB，按[第 4 步](#step-4)确认 USB 模式 |
| **没有轮速** | 手柄和手机没连上 | 删掉手柄配对，重新配对 `X3` 蓝牙 |

USB 设置应该长这样：

![USB 设置](images/beginner-usb-settings.jpg)

## 做完之后

按顺序确认下面三件事：

- [ ] 手机连上底盘，Robot Info 里的电压、轮速、声呐都有数。
- [ ] 点 Forward 轮子往前转，点 Stop 立刻停。
- [ ] 手柄配对好，摇杆推哪边车往哪边走。

全部确认后，就可以把车放到地上，用摇杆低速开一米试试。

## 相关页面

- 更详细的官方 App 图文教程：[demos/01-gamepad/3-docs/README.md](../demos/01-gamepad/3-docs/README.md)
- 官方 App 安装说明：[demos/01-gamepad/2-app/README.md](../demos/01-gamepad/2-app/README.md)
- 准备清单和总时长：[demos/01-gamepad/1-setup/README.md](../demos/01-gamepad/1-setup/README.md)
- 官方 OpenBot 项目：<https://github.com/isl-org/OpenBot>
