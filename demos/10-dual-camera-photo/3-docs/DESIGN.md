# 10 双机位拍照（Dual-Camera Photo）详细设计

> 当前最小实现与边界见 [README.md](README.md)，下文为完整设计，不能视为已交付功能。
>
> 状态：设计稿 · 目标平台：Android 先行（两台同型号手机 + 两台 OpenBot） · 预计：同步双拍 MVP 3–4 天，完整版 8–12 天
> 复用：09 PhotoBot 的跟踪/构图/选片、04 FollowCam 的 BLE 与运动控制、05 Zenoh 的链路与消息序列化

## 1. 一句话与展示目标

两台 OpenBot 各架一部手机，一台拍全景，一台拍特写；它们共享同一个倒计时和快门时刻，一次动作得到两个机位的照片。

展示视频要证明三件事：

1. 两台车不是各自独立按快门，而是同一瞬间触发。
2. 两个机位有明确分工：一台保证人和环境完整，一台抓表情和动作细节。
3. 拍摄结束后，照片按机位自动成对展示，而不是靠人工在相册里找。

推荐成片镜头：两台车一左一右摆好，手机显示“已配对” → 一个人从画面中跑过 → 两台车同时调整构图 → 3–2–1 倒计时 → 两台手机同时响快门 → 分屏展示广角与特写 → 相册里两张照片自动配成一组。

## 2. 场景与范围

### 2.1 目标场景

- 单人运动抓拍：广角交代环境，特写抓表情和动作。
- 2–5 人合影：广角保证全员入镜，特写拍主角半身。
- 宠物玩耍：广角拍人和宠物的互动，特写拍宠物脸部。
- 两个固定角度的产品/场景展示：同一时刻从正面和侧面各拍一张。

### 2.2 本期要做

- 两台 Android 手机在同一 Wi-Fi 下配对，指定主机和从机。
- 主机统一发起倒计时、按下快门、取消拍摄。
- 基于单调时钟的时钟同步，按相机传感器时间戳配对照片。
- 广角与特写两种角色的独立构图控制。
- 双机连拍、选片、按 `pairId` 成对展示。
- 任一机位断链、切后台、碰撞或手动停止时，两台车都进入安全状态。

### 2.3 本期不做

- 不做多车共同建图、共同定位、编队或自主导航。
- 不保证两台车在运动中保持精确的相对位置；拍摄时以低速走位和短距离调整为主。
- 不做跨机位的人脸/宠物身份识别；多人场景下特写机位由用户点选或按中心人物取景。
- 不做专业级硬件同步线；消费级手机之间用软件时钟同步，目标误差 100 ms 以内。
- 不做双机视频同步录制；首版只做照片。

### 2.4 最小准备

| 项目 | 要求 |
| --- | --- |
| 底盘 | 2 台 OpenBot，各自保留超声波、碰撞和 BLE 急停 |
| 手机 | 2 台同型号 Android，连接同一个 5 GHz Wi-Fi 或热点 |
| 网络 | 笔记本/小主机运行 `zenohd`，或一台 5 GHz 路由器把两台手机和 PC 放在同一网段 |
| 支架 | 2 个横屏手机支架，一高一低，俯仰角固定 |
| 场地 | 至少 3 m × 3 m，胶带标两个 staging zone，两车净空 ≥ 0.8 m |

## 3. 机位分工

| 角色 | 位置 | 镜头 | 取景目标 | 适合内容 |
| --- | --- | --- | --- | --- |
| 广角机 `WIDE` | 距主体 3–4.5 m，正前方或略偏 15° | 1× 主摄，必要时 1.2× | 全体人物或主体 + 环境，主体高度约占画面 50–60% | 合影、全身动作、场景交代 |
| 特写机 `CLOSEUP` | 距主体 1.5–2.5 m，偏 30–45° | 2× 长焦或 2× 数字变焦 | 脸部/上半身，主体高度约占画面 70–85% | 表情、宠物脸、动作细节 |

两台车呈 60–90° 夹角，车头都朝向主体，走位沿各自的径向进退，不横穿对方路径。

### 3.1 机位摆放

- 用胶带在地面标出两个 `staging zone`，每个约 0.6 m × 0.6 m。
- 两车之间至少留 0.8 m 净空；任何自动走位都不得越过中线。
- 广角机稍远、稍高；特写机稍近、略低，避免拍到同一角度的重复画面。
- 手机支架固定俯仰角；首版不做自动云台，构图只靠位置、水平转向和变焦。

### 3.2 角色选择

- 先启动的一台点“作为主机”，另一台点“加入主机”。
- 主机默认拿广角机位；从机默认拿特写机位。
- 设置里允许交换角色，但一次拍摄中不动态交换。

## 4. 用户流程

### 4.1 配对

1. 两台手机连接同一个 5 GHz Wi-Fi 或手机热点。
2. 主机 App 显示 6 位会话码和本机 IP。
3. 从机输入会话码，或扫描主机二维码。
4. 双方显示“已配对：主机 / 广角”“已配对：从机 / 特写”。
5. 自动做 10 次时钟同步，显示链路质量：`良好 / 一般 / 不可同步`。

### 4.2 拍摄

1. 两部手机分别连接各自的底盘，确认超声波、碰撞和电量状态。
2. 选择模式：`合影`、`单人抓拍`、`宠物抓拍`、`双角度静物`。
3. 主机点“准备”，两台车各自调整构图；屏幕显示“广角就位”“特写就位”。
4. 两边都就位后，主机点“拍摄”，开始 3–2–1 倒计时。
5. 倒计时结束，两台手机在同一目标时刻触发快门，各连拍 3–5 张。
6. 两台手机各自选片，主机汇总缩略图和元数据。
7. 相册按 `pairId` 展示一组两张，可左右切换、并排查看或导出。

### 4.3 异常处理

| 情况 | 行为 |
| --- | --- |
| 配对后 3 次心跳丢失 | 两台车立即停车，屏幕显示“链路中断” |
| 时钟同步 RTT 持续大于 30 ms | 禁止倒计时双拍，提示靠近路由器或改用 5 GHz |
| 任一台未在目标时刻前 300 ms 进入 `ARMED` | 主机取消本次拍摄，两台都不按快门 |
| 一台已拍、另一台未拍 | 标记为“单机位”，允许保留，不伪装成双机位 |
| 任一台丢失主体超过 0.6 秒 | 停止走位，取消倒计时 |
| 碰撞、切后台、相机中断 | 本机立即停车并广播 `abort`；对端看门狗也会停车 |

## 5. 总体架构

```text
主机手机                                     从机手机
┌─────────────────────────┐                 ┌─────────────────────────┐
│ PhotoSession (WIDE)     │                 │ PhotoSession (CLOSEUP)  │
│  ├ SubjectTracker       │                 │  ├ SubjectTracker       │
│  ├ CompositionController│                 │  ├ CompositionController│
│  ├ Camera2PhotoController│                │  ├ Camera2PhotoController│
│  └ BurstSelector        │                 │  └ BurstSelector        │
│                         │                 │                         │
│ PairCoordinator (Master)│◄── Wi-Fi ──────►│ PairCoordinator (Slave) │
│  ├ ClockSync            │   Zenoh/JSON    │  ├ ClockSync            │
│  ├ Arm/Fire/Abort       │                 │  ├ Arm/Fire/Abort       │
│  └ ResultAggregator     │                 │  └ ResultPublisher     │
└───────────┬─────────────┘                 └───────────┬─────────────┘
            │ BLE                                       │ BLE
        OpenBot A                                  OpenBot B
```

关键边界：

- **网络只传协调消息**：配对、心跳、时钟同步、准备、开拍、取消、结果元数据。
- **运动控制完全本地**：每台车根据自己的相机画面计算转向和前后，不接收另一台车的电机指令。
- **照片不默认过网**：全分辨率照片留在本机；主机只收 640 px 缩略图和元数据用于成对展示。

| 模块 | 职责 |
| --- | --- |
| `PhotoSession` | 复用 09 的拍摄会话，增加角色和双机状态 |
| `PairCoordinator` | 主机/从机状态机、心跳、准备与开拍协调 |
| `ClockSync` | ping/pong 估计主机与从机的时钟偏移和 RTT |
| `ShotScheduler` | 把主机目标时刻换算成本地单调时钟并调度快门 |
| `PairGallery` | 按 `pairId` 聚合两张照片和元数据 |
| `SafetyWatchdog` | 心跳超时、拍摄超时、异常状态下的本地停车 |

## 6. 配对与链路

### 6.1 传输选择

MVP 复用 05 已经验证的 Zenoh 链路：两台手机都连接同一个 `zenohd` router，使用显式 TCP endpoint，关闭 multicast scouting。

```powershell
zenohd -l tcp/0.0.0.0:7447
```

- 开发/拍摄时 router 跑在笔记本或小主机上，手机连接同一热点。
- 这样可以直接复用 05 Android 的 `Config.fromJson5`、`Session` 和 JSON 发布/订阅代码，减少首版风险。
- 后续再做无 PC 方案：主机手机开热点 + Android NSD 发现，或改用直接 TCP socket。

### 6.2 Topic 设计

所有 topic 带会话码，避免同场地多组设备串台：

| Topic | 方向 | 内容 | 频率 |
| --- | --- | --- | --- |
| `openbot/photo/{code}/hello` | 双向 | 设备 ID、角色、App 版本、能力 | 配对时 3 次 |
| `openbot/photo/{code}/heartbeat` | 双向 | 序号、状态、电量、是否就位 | 2 Hz |
| `openbot/photo/{code}/clock/ping` | 主机 → 从机 | `t0` 主机发送时刻 | 同步时 10 次 |
| `openbot/photo/{code}/clock/pong` | 从机 → 主机 | `t0`、`t1` 从机收到、`t2` 从机发送 | 同步时 10 次 |
| `openbot/photo/{code}/arm` | 主机 → 从机 | `pairId`、模式、目标时刻、倒计时 | 每次拍摄 1 次 |
| `openbot/photo/{code}/ready` | 从机 → 主机 | `pairId`、是否就位、预估快门延迟 | 每次拍摄 1 次 |
| `openbot/photo/{code}/abort` | 双向 | `pairId`、原因 | 异常时 |
| `openbot/photo/{code}/result` | 从机 → 主机 | 照片元数据、缩略图、评分 | 拍摄后 |
| `openbot/photo/{code}/thumbnail` | 从机 → 主机 | 640×480 JPEG 缩略图 | 拍摄后 1 次 |

控制消息用 JSON，单条控制在 4 KB 以内。缩略图不塞进控制消息：单独走 `thumbnail` topic，640×480、质量 60，约 30–80 KB；首版可以用 Base64 编码，但不要和 4 KB 的控制消息混在一起。

### 6.3 心跳与看门狗

- 两端每 300 ms 发一次心跳，连续 3 次未收到对端心跳即判定断链（约 0.9 秒）。
- 断链后本机立即零输出，并取消倒计时/连拍。
- 主机断链不影响从机本地停车；从机断链也不影响主机本地停车。
- 恢复连接后不自动续拍，必须用户重新点“准备”。

## 7. 时钟同步与同步快门

### 7.1 为什么不用墙上时间

两台手机的 `System.currentTimeMillis()` 可能相差几十到几百毫秒，且会被系统校时调整。同步必须使用单调时钟，并在启动时估计两台单调时钟的偏移。

这里统一用 `System.nanoTime()`，因为 Camera2 的 `SENSOR_TIMESTAMP` 通常就在 `CLOCK_MONOTONIC` / `nanoTime` 时间基上。`SystemClock.elapsedRealtimeNanos()` 包含深睡眠时间，和 `nanoTime` 不是同一个时间基，不能混用。若某些机型实测 `SENSOR_TIMESTAMP` 与 `nanoTime` 有固定偏差，在拍照时记录一次校准常量，后续统一换算。

### 7.2 ping/pong 估计

主机在 `t0` 发送 ping，从机在 `t1` 收到、`t2` 回复，主机在 `t3` 收到 pong：

```text
RTT    = (t3 - t0) - (t2 - t1)
offset = ((t1 - t0) + (t2 - t3)) / 2
```

其中 `offset` 定义为“从机时钟 − 主机时钟”，即 `主机时钟 ≈ 从机时钟 − offset`。

- 启动时连续测 10 次，取 RTT 最小的一次作为初始偏移。
- 每 10 秒重测 5 次，仍然取最小 RTT 样本，缓慢更新偏移。
- RTT 大于 30 ms 的样本丢弃；连续没有合格样本则标记“时钟不可用”，禁止双拍。
- 偏移单次跳变超过 20 ms 时先不采用，重新测量；避免网络抖动把时间轴拉歪。

### 7.3 开拍调度

1. 主机收到从机 `ready` 后，确定 `pairId`。
2. 主机取 `T_fire_master = now_master + 3.0 s`，广播 `arm`。
3. 从机换算 `T_fire_slave = T_fire_master + offset`。
4. 两端用本地单调时钟调度，在 `T_fire - 250 ms` 进入 `ARMED`，在 `T_fire` 触发快门。
5. 两端 UI 用同一个目标时刻显示 3–2–1，不各自倒计时。

目标：两张照片的相机传感器时间戳相差不超过 100 ms；超过 150 ms 标记为“未同步”。

### 7.4 用传感器时间戳配对

- 不能拿“按下按钮的时间”当照片时间；Camera2 的请求、曝光和回传都有延迟。
- 每张 JPEG 记录 `CaptureResult.SENSOR_TIMESTAMP`，必要时同时记录 `Image.getTimestamp()`；两者都按 `nanoTime` 时间基处理。
- 从机把传感器时间戳换算到主机时间轴后上传；主机按最接近 `T_fire_master` 的照片配对。
- 若一台连拍多张，选与目标时刻最近且清晰度合格的一张；其余留在本机 `burst/`。

### 7.5 同步精度验收

| 指标 | 目标 | 不可接受 |
| --- | --- | --- |
| 时钟偏移误差中位数 | ≤ 20 ms | > 50 ms |
| 单次 RTT | ≤ 15 ms | > 30 ms |
| 两张照片传感器时间差 | ≤ 100 ms | > 150 ms |
| 10 分钟漂移 | ≤ 50 ms | > 100 ms |

## 8. 双机位构图

### 8.1 各自闭环

两台手机各自运行 09 的 `SubjectTracker` 和 `CompositionController`，只共享“拍什么模式”和“何时拍”，不共享控制量。

| 模式 | 广角机 | 特写机 |
| --- | --- | --- |
| 合影 | 所有人入框，主体高度 0.55，左右留 6%、上下留 8% | 中心人物或用户点选人物，半身高度 0.75–0.85 |
| 单人抓拍 | 全身高度 0.65，保留跑动空间 | 上半身高度 0.80，跟随头部/肩部 |
| 宠物抓拍 | 人和宠物都尽量入框，宠物高度 0.35–0.5 | 宠物脸部高度 0.55–0.7 |
| 双角度静物 | 正面全貌，主体高度 0.6 | 侧面细节，主体高度 0.75，2× 变焦 |

### 8.2 多人场景的取景

跨机位身份关联不在首版范围。多人时采用以下优先级：

1. 用户在特写机屏幕上点选一个人，特写机锁定该人。
2. 没有点选时，特写机选面积最大且最靠中心的人。
3. 广角机始终以全体人物框的并集为准。

如果特写机锁定的人与广角机的“主角”不一致，App 明确显示两个机位各自锁定了谁，避免成片后才发现拍错人。

### 8.3 走位约束

- 拍摄过程中最大前进速度 0.15 m/s，转向优先于前进。
- 任一机位距主体小于各自安全距离时只停不走：广角 1.5 m，特写 1.0 m。
- 两车不朝向对方行驶，机位摆放和走位边界保证至少 0.8 m 净空；若超声波或碰撞检测到障碍，立即停车。
- 倒计时开始后冻结走位和变焦，只保留对焦/曝光锁定，减少快门时刻的画面变化。

## 9. 拍摄、连拍与成对展示

### 9.1 每台手机的拍摄流程

1. `ARMED` 前持续写 1 秒环形缓冲。
2. `T_fire` 触发 3–5 张连拍；合影间隔 250 ms，动作抓拍间隔 120–160 ms。
3. 同时请求一张最高分辨率 JPEG 作为主照片。
4. 用 09 的 `FrameScorer` 选本机最佳一张，计算清晰度、曝光、人脸/构图分数。
5. 保存原片和 `pairId`、`role`、`sensorTimestampNs`、`masterTimestampNs`、`score`。

### 9.2 主机汇总

- 从机上传最佳照片的 640 px 缩略图和元数据，不上传原图。
- 主机按 `pairId` 建组，显示“广角 / 特写”两张。
- 若只有一台有结果，显示“单机位”，并保留原因（未就位、未同步、拍摄失败）。
- 用户点“导出这一组”时，才通过 Wi-Fi 传输原图，或直接用两台手机各自导出。

### 9.3 成片排序

- 先按 `pairId` 分组，再按本机评分选每组最佳。
- 合影优先看广角机是否全员入镜；特写机只作为表情补充，不因特写模糊否定整组。
- 动作抓拍优先看两台的传感器时间差和动作峰值；时间差超标时在 UI 标注。

## 10. 安全设计

双机拍摄的风险主要来自两台车在同一空间低速移动，而不是高速碰撞。安全设计按“各自能独立停下来”为底线：

- 每台车保留自己的超声波、碰撞检测和 BLE 看门狗，不因双机模式关闭任何安全传感器。
- 每台手机都有独立“停止”按钮；任一台停止只保证本机停车，同时广播 `abort` 让对端也停。
- 主机失联时，从机在 1 秒内本地停车；从机失联时，主机同样停车。
- 倒计时和连拍期间两台车都不走位，减少同步时刻的运动不确定性。
- 两车不相对行驶；特写机从侧前方接近，广角机在后场，走位路径不交叉。
- 拍摄场地清空地面线缆和易倒物；宠物场景由人看护，宠物冲向镜头时立即停车。
- 这套约束与 [多机协同路线](../../../docs/product/openbot-fleet-and-multi-robot-roadmap.md) 中的原则一致：先做分时、低速、可独立急停的协同，不把“能配对”说成“能同场自主避碰”。

## 11. 状态机

主机和从机各自维护状态，通过 `arm/ready/abort` 对齐。

```text
IDLE -> PAIRING -> READY -> ARMING -> ARMED -> FIRING -> SELECTING -> REVIEW
任意状态 --停止/断链/异常--> STOPPED
```

| 状态 | 电机 | 相机 | 网络 |
| --- | --- | --- | --- |
| `IDLE` | 停 | 预览 | 未连接 |
| `PAIRING` | 停 | 预览 | hello、心跳、时钟同步 |
| `READY` | 可微调 | 预览 + 构图 | 心跳、状态上报 |
| `ARMING` | 停 | 冻结变焦、锁定 AE/AWB | 等待双方就位 |
| `ARMED` | 停 | 环形缓冲 | 等待 `T_fire` |
| `FIRING` | 停 | 连拍 | 记录传感器时间戳 |
| `SELECTING` | 停 | 选片 | 上传缩略图和元数据 |
| `REVIEW` | 停 | 展示 | 可导出原图 |
| `STOPPED` | 停 | 关闭会话 | 广播 abort、清理缓冲 |

主机额外规则：

- 只有收到从机 `ready=true` 才能进入 `ARMING`。
- `ARMED` 后 300 ms 内仍未收到从机心跳，取消本次拍摄。
- 从机结果 5 秒未到，标记“单机位”，不阻塞主机选片。

从机额外规则：

- 收到 `arm` 后先检查本地是否已就位、时钟是否可用、相机是否空闲。
- 任一条件不满足，立即回 `ready=false` 和原因，不进入倒计时。
- `T_fire` 前 250 ms 仍未进入 `ARMED`，本地放弃并按快门保护，避免半拍。

## 12. 数据结构与接口

```kotlin
enum class CameraRole { WIDE, CLOSEUP }
enum class PairState { IDLE, PAIRING, READY, ARMING, ARMED, FIRING, SELECTING, REVIEW, STOPPED }

data class PairHello(
    val deviceId: String,
    val role: CameraRole,
    val appVersion: String,
    val cameraCapabilities: List<String>,
)

data class ClockSample(
    val t0MasterNs: Long,
    val t1SlaveNs: Long,
    val t2SlaveNs: Long,
    val t3MasterNs: Long,
) {
    val rttNs: Long get() = (t3MasterNs - t0MasterNs) - (t2SlaveNs - t1SlaveNs)
    // 从机时钟 - 主机时钟；换算到主机时间基时用 slave + offset
    val slaveMinusMasterNs: Long get() = ((t1SlaveNs - t0MasterNs) + (t2SlaveNs - t3MasterNs)) / 2
}

data class ArmCommand(
    val pairId: String,
    val mode: PhotoMode,
    val fireAtMasterNs: Long,
    val countdownS: Int,
)

data class ShotResult(
    val pairId: String,
    val role: CameraRole,
    val sensorTimestampNs: Long,
    val masterTimestampNs: Long,
    val localUri: String,
    val thumbnailJpeg: ByteArray?,
    val score: Float,
    val syncDeltaMs: Long?,
)

interface PairLink {
    fun publish(topic: String, payload: ByteArray)
    fun subscribe(topic: String, handler: (ByteArray) -> Unit)
}

interface ShotScheduler {
    fun scheduleAt(localMonotonicNs: Long, action: () -> Unit)
}
```

接口约束：

- `ShotScheduler` 必须基于 `System.nanoTime()`，不能基于墙上时间；调度和相机时间戳保持同一时间基。
- `PairLink` 只负责消息，不直接调用电机；运动控制仍由 `PhotoSession` 本地闭环。
- `ShotResult.syncDeltaMs` 由主机计算并回写，便于相册标注“同步 / 未同步”。

## 13. 代码落点与复用

建议目录：

```text
demos/10-dual-camera-photo/
  1-setup/README.md
  2-app/android/app/src/main/java/io/openbene/dualphoto/
    MainActivity.kt
    DualPhotoSession.kt
    pair/PairCoordinator.kt
    pair/ClockSync.kt
    pair/ZenohPairLink.kt
    pair/ShotScheduler.kt
    camera/Camera2PhotoController.kt
    camera/FrameRingBuffer.kt
    vision/SubjectTracker.kt
    vision/CompositionController.kt
    vision/FrameScorer.kt
    store/PairGallery.kt
    ui/PairReviewPanel.kt
  3-docs/DESIGN.md
  4-video/README.md
```

复用清单：

| 能力 | 来源 | 用法 |
| --- | --- | --- |
| 跟踪、构图、连拍、选片 | `demos/09-photo-bot/2-app/android` | 直接复用或抽成 `photocore` 源码集 |
| Camera2 预览/YUV/JPEG | 04 Android `vision/CameraFeed.kt` | 增加高分辨率拍照与传感器时间戳 |
| BLE 连接与控制 | 04 Android `ble/OpenBotBle.kt` | 每台手机控制各自的底盘 |
| Zenoh 会话与 JSON | 05 Android `ZenohTransport.kt` | 改成双机 `PairLink`，关闭 multicast |
| 运动内核 | 04 `follow/FollowKernel.kt` | 低速走位与近距停车 |

首版允许复制 09 的源码到 10，先把双机链路跑通；等两个 demo 都稳定后，再把相机、跟踪、构图、选片抽成共享模块，避免过早做跨工程依赖。

## 14. 里程碑

| 阶段 | 内容 | 预估 | 验收 |
| --- | --- | --- | --- |
| M0 | 配对、心跳、时钟同步、断链停车 | 1–2 天 | 100 次 ping 的偏移误差中位数 ≤ 20 ms；拔网 1 秒内停车 |
| M1 | 手动双拍：主机触发，两台各拍一张 | 1–2 天 | 20 组中 ≥ 18 组双机都有照片，传感器时间差 ≤ 150 ms |
| M2 | 广角/特写各自构图、倒计时、连拍 | 2–3 天 | 2–3 人合影 10 组，广角全员入镜 ≥ 8 组 |
| M3 | 结果汇总、成对相册、单机位标记 | 1–2 天 | 拍摄后 5 秒内看到两机位缩略图 |
| M4 | 打磨：断链恢复、日志、拍摄脚本、文档 | 1–2 天 | 连续 15 分钟无碰撞、无崩溃 |

M1 完成即可拍一版“两台车同时按快门”的短视频；M2 + M3 完成后再拍“广角 + 特写”的完整成片。

## 15. 测试与验收

### 15.1 链路与时钟

- `ClockSyncTest`：给定 t0–t3，验证 RTT/offset 公式和异常样本过滤。
- `ShotSchedulerTest`：主机目标时刻换算到从机本地时刻，验证提前 250 ms 进入 `ARMED`。
- `PairStateMachineTest`：未就位、断链、超时、单机位、取消拍摄。
- 现场记录 10 分钟 RTT 和 offset，画时间序列，确认没有持续漂移。

### 15.2 同步精度

| 用例 | 通过标准 |
| --- | --- |
| 30 组静态双拍 | ≥ 27 组传感器时间差 ≤ 150 ms，且两组照片都清晰 |
| 10 组跑动双拍 | 广角保留全身，特写有 1 张可用表情；时间差 ≤ 150 ms |
| Wi-Fi 拥塞 | 允许拒绝拍摄并提示，不允许两台各拍各的 |
| 10 分钟连续待机 | 时钟偏移漂移 ≤ 50 ms |

### 15.3 构图与安全

| 用例 | 通过标准 |
| --- | --- |
| 2–3 人合影 | 广角全员完整入镜；特写主角半身清晰 |
| 单人跑过画面 | 两台都不碰撞；广角不丢人，特写能抓到 1 张动作帧 |
| 两车靠近到 0.8 m | 双方都停止向对方方向运动 |
| 从机切后台 | 主机 1 秒内停车并取消拍摄 |
| 主机断电 | 从机 1 秒内停车 |
| 宠物冲向特写机 | 特写机停车，不继续前进 |

## 16. 风险与对策

| 风险 | 影响 | 对策 |
| --- | --- | --- |
| Wi-Fi 抖动导致时间同步不稳 | 两张照片错开 | 5 GHz/靠近 router；最小 RTT 采样；RTT 超限直接拒绝双拍 |
| Camera2 快门延迟不一致 | 传感器时间戳仍可能差 100 ms 以上 | 用传感器时间戳配对；标定机型；必要时改用倒计时 + 音频提示作为兜底 |
| 多人场景特写拍错人 | 成片主角不一致 | 特写机手动点选；UI 显示各机位锁定对象；首版限制 1–3 人 |
| 两台车互相遮挡/碰撞 | 设备损坏 | 固定 staging zone；夹角 60–90°；低速；独立超声波和急停 |
| 两台手机曝光/白平衡不同 | 分屏观感不一致 | 倒计时前锁定 AE/AWB；后期统一色调；避免一台逆光一台顺光 |
| 主机成为单点 | 主机异常导致拍不了 | 从机保留本地停车和单拍能力；主机异常明确提示，不静默降级 |
| 手机发热/电量 | 连拍中断 | 外接电源；每 20 分钟休息；降低预览分辨率 |

## 17. 拍摄脚本

1. 0–5 s：客厅，两台 OpenBot 一左一右，手机屏幕分别显示“主机·广角”“从机·特写”，中间显示“已配对”。
2. 5–12 s：一个人从画面左侧跑向右侧；广角机缓慢后退保持全身，特写机转向跟住上半身。
3. 12–18 s：主机点“拍摄”，两台手机同时显示 3–2–1；倒计时结束，两台手机几乎同时完成拍摄，画面同时闪一下。
4. 18–26 s：分屏展示同一瞬间的广角与特写；再切到相册，一组两张自动并排。
5. 26–34 s：三人站好拍合影；广角全员入镜，特写拍中间人物笑脸。
6. 34–42 s：宠物追球，广角拍人和宠物，特写拍宠物脸部；展示两组成片。
7. 42–48 s：安全镜头：关掉从机 Wi-Fi，两台车立即停下，屏幕显示“链路中断”。
8. 结尾卡：`OpenBot Dual-Camera Photo — 一个瞬间，两个机位`。

拍摄要点：两台车都提前充满电；路由器放在场地中央、离两台手机都在 5 m 内；地面用胶带标好机位；倒计时期间人和宠物保持动作连贯；分屏素材后期对齐到同一帧再展示。

## 18. 后续扩展

- 双机位视频：两台手机同时录 10 秒，按时间戳对齐，做画中画或分屏。
- 三机位：广角、特写、侧后方，主机统一调度；先解决三台时钟同步和结果汇总。
- 自动选主角：用 08 的参考图匹配，让特写机锁定指定的人或宠物。
- 与 11 3DGS 联动：双机位拍照后，绕主体采一圈，生成可旋转的 3DGS 快照。
- 无 PC 直连：主机开热点 + NSD 发现，或改用 TCP/WebRTC，去掉 `zenohd` 依赖。
