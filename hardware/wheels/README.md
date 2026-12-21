# Wheels 主板

当前设计为 R2，支持两个 12 V、110 RPM 的 520 电机和一个俯仰总线舵机。板框为 66 × 88 mm，四层板，使用外置整包 BMS 的 4S 电池。

从 [KiCad 工程入口](r2/kicad/Wheels_R2.kicad_pro)打开工程。首次评审请先阅读[验收说明](r2/docs/验收说明.md)。该版本已经布线并通过所配置的 KiCad 检查，尚未进行实物验证，部分料号与实物接口仍需确认。

|位置|用途|
|---|---|
|[r2/kicad](r2/kicad/)|可编辑原理图、PCB、工程配置和本地符号及封装库|
|[r2/docs](r2/docs/)|验收说明、原理图 PDF、PCB 分层 PDF|
|[r2/bom](r2/bom/)|BOM 元器件清单|
|[r2/reports](r2/reports/)|ERC、DRC、网络表及引脚核对记录|
|[releases/Wheels_R2_Review.zip](releases/Wheels_R2_Review.zip)|当前 R2 验收资料压缩包|
|[archive](archive/)|历史方案、旧工程、生成脚本、中间文件和原始压缩包|

后续设计修改以 `r2/kicad` 为准，并同步更新 BOM、说明、检查报告和验收压缩包。保留 `Wheels.pretty`、`WheelsDraft.kicad_sym` 和两个库表，库表通过 `${KIPRJMOD}` 引用本地库。

历史工程与当前 R2 的固件、尺寸和接口定义可能不同。归档中的生成脚本会覆盖生成文件，且部分仍使用旧工作目录结构，只作为设计过程记录保存。迁移记录见 [migration_manifest.json](archive/migration_manifest.json)。
