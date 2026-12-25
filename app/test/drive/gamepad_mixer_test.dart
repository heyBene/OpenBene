import 'package:flutter_test/flutter_test.dart';
import 'package:openbene_app/core/drive/gamepad_mixer.dart';

void main() {
  group('GamepadMixer', () {
    test('applies deadzone to small stick drift', () {
      expect(GamepadMixer.applyDeadzone(0.05), 0.0);
      expect(GamepadMixer.applyDeadzone(-0.07), 0.0);
      expect(GamepadMixer.applyDeadzone(0.5), 0.5);
    });

    test('dual stick mixes forward and steering differentially', () {
      final straight = GamepadMixer.mixDualStick(
        steering: 0.0,
        throttle: 1.0,
        speedScale: 1.0,
      );
      expect(straight.left, closeTo(straight.right, 1e-6));
      expect(straight.left, greaterThan(0.8));

      final rightTurn = GamepadMixer.mixDualStick(
        steering: 0.8,
        throttle: 0.5,
        speedScale: 1.0,
      );
      expect(rightTurn.left, greaterThan(rightTurn.right));
    });

    test('D-pad layout honors speed preset and button triggers', () {
      final slow = GamepadMixer.mixAxes(
        axes: const {},
        buttons: const {'a': true},
        layout: GamepadLayout.dpad,
        preset: SpeedPreset.slow,
      );
      final fast = GamepadMixer.mixAxes(
        axes: const {},
        buttons: const {'a': true},
        layout: GamepadLayout.dpad,
        preset: SpeedPreset.fast,
      );
      expect(slow.left, lessThan(fast.left));
      expect(slow.left, greaterThan(0));
    });

    test('WASD/QE commandForKey matches expected signs and arc scaling', () {
      final fwd = GamepadMixer.commandForKey(
        DriveKey.forward,
        speedPercent: 50,
        turnPercent: 40,
      );
      expect(fwd.leftPwm, fwd.rightPwm);
      expect(fwd.leftPwm, greaterThan(0));

      final left = GamepadMixer.commandForKey(
        DriveKey.turnLeft,
        speedPercent: 50,
        turnPercent: 40,
      );
      expect(left.leftPwm, lessThan(0));
      expect(left.rightPwm, greaterThan(0));

      final arcLeft = GamepadMixer.commandForKey(
        DriveKey.arcLeft,
        speedPercent: 50,
        turnPercent: 40,
      );
      expect(arcLeft.leftPwm, lessThan(arcLeft.rightPwm));
      expect(arcLeft.leftPwm, greaterThan(0));
    });
  });
}
