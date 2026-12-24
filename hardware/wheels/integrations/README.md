# Wheels 外部板卡复用与传感器接入评估

本目录收录已完成的资料核对及复用评估。结论依据官方生产资料、固件、用户提供的商品图与资料包，尚未完成逐网连接审计、接线测试或实物验证。

| 文档 | 内容 |
|---|---|
| [原板完整接线表](port_reuse/wiring/OpenBot_520_完整接线表.md) | CN8 接 ToF、两个空余电机口接舵机串口、电池分支稳压，附 PDF、CSV 和针脚定位图 |
| [OpenBot V1C 底板复用](openbot_baseboard_v1c/README.md) | 四路 DRV8870、ESP32 型号、两轮适配、四串供电差异及工程资料缺口 |
| [舵机与 ToF 扩展](openbot_baseboard_v1c/扩展舵机与ToF评估.md) | 底板与 CH340G 前板接口占用、独立 UART/I2C、供电及引线需求 |
| [前部超声波板](openbot_front_sensor/README.md) | CH340G/CP2102N 两版组成、主要元器件和 Gerber 查看方式 |
| [VL53L8CX 资料核对](vl53l8cx/README.md) | 六针资料与九针红板差异、旧 HeyBene V2 接入方向及待测参数 |
| [资料校验记录](sources.json) | 已核对生产资料及用户资料包的来源和 SHA256 |

本次版本提交包含上述文档及来源校验记录。下载缓存、原始资料包、厂商 PDF、厂商示例代码和本地辅助渲染图保留在本地。各文档会明确标识本地路径，并提供可用的公开来源链接。

原 HeyBene V2、此前设计的 R2.1 和 OpenBot ESP32 V1C 是三种不同板卡。使用各自的接口定义与 GPIO 分配，不能混用。
