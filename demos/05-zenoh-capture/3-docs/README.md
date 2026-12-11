# 3. 文档：Zenoh 数据采集

| 文档 | 平台 |
| --- | --- |
| [android.md](android.md) | Android 端操作步骤 |
| [ios.md](ios.md) | iPhone 端操作步骤 |

两篇都以"电脑先起服务、手机再连"的顺序写。第一次做，先看和你手机平台对应的那篇。

## 实机界面

运行 zenoh 教程中的程序（`run_pc.py`，Windows 上双击 `run-pc.cmd` 也可以）后，在 App 里输入电脑的 IP 就能连接电脑：

| 连接电脑 | 采集设置 | 键盘控车 |
| --- | --- | --- |
| ![手机端填电脑 IP 连接](images/zenoh-ios-connect.png) | ![选择数据类型、频率和图片压缩大小](images/zenoh-ios-capture-settings.png) | ![搜索蓝牙连接 OpenBot 并按 WASD 控车](images/zenoh-ios-keyboard-drive.png) |

在 App 中可以选择需要传输的数据类型，比如图片、深度图、置信图、IMU 等，还可以选择需要上传的数据频率和图片压缩大小。

然后搜索蓝牙，连接 OpenBot 后即可通过键盘对 OpenBot 进行控制。如果速度不合适，还可以调整轮速，来适应不同的地面环境。

在电脑端我们可以看到各项数据被实时传入，并且符合我们设定的频率：

![电脑端实时控制台：RGB、深度、置信度、IMU 和传输状态](images/zenoh-pc-console.png)

然后我们可以在电脑端控制 OpenBot 移动，还能录制数据包，用于后续的训练、导航等内容，非常适合二次开发。

录制完成后，我们可以在 Foxglove 中打开录制的文件，可以看到各项数据，并且数据的时间同步都已经做好：

![Foxglove 回放录制文件：RGB 画面、深度图、置信度图和元数据](images/zenoh-foxglove-playback.png)

这些数据可以直接接入 ROS 等进行后续的建图和导航。
