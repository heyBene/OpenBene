# OpenBot RTR-520 · VL53L8CX 四线测距实验

2026-12-28 在 OpenBot ESP32 Base Board V1C + CH340G 前板上，通过 CN8 状态灯接口接入九针红色 VL53L8CX 模块，完成专用固件烧写、实物通信与测距测试、记录回放及桌面实时热力图。此程序临时替换机器人固件，停用电机、舵机控制和 BLE。

## 已验证结果

| 检查 | 实测结果 |
|---|---|
| 编译 | ESP32 Arduino core 2.0.17；Flash 377761 bytes，静态 RAM 25928 bytes |
| 烧写 | 经典 ESP32-D0WD-V3 / 4 MB Flash，写入各段哈希校验通过 |
| 电气检查 | 用户测量四根线导通，VIN、空闲 SDA/SCL 对 GND 均约 3.3 V |
| I2C 与初始化 | 0x29 应答，身份检查、初始化、8×8 / 5 Hz 配置及启动成功 |
| 第一段采集 | 40 秒含初始化，143 个完整帧，无驱动报错 |
| 第二段采集 | 60 秒，301 个完整帧，无驱动报错；设备帧间最大间隔 200 ms |
| 实时显示 | 桌面直接读取 USB 串口，实测约 5 fps，64 区域热力图与毫米数值 |

以上证明这块实物模块在本次接线和 USB 供电条件下能够通信及测距。尚未验证距离精度、安装方向、长时间可靠性、电机干扰、舵机或与机器人应用集成。早期出现过 SDA 低电平，USB 重连后恢复，其确切原因未确定。

## 四线连接

| 底板 CN8 针脚 | 原始网络 | ToF 模块丝印 |
|---|---|---|
| 2 | 3.3 V | VIN |
| 3 | GND | GND |
| 4 | GPIO15 | SDA/MOSI |
| 5 | GPIO2 | SCL/CLK |

拔下 CN8 原状态灯板。CN8-1 为电池/电机 VM，绝不能接 ToF；CN8-6 为 GPIO0，不使用。针号按 PCB 元件面焊盘定位，详见[针号定位图](diagrams/CN8_针号定位.png)。面对元件面、OpenBot 字样摆正且两个 DC 插座在右时，CN8 从左到右为 6→1，1 号靠近 H2 跳帽。背面左右镜像。

仅四根外接线要求模块自身已正确设置 LPn、NCS、SPI_I2C_N 和电平转换。本次实物可以运行，但供应商没有提供匹配九针板的原理图，不能据此确认所有同外观模块的电压范围和默认配置。不要用不匹配的六针 RTrobot 原理图推导此板，也不要直接改变 VIN 电压或强拉控制脚。

本次测试电池断开，由 CH340G 前板 USB 供电，前板与底板保留十芯连接。测通断时先拔 USB，信号和供电电压用直流电压档测量。

## 编译与烧写

固件位于 [tof_diagnostic.ino](tof_diagnostic/tof_diagnostic.ino)，使用 ST 官方 [stm32duino/VL53L8CX](https://github.com/stm32duino/VL53L8CX) 驱动，固定提交 `a93a9d6796f2a74835a4088f225daec343153c62`。其许可证保存在 `licenses/`。没有合入商家包中板型不匹配的 RTrobot 封装。

先安装 Arduino CLI 和 `esp32:esp32@2.0.17`。PowerShell 进入本目录后运行：

```powershell
arduino-cli core update-index --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core install esp32:esp32@2.0.17 --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
.\build.ps1
```

CLI 未在 PATH 时，可通过 `build.ps1 -ArduinoCli '完整路径/arduino-cli.exe'` 指定。脚本下载固定版本驱动至 `.cache/` 并编译到 `build/`，不自动烧写。`build_manifest.json` 是本次已烧写构建的哈希记录；不同工具路径的重建产物不保证逐字节相同。

**烧写前断电拔下 ToF 插头，再连接 USB。** GPIO2 为启动配置脚，实测 ToF 接入时下载报 `Wrong boot mode (0xb)`，拔下后成功。根据实际串口替换 COM11：

```powershell
arduino-cli upload --fqbn esp32:esp32:esp32 --port COM11 --input-dir build --upload-property upload.speed=460800 tof_diagnostic
```

烧写完成后拔 USB，接回 ToF，再连接 USB 正常启动。原板全片 Flash 备份仅存本地，不随仓库分发。编译缓存、二进制和个人设备备份不提交 Git。

## 实时热力图

Python 需要 Tkinter（Windows 官方 Python 自带）和 pyserial：

```powershell
python -m pip install -r requirements.txt
python live_tof.py --port COM11
```

窗口直接显示 8×8 区域距离、帧号、有效区域数和实际接收帧率。灰格表示无有效值；蓝→青→绿→黄→红表示由近到远。可选 500/1000/2000/4000 mm 色阶上限，数值不裁剪。暂停画面时仍记录数据，超过两秒无新帧会提示画面过期，关闭窗口释放串口。不要同时开启其他串口监视器或日志采集工具。

运行时日志在 `logs/live_*.log`，最新状态在 `logs/live_status.json`，均保持本地。显示沿用传感器原始区域顺序，未标定机器人朝向。

## 采集与回放

```powershell
python capture_serial.py --port COM11 --seconds 60 --reset --output logs/new_test.log
python build_tof_view.py
```

`--reset` 通过 RTS 重置 ESP32，用来捕获初始化输出。不加该参数则直接接收正在运行的测距流。脚本不发送电机或舵机命令。

[打开本次 444 帧的交互回放](reports/ToF_8x8_实测回放.html)。下载后用浏览器打开，可播放和拖动；GitHub 文件页显示源码。该回放是已采集数据，实时画面使用桌面程序。

原始日志和摘要在 `logs/`，统计在 [tof_measurement_summary.json](reports/tof_measurement_summary.json)。`MM` 为毫米，只有存在目标且 ST `target_status=5` 时显示距离，其余为 -1；原始 `STATUS` 保留以便排查。`VALID` 为严格有效区域数，不代表所有场景都应有 64 个有效区域。

| 日志 | 含义 |
|---|---|
| `20261228_flash.txt` | 各写入段哈希校验通过 |
| `20261228_tof_disconnected.*` | 模块拔下时无应答，符合预期 |
| `20261228_tof_connected.*` | 初次接入时 SDA 低，未进入初始化 |
| `20261228_tof_after_voltage_check.*` | 供电及信号检查后初始化成功，143 帧 |
| `20261228_tof_stability_60s.*` | 随后 60 秒采集，301 帧 |

## 下一步验证

用已知距离的平整目标在 0.3/0.5/1 m 处检查读数；复测多次冷启动；确认安装方向；在电机和舵机工作时检查供电与通信。完成这些验证后，再考虑把驱动合入机器人应用。网页烧写也需要包含本驱动的编译产物，OpenBot 官网的原版固件不能直接替代此测试程序。
