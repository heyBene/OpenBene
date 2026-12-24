# OpenBot RTR 前部超声波与碰撞传感器板

官方名称为 Front Bump Sensor Board。RTR-520 配套板包括前部超声波测距、两个碰撞开关及 USB 转串口。官方提供 CP2102N 和 CH340G 两个版本。本次默认打开 CP2102N 版供查看，两个版本均已下载。

## 本地文件位置

- CP2102N/Gerber_SensorBoardFront_CP2102N_V1.zip
- CH340G/Gerber_SensorBoardFront_CH340G_V1.zip
- 各版本目录包含官方 BOM、贴片坐标、便于阅读的 UTF-8 TSV 副本及解压后的 gerber 子目录。
- 本地 sources.json 记录下载地址和文件 SHA256，上级目录 sources.json 提供可随文档提交的精简校验记录。原始 Gerber、BOM、贴片坐标和渲染图未随本次文档提交分发，可从文末官方目录获取同名文件。

在 KiCad 的 Gerber 查看器中，通过“文件 → 打开 Zip 归档文件”打开上述压缩包。此次已经通过命令行将 CP2102N 版顶底铜层、顶底丝印和外形五个图层载入查看器并确认显示。右侧图层复选框可切换显示，单独开启 GTO 和 GKO 可查看顶面器件标注与板框。完整 ZIP 还包含钻孔、阻焊、锡膏及装配图层，本次屏幕中未全部加载。

## CP2102N 版主要元器件

| 位号 | 官方 BOM 内容 | 用途 |
|---|---|---|
| LS1 / LS2 | RCWL-1640-A-X-T / RCWL-1640-A-X-R | 超声波发射和接收探头 |
| U2 | RCWL-9600 | 超声波测距控制芯片 |
| SW1 / SW2 | TS6620CJ | 前部碰撞检测开关 |
| U3 | CP2102N-A01-GQFN28 | USB 转串口 |
| USBC1 | TYPE-C-31-M-12 | USB-C 接口 |
| U1 | XC6206P332MR | 3.3 V 稳压器 |
| CN4 | 1.25T-10A | 十针连接器，具体针序需结合丝印和电气网络核对 |

本次仅下载与显示生产资料，没有修改板卡、重建原理图或验证接线与供电。Gerber 是制造图形，当前查看内容不能替代带网络关系的可编辑设计工程。

官方说明 https://www.openbot.org/docs/body/rtr/

官方目录 https://github.com/ob-f/OpenBot/tree/master/body/rtr/pcb
