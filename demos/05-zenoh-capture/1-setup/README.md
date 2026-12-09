# 1. 准备：Zenoh 数据采集

## 你需要什么

| 东西 | 要求 |
| --- | --- |
| 电脑 | Python 3.8+，同一局域网 |
| Android 手机 | Android 11 及以上；或 |
| iPhone | iOS 16 及以上，要深度就选 LiDAR 机型 |
| 小车（可选） | 要控车时才需要，BLE 能连 |
| 网络 | 第一次运行要联网下载 Zenoh router |

## 软件

- 手机端源码在 [`../2-app/android/`](../2-app/android/) 和 [`../2-app/ios/`](../2-app/ios/)。
- 电脑端在 `2-app/ios/pc`，一键脚本：`2-app/ios/scripts/run-pc.cmd`。

## 端口

| 端口 | 用途 |
| --- | --- |
| 7447 | 手机连电脑的 Zenoh router |
| 8080 | 电脑上的网页预览（可用 `VIEW_PORT` 改） |

## 第一次之前

1. 电脑和手机连同一个 WiFi 或路由器。
2. 电脑防火墙放行 7447；预览页只监听本机 127.0.0.1。
3. 手机给相机权限。

## 大概要多久

1 小时，第一次下载 router 和装依赖会占一半。

下一步：[3-docs/README.md](../3-docs/README.md)。

