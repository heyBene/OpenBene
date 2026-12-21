# Wheels 固件模块与 520 改版接口清单

整理日期：2026-12-18。

范围：静态阅读源码，整理模块、当前代码引脚与 520 改版影响；未修改固件，未编译、烧录或进行电气测试。引脚表描述当前程序，不代表已核验 PCB 实物接线，也不是新版 PCB 定稿。

## 1. 源码基线

- BodyController：`179bf47e212a03ccf43d1dfd4c2f268469ee456a`，目录 `firmware/New_fireware/`。
- OpenBot：`16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1`，文件 `firmware/openbot/openbot.ino`，重点为 RTR_520 分支。
- 用户约束：新电机与 OpenBot RTR_520 同款；沿用原电池；未知的物理接线暂缓核对。
- 后续用户确认：新版删除麦克风阵列、防跌落，不再作为预留功能；现有两只成品轮均集成电机与编码器，每只共六根线，外接一块双路 TB6612-2B 驱动板。
- 最新设计输入：电机侧按 OpenBot RTR_520 原版公开硬件方案建立设计基线，不要求先提供电机实物照片；旧 TB6612-2B 不再作为新板必须沿用的模块；iPad 独立充电；新板暂定 100 × 100 mm，安装孔可重新设计。
- 本次源码：[Wheels 固件目录](https://github.com/heyBene/BodyController/tree/179bf47e212a03ccf43d1dfd4c2f268469ee456a/firmware/New_fireware)、[OpenBot 固件](https://github.com/ob-f/OpenBot/blob/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/firmware/openbot/openbot.ino)。

## 2. 当前版本的性质

`New_fireware` 已经是 GB3223 有刷编码器电机与 TB6612 双通道驱动的适配版本。`Motor.ino` 明确说明其替换了原 ER4820 串口电机协议，将轮速闭环搬到 ESP32。

因此，本次工作应理解为：在已有有刷电机控制结构上适配 520，并重新整理整板接口。不能把此目录当成尚未改动的 ER4820 原版。

判定顺序：实际配置宏与执行代码优先，历史注释和 README 次之。当前文件中仍存在 INA219 关闭、舵机占用 UART0、左轮方向使用 GPIO17/18 等过时表述。

模块划分说明：“编码器采集”是 MCU 的功能划分，不是另购或另装编码器。现有编码器已经装在轮子/电机组件里；六根外接线可按电机动力两根、编码器供电与地两根、编码器 A/B 反馈两根理解。物理插头线序仍待核验，不按线色猜测。

## 3. 模块清单

| 编号 | 模块 | 当前代码功能与状态 | 主要文件 | 对 PCB 的意义 |
|---|---|---|---|---|
| M01 | 主控与任务调度 | ESP32-S3、Arduino、FreeRTOS；队列、互斥锁、任务监测和 NVS 参数存储 | New_fireware.ino、System.ino、Debug.ino | 主控最小系统、供电、复位、启动与调试接口 |
| M02 | BLE 通信与命令解析 | 已启用；接收电机、舵机、继电器、查询及 Wi-Fi 配网命令，返回状态 | Bluetooth.ino、Protocol.ino、Command.ino | 使用主控无线能力，本身无需额外有线数据插座 |
| M03 | Wi-Fi / micro-ROS | 已启用；当前选择 Wi-Fi UDP；订阅 /cmd_vel，发布 /base/heartbeat 与 /base/status | MicroRosTransport.ino、MicroRosConfig.h、MicroRosWifiConfig.* | 使用主控无线能力；兼顾天线布局，不额外占 UART |
| M04 | 双轮动力驱动 | 用户确认现有两只成品轮外接一块双路 TB6612-2B；每轮 PWM + 两根方向线；20 kHz、8 bit；前馈 + PI 本地轮速闭环 | Motor.ino | 两路有刷 H 桥及电机动力接口；新板驱动选型待定，不默认沿用 TB6612 |
| M05 | 电机内置编码器信号采集 | 编码器随成品轮集成；每轮 A/B 两相信号；A 相 CHANGE 中断，B 相判方向；有符号连续计数 | Motor.ino | MCU 读取现有内置编码器，不增加独立编码器硬件；共四根信号输入，另需供电、地及电平适配 |
| M06 | 底盘运动学与轮里程计 | 车体速度到轮 RPM、运动平滑与里程计计算；车体外环 PI 当前关闭，/odom 默认不发布，标定标志为 0 | ChassisControl.ino、ChassisOdometry.*、MicroRosConfig.h | 软件能力，通常无需额外插座；依赖编码器质量和几何标定 |
| M07 | 俯仰与旋转舵机 | 已初始化；SCServo 的 SCSCL 协议，注释注明 SCS215；两个 ID 共用 UART1，115200 | Servo.ino | 串行总线舵机接口，不应直接按普通 PWM 舵机接法设计 |
| M08 | 电池与充电状态监测 | INA219 当前启用，地址 0x40；读取电压、电流，估算 SoC 与充放电状态 | Battery.ino、MicroRosConfig.h | I2C + 电流采样通路；不是充电器，也不是 BMS |
| M09 | iPad 吸附检测 | 已初始化；模拟霍尔读数，经阈值判断 iPad 是否吸附 | Hall.ino | 模拟量输入、传感器供电与地 |
| M10 | 继电器控制 | 已初始化；代码约定 LOW 闭合、HIGH 断开 | Relay.ino | 数字控制信号及继电器驱动；触点实际控制哪条电源暂不推断 |
| M11 | 防跌落（新版删除） | 历史源码有实现但当前关闭；TCA9548A + 四个 VL6180X，独立 I2C | FallDetection.ino、Adafruit_VL6180X.* | 用户已确认新版删除，不保留专用传感器和连接器 |
| M12 | 四麦声源定位（新版删除） | 历史源码有实现但当前关闭；两路 I2S 采集四麦，FFT/相关处理声源角度 | MicArray.ino | 用户已确认新版删除，不保留专用麦阵和连接器 |
| M13 | 安全与故障处理 | 断连停车、ROS 指令超时、低电压分级、编码器方向/无反馈诊断等；部分电机保护参数仍为台架调试值 | Safety.ino、Motor.ino、Bluetooth.ino、MicroRosTransport.ino | 软件保护与硬件保护分开设计，不能视为已有硬件急停或过流保护 |
| M14 | 整板供电与保护 | 源码仅能揭示负载、检测方式与部分电池假设，无法还原完整供电电路 | 待实物/原理图核对 | 沿用原电池；规划输入、支路供电、保护、连接器及电源测试点 |

## 4. 当前代码中的 GPIO

### 电机与编码器

以下是 TB6612 到 MCU 的控制信号，不是直接连接电机动力线的 GPIO。

| 信号 | 左轮 | 右轮 |
|---|---:|---:|
| PWM | GPIO10 | GPIO48 |
| IN1 | GPIO8 | GPIO1 |
| IN2 | GPIO35 | GPIO2 |
| 编码器 A | GPIO15 | GPIO13 |
| 编码器 B | GPIO16 | GPIO14 |

来源：[Motor.ino 引脚定义](https://github.com/heyBene/BodyController/blob/179bf47e212a03ccf43d1dfd4c2f268469ee456a/firmware/New_fireware/Motor.ino#L46)。

### 其他接口

| 模块 | 当前 GPIO / 总线 | 当前状态 |
|---|---|---|
| 舵机 | UART1 RX=GPIO5，TX=GPIO6，115200 | 初始化；总线收发电路与线序待实物核验 |
| INA219 | SDA=GPIO17，SCL=GPIO18 | 启用 |
| 霍尔 | GPIO3 ADC | 初始化 |
| 继电器 | GPIO19 | 初始化 |
| 麦阵第一组 | DATA=35、WS=12、BCK=21 | 关闭 |
| 麦阵第二组 | DATA=8、WS=10、BCK=48 | 关闭 |
| 防跌落 | Wire1 SDA=36、SCL=37 | 关闭 |
| 调试/烧录控制台 | Serial0 / UART0，经板上 USB-UART 桥 | 当前代码路径 |
| ROS 控制链路 | Wi-Fi UDP | 当前配置，不占舵机 UART |

明确存在的资源复用：麦阵的 GPIO35、8、10、48 已被电机控制占用，不能直接把麦阵开关改为 1 就认为可恢复。INA219 当前已经恢复启用，左轮方向实际为 GPIO8/35，不能继续使用过时的 17/18 注释画图。

上表中的麦阵、防跌落引脚仅作旧代码审阅记录。新版已删除这两项需求，可以重新规划其资源，无需保留原接口。

新版选脚时应重新审核具体 S3 模组：GPIO3 为启动配置相关引脚，部分模组的 GPIO35 有存储器资源约束；若使用 S3 原生 USB，GPIO19/20 要留给 D-/D+，不能再直接沿用 GPIO19 的继电器分配。当前使用外部 USB-UART 桥，不据此判定旧板已有 USB 冲突。

参考：[Espressif GPIO 说明](https://docs.espressif.com/projects/esp-idf/en/latest/esp32s3/api-reference/peripherals/gpio.html)、[S3 原理图设计指南](https://docs.espressif.com/projects/esp-hardware-design-guidelines/en/latest/esp32s3/schematic-checklist.html)。

## 5. OpenBot 520 对照与迁移影响

OpenBot 对照版本的 RTR_520 配置为普通 ESP32，面向四个轮位；PWM 为 5 kHz、8 bit。固件注释标注 530 rpm、减速比 19、每电机轴转 11 个脉冲，输出轴每转计数 209。测速中断实际使用 RISING。

### 新增硬件 BOM 核对

同一 OpenBot 提交的硬件 BOM 已读取并按 UTF-16 解码核对：

- `body/rtr/pcb/BOM_BaseBoard_ESP32_V1C.csv`：DRV8870DDAR 四颗（U4/U7/U5/U6）、JST B6B-PH-K-S 六针连接器四个（CN1..CN4）。这是把驱动电路放在主板上的公开集成版本。
- `body/rtr/pcb/BOM_MotorBoard_ESP32_V1_DRV8870.csv`：DRV8870DDAR 两颗（U1/U2）、同系列六针连接器两个；也存在单独驱动板的公开实现。
- 因此，“电机内置编码器”与“驱动板独立或集成在主板”必须分开理解。520 不因外部看不到一块 TB6612 就不需要 H 桥驱动；编码器板也不等于电机功率驱动板。
- 这些 BOM 描述公开版本，不自动证明用户手中 RTR-520 的生产批次完全相同；电机线序、编码器电压及 B 相是否完整引出仍以对应物料和实物为准。

来源：[集成版主板 BOM](https://github.com/ob-f/OpenBot/blob/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/body/rtr/pcb/BOM_BaseBoard_ESP32_V1C.csv)、[双路驱动板 BOM](https://github.com/ob-f/OpenBot/blob/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/body/rtr/pcb/BOM_MotorBoard_ESP32_V1_DRV8870.csv)、[官方 RTR 硬件说明](https://www.openbot.org/docs/body/rtr/)。

### 编码器计数不能直接照搬

- OpenBot：单相上升沿，209 counts/输出轴转。
- Wheels 当前：A 相双边沿（CHANGE），读取 B 相判断方向。
- 若使用同一电机的同一 A 相，保持 Wheels 当前计数算法，理论值为 209 × 2 = 418 counts/输出轴转；须手动转轮实测确认。
- 若以后改成 A/B 两相全部双边沿计数，理论值为 209 × 4 = 836；当前代码不是这种方式。
- 当前 GB3223 的 804.32 counts/rev 应随电机适配更新。不能将注释中的“x1”当成统一计数标准，应看实际中断边沿与 ISR。

### 驱动与上层语义分别处理

- OpenBot 固件的桥路控制为每侧两路输入上的 PWM/高低电平组合；Wheels 当前为 PWM + IN1 + IN2。二者都可用于有刷驱动，但不代表接口及驱动芯片相同。
- 单凭 OpenBot 的固件引脚表不能证明驱动芯片型号、电机堵转电流、编码器供电电压或插头线序；本轮补查 BOM 后已确认上述公开电路使用 DRV8870，其他电气项目继续留待核对。
- Wheels 的 `c<left>,<right>` 数值表示目标 RPM；OpenBot 同类控制值进入 PWM 控制。不能只因字符格式相似就互换。
- 优先保留 Wheels 的 ROS / BLE 上层、底盘运动学和本地闭环结构；调整驱动适配、计数尺度、方向、轮速上限、PI/前馈、起步和刹车参数。
- 轮径、轮距根据新结构实际尺寸决定是否更改并重新验证；不从 OpenBot 车型配置推定 Wheels 的几何。

来源：[RTR_520 配置](https://github.com/ob-f/OpenBot/blob/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/firmware/openbot/openbot.ino#L458)、[计数尺度](https://github.com/ob-f/OpenBot/blob/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/firmware/openbot/openbot.ino#L833)、[RISING 中断](https://github.com/ob-f/OpenBot/blob/16e3d34a64ea4ff19bdaddec7366bf72e5b04cc1/firmware/openbot/openbot.ino#L1298)。

## 6. 电池沿用时的边界

- 用户已明确沿用原电池，先维持该约束，不复制 OpenBot 的电池分压方案覆盖 Wheels 现有 INA219 方案。
- 固件当前以 3S、3000 mAh 建模；这属于软件配置，不代替电池铭牌与放电能力核验。
- INA219 当前采样电阻常量为 0.1 Ω。换双 520 后需复核总电流下的测量范围、压降和电阻功耗。
- INA219 是一条采样通路，不等于每电机独立电流反馈。当前 `motorLeftCurrent` / `motorRightCurrent` 在初始化中设为 -1，不能据字段存在而认定具备独立电机电流保护。
- 充电接口、BMS、稳压器、继电器触点接在哪条供电支路、是否给 iPad 供电，暂留待实物核对，不凭代码补全。

## 7. 新 PCB 的模块分区草案

1. 电池输入、电源保护与稳压分区。
2. ESP32-S3 最小系统、天线和下载调试分区。
3. 左右有刷电机驱动与动力连接器分区。
4. 左右编码器输入、供电与信号处理分区。
5. 串行舵机总线与舵机供电分区。
6. INA219、霍尔、继电器等状态检测与控制分区。

麦阵、防跌落分区及专用连接器已按用户要求从新版设计范围删除。电机与编码器在功能图中分别表示动力输出和反馈输入，在采购/机械清单中按一只完整的带编码器电机组件管理。

现有驱动接口方式下：双电机占 6 个输出，双编码器占 4 个输入，舵机 UART 占 2 个引脚，INA219 I2C 占 2 个，霍尔和继电器各 1 个，共 16 个功能信号 GPIO；不包括下载调试、启动复位、驱动 STBY/FAULT、可选外设等。更换驱动接口后重新计算。

若沿用上述公开 DRV8870 两输入控制方式，双电机驱动控制可为四根输出，而不是当前 TB6612 的六根；结合原有四根编码器输入重新预算。该差异属于候选驱动方案分析，尚未确定新版芯片和最终 GPIO。

下一步按板载双路电机驱动方向形成新版 I/O 分配与连接器定义，并结合旧板照片补齐电源路径。旧插头位置和未确认连线不阻塞本阶段模块划分。

## 8. 最新需求收敛与资料边界

| 项目 | 当前设计输入 |
|---|---|
| 外形 | 暂定 100 × 100 mm；安装孔重新设计，具体孔位待布局阶段定义 |
| 动力 | 两只 OpenBot RTR_520 同款电机；电机与其编码器按完整组件管理 |
| 驱动 | 以 OpenBot 原版公开 DRV8870 方案作为参考基线，按双电机需求规划板载驱动；旧 TB6612-2B 不作为沿用要求 |
| 电池 | 沿用原电池；根据用户提供的旧板正反面和接线照片梳理现有输入、充电、保护与稳压路径 |
| iPad | 独立充电，新板无需为 iPad 设计充电输出 |
| 麦阵/防跌落 | 从新板及相应新版功能需求中删除 |
| 其他功能 | 双舵机、霍尔、继电器、BLE、Wi-Fi/micro-ROS 以现有功能作为保留基线 |

确认方式：

- 电机部分优先使用原版硬件资料、BOM、Gerber 和器件数据手册。固件只能说明控制接口和计数算法，不能替代电气设计资料；不以缺少电机照片阻塞这部分工作。
- 电机实物的作用是交叉核对采购批次、线序、接口和公开设计是否一致，不要求用户现在提供。
- 用户将提供旧主板空板正反面、连接线束的全景与必要的芯片特写，用于还原供电/接口关系。未知内层走线与元件参数继续标记，不凭照片猜定。
- 旧 TB6612 板照片不列为下一阶段必需资料。
- 本阶段不修改或烧录现有固件；先完善电源框图、连接器定义和新板 I/O 分配。

## 9. 实物照片核对结果

本节区分照片直接可读信息、与固件/公开硬件资料相符的信息，以及尚未验证的信息。未将不清晰的芯片丝印、线色或底板电压标注当成完整电气规格。

### 9.1 OpenBot 电机与参考板

- 电机铭牌可读：`JGB37-520`、`DC12V530RPM`。与前述 RTR_520 固件中 530 rpm 标称相符。
- 电机后端有集成编码器板和六线连接器。可辨认 `M1`、`GND`、`C1`、`C2`、`VCC` 等标记；最后一项及准确针序没有完整确认，不以线色确定针号。
- 编码器 VCC 的具体电压、输出电平以及额定/堵转电流仍不能从铭牌照片确认。没有新证据时，继续使用原版硬件方案核对，不要求用户重新提供整套电机规格。
- 蓝色外壳内参考板可见 OpenBot 标记，四个电机连接器标为 M_LF/M_LB/M_RF/M_RB，各有相邻功率器件和电容；与公开集成版结构吻合。功率芯片丝印本身未读清，DRV8870 的识别依据仍为此前公开 BOM，不仅依据照片外形。
- 此参考板与橙色外壳里的 HeyBene V2 主控底板分开记录，不交叉套用 ESP32 与 ESP32-S3 的 GPIO。

照片：[电机铭牌](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/5bade3df3605eae756af2735970bed78.jpg)、[电机后端](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/45c527b0cc4e7ddbb5658c23582916ef.jpg)、[OpenBot 参考主板](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/0e6e91b94c3bfc1b5822cb12f5434dd4.jpg)。

### 9.2 HeyBene V2 空板与装配板

| 分区 | 照片及代码支持的信息 | 尚未确认 |
|---|---|---|
| 主控 | 插装式 ESP32-S3 开发板；部分型号字样被排线遮挡 | 开发板完整型号、模组 Flash/PSRAM 版本、实际排针定义 |
| 电源 | 三块蓝色电源模块，底板分别标有 9V、5V、3V3；另有 9VServo 插座 | 三块模块的准确芯片、额定能力、实际输出及完整连接关系；9V 是丝印，未视为已测值 |
| 电池/开关/充电 | 空板可读 BAT1：GND/BAT+，SW：BAT+/VIN+，CS：GND/VIN- | 装配实物的电池、开关和充电接口具体接法，以及保护板/充电器情况 |
| 电流检测 | INA219 模块位置与底板六针标记相符；可见 R100 采样电阻，固件按 0.1 Ω 处理 | 支路是否全部经过采样、真实峰值电流及量程/功耗余量 |
| 舵机总线 | 底板有 Servo 四针接口，部分 RX/TX 标记可读；右侧有红色独立板 | 红板型号与用途、总线收发电路、供电范围及真实接口线序 |
| 防跌落 | FM/FL/FR/BE 以及 I2C 扩展区域可见 | 新版已删除，无需进一步复刻 |
| 继电器 | 底板有 Relay_L/Relay_R 等标记 | 与固件单一路控制的对应关系、是否外接继电器、触点实际控制对象 |

旧板属于以现成开发板、电源和传感器模块为基础的承载/转接板。空板正反面清晰度足以支持分区与接口盘点，无需整板重拍；不能由此宣称已经恢复完整网表或原理图。

照片：[空板正面](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/4d8158649a282b49b2a0a7e44cef6d36.jpg)、[空板背面](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/fb5ffc1a090aaf6016ae895dcfbfaf74.jpg)、[装配全景](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/ca7ed9a394c030cae3062c1bdb43e6a5.jpg)、[电源模块局部](C:/Users/jiken/Documents/Weixin/xwechat_files/wxid_y3snhphait3b22_a0d0/temp/RWTemp/2026-12/9e20f478899dc29eb19741386f9343c8/932a5b55ffe4c1450430650299946db3.jpg)。

### 9.3 候选电源路径与核对边界

固件注释描述的电池侧顺序为 BAT+ → 开关 → INA219 VIN+ → 采样电阻 → VIN- → 负载，充电正极连接 VIN- 一侧。空板 BAT1/SW/CS 丝印与此有一致之处，但不据此确认所有装配线束均符合该路径。

新原理图暂按功能划分电机电源、舵机电源、主控/逻辑电源支路；芯片型号、输出电压、电流预算和充电/保护方案未确认前不定稿。iPad 无供电输出，麦阵和防跌落不设置支路。

### 9.4 需要补充的局部资料

1. 黑色 ESP32-S3 开发板：移开遮挡后拍整板型号和金属屏蔽罩字样，不需要拆卸开发板。
2. 三块蓝色电源模块：分别拍清主芯片顶面丝印，最好附模块购买型号；当前照片中芯片字样不能可靠辨认。
3. 右侧红色板：完整正面/型号、供电和信号接口；若实际是已弃用的 TB6612 则不需要补拍，只需说明。
4. 电池、开关、充电接口各自的线束去向：补一张能看到另一端的全景，或用文字标注。继电器若确实外接，也说明其控制对象。

先在断电状态下补拍。后续如需测量电压或通断，另行给出明确测点和测试条件，不要求用户现在盲目通电测量。

## 10. 本轮补充照片后的更新

用户已按上述顺序提供主控、电源模块、红色板和装配全景。充电线另一端在电池/开关/充电电极下方，暂不继续拆拍，后续以文字说明。9.4 的重拍清单作为历史记录，本轮不再重复要求这批照片。

- 主控开发板丝印确认到 ESP32-S3-DEV-KIT-NXR8，模组为 ESP32-S3-WROOM-1。Flash 容量不猜测；按 R8 模组约束避开 GPIO35/36/37。原厂手册及微雪当前文档均支持该约束，不能继承旧固件的 GPIO35 电机方向分配。
- 红板型号确认 URT-1，是 UART/USB 到舵机 TTL/RS485 的信号转换器，不是 TB6612，不应随旧电机驱动一起删除。现有 SCS 舵机需要保留 TTL 总线转换功能。
- 电源模块完整外观已记录，但不将仍模糊的芯片字样猜成确定型号；先按电源功能和目标指标设计。
- 充电、电池、开关及继电器触点的真实路径仍待文字说明；不影响信号分配草案，但必须在电源定稿前明确。

已另建 [Wheels V3 接口与电源草案 v0.1](Wheels_V3_接口与电源草案_v0.1.md) 和 [I/O CSV](Wheels_V3_IO_v0.1.csv)，包含 14 个信号 GPIO 的提案、保留资源、连接器功能及带待确认标记的电源框图。未修改现有固件，未生成制造文件。
