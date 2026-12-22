"""Build review report from computed results, including incomplete/failed cases."""
from pathlib import Path
import csv
import json
import numpy as np

b = Path(__file__).resolve().parents[1]
r = b/'results'
s = json.loads((r/'summary.json').read_text('utf8'))
lines = ['**Wheels R2 第一轮电路仿真报告**', '',
    '本轮实际调用 KiCad 附带的 ngspice-47，使用 TI 开关电源模型和通用保护器件模型。PCB 未接实物，原理图和 PCB 未修改。', '',
    '**当前有充电支路的反接保护覆盖缺口，需要整改后再评估整板放行。**', '',
    '**电源结果**', '',
    '|算例|末段平均输出|关键观测|本轮判读|', '|---|---|---|---|']
labels = {'u1_3v3_resistive_startup':'3.3 V 正常软启动', 'u1_3v3_fast_step':'3.3 V 负载变化',
          'u2_12v_full':'12 V 正常软启动及负载变化', 'u3_servo_full':'约 7 V 正常软启动及负载变化'}
for name,label in labels.items():
    c = s['cases'].get(name)
    if not c:
        lines.append(f'|{label}|待完成|无完整波形|不判定|'); continue
    observations = f"启动最高 {c.get('normal_startup_peak_V',c['startup_peak_V']):.3f} V"
    if 'load_interval_min_V' in c:
        observations = f"负载增加最低 {c['load_interval_min_V']:.3f} V，卸载最高 {c['unload_250us_max_V']:.3f} V"
    ok = c['steady_mean_within_screening_band'] and c.get('transient_within_screening_band',True) and c.get('startup_peak_within_screening_band',True)
    lines.append(f"|{label}|{c['final_average_V']:.3f} V|{observations}|{'本轮电压筛查通过' if ok else '存在超出筛查带的结果，需要复核'}|")
    d = np.load(r/(name+'.npz'));t = d['time'];sample = np.linspace(t[0],t[-1],2001)
    with (r/(name+'_overview.csv')).open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.writer(f);w.writerow(['time_s','vin_V','vout_V','inductor_A'])
        w.writerows(zip(sample,*[np.interp(sample,t,d[k]) for k in ['vin','out','l1#branch']]))
lines += ['', '筛查带取设计典型输出的 ±5%，用于本轮初步筛查，尚未确定为整机验收指标。TI 模型参考为 0.600 V，设计按现版数据手册典型 0.596 V 计算，因此模型期望输出分别约为 3.318 V、12.060 V 和 7.020 V。', '',
    '3.3 V 快速负载算例旁路软启动，前 400 µs 只作数值初始化。其初始化阶段出现约 4.196 V 过冲，不能当作真实上电结论。真实上电结论使用另一个正常软启动算例。所有原始波形均保留。', '',
    '**低输入电压**', '']
if 'u2_12v_low_input_full' in s['cases']:
    lines += ['|输入平均值|输出窗口平均值|窗口内输出变化|', '|---|---|---|']
    for row in s['cases']['u2_12v_low_input_full']['windows']:
        lines.append(f"|{row['vin_average_V']:.3f} V|{row['vout_average_V']:.3f} V|{row['window_change_V']:+.3f} V|")
    lines += ['', '输出仍有明显变化的窗口只能用于观察趋势，不能作为已稳定的精确掉压值。降压拓扑无法在输入低于目标时维持 12 V，低电量转速需要结合实测决定。']
else:
    lines += ['正常软启动低压算例待完成。']
lines += ['', '快速初始化版本 `u2_12v_low_input` 的过冲延续到输入变化阶段，测试状态为不确定，未计为通过。正常软启动版本用于复核。', '',
    '**充电和反接支路**', '',
    'Q1 仅串联在主板供电支路，J2 → F2 → D7 → BAT_P 的充电路径绕过它。电池反接时，D7 可能导通，使充电触点出现反向电压，并在接入外部负载或充电器时形成异常电流通路。外置 BMS 和充电器能否阻断该组合故障尚未验证。', '',
    '补充算例在充电触点接 10 Ω 被动等效负载、电池端接反 −16.8 V 时，通用二极管模型给出充电触点约 −16.35 V，负载电流幅值约 1.64 A。这仅说明板内存在通路，不能当作真实故障电流预测，未建模 BMS、保险丝动作或真实充电器。前期通用 CC/CV 充电器反接算例可能进入负输出电压象限，故保留为联调诊断，不用它预测实际充电器行为。', '',
    'D7 采用通用肖特基模型，充电源近似为 16.8 V / 1 A CC/CV，忽略充电器的检测、终止逻辑和 BMS。模拟电池为固定电压源，不能据此计算充电时长或断言实际电池无法充满。', '',
    '|假设电池电压|模拟充电电流|', '|---|---|']
for v in ['16.2','16.4','16.6','16.7']:
    lines.append(f"|{v} V|{s['protection']['d7_charge_current_A_generic'][v]*1000:.2f} mA|")
lines += ['', '串联二极管会显著改变充电尾段，需要用选定的充电器和 BMS 验证终止、均衡及充电触点行为。应评估采用低压降有源防反灌方案，不能提高充电器电压来补偿。', '',
    '在本轮假设的约 10 µA 漏电和 1 MΩ 测量负载下，断开充电器后的触点可显示约 10 V。这个数值属于假设敏感性示例，并非 SS54 的实测漏电或触点电压。D7 不能视作完全电气隔离。', '',
    '通用 PMOS 模型的反接扫描符合预期功能方向，负输入时输出近零，正输入时导通。这未验证 AO4407A 的精确导通电阻、浪涌、温度、器件失效或保险丝分断行为。', '',
    '**覆盖范围与后续判断**', '',
    '本轮没有模拟三路电源共用电池时的相互影响，没有完整电机、编码器、舵机和 ESP32 行为模型，也没有验证 PCB 寄生、器件温升、USB、EMC、开关电源环路裕量、热态性能、电感饱和及电容直流偏压后的极限工况。舵机型号仍未确认，约 7 V 供电暂不能接入实物。', '',
    '当前结果只能支持对应假设工况下的电路判断，整板尚不能认定通过工程验收或据此直接投产。保护与充电方案仍有明确待复核项。', '',
    '**复现与原始资料**', '',
    '- [仿真说明](README.md)列出模型、假设和命令。',
    '- [结构化结果](results/summary.json)包含详细数值与尚未完成的算例。',
    '- `results/*.npz` 保存完整自适应时间序列，`*_overview.csv` 是均匀重采样的查看用数据，不能替代原始数据用于计算峰值。',
    '- [输入映射核对](results/input_mapping_check.json)记录实体芯片与模型引脚映射和模型文件哈希。',
    '- [文件指纹](results/source_sha256.json)记录电路、模型和本轮对应的 KiCad 文件。',
    '- 调试日志保留失败和中止记录，未计入测试通过数量。', '',
    '模型来源见 [TI TPS54302](https://www.ti.com/product/TPS54302#design-tools-simulation)。仿真引擎说明见 [KiCad 10 仿真文档](https://docs.kicad.org/10.0/en/eeschema/eeschema.html#simulator)。', '']
if s['pending_cases']:
    lines.insert(2,'本报告尚有未完成算例，详见结构化结果。')
(b/'仿真报告.md').write_text('\n'.join(lines),encoding='utf8')
formal = {'u1_3v3_resistive_startup','u1_3v3_fast_step','u2_12v_full','u3_servo_full','u2_12v_low_input_full',
          'q1_reverse_polarity_sweep','d7_charge_headroom','d7_reverse_leakage','d7_reversed_pack'}
notes = {
 'engine_rc_smoke':'engine check only; compare with analytic RC response',
 'u1_3v3_startup':'interrupted; replaced by resistive startup harness; no complete result',
 'u2_12v_step':'initialization failed; replaced by normal-soft-start full test',
 'u2_12v_low_input':'completed but inconclusive because initialization transient persists',
 'vendor_compatibility_klu':'matrix/initial-condition compatibility failure',
 'vendor_compatibility_klu_adapted':'matrix/initial-condition compatibility failure',
 'vendor_compatibility_500us':'limited early-startup compatibility comparison only',
 'vendor_compatibility_klu_rshunt':'limited early-startup compatibility comparison only',
 'd7_reversed_pack_charger_generic':'diagnostic only: generic CC/CV source may enter negative-output-voltage quadrant; not a real charger failure-current model',
}
states = {}
for f in sorted((b/'circuits').glob('*.cir')):
 name=f.stem
 states[name]={'role':'formal subcircuit test' if name in formal else 'engine/compatibility/unused harness',
               'complete_waveform_exists':(r/(name+'.npz')).exists(),
               'note':notes.get(name,'see summary.json; model and coverage limitations apply' if name in formal else 'not selected for formal suite; not counted as passed')}
(r/'run_status.json').write_text(json.dumps(states,indent=2),encoding='utf8')
print('Report generated; pending',s['pending_cases'])
