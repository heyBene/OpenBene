# 手机端控制 App 教程：让电脑用代码开车（AI 阅读版）

> 适用：`demos/02-mobile-control/2-app`（`com.openbot.mobile_control`，v1.0.8+9）
> 你要花的时间：**30–40 分钟**。
> 读完这篇，你能做到：手机连上小车，电脑通过 WiFi 连上手机，在电脑终端里按 W 车就前进。

## 这是什么

这个 App 让手机当"中间人"：

```text
电脑（Python SDK） --WiFi--> 手机 App --USB/蓝牙--> 小车
```

它**不是**手柄 App。开车的指令来自电脑，手机只负责转发和推画面。适合你想用 Python 写逻辑、
看实时画面、读传感器的时候。

## 做完你会看到

1. 手机 App 上显示小车已连接（按钮变成 Disconnect）。
2. 点 Start Streaming 后进入相机页，右上角显示 Streaming。
3. 电脑终端连上后，App 首页显示 PC Connected。
4. 电脑终端里按 W，架空的轮子向前转；按回车停。

## 开始之前

| 你要有的东西 | 怎么确认 |
| --- | --- |
| Android 手机 + 这个 App | 装 APK，或在仓库里 `cd demos/02-mobile-control/2-app && flutter run` |
| 小车，电池有电 | 通电后别的 App 能连上它 |
| 能传数据的 USB 线 | 插电脑能传文件的那种 |
| 电脑和手机在同一个 WiFi | 手机看 WiFi 名，电脑看 WiFi 名，一致 |
| 电脑装好 Python 3.8+ | 终端里 `python --version` 有输出 |

第一次一定把**车轮架空**。

## 第 1 步：手机装 App，给权限

1. 安装后打开。
2. 依次允许：相机、蓝牙、位置、附近设备（Android 12+）、存储。
3. 首页标题是 **OpenBot Connection**。

右上角可以在 English / 中文 之间切换，看不懂就切中文。

**应该看到**：首页有连接方式、Connect 按钮、Server Address 一栏。

## 第 2 步：手机连上小车

1. 小车通电，USB 线连到手机；没有线就选 **Bluetooth**。
2. 选 **USB** 或 **Bluetooth**。
3. 点 **Connect**。
4. 蓝牙会弹扫描面板：点 **Scan for OpenBot**，列表里点你的车。

| 控件 | 怎么用 |
| --- | --- |
| **Drive Profile** | 先用 Standard；520 电机起步没力再换 RTR-520 Boost |
| **Test BLE** | 换了档位或换了车，先测一次 |

**应该看到**：按钮从 Connect 变成 **Disconnect**，状态行显示设备名。

**如果不对**：USB 换线；蓝牙给"附近设备"权限，确认车已上电并在广播。

## 第 3 步：开始推流

1. 连上小车后，**Start Streaming** 才会变可点。
2. 点它，进入相机页。

**应该看到**：相机画面，右上角 **Streaming**。

底部三个按钮：

| 按钮 | 作用 |
| --- | --- |
| **Full** | 只看全屏画面 |
| **Sensors** | 展开传感器（帧数、电量、加速度、陀螺仪） |
| **Commands** | 看电脑发过来的指令 |

## 第 4 步：记下 Server Address

回到首页，找到 **Server Address**，它长这样：

```text
192.168.1.23:8765
```

把它抄下来，下一步要用。手机每 2 秒会广播一次这个地址，所以电脑也能自动发现，但第一次建议手抄。

## 第 5 步：电脑装 SDK

在仓库根目录打开终端：

```bash
cd openbene_sdk
pip install -e .
cd examples
```

**应该看到**：`pip install` 最后一行是 Successfully installed openbene。

**如果不对**：提示没有 pip，先用 `python -m ensurepip`；提示权限问题，加 `--user`。

## 第 6 步：电脑连上手机

```bash
python keyboard_drive.py
```

它会问你：

```text
请输入手机IP地址:
```

输入第 4 步抄的地址，**不用加 ws://**，回车。

**应该看到**：

- 终端打印"键盘控制已启动"。
- 手机 App 首页出现 **PC Connected**。

**如果连不上**：确认同一 WiFi、地址没抄错、端口 8765 没被别的程序占用、手机没锁屏。

## 第 7 步：在电脑上按 W

1. 车轮架空。
2. 在终端按 **W**，轮子向前。
3. 按 **回车或空格** 停车。
4. 按 **S** 后退，**A / D** 左右转。
5. 按 **Q** 退出。

**应该看到**：每次按键车都响应，回车立刻停。

方向反了就检查电机线；不要靠改代码硬掰。

## 第一次成功清单

- [ ] 手机连上小车，按钮是 Disconnect
- [ ] 点了 Start Streaming，画面出来
- [ ] 抄下了 Server Address
- [ ] 电脑 `pip install -e .` 成功
- [ ] `keyboard_drive.py` 连上，App 显示 PC Connected
- [ ] W / S / A / D / 回车都正常

## 之后可以玩

- **看传感器**：手机相机页底部 **Sensors**，看帧数、电量、加速度。
- **看指令流**：底部 **Commands**，能看到电脑每一条指令，排查"车为什么不动"最有用。
- **换档位**：首页 **Drive Profile**，RTR-520 Boost 给 520 电机更大起步补偿。
- **写自己的逻辑**：看 `openbene_sdk/examples/` 里的 `basic_control.py`、`full_demo.py`。

## 速查表

| 位置 | 控件 | 作用 |
| --- | --- | --- |
| 首页 | USB / Bluetooth | 选连接方式 |
| 首页 | Connect / Disconnect | 连 / 断小车 |
| 首页 | Drive Profile | Standard / RTR-520 Boost |
| 首页 | Test BLE | 测蓝牙链路 |
| 首页 | Server Address | 电脑要连的地址 |
| 相机页 | Full | 全屏画面 |
| 相机页 | Sensors | 传感器面板 |
| 相机页 | Commands | 指令日志 |

## 卡住了

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 电脑连不上 | 不同网 / 地址错 / 端口占用 | 同一 WiFi，地址照抄，关掉占用 8765 的程序 |
| USB 连不上 | 线只能充电 | 换数据线；Android 允许 OTG |
| 蓝牙搜不到 | 没权限 / 车没广播 | 给"附近设备"权限，车重新上电 |
| 有画面但车不动 | 档位不对 / 底盘没供电 | 换 Drive Profile，看 Commands 有没有指令 |
| 推流很卡 | WiFi 干扰 | 降低分辨率，靠近路由器 |
| 手机锁屏就断 | 省电策略 | 允许后台运行，保持亮屏 |
