import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../chassis/chassis_controller.dart';
import '../chassis/chassis_models.dart';
import 'gamepad_bridge.dart';
import 'gamepad_mixer.dart';

/// Unified manual drive controller supporting physical gamepads, virtual
/// dual joysticks, on-screen WASD/QE pads, and Bluetooth hardware keyboards.
class DriveController extends ChangeNotifier {
  DriveController({
    required this.chassis,
    GamepadBridge? gamepad,
  }) : _gamepad = gamepad ?? GamepadBridge();

  final ChassisController chassis;
  final GamepadBridge _gamepad;

  StreamSubscription<Map<String, dynamic>>? _gamepadSub;
  Timer? _repeatTimer;

  DriveInputMode _inputMode = DriveInputMode.gamepad;
  GamepadLayout _gamepadLayout = GamepadLayout.dualStick;
  SpeedPreset _speedPreset = SpeedPreset.normal;
  int _speedPercent = 47;
  int _turnPercent = 35;

  Map<String, double> _axes = const <String, double>{};
  final Map<String, bool> _buttons = <String, bool>{};
  DriveKey? _activeKey;
  double _virtualSteer = 0.0;
  double _virtualThrottle = 0.0;
  double _leftOutput = 0.0;
  double _rightOutput = 0.0;
  String _debugText = '等待输入';
  ({int leftPwm, int rightPwm, String label})? _heldPwmCommand;

  DriveInputMode get inputMode => _inputMode;
  GamepadLayout get gamepadLayout => _gamepadLayout;
  SpeedPreset get speedPreset => _speedPreset;
  int get speedPercent => _speedPercent;
  int get turnPercent => _turnPercent;
  bool get gamepadConnected => _gamepad.connected;
  List<String> get controllerNames => _gamepad.controllerNames;
  DriveKey? get activeKey => _activeKey;
  double get virtualSteer => _virtualSteer;
  double get virtualThrottle => _virtualThrottle;
  double get leftOutput => _leftOutput;
  double get rightOutput => _rightOutput;
  String get debugText => _debugText;

  Future<void> initialize() async {
    await _gamepad.initialize();
    _gamepadSub = _gamepad.events.listen(_onGamepadEvent);
    notifyListeners();
  }

  Future<void> refreshGamepad() async {
    await _gamepad.refreshConnectionState();
    notifyListeners();
  }

  void setInputMode(DriveInputMode mode) {
    if (_inputMode == mode) return;
    stop();
    _inputMode = mode;
    notifyListeners();
  }

  void setGamepadLayout(GamepadLayout layout) {
    if (_gamepadLayout == layout) return;
    stop();
    _gamepadLayout = layout;
    notifyListeners();
  }

  void setSpeedPreset(SpeedPreset preset) {
    _speedPreset = preset;
    if (_inputMode == DriveInputMode.gamepad) {
      _applyGamepadMix();
    }
    notifyListeners();
  }

  void setSpeedPercent(int value) {
    _speedPercent = value.clamp(10, 100);
    if (_activeKey != null) pressKey(_activeKey!);
    notifyListeners();
  }

  void setTurnPercent(int value) {
    _turnPercent = value.clamp(10, 100);
    if (_activeKey != null) pressKey(_activeKey!);
    notifyListeners();
  }

  void updateVirtualJoystick({
    required double steering,
    required double throttle,
  }) {
    _virtualSteer = steering.clamp(-1.0, 1.0);
    _virtualThrottle = throttle.clamp(-1.0, 1.0);
    final mix = GamepadMixer.mixDualStick(
      steering: _virtualSteer,
      throttle: _virtualThrottle,
      speedScale: _speedPreset.scale,
    );
    _sendNormalized(mix.left, mix.right, label: 'Joystick');
  }

  void releaseVirtualJoystick() {
    _virtualSteer = 0.0;
    _virtualThrottle = 0.0;
    stop();
  }

  void pressKey(DriveKey key) {
    final cmd = GamepadMixer.commandForKey(
      key,
      speedPercent: _speedPercent,
      turnPercent: _turnPercent,
    );
    _activeKey = key;
    _heldPwmCommand = cmd;
    _leftOutput = cmd.leftPwm / 255.0;
    _rightOutput = cmd.rightPwm / 255.0;
    _debugText = '${key.label}  L${cmd.leftPwm} R${cmd.rightPwm}';
    chassis.drivePwm(
      ControlOwner.manualDrive,
      cmd.leftPwm,
      cmd.rightPwm,
      label: key.label,
    );
    _startRepeat(() {
      final active = _heldPwmCommand;
      if (active == null) return;
      chassis.drivePwm(
        ControlOwner.manualDrive,
        active.leftPwm,
        active.rightPwm,
        label: active.label,
      );
    });
    notifyListeners();
  }

  void releaseKey(DriveKey key) {
    if (_activeKey == key) {
      stop();
    }
  }

  bool handleHardwareKey(KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyX) {
      if (event is KeyDownEvent) stop();
      return true;
    }
    final char = switch (key) {
      LogicalKeyboardKey.keyW => 'w',
      LogicalKeyboardKey.keyA => 'a',
      LogicalKeyboardKey.keyS => 's',
      LogicalKeyboardKey.keyD => 'd',
      LogicalKeyboardKey.keyQ => 'q',
      LogicalKeyboardKey.keyE => 'e',
      _ => null,
    };
    if (char == null) return false;
    final driveKey = DriveKey.fromChar(char);
    if (driveKey == null) return false;
    if (event is KeyDownEvent) {
      pressKey(driveKey);
      return true;
    }
    if (event is KeyUpEvent) {
      releaseKey(driveKey);
      return true;
    }
    return false;
  }

  void stop() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
    _activeKey = null;
    _heldPwmCommand = null;
    _virtualSteer = 0.0;
    _virtualThrottle = 0.0;
    _leftOutput = 0.0;
    _rightOutput = 0.0;
    _debugText = '已停车';
    chassis.stopOwner(ControlOwner.manualDrive, label: 'Stop');
    notifyListeners();
  }

  void releaseControl() {
    stop();
    chassis.releaseOwner(ControlOwner.manualDrive);
  }

  void _onGamepadEvent(Map<String, dynamic> event) {
    final type = event['event'] as String?;
    if (type == 'connection') {
      final connected = event['connected'] == true;
      if (!connected) {
        _axes = const <String, double>{};
        _buttons.clear();
        stop();
      }
      notifyListeners();
      return;
    }
    if (_inputMode != DriveInputMode.gamepad) return;

    if (type == 'button') {
      final btn = event['button']?.toString();
      if (btn != null && btn.isNotEmpty) {
        final pressed = event['pressed'] == true;
        _buttons[btn] = pressed;
        if (pressed && btn == 'b' && _gamepadLayout == GamepadLayout.dualStick) {
          stop();
          return;
        }
        _applyGamepadMix();
      }
      return;
    }

    if (type == 'axes') {
      final rawAxes = event['axes'];
      if (rawAxes is Map) {
        _axes = rawAxes.map(
          (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
        );
        _applyGamepadMix();
      }
    }
  }

  void _applyGamepadMix() {
    final mix = GamepadMixer.mixAxes(
      axes: _axes,
      buttons: _buttons,
      layout: _gamepadLayout,
      preset: _speedPreset,
    );
    _debugText =
        'L=${mix.left.toStringAsFixed(2)} R=${mix.right.toStringAsFixed(2)} (${_speedPreset.label})';
    _sendNormalized(mix.left, mix.right, label: 'Gamepad');
  }

  void _sendNormalized(double left, double right, {required String label}) {
    if (left.abs() <= 0.01 && right.abs() <= 0.01) {
      _repeatTimer?.cancel();
      _repeatTimer = null;
      _leftOutput = 0.0;
      _rightOutput = 0.0;
      chassis.stopOwner(ControlOwner.manualDrive, label: 'Stop');
      notifyListeners();
      return;
    }
    _leftOutput = left;
    _rightOutput = right;
    chassis.drive(ControlOwner.manualDrive, left, right, label: label);
    _startRepeat(() {
      if (_leftOutput.abs() <= 0.01 && _rightOutput.abs() <= 0.01) return;
      chassis.drive(
        ControlOwner.manualDrive,
        _leftOutput,
        _rightOutput,
        label: label,
      );
    });
    notifyListeners();
  }

  void _startRepeat(VoidCallback action) {
    _repeatTimer?.cancel();
    _repeatTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => action(),
    );
  }

  @override
  void dispose() {
    _repeatTimer?.cancel();
    _gamepadSub?.cancel();
    unawaited(_gamepad.dispose());
    super.dispose();
  }
}
