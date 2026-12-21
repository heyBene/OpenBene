# Wheels V3：KiCad 元器件摆放草稿 v0.3

2026-12-19。按“先摆放元器件，连线及未确定的 I/O 一起确认”的要求制作。

本版按两台 JGB37-520 12 V 110 RPM（90∶1）设计。详见 520电机核对记录.md。电机页列出商家线束编号和估算的 1980 次/圈，未修改固件。
 
已修正旧版 U1 排针映射。依微雪原厂图，P2 第 1、21、22 脚为 GND，第 2、3 脚为 TXD0、RXD0。请使用本版的排针表。

## 打开方法

1. 从 [KiCad 官方 Windows 下载页](https://www.kicad.org/download/windows/) 安装稳定版。建议保留默认符号库和封装库，便于后续设计。
2. 保持工程文件在同一个文件夹，打开 `Wheels_V3.kicad_pro`，再打开其中的 `Wheels_V3.kicad_sch`。也可以在原理图编辑器中直接打开该根原理图。
3. 根页有三个层级图块，进入后可编辑各页器件。符号已嵌入原理图，附带本地 `WheelsDraft.kicad_sym` 和 `sym-lib-table`，不需要安装第三方器件库。

第一轮安装后需要用实际 KiCad 验证打开、显示及保存。若提示文件解析错误，保留原始文件并记录错误位置；本轮没有声称已经通过 KiCad 打开验证。

## 文件内容

| 文件 | 用途 |
|---|---|
| `Wheels_V3.kicad_pro` | 工程入口及基本项目配置 |
| `Wheels_V3.kicad_sch` | 总览与三个层级入口 |
| `01_Controller_Interfaces.kicad_sch` | 现有 ESP32-S3 开发板完整两组排针、舵机 UART/供电接口、外置 URT-1 功能参考、霍尔和继电器控制接口 |
| `02_Motor_Drivers.kicad_sch` | 两只 DRV8870DDAR、两组驱动限流/VREF 候选元件、去耦/储能电容、两个六芯电机接口 |
| `03_Power_Monitor.kicad_sch` | 电池/开关/充电电极接口、INA219 SOIC-8 候选电路元件、保护器件候选、逻辑/舵机稳压器功能占位 |
| `Component_Review.csv` | 38 个摆放对象及逐项待确认事项；不是采购 BOM |
| `U1_Header_Reference.csv` | 开发板原厂图 P1/P2 引脚编号对照，不是已验证的 PCB 封装 |
| `Wheels_V3_IO_v0.1.csv` | 之前的 GPIO 提案，尚未连线或修改固件 |
| `Schematic_Review_Preview.pdf`、`*_preview.png` | 从原理图文件读取后用脚本绘制的预览；不是 KiCad 导出或兼容性证明 |
| `Validation_Report.json` | 本轮脚本结构检查结果及验证边界 |
| `build_draft.py` | 生成脚本。后续在 KiCad 手工修改后，不要直接重跑覆盖编辑成果 |

## 已做与未做

- 已制作 4 页原理图：1 页总览、3 页模块；摆放 38 个器件/模块/接口对象。
- 全部未连接电气网络，全部未分配 PCB 封装；未生成 PCB、布线、Gerber 或生产 BOM。
- DRV8870 引脚按 TI DDA 手册，INA219 按 **SOIC-8** 引脚定义；两种 INA219 封装的脚号不同，后续换封装必须重新核对。
- ESP32-S3 开发板采用原厂图中的 P1/P2 编号，本地引脚编号为 `P1_01` 等；需要在封装阶段核对实物方向、排距和尺寸。
- DRV8870 符号的 `9` 表示裸露散热焊盘；它在手册中没有普通引脚号，后续必须与实际封装的焊盘编号对应。
- 连接器只使用通用 1~N 编号占位。旁注中的功能集合不等于六芯电机或其他插头的物理针序。
- `M1` 是现有外置 URT-1 的功能参考；`M2/M3` 是尚未选型的稳压器功能占位。三者都从主板 BOM 和 PCB 中排除，不代表已有实际封装或确定内部电路。
- 电阻、电容、保险及 TVS 的 `TBD` 项不能直接采购；D1 仅画两端保护器件占位，尚未确定 TVS 极性及型号。
- INA219 先放入板载 SOIC-8 IC 作为候选，与旧版整块 GY-219 模块不是同一个 PCB 封装。保留旧模块还是集成芯片可在审阅时调整。
- 没有麦克风阵列、防跌落或 iPad 充电接口。

脚本检查了括号及结构、位号和 UUID 唯一性、库符号与实例引脚集合、层级路径、文件引用和 1.27 mm 引脚网格；读取生成文件后检查预览布局。**尚未用 KiCad 打开，尚未运行 ERC/DRC，尚无实物验证。** 未连线阶段的 ERC 会出现未连接提示，不应批量添加未连接标记掩盖它们。

## 下一轮共同确定

1. 先看模块和接口是否齐全，确认保留开发板/URT-1、INA219 集成方式及 GPIO 提案。
2. 确认电机六线针序、编码器供电与输出形式，再补 MCU 侧输入网络。
3. 用文字明确电池、开关、充电器、充电电极和继电器触点的真实接法；不再要求拆下方线束拍照。
4. 确定舵机电源、稳压器、整机电流预算、DRV8870 限流和 INA219 采样参数，完成连接并运行 ERC。
5. 再选连接器及全部 PCB 封装，进行 100 × 100 mm 板框、安装孔、摆放、走线和 DRC。

## 依据

- 用户提供的电机、HeyBene V2 主板、ESP32-S3-DEV-KIT-NXR8 和 URT-1 照片。
- [Wheels 固件](https://github.com/heyBene/BodyController/tree/179bf47e212a03ccf43d1dfd4c2f268469ee456a/firmware/New_fireware)。
- [OpenBot 520 参考硬件目录](https://github.com/ob-f/OpenBot/tree/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/body/rtr/pcb)：采用其 DRV8870 驱动选型方向，未声称复制了完整驱动连线及限流值。
- [微雪 ESP32-S3 开发板原理图](https://files.waveshare.com/upload/e/e1/ESP32-S3-DEV-KIT-N8R8-schematic.pdf)，本地副本 `references/esp32_devkit.pdf`。
- [乐鑫模组手册](https://documentation.espressif.com/esp32-s3-wroom-1_wroom-1u_datasheet_en.pdf)：R8/Octal PSRAM 对 GPIO35/36/37 的约束优先于旧版开发板排针图中可见的 GPIO 名称。
- [TI DRV8870 手册](https://www.ti.com/lit/ds/symlink/drv8870.pdf)、[TI INA219 手册](https://www.ti.com/lit/ds/symlink/ina219.pdf)。
- [URT-1 使用说明](https://files.seeedstudio.com/products/Feetech/URT-1%E4%B8%AD%E6%96%87%E4%BD%BF%E7%94%A8%E8%AF%B4%E6%98%8E.pdf)。
- [KiCad 原理图格式文档](https://dev-docs.kicad.org/en/file-formats/sexpr-schematic/)。本地符号由本草稿脚本生成，未依赖未下载成功的第三方库。
