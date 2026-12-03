# 分支合并与仓库结构整理方案

> 起草日期：2026-12-03 · 状态：待讨论确认

本方案基于对 `origin/*` 全部 15 个分支的实际比对，并在本地临时副本中做了一次完整的合并演练（未改动真实仓库）。

## 1. 分支现状

### 1.1 已经全部在 main 里的分支（可直接删除）

以下分支没有任何 main 之外的提交，删除只损失分支名，不损失代码：

| 分支 | 说明 |
| --- | --- |
| `copilot/34`、`copilot/haoran-summary-phase-3` | 与 main 相同的提交 |
| `feature/nerfcapture-lidar-integration` | 已并入 |
| `task/obstacle-avoidance-setup`、`task/obstacle-clustering`、`task/lidar-preprocessing` | 已并入 |
| `rescue/ble-rawpayload-20260605` | 已并入 |

### 1.2 还没进 main 的分支

| 分支 | 新增提交 | 影响范围 | 合并难度 |
| --- | --- | --- | --- |
| `docs/zenoh-transport-plan` | 1 | 411 行评估文档 + README 链接 | 仅 README / README.zh-CN 重复插入同一条链接，保一条即可 |
| `feature/zenoh-android-transport` | 8 | 新增 `zenoh_android/`（26 文件） | 无冲突 |
| `feature/zenoh-ios-transport` | 12 | 新增 `zenoh_ios/`（863 文件，含 787 个 vendored xcframework 文件）、附带 `zenoh_android/` | 无冲突 |
| `codex/ios-first-build` | 3 | `New demo/` 121 文件，约 1.1 万行 iOS 导航代码 | 无冲突 |
| `copilot/summarize-work-updates` | 2 | 新增一份会议纪要 | 无冲突 |
| `copilot/fix-build-errors-add-lidar-support` | 7 | 2 月的 LiDAR 深度：SDK `sensors.py`、Flutter `app_state.dart`、iOS `LiDARBridge.swift` | 5 处冲突，且用了已废弃的目录布局 |

演练结果：前 5 个分支合并后能形成一条干净的合并链；只有旧 LiDAR 分支需要单独决策。

## 2. 合并顺序（阶段 A）

1. 从 `origin/main` 建 `codex/consolidate-2026-12`。
2. 依次合入：`docs/zenoh-transport-plan` → `feature/zenoh-ios-transport` → `feature/zenoh-android-transport` → `codex/ios-first-build` → `copilot/summarize-work-updates`。
3. `docs/zenoh-transport-plan` 的冲突：两边的 README 都只是想加同一份文档的链接，保留 `docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md` 的相对链接，删掉指向 feature 分支的 GitHub 绝对链接（分支合并后那些链接会失效）。
4. 旧 LiDAR 分支按第 4 节的决策处理。
5. 验证：`openbene_sdk` 的 pytest、可用的 `flutter analyze`；合并前后对 `New demo` 的 iOS 工程做一次构建检查（需要 macOS，确认后再做）。
6. 合入 main 后，删除 7 个已并入分支 + 已合并的 5 个分支，只留 `main`。

## 3. 结构问题诊断

当前根目录有 12 个一级条目，粒度不一致：

- `apps/` 里只有一个 `robot_app`，另外两个 App（`openbot-mobile-control/`、`New demo/`）却放在根目录。
- `New demo/` 名字带空格，工具链里引用容易出问题；里面其实是一个"室内导航"产品族：3 个 App 变体 + shared + 自有 docs + vendored 原版。
- `zenoh_android/`、`zenoh_ios/` 是新的传输层原型，和 App 混在同一层。
- `New demo/docs/` 与根 `docs/` 分成两套文档。
- `.gitignore` 的 `lib/` 规则会忽略 `apps/robot_app/lib/`：该 App 的 Dart 源码目前 0 个文件入库，全新克隆无法构建。这是必须修的 bug。
- 已入库的 `openbene_sdk/examples/demo_data/` 有 192 个文件、4.3 MB 样例图片。

## 4. 建议的目标结构

保守版（推荐）：只收拢 App 区，SDK 与固件保持现有路径，避免打断 CI、文档和外部引用。

```text
OpenBene/
├─ openbene_sdk/                 # PC 端 Python SDK（保持）
├─ openbot/                      # 固件基线（保持）
├─ apps/
│  ├─ robot-app/                 # 原 apps/robot_app
│  ├─ mobile-control/            # 原 openbot-mobile-control
│  ├─ indoor-nav/                # 原 "New demo"
│  │  ├─ android/                #   原 Android
│  │  ├─ android-arindoornav/    #   原 Android-ARIndoorNav
│  │  ├─ ios/                    #   原 IOS
│  │  ├─ shared/                 #   地图、锚点、navcore 参考实现
│  │  ├─ arindoornav-original/   #   原版对照（可考虑移出 Git）
│  │  └─ docs/
│  └─ zenoh/
│     ├─ android/                # 原 zenoh_android
│     └─ ios/                    # 原 zenoh_ios
├─ docs/                         # 仓库级文档，吸收 New demo/docs 中属于平台层的部分
└─ README.md / README.zh-CN.md / CHANGELOG.md / CONTRIBUTING.md / LICENSE / SECURITY.md
```

如果希望更彻底，可以把 `openbene_sdk/` 改成 `sdk/python/`、`openbot/` 改成 `firmware/openbot/`。改动面更大（CI 的 `working-directory`、安装文档、外部引用都要跟着改），建议单独一轮做。

同时修掉：

- 根 `.gitignore` 的 `lib/` 改为 `/lib/`，删掉为 `openbot-mobile-control/lib` 打的补丁式例外；补提交 `apps/robot_app/lib/`。
- `New demo/_ref/` 里的嵌套 Git 仓库不参与构建，改为 LFS 或移出仓库。

## 5. 需要确认的决策

1. 结构整理的范围：只收拢 `apps/`（推荐）／连 SDK、固件一起重组／先只合并分支。
2. 旧 LiDAR 分支：把功能移植到当前 SDK 与 App 布局后再合并（推荐）／按原样手工解冲突合并／只打 tag 归档不合并。
3. `New demo` 的处理：迁到 `apps/indoor-nav` 并改小写目录（推荐）／保留原名只移动到 `apps/` 下／暂不动。

## 6. 执行限制

- 当前工作区的 `.git` 目录是只读的，正式合并需要在能写 Git 的副本里做，或者放开该目录权限。
- 本机暂时连不上 GitHub（`Failed to connect to github.com port 443`），推送要等网络恢复。
- 合并演练副本位于 `C:\Users\jiken\Desktop\OpenBene\.merge-sandbox`，确认方案后可删除。

