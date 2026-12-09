# 1. 准备：AR 室内导航

## 你需要什么

| 东西 | 要求 |
| --- | --- |
| Android 手机 | 支持 ARCore，装 Google Play Services for AR |
| 或 iPhone | iOS 16+，ARKit |
| 打印锚点 | 200mm 实际宽度，平贴地面 |
| 手机支架 | 采集和执行保持同一角度 |
| 小车 | BLE 支持 `c<左>,<右>` 指令 |
| 空间 | 3–4 米平地，能放下 4 个锚点 |

## 软件

- Android 地图版：[ `../2-app/android/` ](../2-app/android/)
- Android 节点链：[ `../2-app/android-arindoornav/` ](../2-app/android-arindoornav/)
- iOS：[ `../2-app/ios/` ](../2-app/ios/)
- 锚点图、地图 JSON、navcore：`../2-app/shared/`

## 第一次之前

1. 按 200mm 实际尺寸打印锚点，不要"适应纸张"。
2. 贴平，箭头朝行进方向，别被踩翘。
3. 车轮架空，先测 PWM 三项方向。

## 大概要多久

布置 20 分钟，第一次跑通 30 分钟；iOS 还要加编译时间。

下一步：[3-docs/README.md](../3-docs/README.md)。

