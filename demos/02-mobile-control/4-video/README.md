# 4. 视频：手机当桥

[![OpenBot Mobile Control 演示封面](mobile-control-demo-cover.jpg)](mobile-control-demo.mp4)

点封面播放。GitHub 页面上会直接打开播放器，不需要下载。

## 视频内容

56 秒的英文讲解片，分三段：

1. **Set up the link**（0:03–0:24）：手机 App 连接 OpenBot，选蓝牙或 USB，手机和电脑接入同一个 Wi-Fi，再跑 `python openbene_demo.py` 起桥接。
2. **One stream, two views**（0:24–0:35）：同一路画面同时出现在手机和电脑的 Live View，传感器包计数、指令计数和链路状态实时刷新。
3. **Drive from the PC**（0:35–0:53）：电脑端用键盘 WASD 开车，遥测数据和录制状态同步显示。

最后 3 秒是 OpenBene 的收尾卡。

## 规格

| 项目 | 值 |
| --- | --- |
| 时长 | 56 秒 |
| 分辨率 | 1920×1080，30 fps |
| 播放文件 | `mobile-control-demo.mp4`（8.5 MB，直接入库，网页可播放） |
| 封面 | `mobile-control-demo-cover.jpg` |

GitHub 网页只预览 10 MB 以内的视频，超过就只给下载链接，所以网页版压到了 8.5 MB。
原片 19.8 MB，留在 `video-studio/out/final/OpenBot_Mobile_Control_Demo.mp4`（本地备份，不入库）。

## 可以拍什么

如果你想展示"电脑用代码开车"这条能力，建议拍 15 秒：

| 镜号 | 画面 |
| --- | --- |
| 1 | 手机夹在车上，屏幕显示 PC Connected |
| 2 | 电脑终端里敲一行命令，车开始走 |
| 3 | 切到电脑上的画面预览，车继续走 |

## 和 V2 的区别

V2 讲的是"采集和传输"，用 Zenoh；这条讲的是"用代码控制"，更偏开发者。
如果要合并，就把这里的终端镜头放进 V2 的开头。

完整拍摄口径见 [`docs/showcase/video-shooting-plan.zh-CN.md`](../../../docs/showcase/video-shooting-plan.zh-CN.md)。
