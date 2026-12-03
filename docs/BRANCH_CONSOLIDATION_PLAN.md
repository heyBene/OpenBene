# 分支合并与仓库结构整理方案

> 最后更新：2026-12-03 · 状态：合并与结构整理已完成，待确认是否推送 main

本方案基于对 `origin/*` 全部 15 个分支的实际比对，已在 `codex/consolidate-branches` 分支上完成合并和结构整理。

## 1. 分支现状

### 1.1 已经全部在 main 里的分支（可以删除）

以下分支没有任何 main 之外的提交，删除只损失分支名，不损失代码：

| 分支 | 说明 |
| --- | --- |
| `copilot/34`、`copilot/haoran-summary-phase-3` | 与 main 相同的提交 |
| `feature/nerfcapture-lidar-integration` | 已并入 |
| `task/obstacle-avoidance-setup`、`task/obstacle-clustering`、`task/lidar-preprocessing` | 已并入 |
| `rescue/ble-rawpayload-20260605` | 已并入 |

### 1.2 还没进 main 的分支

| 分支 | 新增提交 | 影响范围 | 处理结果 |
| --- | --- | --- | --- |
| `docs/zenoh-transport-plan` | 1 | 411 行评估文档 + README 链接 | 已合并，README 冲突保留库内相对链接 |
| `feature/zenoh-android-transport` | 8 | 新增 `apps/zenoh-android/` | 已合并 |
| `feature/zenoh-ios-transport` | 12 | 新增 `apps/zenoh-ios/`（含 vendored xcframework） | 已合并 |
| `codex/ios-first-build` | 3 | 室内导航 iOS/Android 代码，约 1.1 万行 | 已合并到 `apps/indoor-nav/` |
| `copilot/summarize-work-updates` | 2 | 一份会议纪要 | 已合并 |
| `copilot/fix-build-errors-add-lidar-support` | 7 | 2 月的 LiDAR 深度采集 | 暂时未合并，见第 5 节 |

## 2. 已完成的工作

- 从 `origin/main` 建 `codex/consolidate-branches`，依次合入 5 个分支，形成一条合并链。
- 合并后所有 Zenoh 文档改为指向仓库内路径，去掉指向 feature 分支的 GitHub 绝对链接。
- 根目录从 12 个一级条目收敛到 `apps/`、`openbene_sdk/`、`openbot/`、`docs/` 加标准文件。
- `apps/robot-app/lib/` 的 42 个 Dart 源文件原先被忽略规则挡在库外，已补进版本库。
- 未提交的产品文档（RTR 简报、定位分析、车队路线图）与两张设备截图也已收进新结构。

## 3. 目标结构

```text
OpenBene/
├─ openbene_sdk/                 # PC 端 Python SDK
├─ openbot/                      # 固件基线（openbot.ino）
├─ apps/
│  ├─ mobile-control/            # Flutter 手机端 App（WebSocket 控制）
│  ├─ robot-app/                 # 机器人侧 Flutter App
│  ├─ indoor-nav/                # AR 室内导航 Demo
│  │  ├─ android/                #   Android 增强版（ARCore + 地图规划）
│  │  ├─ android-arindoornav/    #   Android 节点链版本
│  │  ├─ ios/                    #   iOS（ARKit + OpenBotNavKit）
│  │  ├─ shared/                 #   地图、可打印锚点、navcore 参考实现
│  │  ├─ docs/                   #   Demo 专属说明
│  │  └─ arindoornav-original/   #   上游原版快照
│  ├─ zenoh-android/             # Zenoh Android SDK 与验证 App
│  └─ zenoh-ios/                 # Zenoh iOS SDK、验证 App 与 PC 控制台
├─ docs/                         # 仓库级文档
│  └─ product/                   #   产品简报、定位、车队路线图
└─ README.md / README.zh-CN.md / CHANGELOG.md / CONTRIBUTING.md / LICENSE / SECURITY.md
```

## 4. 验证结果

- `openbene_sdk` 与 `apps/zenoh-ios/pc`、`apps/indoor-nav/shared` 的 Python 代码全部通过语法编译。
- `apps/indoor-nav/shared/navcore` 的 86 个单元测试全部通过。
- README、架构文档、贡献指南里的相对链接都能解析到实际文件。
- 目录内所有路径引用已批量更新，`git grep` 不再有指向旧目录的引用。
- iOS 工程与 Android Gradle 构建未在本机验证，需要 macOS / Android SDK 环境复跑。

## 5. 待确认的决策

1. 旧 LiDAR 分支 `copilot/fix-build-errors-add-lidar-support`：把 LiDAR 深度采集移植到当前 SDK 与 App 结构后再合并／只打 tag 归档／按原样解冲突合并。
2. `arindoornav-original/`（上游原版快照，含多份 JPEG 锚点图）：保留在库内／移到 LFS／移出仓库。
3. 是否把 `openbene_sdk/` 改成 `sdk/python/`、`openbot/` 改成 `firmware/openbot/`；这会牵动 CI 与外部引用，建议单独一轮。

## 6. 执行限制

- 当前工作区的 `.git` 目录默认只读，整理结果已落在本地分支 `codex/consolidate-branches`。
- 本机暂时连不上 GitHub，推送需要等网络恢复。
