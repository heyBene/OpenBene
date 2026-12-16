package io.openbene.followcam.follow

import java.util.Locale
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min

/** Normalised box in the upright camera image; the origin is top left. */
data class PersonBox(
    val centreX: Double,
    val centreY: Double,
    val width: Double,
    val height: Double,
)

data class PersonDetection(
    val box: PersonBox,
    val confidence: Double,
    val distanceM: Double? = null,
)

data class PwmSettings(
    val drivePwm: Int = 160,
    val leftTurnPwm: Int = 160,
    val rightTurnPwm: Int = 160,
) {
    val valid: Boolean
        get() = drivePwm in 0..255 && leftTurnPwm in 0..255 && rightTurnPwm in 0..255
}

/** Same option surface as the iOS kernel; Android runs without a depth sensor. */
data class FollowTestOptions(
    var confidenceFilter: Boolean = false,
    var requireSinglePerson: Boolean = false,
    var requireStableTarget: Boolean = false,
    var rejectEdgeBoxes: Boolean = false,
    var rejectTargetJump: Boolean = false,
    var strictDetectionTimeout: Boolean = false,
    var pulseTurns: Boolean = false,
    var pauseBeforeReversal: Boolean = false,
    var stopWhenNear: Boolean = true,
    var stopDistanceM: Double = 1.0,
) {
    val enabledNames: List<String>
        get() = listOf(
            confidenceFilter to "置信度",
            requireSinglePerson to "单人",
            requireStableTarget to "3帧",
            rejectEdgeBoxes to "四边",
            rejectTargetJump to "跳变",
            strictDetectionTimeout to "0.35秒",
            pulseTurns to "转向脉冲",
            pauseBeforeReversal to "反向等待",
            stopWhenNear to "距离停车",
        ).filter { it.first }.map { it.second }

    val valid: Boolean
        get() = stopDistanceM.isFinite() && stopDistanceM in 0.5..2.0
}

/** What the follow executor needs from the chassis link. */
interface RobotLink {
    val bumper: String?
    fun drive(left: Double, right: Double)
    fun stop()
}

data class FollowCommand(val left: Double, val right: Double, val action: String)

/** Geometric association and temporal smoothing, not biometric identity. */
class PersonTargetTracker {
    private var previous: PersonBox? = null
    private var filtered: PersonBox? = null
    private var lastTime = Double.NEGATIVE_INFINITY

    var matchedBox: PersonBox? = null
        private set
    var horizontalVelocityX: Double = 0.0
        private set

    fun reset() {
        previous = null
        filtered = null
        lastTime = Double.NEGATIVE_INFINITY
        matchedBox = null
        horizontalVelocityX = 0.0
    }

    fun update(boxes: List<PersonBox>, time: Double): PersonBox? {
        if (time - lastTime > 0.6) reset()
        matchedBox = null
        val old = previous
        val selected = if (old != null) {
            boxes
                .filter {
                    iou(old, it) > 0.05 || hypot(old.centreX - it.centreX, old.centreY - it.centreY) < 0.30
                }
                .maxByOrNull { score(old, it) }
        } else {
            boxes.maxByOrNull { it.width * it.height }
        } ?: return null

        if (old != null && time > lastTime) {
            val dt = time - lastTime
            val velocity = min(2.0, max(-2.0, (selected.centreX - old.centreX) / dt))
            horizontalVelocityX += (1 - exp(-dt / 0.12)) * (velocity - horizontalVelocityX)
        }
        val alpha = min(1.0, max(0.05, 1 - exp(-(time - lastTime) / 0.10)))
        val previousFiltered = filtered
        val result = if (previousFiltered != null) {
            PersonBox(
                centreX = previousFiltered.centreX + alpha * (selected.centreX - previousFiltered.centreX),
                centreY = selected.centreY,
                width = selected.width,
                height = selected.height,
            )
        } else {
            selected
        }
        previous = selected
        matchedBox = selected
        filtered = result
        lastTime = time
        return result
    }

    private fun score(a: PersonBox, b: PersonBox): Double =
        2 * iou(a, b) - hypot(a.centreX - b.centreX, a.centreY - b.centreY)

    private fun iou(a: PersonBox, b: PersonBox): Double {
        val w = max(
            0.0,
            min(a.centreX + a.width / 2, b.centreX + b.width / 2) -
                max(a.centreX - a.width / 2, b.centreX - b.width / 2),
        )
        val h = max(
            0.0,
            min(a.centreY + a.height / 2, b.centreY + b.height / 2) -
                max(a.centreY - a.height / 2, b.centreY - b.height / 2),
        )
        val area = w * h
        return area / max(1e-9, a.width * a.height + b.width * b.height - area)
    }
}

/** OpenBot-style differential steering with slew limiting and corner pivots. */
class ObjectFollowSteering {
    private var steer = 0.0
    private var lastTime: Double? = null
    private var cornerDirection = 0
    private var cornerMoving = false
    private var cornerPulseUntil = Double.NEGATIVE_INFINITY
    private var cornerBrakeUntil = Double.NEGATIVE_INFINITY

    fun reset() {
        steer = 0.0
        lastTime = null
        cornerDirection = 0
        cornerMoving = false
        cornerPulseUntil = Double.NEGATIVE_INFINITY
        cornerBrakeUntil = Double.NEGATIVE_INFINITY
    }

    fun command(
        box: PersonBox,
        pwm: PwmSettings,
        nowS: Double,
        holdForward: Boolean,
        velocityX: Double = 0.0,
        observedCentreX: Double? = null,
    ): FollowCommand {
        val error = box.centreX - 0.5
        val velocity = if (velocityX.isFinite()) min(2.0, max(-2.0, velocityX)) else 0.0
        val desired = if (abs(error) <= 0.04 && abs(velocity) < 0.1) {
            0.0
        } else {
            min(1.0, max(-1.0, (error + velocity * 0.10) * 2))
        }
        val dt = min(0.1, max(0.0, nowS - (lastTime ?: (nowS - 0.05))))
        steer += min(2 * dt, max(-2 * dt, desired - steer))
        lastTime = nowS

        if (holdForward) {
            cornerDirection = 0
            cornerMoving = false
            cornerBrakeUntil = Double.NEGATIVE_INFINITY
            if (steer * desired <= 0) return FollowCommand(0.0, 0.0, "centering reversal brake")
            if (abs(steer) <= 0.12) return FollowCommand(0.0, 0.0, "holding")
            val speed = (if (steer > 0) pwm.rightTurnPwm else pwm.leftTurnPwm) / 255.0
            if (nowS % 0.4 >= 0.12) return FollowCommand(0.0, 0.0, "near turn braking")
            return FollowCommand(
                left = if (steer > 0) speed else -speed,
                right = if (steer > 0) -speed else speed,
                action = "stationary centering",
            )
        }

        val observedError = (observedCentreX ?: box.centreX) - 0.5
        if (cornerDirection != 0) {
            if (abs(observedError) <= 0.10) {
                cornerDirection = 0
                cornerMoving = false
                steer = 0.0
                cornerBrakeUntil = nowS + 0.2
                return FollowCommand(0.0, 0.0, "corner braking")
            }
            if (observedError * cornerDirection < 0) {
                cornerDirection = if (observedError > 0) 1 else -1
                cornerMoving = false
                cornerBrakeUntil = nowS + 0.3
            }
        } else if (
            abs(observedError) > 0.22 ||
            (abs(observedError) > 0.18 && observedError * velocity > 0 && abs(observedError + velocity * 0.12) > 0.24)
        ) {
            cornerDirection = if (observedError > 0) 1 else -1
            cornerMoving = false
            cornerBrakeUntil = max(cornerBrakeUntil, nowS + 0.08)
        }
        if (nowS < cornerBrakeUntil) return FollowCommand(0.0, 0.0, "corner braking")
        if (cornerDirection != 0) {
            if (cornerMoving && nowS >= cornerPulseUntil) {
                cornerMoving = false
                cornerBrakeUntil = nowS + 0.12
                return FollowCommand(0.0, 0.0, "corner braking")
            }
            if (!cornerMoving) {
                cornerMoving = true
                cornerPulseUntil = nowS + 0.18
            }
            val speed = (if (cornerDirection > 0) pwm.rightTurnPwm else pwm.leftTurnPwm) / 255.0
            return FollowCommand(
                left = cornerDirection * speed,
                right = -cornerDirection * speed,
                action = "corner pivot",
            )
        }

        val base = pwm.drivePwm / 255.0
        val turn = (if (steer >= 0) pwm.rightTurnPwm else pwm.leftTurnPwm) / 255.0
        val outer = base + (turn - base) * abs(steer)
        val inner = base * (1 - abs(steer))
        return if (steer >= 0) {
            FollowCommand(outer, inner, "forward arc")
        } else {
            FollowCommand(inner, outer, "forward arc")
        }
    }
}

/**
 * Direct port of the iOS FollowExecutor: countdown start, lost-target stop,
 * reversal settling, corner pivots and optional near-person holding.
 */
class FollowExecutor(
    private val link: RobotLink,
    pwm: PwmSettings = PwmSettings(),
) {
    companion object {
        const val OBSERVATION_TTL_S = 0.60
    }

    private var pwm = pwm
    var options = FollowTestOptions()
        private set

    var active = false
        private set
    var status = "等待目标；请手动开始跟随。"
        private set
    var lastCommand = FollowCommand(0.0, 0.0, "stopped")
        private set
    var box: PersonBox? = null
        private set
    var distanceM: Double? = null
        private set
    var personCount = 0
        private set
    var pending: String? = null
        private set
    var deadlineS: Double? = null
        private set
    var targetState = "尚无检测结果"
        private set
    var gateReason = "未启动"
        private set

    private var lastObservedTimeS: Double? = null
    private var lastSeenTimeS = Double.NEGATIVE_INFINITY
    private var lastMatchedBox: PersonBox? = null
    private var stableCount = 0
    private var motionStartedS: Double? = null
    private var lastTurn = 0
    private var turnStoppedS: Double? = null
    private var reversalUntilS = Double.NEGATIVE_INFINITY
    private var reversingTo = 0
    private var latestTimeS = 0.0
    private var nearHolding = false
    private var rangeClearSinceS: Double? = null
    private var rangeClearFrames = 0
    private val targetTracker = PersonTargetTracker()
    private val arcSteering = ObjectFollowSteering()
    private var trackingPausedSinceS: Double? = null
    private var trackingStableSinceS: Double? = null

    private val requiredFrames: Int
        get() = if (options.requireStableTarget) 3 else 1
    private val ttlS: Double
        get() = if (options.strictDetectionTimeout) 0.35 else OBSERVATION_TTL_S

    fun applyPwm(value: PwmSettings) {
        stop("PWM 已更新，请重新开始跟随。")
        pwm = value
    }

    fun applyOptions(value: FollowTestOptions) {
        clearTarget()
        if (!value.valid) {
            status = "参数无效，已停车。"
            return
        }
        options = value
        status = if (value.enabledNames.isEmpty()) {
            "门槛全部关闭；手动开始后连续跟随，请先架空。"
        } else {
            "已启用：" + value.enabledNames.joinToString("、") + "；请手动开始。"
        }
    }

    fun observe(boxes: List<PersonBox>, timestampS: Double) {
        observeCandidates(boxes.map { PersonDetection(it, 1.0) }, timestampS)
    }

    fun observeDetections(detections: List<PersonDetection>, timestampS: Double) {
        val eligible = detections.filter {
            it.confidence.isFinite() && it.confidence in 0.0..1.0 &&
                (!options.confidenceFilter || it.confidence >= 0.6)
        }
        observeCandidates(eligible, timestampS)
    }

    private fun observeCandidates(candidates: List<PersonDetection>, timestampS: Double) {
        if (!timestampS.isFinite()) {
            stop("检测时间无效，已停车。")
            return
        }
        val previous = lastObservedTimeS
        if (previous != null && timestampS <= previous) return
        if (previous != null && timestampS - previous > ttlS) {
            stableCount = 0
            lastMatchedBox = null
            rangeClearSinceS = null
            rangeClearFrames = 0
        }
        if (previous != null && timestampS - previous > 0.3) {
            rangeClearSinceS = null
            rangeClearFrames = 0
        }
        latestTimeS = max(latestTimeS, timestampS)
        lastObservedTimeS = timestampS
        val boxes = candidates.map { it.box }
        distanceM = null
        personCount = boxes.size
        if (boxes.isEmpty()) {
            targetState = "未检测到目标"
            box = null
            stableCount = 0
            rangeClearSinceS = null
            rangeClearFrames = 0
            arcSteering.reset()
            zero("无目标")
            if (active) status = "当前未看到目标，已零输出。"
            return
        }
        if (options.requireSinglePerson && boxes.size > 1) {
            rangeClearSinceS = null
            rangeClearFrames = 0
            targetState = "单人门槛：检测到多个目标"
            box = null
            stableCount = 0
            zero("单人门槛")
            if (active) status = "单人门槛触发，停车等待目标恢复。"
            return
        }
        val validDetections = candidates.filter { numericAndVisible(it.box) }
        val validBoxes = validDetections.map { it.box }
        val next = targetTracker.update(validBoxes, timestampS)
        if (next == null) {
            targetState = if (validBoxes.isEmpty()) "检测框无效" else "等待匹配原目标"
            box = null
            stableCount = 0
            arcSteering.reset()
            rangeClearSinceS = null
            rangeClearFrames = 0
            zero(targetState)
            return
        }
        if (options.rejectEdgeBoxes && !awayFromEdges(next)) {
            rangeClearSinceS = null
            rangeClearFrames = 0
            targetState = "四边门槛：检测框贴边"
            box = null
            stableCount = 0
            zero("四边门槛")
            if (active) status = "四边门槛触发，停车等待目标回到画面内。"
            return
        }
        if (options.rejectTargetJump && lastMatchedBox != null) {
            val previousBox = lastMatchedBox!!
            val ratio = next.height / previousBox.height
            if (
                hypot(next.centreX - previousBox.centreX, next.centreY - previousBox.centreY) > 0.20 ||
                ratio !in 0.55..1.7
            ) {
                stableCount = 0
                rangeClearSinceS = null
                rangeClearFrames = 0
                lastMatchedBox = next
                box = null
                zero("目标跳变门槛")
                if (active) status = "目标跳变门槛触发，停车等待新鲜目标。"
                return
            }
        }
        lastMatchedBox = next
        box = next
        lastSeenTimeS = timestampS
        val matched = targetTracker.matchedBox
        val measured = validDetections.firstOrNull { it.box == matched }?.distanceM
        if (measured != null && measured.isFinite() && measured in 0.05..8.0) distanceM = measured
        val distance = distanceM
        if (distance != null && distance > options.stopDistanceM + 0.2) {
            if (rangeClearSinceS == null) rangeClearSinceS = timestampS
            rangeClearFrames += 1
        } else {
            rangeClearSinceS = null
            rangeClearFrames = 0
        }
        stableCount = min(3, stableCount + 1)
        targetState = when {
            stableCount < requiredFrames -> "稳定帧门槛：$stableCount/3"
            boxes.size == 1 -> "已检测到目标"
            else -> "${boxes.size} 个框，按连续位置匹配目标"
        }
    }

    fun clearTarget() {
        stop()
        box = null
        distanceM = null
        personCount = 0
        stableCount = 0
        targetState = "尚无检测结果"
        lastMatchedBox = null
        lastObservedTimeS = null
        lastSeenTimeS = Double.NEGATIVE_INFINITY
        targetTracker.reset()
    }

    fun hasFreshTarget(nowS: Double): Boolean =
        stableCount >= requiredFrames && box != null && nowS >= lastSeenTimeS && nowS - lastSeenTimeS <= ttlS

    fun requestStart(nowS: Double, delayS: Double = 5.0) {
        stop("准备跟随；倒计时留出走到相机前的时间。")
        if (!nowS.isFinite() || !delayS.isFinite() || delayS < 0 || !pwm.valid) return
        pending = "start"
        deadlineS = nowS + delayS
    }

    fun stop(reason: String = "跟随已停车；再次跟随需手动开始。") {
        active = false
        pending = null
        deadlineS = null
        motionStartedS = null
        lastTurn = 0
        turnStoppedS = null
        reversalUntilS = Double.NEGATIVE_INFINITY
        reversingTo = 0
        nearHolding = false
        rangeClearSinceS = null
        rangeClearFrames = 0
        trackingPausedSinceS = null
        trackingStableSinceS = null
        arcSteering.reset()
        status = reason
        zero(reason)
    }

    fun pauseForTracking(nowS: Double, reason: String = "相机跟踪受限") {
        if (!active || !nowS.isFinite()) {
            if (pending != null) {
                stop("准备期间相机不可用，请重新开始。")
                return
            }
            zero(reason)
            return
        }
        if (trackingPausedSinceS == null) trackingPausedSinceS = nowS
        trackingStableSinceS = null
        zero("相机跟踪等待恢复")
        status = "$reason；已停车，等待同一会话恢复。"
    }

    fun tick(nowS: Double, trackingNormal: Boolean, linkAvailable: Boolean) {
        if (!active && pending == null) return
        if (!nowS.isFinite() || !linkAvailable || link.bumper != null) {
            stop(
                if (link.bumper != null) "检测到碰撞，已停车。"
                else "相机或蓝牙不可用，已停车；恢复后请手动开始。",
            )
            return
        }
        latestTimeS = max(latestTimeS, nowS)
        if (!trackingNormal) {
            pauseForTracking(nowS)
            val start = trackingPausedSinceS
            if (start != null && nowS - start > 15) {
                stop("相机 15 秒未恢复，已结束跟随；请手动开始。")
            }
            return
        }
        val pausedFrom = trackingPausedSinceS
        if (pausedFrom != null) {
            if (nowS - pausedFrom > 15) {
                stop("相机 15 秒未恢复，已结束跟随。")
                return
            }
            if (trackingStableSinceS == null) trackingStableSinceS = nowS
            val stableSince = trackingStableSinceS ?: nowS
            if (nowS - stableSince < 0.5 - 1e-9) {
                zero("相机恢复确认")
                status = "相机已恢复，停车确认 0.5 秒。"
                return
            }
            trackingPausedSinceS = null
            trackingStableSinceS = null
        }

        val deadline = deadlineS
        if (deadline != null) {
            zero("准备倒计时")
            if (nowS < deadline) {
                status = "准备跟随：${ceil(deadline - nowS).toInt()} 秒。"
                return
            }
            pending = null
            deadlineS = null
            if (!hasFreshTarget(nowS)) {
                stop("跟随未启动：$targetState 或检测已过期。")
                return
            }
            active = true
            motionStartedS = nowS
        }
        if (!active) return
        if (nowS < lastSeenTimeS || nowS - lastSeenTimeS > ttlS) {
            arcSteering.reset()
            zero("等待新鲜目标")
            status = String.format(
                Locale.US,
                "超过 %.2f 秒无有效目标，停车等待；目标重新可见后继续。",
                ttlS,
            )
            return
        }
        val target = box
        if (target == null || stableCount < requiredFrames) {
            zero("目标缺失或稳定帧门槛")
            status = "目标暂不可用，停车等待。"
            return
        }
        if (options.stopWhenNear) {
            if (distanceM == null || (distanceM ?: 0.0) <= options.stopDistanceM) {
                nearHolding = true
                rangeClearSinceS = null
                rangeClearFrames = 0
            } else if (
                nearHolding && rangeClearFrames >= 3 && rangeClearSinceS != null &&
                lastSeenTimeS - rangeClearSinceS!! >= 0.4 - 1e-9
            ) {
                nearHolding = false
            }
        } else {
            nearHolding = false
        }
        val command = arcSteering.command(
            box = target,
            pwm = pwm,
            nowS = nowS,
            holdForward = nearHolding,
            velocityX = targetTracker.horizontalVelocityX,
            observedCentreX = targetTracker.matchedBox?.centreX,
        )
        val turn = if (command.left * command.right < 0) {
            if (command.right > 0) 1 else -1
        } else {
            0
        }
        if (options.pauseBeforeReversal) {
            if (reversingTo != 0) {
                if (nowS < reversalUntilS) {
                    zero("反向等待")
                    status = "反向门槛：停车等待 2 秒。"
                    return
                }
                lastTurn = reversingTo
                reversingTo = 0
            }
            if (turn != 0 && lastTurn != 0 && turn != lastTurn) {
                reversingTo = turn
                reversalUntilS = max(nowS, (turnStoppedS ?: nowS) + 2)
                zero("反向等待")
                status = "反向门槛：停车等待 2 秒。"
                return
            }
        }
        if (turn != 0) lastTurn = turn
        val elapsed = nowS - (motionStartedS ?: nowS)
        if (options.pulseTurns && turn != 0 && elapsed % 0.35 >= 0.10) {
            zero("转向脉冲制动")
            status = "转向脉冲门槛：正在制动。"
            return
        }
        lastCommand = command
        turnStoppedS = null
        gateReason = when {
            nearHolding && distanceM == null -> "距离未知，禁止前进"
            nearHolding -> "近人停车，禁止前进"
            else -> "无门槛拦截"
        }
        link.drive(command.left, command.right)
        status = when {
            nearHolding -> if (distanceM == null) {
                "目标已识别，距离测量不可用；停车等待深度数据，可原地对准。"
            } else {
                String.format(
                    Locale.US,
                    "距目标约 %.2f m，保持停车；远于 %.2f m 并稳定后继续。",
                    distanceM ?: 0.0,
                    options.stopDistanceM + 0.2,
                )
            }
            command.action == "corner pivot" || command.action == "corner braking" ->
                "急转弯：先停止前进，原地转向保持目标在画面内。"
            command.left < command.right -> "向左弧线跟随"
            command.left > command.right -> "向右弧线跟随"
            else -> "连续前进跟随"
        }
    }

    private fun zero(reason: String) {
        if (lastCommand.left * lastCommand.right < 0 && turnStoppedS == null) turnStoppedS = latestTimeS
        gateReason = reason
        lastCommand = FollowCommand(0.0, 0.0, "stopped")
        link.stop()
    }

    private fun numericAndVisible(box: PersonBox): Boolean =
        listOf(box.centreX, box.centreY, box.width, box.height).all { it.isFinite() } &&
            box.width > 0 && box.height > 0 && box.width <= 1 && box.height <= 1 &&
            box.centreX in 0.0..1.0 && box.centreY in 0.0..1.0

    private fun awayFromEdges(box: PersonBox): Boolean =
        box.centreX - box.width / 2 > 0.015 && box.centreX + box.width / 2 < 0.985 &&
            box.centreY - box.height / 2 > 0.015 && box.centreY + box.height / 2 < 0.985
}
