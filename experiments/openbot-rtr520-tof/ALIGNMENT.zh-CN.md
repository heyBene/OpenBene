# ToF 蓝牙数据对齐的实现与边界

这版实现了跨设备对时、数据就绪时间估计和 ARKit 最近位姿匹配；没有完成 ToF 到相机的空间外参标定，也没有证明真机同步精度。它位于原生 iOS「Zenoh Link」采集 Demo。

## 已写入代码的处理

| 层次 | 当前实现 | 位置 |
|---|---|---|
| 完整帧 | 136 字节测距帧拆为 9 条 BLE 通知；检查分片次序和帧号，缺片不发布 | `ble_radio.h`、`ToFRelay.swift` |
| 板端时间 | 帧带 ESP32 的毫秒时间，记录主控发现数据可读的时刻 | `build_ble.py` 生成的固件 |
| 手机对时 | 每 2 秒发序号，板端回复接收与发送时间，手机扣除板端处理时长，选最近 15 秒最小 RTT 样本估算时钟偏移 | `ToFRelay.swift` |
| 数据时间 | 将板端数据就绪时间映射到手机单调时钟，再估算 Unix 纳秒时间；过期或明显超前的测距帧不发布 | `ToFRelay.swift` |
| 相机时间 | ARKit 数据使用 ARFrame.timestamp 换算的采集时刻，避免直接使用编码完成时刻 | `ARCaptureController.swift` |
| 位姿匹配 | 缓存近期 ARKit 位姿，找与 ToF 时间差绝对值最小的已收到位姿，门限 50 ms；仅 tracking 正常时附加矩阵 | `ToFRelay.swift`、`ZenohLink.swift` |

`ToFRelay.swift` 位于 `demos/05-zenoh-capture/2-app/ios/App/Sources/`。ROS 下游不是这项合入的组成部分；不能把旧 ROS 脚本自动视为已经使用这些同步字段。

## 发送到电脑的字段

每帧测距通过 Zenoh 键 `openbene/rtr520/tof/raw` 发布。

| 字段 | 含义 |
|---|---|
| `frame` / `device_ms` | 板端帧号与主控发现数据就绪的毫秒时间 |
| `mm` | 64 个距离值，毫米，无效为 -1 |
| `timestamp_ns` | 手机估算的 ToF 数据就绪 Unix 纳秒时间，不是电脑收包时间 |
| `phone_uptime_s` | 与 ARKit 时间同轴的手机单调时钟估计值 |
| `sync_rtt_ms` | 被选对时样本的往返时长，不能直接当作同步误差 |
| `ble_age_ms` | 手机接收到完整测距帧时，相对估算数据就绪时间的年龄 |
| `pose_delta_ms` | 被匹配 ARKit 位姿时间减去 ToF 时间；没有合格位姿则不附加 |
| `tracking_state` | 合格的最近位姿所处 ARKit 跟踪状态 |
| `camera_to_world` | tracking 正常时附加的列主序 4×4 相机到世界变换 |
| `arrival` | Python 订阅端补充的电脑接收时间，不用于替代采集时间 |

没有合格位姿时测距仍可发布，下游必须检查字段是否存在；不能默认为同一时刻或单位矩阵。

## 尚未完成的空间处理

`camera_to_world` 是相机位姿，不是 ToF 传感器位姿。把 ToF 点转换到世界坐标还需要安装外参：

`T_world_tof = T_world_camera × T_camera_tof`

其中 `T_camera_tof` 需要实测 ToF 相对相机的旋转和平移，并核对长度单位、矩阵存储顺序和坐标轴约定。还需标定 8×8 区域的方向与投影模型。当前代码没有把 64 个距离与 RGB 像素配准，不能直接用于导航或声称已完成空间融合。

## 验证状态

- 对时与位姿匹配逻辑已接入源码；此前固件 Windows 编译和协议样例检查不等于 iOS 真机验证。
- 本次合入检查 iOS 页面和工程源文件引用、Python 语法及 JSON 字段保留行为。
- 当前 Windows 环境没有 Xcode，尚未运行这版 iOS 构建或 iPhone 端到端对照。
- 最小 RTT 方法仍受链路延迟不对称影响；主控轮询发现时间也不等于传感器曝光中心时间。
- 50 ms 只是最近位姿的接纳门限，尚无实测同步误差分布、漂移或动态场景精度结论。

真机验收应同时记录上述时序字段、帧号和跟踪状态，使用可观测的运动/遮挡事件比较 ToF、图像和位姿，再进行安装外参标定。缺片、断连、对时过期或跟踪不正常时也需验证数据处理行为。
