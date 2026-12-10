# 手机端控制 App 教程：让电脑用代码开车（AI 阅读版）

> 适用：`demos/02-mobile-control/2-app`（`com.openbot.mobile_control`，pubspec v1.0.8+9）
> 你要花的时间：**30–40 分钟**，第一次装 Flutter 环境另算。
> 读完这篇，你能做到：手机连上小车，电脑上开一个实时画面窗口，按住 W 车就走、松开就停。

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
3. 电脑上弹出 **OpenBene Live View** 窗口，里面是车上的实时画面，叠着电量、加速度、帧率。
4. 手机首页显示 **PC Connected**。
5. 电脑上按住 W 轮子向前，松开立刻停。

## 开始之前

| 你要有的东西 | 怎么确认 |
| --- | --- |
| Android 手机 | 能开 USB 调试，电脑 `adb devices` 能看到它 |
| 小车，电池有电 | 通电后别的 App 能连上它 |
| 能传数据的 USB 线 | 插电脑能传文件的那种 |
| 电脑和手机在同一个 WiFi | 手机看 WiFi 名，电脑看 WiFi 名，一致 |
| 电脑装好 Flutter、Python 3.8+ | `flutter --version`、`python --version` 都有输出 |

第一次一定把**车轮架空**。

## 第 1 步：装 App（用命令装）

在仓库里编译 Android 安装包：

```powershell
cd C:\Users\jiken\Desktop\OpenBene\demos\02-mobile-control\2-app
flutter pub get
flutter build apk --release
```

产物是 `build\app\outputs\flutter-apk\app-release.apk`，大约 49 MB。

手机用数据线连电脑，确认 adb 能看到：

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
```

列表里出现一行 `device` 就说明连上了，然后安装并打开：

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build\app\outputs\flutter-apk\app-release.apk
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" shell am start -n com.openbot.mobile_control/.MainActivity
```

**应该看到**：终端输出 `Success`，手机上自动打开 App。

> 手机 App 顶部写的是 `v1.0.8 build 2026-03-12`；Android 系统"应用信息"里的版本号是 1.0.6，
> 这是 Android 工程 `build.gradle.kts` 里写死的 `versionName`。功能对应 pubspec 的 1.0.8+9，不影响使用。

iOS 没有 APK，用 Xcode 打开 `ios/Runner.xcworkspace` 运行，第一次跑完去系统设置把 Local Network 打开。

## 第 2 步：手机连上小车

打开 App，首页长这样：

![手机首页](images/app-home.jpg)

上半部分是电脑连接状态和 Server Address（电脑要连的地址），下半部分 **OpenBot Connection** 是手机到小车：
选 USB 或 Bluetooth，再点 Connect。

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

**应该看到**：相机画面，右上角显示 **Connecting**，电脑连上之后变成 **Streaming**。

![手机相机页](images/camera-page.jpg)

底部三个按钮，Sensors 和 Commands 右上角的红色数字是已经收到的传感器包数和指令条数：

| 按钮 | 作用 |
| --- | --- |
| **Full** | 只看全屏画面 |
| **Sensors** | 展开传感器（加速度、陀螺仪、电量、帧率），角上是收到的包数 |
| **Commands** | 看电脑发过来的指令，角上是指令条数 |

## 第 4 步：记下 Server Address

回到首页，找到 **Server Address**，它长这样：

```text
wlan0   ws://192.168.1.161:8765
rmnet_data1   ws://10.3.44.101:8765
```

用 `wlan0` 那行（WiFi 地址），`rmnet_data1` 是手机流量，电脑连不上。

这个地址是**手机自己的 IP**，App 里不能改，也不用改——要填地址的是电脑。手机换 WiFi 后它会变，重新读一次。

## 第 5 步：电脑装依赖

```powershell
cd C:\Users\jiken\Desktop\OpenBene\openbene_sdk
pip install -e .
pip install pynput opencv-python
cd examples
```

`pynput` 用来抓全局按键，`opencv-python` 用来显示实时画面。装过一次就不用再装。

## 第 6 步：连手机，开实时画面

```powershell
python full_demo.py
```

它先问连接方式，选 `1` 手输 IP：

```text
  1. Enter phone IP manually
  2. Auto-discover (UDP broadcast + TCP subnet scan)
```

输入第 4 步记下的地址（例如 `192.168.1.161`），**不加 ws://、不加端口**，回车。
接着问 `Start recording now? [y/N]`，拍演示选 `n`，需要时按 `R` 再开始录数据。

**应该看到**：

- 终端打印 `OK Connected -> 192.168.1.161:8765`。
- 弹出 **OpenBene Live View** 窗口，里面是车上的实时画面，角上叠着电量、加速度和帧率。
- 手机 App 首页出现 **PC Connected**。

![电脑上的 OpenBene Live View 窗口](images/live-window.png)

窗口左上角是加速度、陀螺仪和电量，右上角的 `REC 300` 表示正在录第 300 帧，最下面一行是按键提示。

**如果连不上**：确认同一 WiFi、地址没抄错、端口 8765 没被别的程序占用、手机没锁屏。
先在电脑上跑 `Test-NetConnection -ComputerName 192.168.1.161 -Port 8765`，`TcpTestSucceeded : True` 才说明网络通。

## 第 7 步：实时开车

**按住** `W` 车往前走，**松开立刻停**，不用按回车。按键是全局的，不用点窗口，焦点在别的程序上也生效。

| 按键 | 动作 |
| --- | --- |
| 按住 W / S | 前进 / 后退，松开就停 |
| 按住 A / D | 原地左转 / 右转 |
| W + A / W + D | 边走边转，画弧线 |
| Shift + A / D | 甩尾急转 |
| + / - | 加速 / 减速 |
| R | 开始 / 停止录数据 |
| ESC | 退出 |

**如果不对**：车没反应先看手机是否还显示 PC Connected；画面卡就把窗口拖小；轮子方向反了查电机线。

## 录下来的东西在哪

`full_demo.py` 里的录制（开头选 y 或中途按 R）录的是**数据采集**，不是视频文件：

```text
openbene_sdk/examples/demo_data/<时间戳>/
  images/000001.jpg ...   每一帧存一张图
  labels.csv              每帧的时间戳、加速度、陀螺仪、指令、左右轮速
```

要能直接剪辑的视频，用系统录屏（Win + G）或 OBS 录 **OpenBene Live View** 窗口；
也可以把 `images/` 按 `labels.csv` 的时间戳用 ffmpeg 合成 mp4。

## 两个控制脚本的区别

| 脚本 | 怎么按 | 电脑端视频 | 适合 |
| --- | --- | --- | --- |
| `full_demo.py` | 按住走、松开停，实时 | 有，OpenCV 窗口 | 拍演示、真正开 |
| `keyboard_drive.py` | 敲 `w` 再回车，一条一条发 | 没有 | 调试、脚本里发单条指令 |

`keyboard_drive.py` 每条都要回车，是因为它用 `input()` 读整行；发一次 `forward` 之后不会自己停，
要再发一次 `stop`。想要"按一下动一下、实时响应、电脑上看画面"，用 `full_demo.py`。

## 速查表

| 位置 | 控件 | 作用 |
| --- | --- | --- |
| 手机首页 | USB / Bluetooth | 选连接方式 |
| 手机首页 | Connect / Disconnect | 连 / 断小车 |
| 手机首页 | Drive Profile | Standard / RTR-520 Boost |
| 手机首页 | Server Address | 电脑要连的地址 |
| 相机页 | Full / Sensors / Commands | 全屏 / 传感器 / 指令日志 |
| 电脑 | full_demo.py | 实时画面 + 按住开车 |
| 电脑 | keyboard_drive.py | 一条一条发指令 |

## 卡住了

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 电脑连不上 | 不同网 / 地址错 / 端口占用 | 同一 WiFi，地址照抄，关掉占用 8765 的程序 |
| USB 连不上 | 线只能充电 | 换数据线；Android 允许 OTG |
| 蓝牙搜不到 | 没权限 / 车没广播 | 给"附近设备"权限，车重新上电 |
| 有画面但车不动 | 档位不对 / 底盘没供电 | 换 Drive Profile，看 Commands 有没有指令 |
| 按 W 车不动 | 焦点在别的程序、或已断开 | full_demo 的按键是全局的，确认手机还是 PC Connected |
| 推流很卡 | WiFi 干扰 | 降低分辨率，靠近路由器 |
| 手机锁屏就断 | 省电策略 | 允许后台运行，保持亮屏 |
| 构建时报 `Cannot find JAR kotlin-compiler-embeddable` | Gradle 8.14 缓存下载不完整 | 删掉 `%USERPROFILE%\.gradle\wrapper\dists\gradle-8.14-all`，重新 `flutter build apk --release` |
