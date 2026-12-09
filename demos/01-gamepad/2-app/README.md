# 2. App：官方 OpenBot App

这个 Demo **默认使用官方 OpenBot App**。我们内部那份带轮速 PWM 调节的改版不作为默认，只在需要时单独使用。

官方仓库：<https://github.com/isl-org/OpenBot>

| 平台 | 位置 | 说明 |
| --- | --- | --- |
| Android | <https://github.com/isl-org/OpenBot/tree/master/android> | 用 Android Studio 打开构建；仓库 README 里也有安装方式 |
| iOS | <https://github.com/isl-org/OpenBot/tree/master/ios> | 用 Xcode 打开构建 |

> 如果上面的目录链接失效，从仓库根目录进 `android/` 或 `ios/` 即可；官方仓库偶尔会调整目录名。

## 为什么默认官方版

- 教程里写的按钮和界面，和别人从官方仓库装出来的一致，照着做能复现。
- 官方版跟着 OpenBot 固件一起更新，协议对得上。
- 我们自己那份 PWM 版是调试用的，界面和官方有差异，不适合作为入门默认。

## 需要离线装机时

把 APK 复制到本目录即可，`*.apk` 已忽略，不会误提交进仓库。iOS 请直接在 Xcode 里装到真机。

## 版本说明

教程按官方仓库当前默认分支的版本编写。如果你装的版本界面不同，以官方仓库的 README 为准，并告诉我具体差异，我来同步。

