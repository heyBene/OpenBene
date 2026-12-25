import 'dart:math' as math;

import '../chassis/chassis_models.dart';
import 'follow_models.dart';

/// OpenBot-style forward differential steering with slew limiting and corner
/// pivots, ported from OpenBotNavKit `ObjectFollowSteering`.
class ObjectFollowSteering {
  double _steer = 0.0;
  double? _lastTime;
  int _cornerDirection = 0;
  bool _cornerMoving = false;
  double _cornerPulseUntil = double.negativeInfinity;
  double _cornerBrakeUntil = double.negativeInfinity;

  void reset() {
    _steer = 0.0;
    _lastTime = null;
    _cornerDirection = 0;
    _cornerMoving = false;
    _cornerPulseUntil = double.negativeInfinity;
    _cornerBrakeUntil = double.negativeInfinity;
  }

  FollowCommand command({
    required PersonBox box,
    required ChassisPwmConfig pwm,
    required double nowS,
    required bool holdForward,
    double velocityX = 0.0,
    double? observedCentreX,
    double forwardScale = 1.0,
  }) {
    final error = box.centreX - 0.5;
    final velocity = velocityX.isFinite ? velocityX.clamp(-2.0, 2.0) : 0.0;
    final desired = (error.abs() <= 0.04 && velocity.abs() < 0.1)
        ? 0.0
        : ((error + velocity * 0.10) * 2.0).clamp(-1.0, 1.0);
    final dt = (nowS - (_lastTime ?? (nowS - 0.05))).clamp(0.0, 0.1);
    _steer += (desired - _steer).clamp(-2.0 * dt, 2.0 * dt);
    _lastTime = nowS;

    if (holdForward) {
      _cornerDirection = 0;
      _cornerMoving = false;
      _cornerBrakeUntil = double.negativeInfinity;
      if (_steer * desired <= 0) {
        return const FollowCommand(
          left: 0,
          right: 0,
          action: 'centering reversal brake',
        );
      }
      if (_steer.abs() <= 0.12) {
        return const FollowCommand(left: 0, right: 0, action: 'holding');
      }
      final speed = (_steer > 0 ? pwm.rightTurnPwm : pwm.leftTurnPwm) / 255.0;
      // Pulsed centering when holding near distance.
      final phase = nowS.remainder(0.4).abs();
      if (phase >= 0.12) {
        return const FollowCommand(
          left: 0,
          right: 0,
          action: 'near turn braking',
        );
      }
      return FollowCommand(
        left: _steer > 0 ? speed : -speed,
        right: _steer > 0 ? -speed : speed,
        action: 'stationary centering',
      );
    }

    final observedError = (observedCentreX ?? box.centreX) - 0.5;
    if (_cornerDirection != 0) {
      if (observedError.abs() <= 0.10) {
        _cornerDirection = 0;
        _cornerMoving = false;
        _steer = 0.0;
        _cornerBrakeUntil = nowS + 0.2;
        return const FollowCommand(left: 0, right: 0, action: 'corner braking');
      }
      if (observedError * _cornerDirection < 0) {
        _cornerDirection = observedError > 0 ? 1 : -1;
        _cornerMoving = false;
        _cornerBrakeUntil = nowS + 0.3;
      }
    } else if (observedError.abs() > 0.22 ||
        (observedError.abs() > 0.18 &&
            observedError * velocity > 0 &&
            (observedError + velocity * 0.12).abs() > 0.24)) {
      _cornerDirection = observedError > 0 ? 1 : -1;
      _cornerMoving = false;
      _cornerBrakeUntil = math.max(_cornerBrakeUntil, nowS + 0.08);
    }

    if (nowS < _cornerBrakeUntil) {
      return const FollowCommand(left: 0, right: 0, action: 'corner braking');
    }

    if (_cornerDirection != 0) {
      if (_cornerMoving && nowS >= _cornerPulseUntil) {
        _cornerMoving = false;
        _cornerBrakeUntil = nowS + 0.12;
        return const FollowCommand(left: 0, right: 0, action: 'corner braking');
      }
      if (!_cornerMoving) {
        _cornerMoving = true;
        _cornerPulseUntil = nowS + 0.18;
      }
      final speed =
          (_cornerDirection > 0 ? pwm.rightTurnPwm : pwm.leftTurnPwm) / 255.0;
      return FollowCommand(
        left: _cornerDirection * speed,
        right: -_cornerDirection * speed,
        action: 'corner pivot',
      );
    }

    final base = (pwm.drivePwm / 255.0) * forwardScale.clamp(0.35, 1.0);
    final turn = (_steer >= 0 ? pwm.rightTurnPwm : pwm.leftTurnPwm) / 255.0;
    final outer = base + (turn - base) * _steer.abs();
    final inner = base * (1.0 - _steer.abs());
    return _steer >= 0
        ? FollowCommand(left: outer, right: inner, action: 'forward arc')
        : FollowCommand(left: inner, right: outer, action: 'forward arc');
  }
}
