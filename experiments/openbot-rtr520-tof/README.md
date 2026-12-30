# RTR-520 ToF 蓝牙采集实验

OpenBot ESP32 通过 BLE 将 VL53L8CX 的 8×8 测距发送到 iPhone，原生 **Zenoh Link** Demo 对时、匹配 ARKit 位姿后，经手机网络发送至电脑。该实验固件停用 Wi-Fi、电机和舵机控制，与统一 Flutter 主应用分开。

- [安装、烧写与 App 入口](BLE.zh-CN.md)
- [时间与位姿对齐、字段和空间标定边界](ALIGNMENT.zh-CN.md)
- [iOS Xcode 工程](../../demos/05-zenoh-capture/2-app/ios/App/OpenBeneZenohDemo.xcodeproj)

当前提供实验代码，iOS 真机端到端及同步精度尚未完成验证。安装时从 `heyBene/OpenBene` 的 `main` 获取并重新编译；App 的「采集设置 → 底盘 ToF」开启后，连接 Zenoh 即自动搜索 `BeneToF`。
