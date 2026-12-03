# 分支合并与仓库结构整理方案

> 最后更新：2026-12-03 · 状态：合并与结构整理已完成，本地 main 就绪，待确认推送

## 1. 分支现状

### 1.1 已经全部在 main 里的分支（可以删除）

| 分支 | 说明 |
| --- | --- |
| `copilot/34`、`copilot/haoran-summary-phase-3` | 与 main 相同的提交 |
| `feature/nerfcapture-lidar-integration` | 已并入 |
| `task/obstacle-avoidance-setup`、`task/obstacle-clustering`、`task/lidar-preprocessing` | 已并入 |
| `rescue/ble-rawpayload-20260605` | 已并入 |
| `docs/zenoh-transport-plan` | 本次合并 |
| `feature/zenoh-android-transport`、`feature/zenoh-ios-transport` | 本次合并 |
| `codex/ios-first-build` | 本次合并 |
| `copilot/summarize-work-updates` | 本次合并 |

### 1.2 唯一还没进 main 的分支

`copilot/fix-build-errors-add-lidar-support`：2 月的 LiDAR 深度采集，改动的是已废弃的目录布局（`openbene_sdk/src/sensors.py`、`openbot-mobile-control/lib/services/app_state.dart`），有 5 处冲突。它的 Flutter 代码与当前主导航 App 的改动重叠，没有验证过能否共用。建议移植 LiDAR 能力到当前结构后再合并；若暂不需要，打 tag 归档即可，代码不会丢。

## 2. 已完成的工作

- 本地 `main` 依次合入 5 个分支，形成一条可追溯的合并链（`origin/main` 之后 36 个提交，其中 5 个合并提交）。
- 合并时只解决了一处真实冲突：README 里两边都加了同一份 Zenoh 文档链接，保留库内相对链接，删掉合并后会失效的分支绝对链接。
- 根目录从 12 个一级条目收敛到 `apps/`、`openbene_sdk/`、`openbot/`、`docs/` 加标准文件。
- `apps/robot-app/lib/` 的 42 个 Dart 源文件原先被 `lib/` 忽略规则挡在库外，已补进版本库；新版克隆可以直接构建。
- 修掉了把移动端 iOS / Linux / macOS / Windows / Web 平台目录整体忽略的规则。
- 未提交的产品文档（RTR 简报、定位分析、车队路线图）与两张设备截图已收进 `docs/product/` 与 `apps/indoor-nav/docs/screenshots/`。
- 旧目录 `New demo/`、`openbot-mobile-control/`、`zenoh_android/`、`apps/robot_app/` 已逐个文件比对，与原内容一致后移到临时备份区，工作区现在就是新结构。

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
│  │  ├─ docs/                   #   Demo 说明与设备截图
│  │  └─ arindoornav-original/   #   上游原版快照
│  ├─ zenoh-android/             # Zenoh Android SDK 与验证 App
│  └─ zenoh-ios/                 # Zenoh iOS SDK、验证 App 与 PC 控制台
├─ docs/                         # 仓库级文档
│  └─ product/                   #   产品简报、定位、车队路线图
└─ README.md / README.zh-CN.md / CHANGELOG.md / CONTRIBUTING.md / LICENSE / SECURITY.md
```

## 4. 验证结果

- `apps/indoor-nav/shared/navcore` 的 86 个单元测试全部通过。
- `openbene_sdk`、`apps/zenoh-ios/pc`、`apps/indoor-nav/shared` 的 Python 代码通过语法编译。
  `openbene_sdk/tests/obstacle_avoidance` 中的 3 个用例需要 pytest，本机未安装，其余 13 个用例通过。
- README、架构文档、贡献指南中的相对链接都能解析到实际文件；剩下的断链都在本地工作区或历史变更记录里，不属于公开文档。
- 未在本机验证：iOS 工程构建（需要 macOS）、Android Gradle 构建，以及移动端 `flutter analyze`（在此执行环境中没有产出结果）。

## 5. 待确认的决策

1. 是否把本地 `main` 推送到 GitHub：这是对 main 的正式改写，远程所有相关分支都会显示为已合并。
2. 远程分支的清理：推送后删除 14 个已合并分支，只保留 `main` 与旧 LiDAR 分支（或给它打 tag 后删除）。
3. `apps/indoor-nav/arindoornav-original/`（上游原版快照，含多份 2 MB 的 JPEG 锚点图）：保留在库内／移到 LFS／移出仓库。
4. 是否继续把 `openbene_sdk/` 改成 `sdk/python/`、`openbot/` 改成 `firmware/openbot/`；会牵动 CI 与外部引用，建议单独一轮。

## 6. 现状与回退

- 本地 `main` 已指向整理结果；切换前的未提交改动保存在 `git stash`（名称 `pre-consolidation-worktree (2026-12-03)`）。
- 旧目录备份在 `C:\\Users\\jiken\\AppData\\Local\\Temp\\openbene-old-trees-20261203`。
- 远程 `origin/main` 未改动；如需回退，`git reset --hard origin/main` 即可。
- 本机暂时连不上 GitHub（`Failed to connect to github.com port 443`），推送需要等网络恢复。
