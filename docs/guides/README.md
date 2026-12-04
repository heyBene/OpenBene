# App 教程索引（AI 阅读版）

> 这些教程由解析各自 App 的界面代码/资源整理而成，配图为布局示意图，不是真机截图。
> 与真机不一致时，以 App 内的实际界面为准。
>
> 只想先跑起来：见 [Demo 清单](../demos.md)，里面有每个 Demo 的启动命令和平台要求。

| App | 位置 | 平台 | 教程 |
| --- | --- | --- | --- |
| OpenBot 官方 App（PWM 版） | 独立 APK `org.openbot.app.robot` | Android | [openbot-app-beginner-guide.zh-CN.md](openbot-app-beginner-guide.zh-CN.md) |
| 手机端控制 App | `apps/mobile-control/` | Flutter（Android / iOS） | [mobile-control-guide.zh-CN.md](mobile-control-guide.zh-CN.md) |
| 机器人端 / 手柄 App | `apps/robot-app/` | Flutter（Android / iOS） | [robot-app-guide.zh-CN.md](robot-app-guide.zh-CN.md) |
| AR 锚点导航（地图版） | `apps/indoor-nav/android/` | Kotlin + ARCore | [indoor-nav-android-guide.zh-CN.md](indoor-nav-android-guide.zh-CN.md) |
| AR 节点链导航（Android） | `apps/indoor-nav/android-arindoornav/` | Kotlin + ARCore | [indoor-nav-android-arindoornav-guide.zh-CN.md](indoor-nav-android-arindoornav-guide.zh-CN.md) |
| AR 锚点导航（iOS） | `apps/indoor-nav/ios/` | Swift + ARKit | [indoor-nav-ios-guide.zh-CN.md](indoor-nav-ios-guide.zh-CN.md) |
| 纯净跟随拍摄版 | `apps/follow-cam/` | Swift + ARKit（iOS 16+） | [follow-cam-guide.zh-CN.md](follow-cam-guide.zh-CN.md) |
| Zenoh Android 验证 App | `apps/zenoh-android/` | Kotlin | [zenoh-android-guide.zh-CN.md](zenoh-android-guide.zh-CN.md) |
| Zenoh iOS 验证 App | `apps/zenoh-ios/` | SwiftUI | [zenoh-ios-guide.zh-CN.md](zenoh-ios-guide.zh-CN.md) |

## 阅读顺序建议

1. 只想把车开起来：先看 OpenBot 官方 App，或 `mobile-control` + `robot-app` 组合。
2. 想做室内定点导航：按 Android 地图版 → Android 节点链 → iOS 的顺序。
3. 只关心传输性能：看两个 Zenoh 教程。
4. 要拍跟随镜头、画面里不能有框和按钮：看 FollowCam 教程。
