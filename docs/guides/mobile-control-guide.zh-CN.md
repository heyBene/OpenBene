# 手机端控制 App 教程（AI 阅读版）

> **文档标注：AI 阅读版。** 根据 `apps/mobile-control` 的界面代码整理，界面图为示意。
> 适用：`apps/mobile-control`（`com.openbot.mobile_control`，v1.0.8+9）

## 这个 App 是干什么的

它把手机变成**小车和电脑之间的桥**：手机通过 USB 或蓝牙连小车，同时开一个 WebSocket 服务，等电脑上的 Python SDK 连进来。

```text
电脑（Python SDK） --WiFi/WebSocket--> 手机 App --USB/BLE--> 小车
```

它不是用来手动开车的手柄 App；开车的指令来自电脑。

![界面示意图](images/mobile-control.svg)

## 1. 首次打开

1. 允许相机、蓝牙、位置权限（Android 12+ 还要「附近设备」）。
2. 首页标题是 **OpenBot Connection**。
3. 右上角可以在 `English` / `中文` 之间切换。

## 2. 连接小车

| 控件 | 作用 | 怎么用 |
| --- | --- | --- |
| **USB** / **Bluetooth** | 选择连接方式 | 有线选 USB，无线选 Bluetooth |
| **Connect / Disconnect** | 建立或断开小车连接 | 点 Connect，成功后变 Disconnect |
| **Drive Profile** | 底盘驱动档 | `Standard` 通用，`RTR-520 Boost` 给 520 电机更大的起步补偿 |
| **Test BLE** | 测试蓝牙链路 | 改完档位或换车后先测一次 |
| 状态行 | `Not connected` / 已连接 | 连上后显示设备名 |

蓝牙连接会弹出扫描面板：

- **Scan for OpenBot**：开始扫描
- **Scan again**：重新扫
- 列表里点设备名连接；显示 `Unknown Device` 说明这个名字不是 OpenBot

## 3. 开始推流

连上小车后，**Start Streaming** 才会变成可点。

点它进入相机页：

| 控件 | 作用 |
| --- | --- |
| 相机预览 | 手机摄像头画面，会推给电脑 |
| 右上角状态 | `Streaming` 表示正在推流 |
| 右上角退出图标 | 停止推流并断开 |
| 底部 **Full** | 只看全屏画面 |
| 底部 **Sensors** | 展开传感器面板 |
| 底部 **Commands** | 展开电脑下发的命令日志 |

## 4. 让电脑连上来

1. 手机和电脑连同一个 WiFi。
2. 首页 **Server Address** 会显示手机的 IP 和端口，例如 `192.168.1.23:8765`。
3. 电脑上运行 SDK，地址填这个 IP（不用加 `ws://`，SDK 会自己补）。
4. 连上后，首页状态会显示 **PC Connected**。

SDK 的自动发现也可以：手机会每 2 秒广播一次地址。

## 5. 首页底部的 Quick Setup Guide

记不住顺序就看它：连接小车 → 开始推流 → 电脑连服务器地址。

## 6. 常见问题

| 现象 | 处理 |
| --- | --- |
| 电脑连不上 | 确认同一 WiFi、地址是 App 里显示的、端口 8765 没被占用 |
| USB 连不上 | 换能传数据的线；Android 需要 OTG 权限 |
| 蓝牙搜不到 | 给「附近设备」权限；小车已上电并在广播 |
| 有画面但车不动 | 检查 Drive Profile 和底盘供电；看 Commands 有没有收到指令 |
| 推流很卡 | 降低相机分辨率；检查 WiFi 干扰 |

## 上手清单

1. 装 App，权限全给。
2. USB 或蓝牙连上小车，按钮变成 Disconnect。
3. 点 Start Streaming 进入相机页。
4. 记下 Server Address。
5. 电脑上用 SDK 连这个地址。
6. 首页出现 PC Connected，就可以下指令了。

## 真机截图清单（可选）

1. 连接首页（未连接）
2. 蓝牙扫描面板
3. 相机页 + Sensors 面板
4. 相机页 + Commands 面板
