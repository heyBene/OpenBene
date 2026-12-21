# 历史记录

本目录保留 Wheels 早期需求、设计草稿、旧版 PCB、R2 生成过程文件和历史压缩包。最新工程位于 [r2/kicad](../r2/kicad/)，当前验收包位于 [releases](../releases/)。

- `Wheels_R2` 保存 R2 原工作目录及生成脚本。
- `Wheels_V3_EDA_draft`、`Wheels_V3_110RPM_v0.3`、`Wheels_V3_PCB_v0.4`、`Wheels_Integrated_60x80` 保存各阶段工程。
- `Wheels_新主板_独立设计` 和 `planning` 保存需求及接口讨论资料。
- `packages` 保存迁移前的原始压缩包。
- `session-state` 保存原 KiCad 本机界面状态。
- `migration_manifest.json` 记录迁移时的原路径、目标路径和 SHA-256。它记录迁移瞬间的内容，后续正式工程修改不回写这份记录。

归档内容保留原样，旧路径、旧检查状态和设计假设仅供追溯。重新执行历史生成脚本前应检查路径、依赖和覆盖行为。
