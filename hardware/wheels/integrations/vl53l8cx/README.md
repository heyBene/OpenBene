# VL53L8CX 资料包核对与原 HeyBene V2 接入记录

本记录针对原 HeyBene V2 实物板，不采用 R2.1 的 GPIO 分配。依据用户提供的 `VL53L8资料.rar`、商品图、原板照片及此前原版固件核对记录。仅检查文档和源码，未上电、测量、编译或烧录。

## 资料检查结果

压缩包共 444 个条目。已在本地提取 VL53L8CX 原理图、装配图、单独的芯片手册及 ESP32 例程，并保留原文件与版权信息。其余包含 ST 的官方资料、软件压缩包，以及 STM32、K210 和 RP2040 示例。原始文件清单及逐文件 SHA256 保存在本地 archive_manifest.json，资料包整体校验值见上级目录 sources.json。本次文档提交不包含原始资料包、厂商 PDF 或示例代码。

| 核对项 | 包内资料 | 用户九针商品图 |
|---|---|---|
| 板卡标识 | RTrobot，图纸日期 2024-01-28，标题 VL53LxCH | 板面标 VL53L8CX，制造商未确认 |
| 接口 | J1 六针 | 单排九针 |
| 板宽 | 装配图约 19.1 mm | 商品尺寸图约 33 mm |
| 接口顺序 | 1=GND，2=VCC，3=SCL，4=SDA，5=INT，6=SYNC | VIN、GND、SDA/MOSI、SCL/CLK、MISO、LPn、INT、NCS、SPI_I2C_N |
| 电平转换 | U2/U3 为 2N7002DW，配合上下拉电阻 | 中间芯片丝印疑似 TXS0104E |
| 模式控制 | 图中 SENSOR_I2C_N、SENSOR_NCS 通过排阻拉低；LPn 通过 R2 拉至 1.8 V | 引出至排针，板上实际连接未确定 |

**结论：包内这份模块原理图与九针商品图不是同一块 PCB，不能用它确定九针板的接线或供电。** 芯片手册可用于查询器件特性，板级电路不能混用。

包内原理图将输入 VCC 送至两个 XC6206 稳压器，输出网络分别为 3.3 V 和 1.8 V。第二颗稳压器符号仍标 `XC6206P_3.3V`，但输出网络为 `VCC_1.8V`，图纸存在标注不一致。不能仅据此确认实物料号、输入范围，也不能据此把九针板 VIN 改接 5 V。

## ESP32 例程可用信息

- `vendor/ESP32/VL53LxCH/README.md` 为 ESP-IDF 构建说明。此代码不能作为原 Arduino/micro-ROS 固件直接覆盖烧录。
- `main/main.c` 默认 SDA=GPIO18、SCL=GPIO19、400 kHz，创建独立 I2C_NUM_0 驱动。原 HeyBene V2 已有 INA219 总线，之前核对为 SDA=GPIO17、SCL=GPIO18。直接照用示例会改变接线，GPIO19 在原板还用于继电器。
- `main/vl53lx_test.c` 使用 `g_Config.platform.address=0x52`。这是低层驱动使用的 8 位地址形式，标准 7 位 I2C 扫描地址应为 0x29。移植时需核对地址格式。
- `main/main.c` 默认调用 example13，可先参考 Example_1_ranging_basic.c 做最小测距验证，再考虑接入原固件的任务与通信。
- 当前示例的平台封装和测试文件带 RTrobot 的非商业使用条款。若项目集成，应先确认授权，或依据适用许可使用 ST 官方驱动并自行编写平台层。本次未将示例代码合入产品固件。

## 原板接入方向与缺口

原版 GPIO17/18 的 I2C 总线仍是候选接入位置，可通过 INA219 插座网络并联。需先确认实际运行固件版本和模块电气接口，再确定接线。以下项目仍缺依据。

1. 九针板 VIN 的允许输入及板上稳压器型号。
2. 九针板 SDA、SCL、LPn、INT 等各针是否经过电平转换。
3. 九针板 LPn、NCS、SPI_I2C_N 默认上下拉及所处电压域。

用户后续反馈，商家确认九针红板为国内自产，并无法提供该版原理图。因此后续采用实物核对芯片、断电测通断及独立限流电源测电压的方式确定接口。现有资料尚不足以给出最终通电接线表。

## 本地参考资料

以下路径对应本地提取资料，未随本次文档提交分发。

- 包内模块原理图 `vendor/Database/vl53l8ch/VL53L8CX_Schematic.pdf`。
- 包内装配尺寸图 `vendor/Database/vl53l8ch/VL53L8CX_AssemblyDrawing.pdf`。
- 芯片手册 `vendor/VL53L8CX_Datasheet.pdf`，公开版本见 [ST 官方数据手册](https://www.st.com/resource/en/datasheet/vl53l8cx.pdf)。
- ESP32 例程入口 `vendor/ESP32/VL53LxCH/main/main.c`。
