# 1. 准备：纯净跟随拍摄版

## 你需要什么

| 东西 | 要求 |
| --- | --- |
| iPhone | iOS 16 及以上，装在车上 |
| Mac + Xcode | 这个 App 需要自己编译一次 |
| XcodeGen | `brew install xcodegen` |
| 小车 | BLE 能连 |
| iPhone 12 Pro 或更新（可选） | 有 LiDAR 才能"保持距离自动停" |
| 车用手机夹、泡棉、充电宝 | 固定与供电 |

## 软件

源码在本目录的 [`../2-app/`](../2-app/)。构建：

```bash
cd 2-app
xcodegen generate
open OpenBeneFollowCam.xcodeproj
```

在 Xcode 里选 Team，真机运行。

## 第一次之前

1. 手机装好 App，允许相机和蓝牙。
2. 车轮架空。
3. 准备横屏的手机夹，装车前定好朝向。

## 大概要多久

编译 10 分钟，试车 20 分钟。

下一步：[3-docs/README.md](../3-docs/README.md)。

