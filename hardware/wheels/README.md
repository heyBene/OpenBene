# Wheels 主板

## 外部板卡复用与传感器接入

[资料评估入口](integrations/README.md)包含 OpenBot RTR-520 底板、CH340G/CP2102N 前部超声波板、舵机与 ToF 扩展方案，以及 VL53L8CX 九针模块资料核对。当前属于静态评估，尚未形成最终接线表或完成上电验证。

## R2.1 当前评审版

[工程](r21/kicad/Wheels_R21.kicad_pro) · [联合测试与限制](r21/README.md) · [评审包](releases/Wheels_R21_Review.zip)

可交接审核资料如下。

- [工程师审核 PDF](r21/handoff/Wheels_R21_Engineer_Review.pdf)，含已知问题、5 页原理图和 PCB 正面图。
- [完整 I/O 分配 PDF](r21/docs/io/Wheels_R21_All_IO.pdf)，包含全部模组引脚及外接插座。
- [可编辑 I/O 表格 CSV](r21/docs/io/Wheels_R21_IO.csv)。
- [硬件工程师交接包](r21/handoff/Wheels_R21_Engineer_Handoff.zip)，含工程、BOM、I/O 文件、检查与仿真资料。

J2 经 F2 转接 J10，必须外接充电保护。R10 默认不装，电池采样不可用。低电量重载仍会掉压，未放行生产。

## R2 历史基线

R2 支持两个 12 V、110 RPM 的 520 电机和一个俯仰总线舵机。板框为 66 × 88 mm，四层板，使用外置整包 BMS 的 4S 电池。

从 [KiCad 工程入口](r2/kicad/Wheels_R2.kicad_pro)打开工程。首次评审请先阅读[验收说明](r2/docs/验收说明.md)。该版本已经布线并通过所配置的 KiCad 检查，尚未进行实物验证，部分料号与实物接口仍需确认。

|位置|用途|
|---|---|
|[r2/kicad](r2/kicad/)|可编辑原理图、PCB、工程配置和本地符号及封装库|
|[r2/docs](r2/docs/)|验收说明、原理图 PDF、PCB 分层 PDF|
|[r2/bom](r2/bom/)|BOM 元器件清单|
|[r2/reports](r2/reports/)|ERC、DRC、网络表及引脚核对记录|
|[r2/simulation](r2/simulation/README.md)|电路仿真输入、模型、波形和结果，结论见[仿真报告](r2/simulation/仿真报告.md)|
|[releases/Wheels_R2_Review.zip](releases/Wheels_R2_Review.zip)|R2 仿真前的原始验收快照|
|[releases/Wheels_R2_Simulation_Review.zip](releases/Wheels_R2_Simulation_Review.zip)|含第一轮仿真结果与当前工程的评审包，已标注充电保护待整改项|
|[archive](archive/)|历史方案、旧工程、生成脚本、中间文件和原始压缩包|

后续设计修改以 `r2/kicad` 为准，并同步更新 BOM、说明、检查报告和验收压缩包。保留 `Wheels.pretty`、`WheelsDraft.kicad_sym` 和两个库表，库表通过 `${KIPRJMOD}` 引用本地库。

历史工程与当前 R2 的固件、尺寸和接口定义可能不同。归档中的生成脚本会覆盖生成文件，且部分仍使用旧工作目录结构，只作为设计过程记录保存。迁移记录见 [migration_manifest.json](archive/migration_manifest.json)。
