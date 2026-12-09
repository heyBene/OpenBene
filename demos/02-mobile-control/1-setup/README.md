# 1. 准备：手机端控制 App

## 你需要什么

| 东西 | 要求 |
| --- | --- |
| Android 手机 | 装这个 App；也可以用 Flutter 自己编译 |
| 小车 | 通电，蓝牙或 USB 能连 |
| 电脑 | Python 3.8+，和手机同一个 WiFi |
| USB 数据线 | 有线连接底盘时用 |

## 软件

- App 源码在本目录的 [`../2-app/`](../2-app/)。
- 电脑端 SDK 在仓库的 `openbene_sdk/`。

## 第一次之前

1. 手机装好 App，权限全给（相机、蓝牙、位置、附近设备、存储）。
2. 电脑装依赖：在 `openbene_sdk` 目录执行 `pip install -e .`。
3. 确认手机和电脑连的是同一个 WiFi。

## 大概要多久

30–40 分钟，第一次装 Python 依赖会慢一点。

下一步：[3-docs/README.md](../3-docs/README.md)。

