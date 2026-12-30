# RTR_520 → iPhone → Zenoh

本实验使用 demos/05-zenoh-capture/2-app/ios/App/OpenBeneZenohDemo.xcodeproj。需要在 Mac 上用 Xcode 构建并安装修改后的 Demo。主应用和既有安装包没有此开关。

## Mac 真机验证

在 `heyBene/OpenBene` 仓库根目录切换到 `main` 并拉取后，打开工程。此功能位于原生采集 Demo，安装后的显示名是「Zenoh Link」，不是仓库根目录 `app/` 下的 Flutter 主应用。

```sh
git fetch origin
git switch main
git pull --ff-only
open demos/05-zenoh-capture/2-app/ios/App/OpenBeneZenohDemo.xcodeproj
```

在 Xcode 为 OpenBeneZenohDemo 选择自己的 Signing Team 和 iPhone，等待本地 Swift Package 依赖解析完成后运行。若重新生成工程，在 App 目录运行 xcodegen generate，project.yml 的 Sources 目录规则会自动包含 ToFRelay.swift。

入口在首页「采集设置」中，「RGB 画面」下方的「底盘 ToF」开关；不需要先连接板子才显示。开启后连接 Zenoh，App 会自动扫描 BeneToF，没有单独的扫描按钮。旧安装包不会因切换 Git 分支自动更新，需要重新构建安装。

保持 App 前台运行，选择真实 ARKit、位姿和底盘 ToF，再连接 Zenoh。当前板上尚未烧录 BeneToF 固件，所以在完成烧写前，手机停在搜索 BeneToF 属于预期现象。手机端此时仍可单独验证相机权限、ARKit 及 Zenoh 连接。此版本不包含驾驶控制与 ToF 的合并固件。

固件构建需要预先安装 arduino-cli 和 ESP32 Arduino Core 2.0.17，可通过 --arduino-cli 指定工具路径。build_ble.py 自动下载固定版本的 ST 传感器驱动，无需拷贝本机缓存。电脑蓝牙测试脚本还需要 pip install bleak。以下验证状态属于首次实现时的记录。

## 操作

1. 断电后拔下 ToF，连接 USB。运行 python build_ble.py，复用 .cache/st 和 .cache/arduino-cli.exe。仅写入 build/ble/tof_ble.ino.bin 到已确认的当前板应用分区 0x10000。构建配置 huge_app 只用于编译，本次应用 1237024 字节，小于现板默认应用槽 1310720 字节。不要把构建目录中的分区表一起写入。固件禁用电机、舵机、原车控制及 Wi-Fi。
2. 烧写完成后可用 python ble_check.py 验证 BLE 对时。该脚本使用 Windows 的 bleak，退出后再从手机连接。无 ToF 时可对时，不生成测距数据。
3. 断开 USB 和电池后按原接线接回 CN8，再上电。手机与运行 zenohd 的电脑同网。在 Demo 中设置电脑地址，选择真实 ARKit，开启位姿和底盘 ToF，连接 Zenoh。底盘 ToF 会关掉 LiDAR 深度开关。允许蓝牙和本地网络权限。由 App 扫描 BeneToF，无需在系统配对。只开一台同固件的板子。
4. 在电脑使用带 zenoh 的 Python 运行 tof_zenoh.py sub，观察 openbene/rtr520/tof/raw。默认路由地址为 tcp/127.0.0.1:7447。检查帧号、有效区数、sync_rtt_ms、ble_age_ms、pose_delta_ms、tracking_state 和 camera_to_world。

## 时间与坐标

每帧是小端序 uint32 帧号、uint32 板端数据就绪毫秒、64 个 int16 毫米值（无效为 -1）。9 条通知各带 0x51、分片号、帧号低 16 位，负载为 16 字节，末片 8 字节。缺片帧丢弃。手机每 2 秒写入 4 字节序号，板端回复四个 uint32，分别为 0xffffffff、序号、接收和发送毫秒数。手机用最近 15 秒内扣除板端处理时间后往返时间最短的样本估算偏移。单向延迟不对称及传感器积分时间仍会造成偏差。

timestamp_ns 为手机估算的数据就绪 Unix 纳秒，phone_uptime_s 与 ARFrame.timestamp 同轴。ARKit 帧本身改用采集时刻转换的时间戳。手机从已收到的位姿中选择相差最多 50 ms 的最近帧，仅在跟踪正常时附加列主序 4×4 相机到世界矩阵。缺少位姿时仍发布测距。电脑 arrival 是接收时间。现有 tof_ros.py 仍使用到达时间，尚未接入该矩阵或完成外参标定。当前实验不能直接用于自主导航。

详细实现、字段含义和未完成的空间标定见 [数据对齐说明](ALIGNMENT.zh-CN.md)。对时与位姿匹配已经写入代码，但其真机误差没有测量，50 ms 是匹配门限，不是同步精度保证。

## 本次检查

Windows 编译通过。独立测试主题 openbene/test/ble_schema 使用合成 JSON 通过本机 Zenoh 会话和 tof_zenoh.validate，保留距离、时间戳及矩阵。首次烧写时 COM11 缺失，尚未完成板端、iOS 编译和真机验证。
