# AR 锚点导航（Android 地图版）教程（AI 阅读版）

> **文档标注：AI 阅读版。** 根据 `apps/indoor-nav/android` 的布局与文案整理，界面图为示意。
> 适用：`apps/indoor-nav/android`（`com.openbene.anchornav`，0.2.0）

## 它解决什么问题

手机装在车上，用 ARCore 识别贴在地上的图像锚点，把 AR 坐标对齐到楼层地图，再用 Dijkstra 规划一条到房间的路线，通过蓝牙直接驱动底盘。

![界面示意图](images/indoor-nav-android.svg)

## 1. 首次使用

1. 安装 App，允许相机、蓝牙、位置权限。
2. 手机需要支持 ARCore，并装好 Google Play Services for AR；不支持时 App 会直接提示。
3. 确认小车固件支持 BLE 文本协议 `c<left>,<right>`。

## 2. 首页按钮

| 控件 | 作用 |
| --- | --- |
| **Destination** 下拉框 | 选目的地房间 |
| 路线摘要 | 选完房间后显示总距离和转向列表 |
| **Drive a real OpenBot over Bluetooth LE** 开关 | 打开才真的驱动底盘；关闭时只记录指令（mock） |
| **Scan for OpenBot** | 扫描并选择底盘 |
| **Start AR navigation** | 进入 AR 相机 |
| **Follow mode** 开关 | 不按地图走，改成跟着镜头里的人 |
| 状态文字 | `Waiting for a marker fix…` / `Localised` / 行驶中等 |

## 3. 一次完整导航

1. 把车放在**入口锚点**前约 1 米，镜头朝下能看到贴纸。
2. 打开蓝牙开关，点 **Scan for OpenBot**，选中底盘。
3. 选目的地。
4. 点 **Start AR navigation**。
5. 等状态变成已定位（识别到锚点）。
6. 点 **Start driving**，车开始走。
7. 中途点 **Stop** 立即停车。

## 4. 锚点与地图约定

- 地图坐标：x 向东、y 向北，yaw 从 +x 逆时针，单位米。
- 贴纸要平放在地面，箭头指向行进方向。
- 每到一个锚点都会重新对齐，漂移会被清零。
- 地图 JSON 在 `apps/indoor-nav/shared/maps/demo_floor.json`，4 个锚点、2 个房间。

## 5. 跟随模式

打开 **Follow mode** 后不需要地图和锚点：相机检测到人，框偏左/偏右就转向，框太小就前进，太大就停。

目标框高度是唯一距离信号，第一次一定要架空标定。

## 6. 常见问题

| 现象 | 处理 |
| --- | --- |
| 一直 Waiting for marker | 锚点没进画面；光线太暗；贴纸尺寸和地图不一致 |
| 提示没有 ARCore | 换支持 ARCore 的手机，装 Google Play Services for AR |
| 选不到底盘 | 蓝牙开关打开；小车已上电；给了附近设备权限 |
| 车走偏 | 检查手机支架是否固定、锚点是否被踩歪 |
| 车不动 | 蓝牙开关是否关闭（关闭只预览） |

## 上手清单

1. 贴好 4 张锚点，确认和地图一致。
2. 开蓝牙开关 → Scan for OpenBot → 选底盘。
3. 选目的地，看路线摘要。
4. 车放入口锚点前，点 Start AR navigation。
5. 等定位成功，点 Start driving。
6. 随时 Stop。

## 真机截图清单（可选）

1. 首页（已选目的地）
2. 路线摘要
3. AR 相机页（已定位）
4. 跟随模式
