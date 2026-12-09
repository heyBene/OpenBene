# OpenBene × ROS 2 接入指南：流程篇

这篇教程讲的是**流程**：怎么把一台 ROS 2 机器人从零接入「传感器 → 传输 → 建图 → 定位 → 导航」的完整链路。我们不随教程发布源码——每个阶段都会讲清楚目标、要解决的问题和验收标准，你可以按自己的技术栈和硬件去搭建对应的部分。

这套流程在 Beneros 项目上已经完整实车验证过，下面所有经验值（频率、超时、参数）都来自真实运行记录，可以直接当作你自己搭建时的设计基准。

## 0. 全景：系统由哪几块组成

```mermaid
graph LR
    A["手机 App<br/>传感器端"] -- "WiFi + Zenoh" --> B["上位机<br/>ROS 2 主控"]
    B --> C["RTAB-Map<br/>建图 / 定位"]
    B --> D["Nav2<br/>导航"]
    B -- "/cmd_vel" --> E["底盘执行层<br/>micro-ROS 或 BLE"]
```

- **传感器端（手机 App）**：负责一切感知原始数据——RGB 相机、深度图、视觉里程计（VIO）、IMU。把感知放在手机上是这套架构的核心决策：手机芯片的 ISP 和 AR 类框架比自己接 USB 相机省力得多，而且算力消耗不占用上位机。
- **传输层（Zenoh）**：手机和上位机之间的所有数据都走 Zenoh。选它的原因：跨设备发现简单（家庭 WiFi 即用）、对 WiFi 丢包的容忍比默认 DDS 组播好得多。
- **计算层（上位机）**：跑 RTAB-Map 建图/定位和 Nav2 导航。一台普通笔记本或迷你主机就够。
- **执行层（底盘）**：接收 `/cmd_vel`，回传遥测。有两条已验证的实现路径（见第 9 节）。

### 全流程启动框图

实机跑通时各组件的启动顺序和验收门控如下。F 之前的步骤都不需要底盘运动，可以先在"只有手机和电脑"的情况下完成大半条链路：

```mermaid
flowchart TD
    A["T1: 上位机启动<br/>Zenoh 路由器 TCP 7447<br/>+ 时间同步服务"] --> B["手机 App 连接 WiFi<br/>指向上位机 IP，点 Publish"]
    A --> C["T2: 上位机启动<br/>micro-ROS Agent UDP 8888<br/>（底盘走 WiFi 路径时）"]
    B --> D{"数据契约检查<br/>topic hz 对照验收表"}
    D -->|不达标| E["排查：<br/>时钟同步 / QoS / WiFi"] --> D
    D -->|达标| F["RTAB-Map 建图<br/>RGB-D + IMU + VIO 模式"]
    F --> G["导出地图<br/>.db 数据库 + pgm/yaml"]
    G --> H["RTAB-Map 定位模式<br/>加载 .db"]
    H --> I{"重定位成功？<br/>看内点匹配"}
    I -->|否| H
    I -->|是| J["Nav2 启动<br/>加载 footprint 与限幅参数"]
    C --> J
    J --> K["导航任务执行<br/>/cmd_vel 下发到底盘"]
    V["Foxglove 可视化<br/>任意阶段可挂"] -.-> F
```

### 技术选型一览（用了什么、为什么）

| 环节 | 选型（具体包） | 为什么是它 |
|---|---|---|
| ROS 2 版本 | Jazzy（`ros-jazzy-*`） | 当前 LTS；Ubuntu 有官方 apt 包，macOS arm64 有 RoboStack conda 包，两条路线都能装齐 |
| 中间件 RMW | `rmw_zenoh_cpp` | DDS 默认走组播，家庭 WiFi 上不可靠（很多路由器丢组播或开了 AP 隔离）；Zenoh 走 TCP 单播 + 中心路由器，跨网段也能通，且重连行为更好 |
| 建图 / 定位 | `ros-jazzy-rtabmap-ros`（RTAB-Map） | 同时支持 RGB-D、外部里程计、IMU 三种输入融合；带内存管理机制，小内存机器能跑长会话；数据库可直接复用为定位模式 |
| 视觉里程计 | ARKit VIO（手机端） | 手机自带的 VIO 在精度和频率（30 Hz）上远超自己搭的方案，还免费把感知算力从上位机挪走；SLAM 侧只吃它输出的 `odom→base_link` |
| 深度感知 | ARKit LiDAR sceneDepth（手机端） | 有硬件就用原生输出，registered 到 RGB 光学系，省掉自建深度-彩色配准 |
| 图像桥接 | `ros-jazzy-image-transport`（republish） | App 发压缩图、RTAB-Map 吃 raw 图，这个标准件负责转格式；避免自己写解码节点引入时延 |
| 可视化 | `ros-jazzy-foxglove-bridge` + Foxglove Studio | rviz 在 macOS 不可用；Foxglove 是 Web 界面，家里任何设备（包括手机）都能连上看图 |
| 导航 | Nav2（`ros-jazzy-nav2-*`） | ROS 2 官方导航栈，lifecycle 管理启停，footprint/代价地图参数化齐全 |
| 底盘链路（主） | micro-ROS：ESP32 固件 + XRCE Agent（UDP 8888） | micro-ROS 是 ESP32 的一等公民支持；下行指令和上行遥测走同一条链，遥测（电池/编码器/安全状态）完整，导航必需 |
| 底盘链路（辅） | 手机 App 经 Zenoh 中转 BLE | 零配置的演示/遥控路径；实现成本低，但带宽和遥测能力有限 |
| BLE 配网工具 | bleak + pyobjc CoreBluetooth（macOS 端） | 上位机通过 BLE 把 WiFi 凭据写进底盘固件，免手动配网；选 bleak 是因为它是纯 Python 跨平台 BLE 库 |
| 录制与回归 | `rosbag2` + MCAP | 标准录制格式；`--clock` 回放可确定性复现一段采集，做建图回归不用每次推车实测 |
| 任务级精对准（可选） | AprilTag 2 | 回充这类需要厘米级对准的任务，用一个视觉锚点比纯 SLAM 位姿可靠；开源、检测稳定 |

**三层约定**（后面每节都会引用）：

| 方向 | 链路 | 内容 |
|---|---|---|
| 上行 | 手机 → 上位机 | RGB + CameraInfo、深度 + 置信度、VIO 里程计、IMU、TF |
| 下行 | 上位机 → 底盘 | `/cmd_vel` 限速运动指令（带超时停车） |
| 上行 | 底盘 → 上位机 | 遥测：电池电压/电流、编码器、安全状态、心跳 |

## 1. 准备清单

- **家庭 WiFi**：手机和上位机同一网段；如果底盘走 WiFi 路径，注意它只能连 **2.4 GHz**。路由器不要开「AP 隔离」。
- **上位机**：Ubuntu 24.04（物理机/虚拟机）或 macOS 14+（Apple Silicon）。8 GB 内存起，20 GB 空闲磁盘。两种系统的 ROS 安装路线不同，见第 2 节。
- **手机**：iPhone/iPad。深度和 VIO 依赖 ARKit，这是整个感知链路的根基；换 Android 需要自己补齐深度估计和视觉里程计。
- **底盘**：ESP32 类底盘控制板即可，后面第 9 节讲接入方式。

**版本配套原则**：上位机栈、手机 App、底盘固件是一个三件套，接口语义必须配套。升级其中一个时要确认和另外两个的话题、字段、时间戳语义仍然一致。这是整个项目里最容易踩的坑——我们自己的历史里就出现过因为 App 版本和文档基线不一致而误判数据能力的情况。

### 复现前检查：App 端必须"说 ROS 语言"

复现第一步不是装 ROS，是确认你的手机 App 发布的是**标准 ROS 2 话题**。判断方法：App 连上后在上位机执行 `ros2 topic list | grep beneros`，能列出 `/beneros/camera/...` 等话题，`ros2 topic echo /beneros/imu/data --once` 能出数据，才算接入成功。

注意：OpenBene 仓库现有的 `demos/05-zenoh-capture/2-app/ios` / `demos/05-zenoh-capture/2-app/android` 是**传输验证 Demo**，发的是自定义 ZPKD 封包（配套 PC 控制台），不是 ROS 消息，直接喂给 RTAB-Map 喂不进去。两条可行路线：

- App 直接发布 ROS 序列化消息（与 Beneros 契约一致），上位机零桥接；
- 或者沿用 Demo App 采集，在 PC 侧写一个桥接节点，把 ZPKD 解码成 `sensor_msgs/CompressedImage`、`sensor_msgs/Image`、`nav_msgs/Odometry`、`sensor_msgs/Imu`，再经 rmw_zenoh 发布。

**感知能力门槛**：RGB-D 主链需要 iPhone/iPad（ARKit LiDAR 提供深度、VIO 提供里程计）。OpenBot 走 Android 时只有 RGB + IMU，没有深度和 VIO——要在 RTAB-Map 里换单目或双目模式（精度和尺度都会变），或者外接深度相机。这是复现前要定下的架构选择。

**端口清单**：上位机放行 TCP 7447（Zenoh）和 8765（Foxglove）；Windows 主机记得检查防火墙；底盘走 WiFi 路径还要放行 UDP 8888。手机和上位机必须同网段。

## 2. 阶段一：上位机装好 ROS 2 环境

按你的系统二选一。

**Ubuntu 24.04 路线**：用 apt 装官方 Jazzy 包，至少包含：`ros-jazzy-ros-base`、`ros-jazzy-rmw-zenoh-cpp`、`ros-jazzy-rtabmap-ros`、`ros-jazzy-foxglove-bridge`、`ros-jazzy-image-transport`、`ros-jazzy-nav2-*`（做导航时）。国内网络建议配镜像源。

**macOS（Apple Silicon）路线**：apt 不可用，用 [RoboStack](https://robostack.github.io)（conda-forge 的 ROS 发行版）装 Jazzy，我们验证过的环境是 macOS 15 / arm64 / Python 3.12 / Nav2 1.3.12。conda 装完后同样有完整的 `ros2` 命令行和包体系。

```bash
mamba create -n ros2-jazzy -c conda-forge -c robostack-jazzy \
  ros-jazzy-ros-base ros-jazzy-rmw-zenoh-cpp ros-jazzy-rtabmap-ros \
  ros-jazzy-foxglove-bridge ros-jazzy-image-transport \
  ros-jazzy-nav2-bringup ros-jazzy-rosbag2-storage-mcap
mamba activate ros2-jazzy
```

装完验收：新开终端 `ros2 --help` 能出帮助，`RMW_IMPLEMENTATION=rmw_zenoh_cpp ros2 topic list` 不报错。

> 低配机器：4 GB 内存先建 2 GB swap；编译自己代码时 colcon 用 `--parallel-workers 1`，RTAB-Map 限 `OMP_NUM_THREADS=2`。

## 3. 阶段二：传输层（Zenoh）

这一层要解决三件事。

**路由器**：上位机上起一个 Zenoh 路由器监听 TCP 7447，所有设备连它。要点：整个系统只需要一个路由器实例，重复启动会在报错里看到 `Address already in use`——那不代表数据没通。用 flock 之类的文件锁做单实例保护，终端关闭时自动清理退出。

```bash
export ROS_DOMAIN_ID=0
export RMW_IMPLEMENTATION=rmw_zenoh_cpp
ros2 run rmw_zenoh_cpp rmw_zenohd    # 监听 TCP 7447
# 验活：ss -ltn | grep 7447    （Windows: netstat -ano | findstr 7447）
```

**RMW 切换**：所有参与进程统一 `export RMW_IMPLEMENTATION=rmw_zenoh_cpp` 和 `export ROS_DOMAIN_ID=0`，写进 `.bashrc`。任何一边忘了切，就会出现「话题存在但互相收不到」的经典故障。

**时间同步**：手机和上位机是两个时钟域，所有时间戳判断（数据是否过期、RGB 和深度是否配对）都依赖统一时钟。做法：一个常驻时间同步服务，周期性对齐手机与上位机时钟并记录 RTT 和不确定度。当同步无效时要能在诊断里报出来——我们历史上出现过时钟无效后图像链路掉到 0.5 Hz 而里程计正常的故障，症状非常有迷惑性，根因是时间戳不可信。

### 时间同步的降级路径（分两段推进）

时间同步服务是最容易拖慢复现进度的一环，别让它卡住整条链路。按两段推进：

**第一段：先跑通不用 IMU 的 RGB-D 链路。** 建图时用 `use_imu:=false`，只依赖 RGB-D 配准和外部里程计。RTAB-Map 对图像用近似同步即可工作，你可以在这段里验证：话题频率、图像/深度配对、地图能否正常累积。验收：走一圈能闭合，地图无明显漂移；`ros2 topic hz` 达标；`ros2 topic echo /beneros/odom --once` 时间戳单调递增。

**第二段：接入时钟同步后打开 IMU。** 同步服务的判据是 RTT 和不确定度都低于阈值，而不是"服务在跑"。打开 IMU 后重新核对：IMU 频率 ≥ 50 Hz、时间戳年龄 < 0.2 s、地图没有因为姿态融合变差。诊断里必须能看到时钟状态字段，同步失效时能触发降级或暂停建图。

在两段之间，如果发现图像链路频率异常但 odom 正常，先怀疑时间戳而不要动传感器参数——这正是我们踩过的坑。

## 4. 阶段三：传感器端接入（数据契约）

手机 App 要发布的数据清单如下。这张表是整个系统的接口地基，建议原样冻结进你和 App 的契约文档：

| 数据 | 话题（示例） | 类型 | 目标频率 | 说明 |
|---|---|---|---|---|
| RGB | `/beneros/camera/wide/image_raw/compressed` | CompressedImage | 15 Hz | JPEG，走压缩省带宽 |
| 相机内参 | `camera/wide/camera_info` | CameraInfo | 与图同步 | 反投影、配准必需 |
| 深度图 | `camera/depth/image` | Image 32FC1 | 15 Hz | registered 到 RGB 光学系 |
| 深度置信度 | `camera/depth/confidence` | Image mono8 | 与图同步 | 质量门控用 |
| VIO 里程计 | `/beneros/odom` | nav_msgs/Odometry | 30 Hz | **唯一的 odom 权威**，发 `odom→base_link` TF |
| IMU | `/beneros/imu/data` | sensor_msgs/Imu | 100 Hz | 姿态、重力、RTAB-Map 初始化 |
| 诊断 | `/diagnostics` | diagnostic_msgs | ≥ 1 Hz | 频率、丢帧、时钟、跟踪质量 |

**QoS 必须分层约定**（不一致 = 收不到数据）：

- 图像、IMU、点云：Best Effort——WiFi 上 Reliable 重传只会堆积延迟；
- `/tf_static`：Reliable + Transient Local，保证后启动的节点也能拿到静态外参；
- `/odom` 与 `/tf`：与 Nav2 契约对齐（`/tf` Reliable，odom Best Effort），全链路只允许一个发布者；
- 契约冻结前用 `ros2 topic info -v` 逐条核对两端的 Durability/Reliability。

两条硬性语义：VIO 是唯一 odom 来源，SLAM 只发 `map→odom`；深度图必须带内参和单位说明（iPhone LiDAR 有效距离约 5 m，超出的数据噪声很大）。

## 5. 阶段四：SLAM 建图（RTAB-Map）

输入齐了以后，建图本身是最不费事的一步。要点：

- **模式**：RGB-D + IMU + 外部里程计。RTAB-Map 订阅 raw Image，而 App 发的是压缩图——中间需要一层 republish relay；深度图尺寸和 RGB 不一致时再补一层 resize relay。保持每个 relay 只有一个实例，重复的 relay 会造成重复订阅。
- **配置**：`use_sim_time:=false`（真实机器人）；给数据库一个明确的输出路径；`Grid/RangeMax` 按 5.0 配，和手机 LiDAR 的有效距离对齐。
- **坐标系**：ROS 惯例 Z-up；光学 frame 的 z 朝前。手机内部是 Y-up，`base_link`（Y-up）到 `base_footprint`（Z-up）之间用一条标定好的静态 TF 转换，并且保证 `base_link→base_footprint` 只有一个发布者。
- **产出**：建图结束时导出 `map.pgm/map.yaml` 和 RTAB-Map 数据库 `.db`——数据库是后面定位模式的输入，比 pgm 重要。

**话题重映射**：RTAB-Map 默认订阅 `rgb/image` 这类通用名，App 发的是带命名空间的话题，必须逐条重映射：

| RTAB-Map 输入 | 重映射到 |
|---|---|
| `rgb/image` | `/beneros/camera/wide/image_raw`（republish 解压后） |
| `rgb/camera_info` | `/beneros/camera/wide/camera_info` |
| `depth/image` | `/beneros/camera/depth/image` |
| `depth/camera_info` | `/beneros/camera/depth/camera_info` |
| `odom` | `/beneros/odom` |
| `imu` | `/beneros/imu/data` |

解压 relay 一键式写法：

```bash
ros2 run image_transport republish compressed raw --ros-args \
  -r in/compressed:=/beneros/camera/wide/image_raw/compressed \
  -r out:=/beneros/camera/wide/image_raw
```

验收：RTAB-Map 日志无输入超时告警，地图在 Foxglove 里随走随更新，闭环处无明显漂移。

## 6. 阶段五：可视化（Foxglove）

上位机起 `foxglove-bridge`（WS 端口 8765），任何同网段设备打开 Foxglove Studio 连 `ws://<上位机IP>:8765`，配 Map / TF / Image 面板即可实时看到建图过程。

```bash
ros2 run foxglove_bridge foxglove_bridge --ros-args -p port:=8765
```

一个算力取舍的经验：在线建图时如果要保建图帧率，可以暂时不开 Foxglove；需要边看边建就接受频率略降。两者抢 CPU 的症状是图像频率先掉，排查时别误判成传感器问题。

## 7. 阶段六：验证与回归（不要跳过）

```bash
ros2 topic hz /beneros/camera/wide/image_raw/compressed
ros2 topic hz /beneros/odom
ros2 topic hz /beneros/imu/data
ros2 topic echo /diagnostics --once
```

对照验收目标（达不到再排查，不要带病往下走）：

| 数据 | 验收目标 | 兜底下限 |
|---|---|---|
| RGB / 深度 / 置信度 | 15 Hz | ≥ 10 Hz |
| odom / TF | 30 Hz | ≥ 20 Hz |
| IMU | 100 Hz | ≥ 50 Hz |
| RGB-D 时间戳配对偏差 | < 50 ms | — |
| 时间戳年龄 | < 0.2 s | — |

**建立回归基准**：录一段 MCAP bag（`ros2 bag record -a`，≥ 60 s），之后每次改配置，用 `ros2 bag play <bag> --clock` 回放喂给 RTAB-Map，对比建图结果。这能把「我的改动有没有让建图变差」变成可重复验证的问题，而不是每次都推车实测。

录 MCAP 需要 `ros-jazzy-rosbag2-storage-mcap`（apt/conda 同名包装上即可），录制命令：

```bash
ros2 bag record -a -s mcap -o ~/rosbags/run1
```

## 8. 阶段七：从建图到定位与导航（进阶）

**定位模式**：复用建图阶段的 `.db`，以 localization 模式启动 RTAB-Map，不再更新地图。注意区分两个就绪信号：标定 ready 只说明地板/外参可用，**重定位成功**要看内点匹配——只看前者会带着错误位姿去导航。

**Nav2**：在定位之上叠加。要重做的参数：机器人 footprint 和 inflation（按你的车体尺寸）、最大速度/加速度（按底盘实际能力限幅）。契约上：`/cmd_vel` Best Effort 10–20 Hz 稳定发布；执行层带超时停车（Beneros 用 300 ms，OpenBot 标准固件是 0.5 s 无指令自动停车，按你实际烧录的固件对齐）。

**Nav2 参数骨架**：只需要改下面这几块，其余用 `nav2_bringup` 的默认值。数值是小型两轮底盘的保守起点，按你实测的尺寸和速度替换：

```yaml
bt_navigator:
  ros__parameters:
    global_frame: map
    robot_base_frame: base_footprint

controller_server:
  ros__parameters:
    controller_frequency: 10.0
    FollowPath:
      max_vel_x: 0.15          # 先给底盘最大速度的一半，跑稳再提
      max_vel_theta: 0.8
      acc_lim_x: 0.3
      acc_lim_theta: 1.0

local_costmap:
  local_costmap:
    ros__parameters:
      robot_radius: 0.12       # 车体最大外接圆半径 + 约 2 cm 余量
      inflation_radius: 0.25
      update_frequency: 5.0

global_costmap:
  global_costmap:
    ros__parameters:
      robot_radius: 0.12
      inflation_radius: 0.35
```

启动方式：`ros2 launch nav2_bringup navigation_launch.py params_file:=my_nav2.yaml`。先用 RViz/Foxglove 发一个很近的目标点（1 米内、无遮挡）验证闭环，再逐步放远。`robot_radius` 填小了会擦墙，填大了会进不了门——这两个数字值得实测一次。

如果任务里有厘米级对准需求（比如充电回充对接），在 Nav2 到达预定点之后叠加一个 AprilTag 2 检测器做末段视觉锚定，比单纯依赖 SLAM 位姿可靠得多。检测节点由任务流程统一管理，不要手动起第二个同名实例。

**分段验收**，每段留存日志，不要直接跑全程：

1. 定位锁定：输出位姿，`map→odom` 稳定；
2. 导航到预定点：到位、停车、释放控制权；
3. 完整任务：从起点到目标全程。

## 9. 执行层：底盘链路的两条已验证路径

**路径 A：micro-ROS（推荐，这套流程的主用路径）**。底盘 ESP32 跑 micro-ROS 固件接入家庭 WiFi，上位机起 micro-ROS Agent（UDP 8888，Fast DDS）。下行 `/cmd_vel` 直达底盘，上行遥测（电池、编码器、安全状态、心跳）完整回传，适合做导航。我们还在固件里做了自动配网：通过 BLE 把 WiFi 凭据写进底盘，免手动配网。

**路径 B：手机 App 中转 BLE**。上位机把 `/cmd_vel` 经 Zenoh 发给手机 App，App 转成蓝牙指令驱动底盘。优点是零配置；缺点是多一跳、带宽窄、遥测能力有限，适合演示和遥控。

OpenBot 标准固件的速度指令是 BLE 字符串 `c<左>,<右>`（-1 到 1 归一化），所以这条路径需要在主机侧加一个小转换节点：`geometry_msgs/Twist` → 左右轮速 → `c<l,r>` 字符串再经 Zenoh 发给 App。转换时注意电机方向（一侧常反装）和轮距换算。

无论哪条路径，固件侧要有三条安全语义：`/cmd_vel` 超时停车（看门狗）；零速保活（连接建立但未给速度时持续发 0，保证反馈链路可被持续采样）；停车要有**回执确认**（我们定义 `stopped_feedback_confirmed`）——程序退出不等于车真的停了。

## 10. 常见坑清单

| 现象 | 根因 |
|---|---|
| 话题存在但互相收不到 | 一边没切 `RMW_IMPLEMENTATION`，或 QoS 两端不一致 |
| 图像链路突然掉到个位数频率 | 先查时钟同步和发布队列堆积，不是传感器能力上限 |
| 脚本报 `command not found` | 脚本经过 Windows 中转变成 CRLF，转回 LF |
| 编译进程被杀 | 内存不足，降 colcon 并行度 |
| Foxglove 一开图像就掉帧 | 计算层抢算力，或可视化和建图同时跑在低配机器上 |
| 定位"成功"但导航乱走 | 只看了标定 ready，没确认重定位内点匹配 |
| 换了 App 版本后数据对不上 | 三件套版本错配，回到第 1 节的配套原则 |
| 路由器报 `Address already in use` | 已有一个实例在跑，查进程而不是再起一个 |

## 11. 参考实现

本教程描述的每个阶段在 Beneros 项目里都有对应的已验证实现（上位机栈、iPad App、底盘固件），你可以对照它们的公开分支检查自己的理解，但搭建时建议按本文的流程自行实现——直接搬整套代码会继承一堆和你硬件不匹配的假设。有三个值得单独参考的设计：跨设备时钟同步服务、QoS 分层契约、执行层的停车回执语义。这三处的工程细节，比任何建图参数都更决定系统在真实家庭环境里的可靠性。
