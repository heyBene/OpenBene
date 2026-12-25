import 'dart:math' as math;

import '../chassis/openbot_protocol.dart';

enum DriveInputMode { gamepad, joystick, keys }

enum GamepadLayout { dualStick, dpad }

enum SpeedPreset {
  slow(0.45, '慢速'),
  normal(0.75, '标准'),
  fast(1.0, '高速');

  const SpeedPreset(this.scale, this.label);
  final double scale;
  final String label;
}

enum DriveKey {
  arcLeft('q', '↖', '左弧线'),
  forward('w', '↑', '前进'),
  arcRight('e', '↗', '右弧线'),
  turnLeft('a', '←', '左转'),
  reverse('s', '↓', '后退'),
  turnRight('d', '→', '右转');

  const DriveKey(this.key, this.arrow, this.label);
  final String key;
  final String arrow;
  final String label;

  static DriveKey? fromChar(String ch) {
    final lower = ch.toLowerCase();
    for (final value in DriveKey.values) {
      if (value.key == lower) return value;
    }
    return null;
  }
}

class DifferentialMix {
  const DifferentialMix(this.left, this.right, {this.label = ''});
  final double left;
  final double right;
  final String label;

  bool get isZero => left.abs() <= 0.005 && right.abs() <= 0.005;
}

/// Pure Dart mixer for physical gamepads, virtual joysticks, and WASD/QE keys.
class GamepadMixer {
  GamepadMixer._();

  static const double deadzone = 0.08;
  static const double steeringExponent = 1.32;
  static const double throttleExponent = 1.55;
  static const double arcScale = 0.55;

  static double applyDeadzone(double value, {double zone = deadzone}) {
    if (!value.isFinite || value.abs() <= zone) return 0.0;
    return value.clamp(-1.0, 1.0);
  }

  static double signedResponse(double value, double exponent) {
    if (value == 0) return 0.0;
    final mag = math.pow(value.abs().clamp(0.0, 1.0), exponent).toDouble();
    return value.isNegative ? -mag : mag;
  }

  static double normalizeTrigger(double value) {
    if (!value.isFinite) return 0.0;
    if (value < 0) return ((value + 1.0) / 2.0).clamp(0.0, 1.0);
    return value.clamp(0.0, 1.0);
  }

  static DifferentialMix mixDualStick({
    required double steering,
    required double throttle,
    double speedScale = 1.0,
    double throttleGain = 0.92,
    double steeringGain = 0.76,
  }) {
    final s = signedResponse(applyDeadzone(steering), steeringExponent) *
        steeringGain;
    final t = signedResponse(applyDeadzone(throttle), throttleExponent) *
        throttleGain;
    final left = ((t + s) * speedScale).clamp(-1.0, 1.0);
    final right = ((t - s) * speedScale).clamp(-1.0, 1.0);
    return DifferentialMix(left, right, label: 'Dual');
  }

  static DifferentialMix mixAxes({
    required Map<String, double> axes,
    required Map<String, bool> buttons,
    required GamepadLayout layout,
    required SpeedPreset preset,
  }) {
    if (layout == GamepadLayout.dualStick) {
      final steering = applyDeadzone(axes['lx'] ?? axes['hatX'] ?? 0.0);
      final triggerThrottle = applyDeadzone(
        normalizeTrigger(axes['rt'] ?? axes['gas'] ?? 0.0) -
            normalizeTrigger(axes['lt'] ?? axes['brake'] ?? 0.0),
      );
      final stickThrottle = applyDeadzone(-(axes['ry'] ?? axes['ryAlt'] ?? 0.0));
      final throttle =
          triggerThrottle.abs() > 0.01 ? triggerThrottle : stickThrottle;
      return mixDualStick(
        steering: steering,
        throttle: throttle,
        speedScale: preset.scale,
      );
    }

    final leftBtn = buttons['dpad_left'] == true;
    final rightBtn = buttons['dpad_right'] == true;
    final double steering;
    if (leftBtn && !rightBtn) {
      steering = -1.0;
    } else if (rightBtn && !leftBtn) {
      steering = 1.0;
    } else {
      final hatX = applyDeadzone(axes['hatX'] ?? 0.0);
      steering = hatX.abs() > 0.01 ? hatX : applyDeadzone(axes['lx'] ?? 0.0);
    }

    final triggerThrottle = applyDeadzone(
      normalizeTrigger(axes['rt'] ?? axes['gas'] ?? 0.0) -
          normalizeTrigger(axes['lt'] ?? axes['brake'] ?? 0.0),
    );
    final double throttle;
    if (triggerThrottle.abs() > 0.01) {
      throttle = triggerThrottle;
    } else {
      final go =
          buttons['a'] == true ||
          buttons['r1'] == true ||
          buttons['dpad_up'] == true;
      final stop =
          buttons['b'] == true ||
          buttons['l1'] == true ||
          buttons['dpad_down'] == true;
      if (go && !stop) {
        throttle = 1.0;
      } else if (stop && !go) {
        throttle = -1.0;
      } else {
        throttle = applyDeadzone(-(axes['ry'] ?? axes['ryAlt'] ?? 0.0));
      }
    }

    return mixDualStick(
      steering: steering,
      throttle: throttle,
      speedScale: preset.scale,
      throttleGain: throttle >= 0 ? 0.78 : 0.45,
      steeringGain: 0.65,
    );
  }

  /// Mirrors `demos/05-zenoh-capture/2-app/android/.../DriveController.kt`.
  static ({int leftPwm, int rightPwm, String label}) commandForKey(
    DriveKey key, {
    required int speedPercent,
    required int turnPercent,
  }) {
    final drive =
        (speedPercent.clamp(1, 100) * OpenBotProtocol.maxPwm / 100.0).round();
    final turn =
        (turnPercent.clamp(1, 100) * OpenBotProtocol.maxPwm / 100.0).round();
    final inner = (drive * arcScale).ceil().clamp(1, OpenBotProtocol.maxPwm);
    return switch (key) {
      DriveKey.forward => (leftPwm: drive, rightPwm: drive, label: key.label),
      DriveKey.reverse => (leftPwm: -drive, rightPwm: -drive, label: key.label),
      DriveKey.turnLeft => (leftPwm: -turn, rightPwm: turn, label: key.label),
      DriveKey.turnRight => (leftPwm: turn, rightPwm: -turn, label: key.label),
      DriveKey.arcLeft => (leftPwm: inner, rightPwm: drive, label: key.label),
      DriveKey.arcRight => (leftPwm: drive, rightPwm: inner, label: key.label),
    };
  }
}
