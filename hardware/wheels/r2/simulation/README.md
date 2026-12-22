# Wheels R2 电路仿真

本目录保存电路级仿真输入、模型来源、原始波形和分析脚本。仿真通过 KiCad 附带的 ngspice-47 共享库实际运行，未连接实物。最终结果见 `results/summary.json`，待完成的算例列在其中的 `pending_cases`。

## 模型与对应关系

- 开关电源使用 [TI TPS54302 未加密 PSpice 模型](https://www.ti.com/product/TPS54302#design-tools-simulation)，原始下载地址为 https://www.ti.com/lit/zip/slvmbl9 。压缩包和原始文件位于 `models`。保留厂商声明。
- 官方模型标注发布于 2016 年，内部参考为 0.600 V，温度效应未建模。当前设计按数据手册典型参考 0.596 V 计算，两者名义输出有约 0.67% 差异。
- `TPS54302_ngspice.LIB` 仅将内部对外部 EN 引脚的初始条件移到测试电路。原始文件不改动，`scripts/check_inputs.py` 验证修改范围及芯片引脚映射。KLU 算例添加 1 TΩ 数值泄放以避免理想源节点的矩阵问题，未修改芯片控制方程。500 us 兼容性对照只能检查初期启动趋势，不能证明所有工作点等效。
- Q1 使用通用 PMOS 模型，D7 使用通用肖特基模型。它们只用于检查电路功能及假设敏感性，不代表 AO4407A、SS54 的精确器件特性或温度曲线。
- 电源算例核对了现有 BOM 的芯片引脚、电感和反馈分压。每路单独供电，输入串联电阻假设 0.10 Ω，电感 10 µH、DCR 18 mΩ，陶瓷输出电容合并为 44 µF、ESR 5 mΩ。电机另加 200 µF、舵机另加 100 µF，合并 ESR 假设 0.10 Ω。没有提取 PCB 寄生，也未包含全部下游去耦，未取得准确的电容直流偏压曲线。

## 算例

|算例|条件|目的|
|---|---|---|
|engine_rc_smoke|1 kΩ / 1 µF|与解析解比较，验证引擎及数据读取，不是 PCB 测试|
|u1_3v3_resistive_startup|16.8 V 输入，11 Ω 负载，正常软启动|3.3 V 启动|
|u1_3v3_fast_step|0.1 A 基础负载，增加 0.5 A 再卸载|3.3 V 动态响应，旁路软启动，前 400 µs 只作数值初始化|
|u2_12v_full|正常软启动，基础约 0.3 A，6 ms 增加 2.1 A，7 ms 卸载|12 V 起步和负载变化|
|u3_servo_full|正常软启动，基础约 0.1 A，6 ms 增加 1.4 A，7 ms 卸载|约 7 V 电源响应，负载为假设值|
|u2_12v_low_input|输入由 16.8 V 降到 12.4 V，再降到 11.5 V|降压电源接近压差极限时的表现，旁路软启动|
|u2_12v_low_input_full|正常软启动后，同样降低输入电压|替代受快速初始化过冲影响的低压算例|
|q1_reverse_polarity_sweep|输入从 −16.8 V 到 +16.8 V，10 Ω 负载|通用模型的反接功能筛查|
|d7_charge_headroom|16.8 V / 1 A 理想 CC/CV 近似源，电池电压扫描|串联二极管的充电压差影响|
|d7_reverse_leakage|电池电压扫描，触点接 1 MΩ|假设漏电下的高阻触点电压|
|d7_reversed_pack|电池端接反，充电触点接 10 Ω 被动负载|检查绕过 Q1 的充电支路是否仍导通，不模拟实际充电器或 BMS|

电阻基础负载的电流随实际输出电压变化，表中电流为名义值。脉冲电流源模拟负载变化，不模拟完整电机、舵机或 ESP32 行为。充电器模型只近似 CC/CV，不包含电池检测、充电终止、充电电流动态响应及 BMS。

## 复现

在项目根目录使用 Python，需安装 numpy 和 matplotlib，已有 KiCad 10 的 ngspice.dll。可通过 `--dll` 或环境变量 `NGSPICE_DLL` 指定库路径。引擎需要旁边的 `lib/ngspice/*.cm` 代码模型。

```powershell
python hardware/wheels/r2/simulation/scripts/check_inputs.py
python hardware/wheels/r2/simulation/scripts/ngrun.py hardware/wheels/r2/simulation/circuits/u2_12v_full.cir hardware/wheels/r2/simulation/results/u2_12v_full.npz
python hardware/wheels/r2/simulation/scripts/analyze.py
```

重新运行本轮全部正式算例可使用 `python hardware/wheels/r2/simulation/scripts/run_suite.py`，开关模型计算耗时较长。只重新分析现有结果可加 `--analyze-only`，只重新计算指定电路可加 `--case u2_12v_full`。未选入正式测试集的联调算例不计入通过数量。

每个 `.cir` 是独立输入，输出 `.npz` 保存完整时间序列，`.log` 保存求解器信息。图表由原始波形生成。求解器只输出常量、未算到终点或报收敛失败均不算通过。联调失败算例的日志应保留用于追溯。

完整 `.npz` 波形保存在本机项目目录，作为可重新生成的大体积文件排除在 Git 之外。电路、模型、日志、数值结果、图表和查看用 CSV 可纳入版本管理。`results/*_overview.csv` 为重采样数据，峰值计算使用完整波形。

脚本以 ±5% 作为本轮稳态及负载瞬变的初步筛查带，这是分析假设，尚未作为整机验收指标确定。即使在该范围内，也不能认定热设计、稳定裕量、EMC、USB、固件、整机动力学、充电保护或器件极限已验证。仿真涉及的元器件、BMS 和实物线序仍需按验收说明确认。
