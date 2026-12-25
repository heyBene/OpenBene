import 'dart:math' as math;

import '../chassis/chassis_models.dart';
import 'follow_models.dart';
import 'object_follow_steering.dart';
import 'person_target_tracker.dart';

/// Pure Dart follow execution state machine ported from OpenBotNavKit
/// `FollowExecutor.swift` with tiered distance control and NO sonar protection.
class FollowExecutor {
  FollowExecutor({
    required this.onDrive,
    required this.onStop,
    required this.hasBumperWarning,
    ChassisPwmConfig pwm = const ChassisPwmConfig(),
  }) : _pwm = pwm;

  static const double observationTtlS = 0.60;

  final void Function(double left, double right, String action) onDrive;
  final void Function() onStop;
  final bool Function() hasBumperWarning;

  ChassisPwmConfig _pwm;
  FollowOptions _options = const FollowOptions();

  bool active = false;
  String status = '等待目标；请手动开始跟随。';
  FollowCommand lastCommand = FollowCommand.stopped;
  PersonBox? box;
  double? distanceM;
  int detectionCount = 0;
  String? pending;
  double? deadlineS;
  String targetState = '尚无检测结果';
  String gateReason = '未启动';

  double? _lastObservedTimeS;
  double _lastSeenTimeS = double.negativeInfinity;
  PersonBox? _lastMatchedBox;
  int _stableCount = 0;
  double? _motionStartedS;
  int _lastTurn = 0;
  double? _turnStoppedS;
  double _reversalUntilS = double.negativeInfinity;
  int _reversingTo = 0;
  double _latestTimeS = 0.0;
  bool _nearHolding = false;
  double? _rangeClearSinceS;
  int _rangeClearFrames = 0;
  final PersonTargetTracker _targetTracker = PersonTargetTracker();
  final ObjectFollowSteering _arcSteering = ObjectFollowSteering();
  double? _trackingPausedSinceS;
  double? _trackingStableSinceS;

  FollowOptions get options => _options;
  ChassisPwmConfig get pwm => _pwm;
  bool get nearHolding => _nearHolding;

  int get _requiredFrames => _options.requireStableTarget ? 3 : 1;
  double get _ttlS => _options.strictDetectionTimeout ? 0.35 : observationTtlS;

  void applyPwm(ChassisPwmConfig value) {
    stop(reason: 'PWM 已更新，请重新开始跟随。');
    _pwm = value;
  }

  void applyOptions(FollowOptions value) {
    clearTarget();
    if (!value.isValid) {
      status = '跟随参数无效，已停车。';
      return;
    }
    _options = value;
    status = value.enabledNames.isEmpty
        ? '门槛已关闭；手动开始后连续跟随。'
        : '已启用：${value.enabledNames.join('、')}；请手动开始。';
  }

  void observeDetections(
    List<PersonDetection> detections,
    double timestampS,
  ) {
    if (!timestampS.isFinite) {
      stop(reason: '检测时间无效，已停车。');
      return;
    }
    final eligible = detections
        .where(
          (d) =>
              d.confidence.isFinite &&
              d.confidence >= 0.0 &&
              d.confidence <= 1.0 &&
              (!_options.confidenceFilter || d.confidence >= 0.6),
        )
        .toList();

    if (_lastObservedTimeS != null && timestampS <= _lastObservedTimeS!) return;
    if (_lastObservedTimeS != null && timestampS - _lastObservedTimeS! > _ttlS) {
      _stableCount = 0;
      _lastMatchedBox = null;
      _rangeClearSinceS = null;
      _rangeClearFrames = 0;
    }
    if (_lastObservedTimeS != null && timestampS - _lastObservedTimeS! > 0.3) {
      _rangeClearSinceS = null;
      _rangeClearFrames = 0;
    }

    _latestTimeS = math.max(_latestTimeS, timestampS);
    _lastObservedTimeS = timestampS;
    distanceM = null;
    detectionCount = eligible.length;

    if (eligible.isEmpty) {
      targetState = '未检测到目标';
      box = null;
      _stableCount = 0;
      _rangeClearSinceS = null;
      _rangeClearFrames = 0;
      _arcSteering.reset();
      _zero('无目标');
      if (active) status = '当前未看到目标，已零输出。';
      return;
    }

    if (_options.requireSinglePerson && eligible.length > 1) {
      _rangeClearSinceS = null;
      _rangeClearFrames = 0;
      targetState = '单人门槛：检测到多个目标';
      box = null;
      _stableCount = 0;
      _zero('单人门槛');
      if (active) status = '单人门槛触发，停车等待目标恢复。';
      return;
    }

    final validDetections = eligible.where((d) => d.box.isValid).toList();
    final validBoxes = validDetections.map((d) => d.box).toList();
    final next = _targetTracker.update(validBoxes, timestampS);
    if (next == null) {
      targetState = validBoxes.isEmpty ? '检测框无效' : '等待匹配原目标';
      box = null;
      _stableCount = 0;
      _arcSteering.reset();
      _rangeClearSinceS = null;
      _rangeClearFrames = 0;
      _zero(targetState);
      return;
    }

    if (_options.rejectEdgeBoxes && !next.awayFromEdges) {
      _rangeClearSinceS = null;
      _rangeClearFrames = 0;
      targetState = '四边门槛：检测框贴边';
      box = null;
      _stableCount = 0;
      _zero('四边门槛');
      if (active) status = '四边门槛触发，停车等待目标回到画面内。';
      return;
    }

    if (_options.rejectTargetJump && _lastMatchedBox != null) {
      final prev = _lastMatchedBox!;
      final ratio = next.height / prev.height;
      final jump = math.sqrt(
        math.pow(next.centreX - prev.centreX, 2) +
            math.pow(next.centreY - prev.centreY, 2),
      );
      if (jump > 0.20 || ratio < 0.55 || ratio > 1.7) {
        _stableCount = 0;
        _rangeClearSinceS = null;
        _rangeClearFrames = 0;
        _lastMatchedBox = next;
        box = null;
        _zero('目标跳变门槛');
        if (active) status = '目标跳变门槛触发，停车等待稳定目标。';
        return;
      }
    }

    _lastMatchedBox = next;
    box = next;
    _lastSeenTimeS = timestampS;

    PersonDetection? matchedDetection;
    final matchedBox = _targetTracker.matchedBox;
    for (final d in validDetections) {
      if (d.box == matchedBox) {
        matchedDetection = d;
        break;
      }
    }
    final measured = matchedDetection?.distanceM;
    if (measured != null &&
        measured.isFinite &&
        measured >= 0.05 &&
        measured <= 8.0) {
      distanceM = measured;
    }

    _updateRangeClearTracking(next, timestampS);

    _stableCount = math.min(3, _stableCount + 1);
    if (_stableCount < _requiredFrames) {
      targetState = '稳定帧门槛：$_stableCount/3';
    } else if (eligible.length == 1) {
      targetState = '已锁定目标';
    } else {
      targetState = '${eligible.length} 个目标，按位置关联';
    }
  }

  void _updateRangeClearTracking(PersonBox matchedBox, double timestampS) {
    switch (_options.distanceMode) {
      case DistanceControlMode.lidarMetric:
        final d = distanceM;
        if (d != null && d > _options.stopDistanceM + 0.2) {
          _rangeClearSinceS ??= timestampS;
          _rangeClearFrames += 1;
        } else {
          _rangeClearSinceS = null;
          _rangeClearFrames = 0;
        }
      case DistanceControlMode.visualScale:
        final holdThreshold =
            _options.targetBoxHeight * (1.0 - _options.heightDeadband);
        // Hysteresis so bounding-box jitter doesn't chatter near the threshold.
        if (matchedBox.height < holdThreshold * 0.90) {
          _rangeClearSinceS ??= timestampS;
          _rangeClearFrames += 1;
        } else {
          _rangeClearSinceS = null;
          _rangeClearFrames = 0;
        }
      case DistanceControlMode.continuous:
        _rangeClearSinceS = null;
        _rangeClearFrames = 0;
    }
  }

  void clearTarget() {
    stop();
    box = null;
    distanceM = null;
    detectionCount = 0;
    _stableCount = 0;
    targetState = '尚无检测结果';
    _lastMatchedBox = null;
    _lastObservedTimeS = null;
    _lastSeenTimeS = double.negativeInfinity;
    _targetTracker.reset();
  }

  bool hasFreshTarget(double nowS) =>
      _stableCount >= _requiredFrames &&
      box != null &&
      nowS >= _lastSeenTimeS &&
      nowS - _lastSeenTimeS <= _ttlS;

  void requestStart({required double nowS, double delayS = 3.0}) {
    stop(reason: '准备跟随，倒计时留出站位时间。');
    if (!nowS.isFinite || !delayS.isFinite || delayS < 0 || !_pwm.isValid) {
      return;
    }
    pending = 'start';
    deadlineS = nowS + delayS;
  }

  void stop({String reason = '跟随已停车；再次跟随需手动开始。'}) {
    active = false;
    pending = null;
    deadlineS = null;
    _motionStartedS = null;
    _lastTurn = 0;
    _turnStoppedS = null;
    _reversalUntilS = double.negativeInfinity;
    _reversingTo = 0;
    _nearHolding = false;
    _rangeClearSinceS = null;
    _rangeClearFrames = 0;
    _trackingPausedSinceS = null;
    _trackingStableSinceS = null;
    _arcSteering.reset();
    status = reason;
    _zero(reason);
  }

  void pauseForTracking({required double nowS, String reason = '相机跟踪受限'}) {
    if (!active || !nowS.isFinite) {
      if (pending != null) {
        stop(reason: '准备期间相机不可用，请重新开始。');
        return;
      }
      _zero(reason);
      return;
    }
    _trackingPausedSinceS ??= nowS;
    _trackingStableSinceS = null;
    _zero('相机跟踪等待恢复');
    status = '$reason；已停车，等待恢复。';
  }

  void tick({
    required double nowS,
    required bool trackingNormal,
    required bool linkAvailable,
  }) {
    if (!active && pending == null) return;
    if (!nowS.isFinite || !linkAvailable) {
      stop(reason: '相机或底盘不可用，已停车；恢复后请手动开始。');
      return;
    }
    _latestTimeS = math.max(_latestTimeS, nowS);

    if (!trackingNormal) {
      pauseForTracking(nowS: nowS);
      final started = _trackingPausedSinceS;
      if (started != null && nowS - started > 15.0) {
        stop(reason: '相机 15 秒未恢复，已结束跟随。');
      }
      return;
    }

    final pausedFrom = _trackingPausedSinceS;
    if (pausedFrom != null) {
      if (nowS - pausedFrom > 15.0) {
        stop(reason: '相机 15 秒未恢复，已结束跟随。');
        return;
      }
      _trackingStableSinceS ??= nowS;
      if (nowS - _trackingStableSinceS! < 0.5 - 1e-9) {
        _zero('相机恢复确认');
        status = '相机已恢复，停车确认 0.5 秒。';
        return;
      }
      _trackingPausedSinceS = null;
      _trackingStableSinceS = null;
    }

    final deadline = deadlineS;
    if (deadline != null) {
      _zero('准备倒计时');
      if (nowS < deadline) {
        status = '准备跟随：${(deadline - nowS).ceil()} 秒';
        return;
      }
      pending = null;
      deadlineS = null;
      if (!hasFreshTarget(nowS)) {
        stop(reason: '跟随未启动：$targetState 或检测已过期。');
        return;
      }
      active = true;
      _motionStartedS = nowS;
    }

    if (!active) return;

    if (nowS < _lastSeenTimeS || nowS - _lastSeenTimeS > _ttlS) {
      _arcSteering.reset();
      _zero('等待新鲜目标');
      status = '超过 ${_ttlS.toStringAsFixed(2)} 秒无目标，停车等待。';
      return;
    }

    final target = box;
    if (target == null || _stableCount < _requiredFrames) {
      _zero('目标缺失或稳定帧门槛');
      status = '目标暂不可用，停车等待。';
      return;
    }

    double forwardScale = 1.0;
    switch (_options.distanceMode) {
      case DistanceControlMode.lidarMetric:
        if (distanceM == null || distanceM! <= _options.stopDistanceM) {
          _nearHolding = true;
          _rangeClearSinceS = null;
          _rangeClearFrames = 0;
        } else if (_nearHolding &&
            _rangeClearFrames >= 3 &&
            _rangeClearSinceS != null &&
            _lastSeenTimeS - _rangeClearSinceS! >= 0.4 - 1e-9) {
          _nearHolding = false;
        }
      case DistanceControlMode.visualScale:
        final holdThreshold =
            _options.targetBoxHeight * (1.0 - _options.heightDeadband);
        if (target.height >= holdThreshold) {
          _nearHolding = true;
          _rangeClearSinceS = null;
          _rangeClearFrames = 0;
        } else if (_nearHolding && _rangeClearFrames >= 2) {
          _nearHolding = false;
        }
        if (!_nearHolding) {
          // Smoothly scale forward speed down as visual box approaches hold size.
          final ratio = ((holdThreshold - target.height) /
                      math.max(holdThreshold, 1e-6)) *
                  2.5 +
              0.4;
          forwardScale = ratio.clamp(0.4, 1.0);
        }
      case DistanceControlMode.continuous:
        _nearHolding = false;
    }

    final command = _arcSteering.command(
      box: target,
      pwm: _pwm,
      nowS: nowS,
      holdForward: _nearHolding,
      velocityX: _targetTracker.horizontalVelocityX,
      observedCentreX: _targetTracker.matchedBox?.centreX,
      forwardScale: forwardScale,
    );

    final turn = (command.left * command.right < 0)
        ? (command.right > 0 ? 1 : -1)
        : 0;
    if (_options.pauseBeforeReversal) {
      if (_reversingTo != 0) {
        if (nowS < _reversalUntilS) {
          _zero('反向等待');
          status = '反向门槛：停车等待 2 秒。';
          return;
        }
        _lastTurn = _reversingTo;
        _reversingTo = 0;
      }
      if (turn != 0 && _lastTurn != 0 && turn != _lastTurn) {
        _reversingTo = turn;
        _reversalUntilS = math.max(nowS, (_turnStoppedS ?? nowS) + 2.0);
        _zero('反向等待');
        status = '反向门槛：停车等待 2 秒。';
        return;
      }
    }
    if (turn != 0) _lastTurn = turn;

    final elapsed = nowS - (_motionStartedS ?? nowS);
    if (_options.pulseTurns &&
        turn != 0 &&
        elapsed.remainder(0.35).abs() >= 0.10) {
      _zero('转向脉冲制动');
      status = '转向脉冲门槛：正在制动。';
      return;
    }

    if (hasBumperWarning()) {
      _zero('碰撞短暂停车');
      status = '检测到碰撞，短暂停车，提示结束后自动恢复。';
      return;
    }

    lastCommand = command;
    _turnStoppedS = null;
    if (_nearHolding) {
      gateReason = switch (_options.distanceMode) {
        DistanceControlMode.lidarMetric =>
          distanceM == null ? '深度未知，禁止前进' : 'LiDAR 近距停车',
        DistanceControlMode.visualScale => '视觉框高达到保持阈值',
        DistanceControlMode.continuous => '无门槛拦截',
      };
    } else {
      gateReason = '无门槛拦截';
    }

    onDrive(command.left, command.right, command.action);

    if (_nearHolding) {
      if (_options.distanceMode == DistanceControlMode.lidarMetric) {
        status = distanceM == null
            ? '目标已识别，深度暂不可用；停车等待，可原地对准。'
            : '距目标约 ${distanceM!.toStringAsFixed(2)} m，保持停车（>${(_options.stopDistanceM + 0.2).toStringAsFixed(2)} m 恢复）。';
      } else {
        status =
            '框高 ${(target.height * 100).round()}% 已达保持阈值，停车原地对准。';
      }
    } else if (command.action == 'corner pivot' ||
        command.action == 'corner braking') {
      status = '急转弯：暂停前进，原地转向锁住目标。';
    } else if (command.left < command.right) {
      status = '向左弧线跟随';
    } else if (command.left > command.right) {
      status = '向右弧线跟随';
    } else {
      status = '前进跟随';
    }
  }

  void _zero(String reason) {
    if (lastCommand.left * lastCommand.right < 0 && _turnStoppedS == null) {
      _turnStoppedS = _latestTimeS;
    }
    gateReason = reason;
    lastCommand = FollowCommand.stopped;
    onStop();
  }
}
