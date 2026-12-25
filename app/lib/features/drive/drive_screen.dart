import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../core/chassis/chassis_controller.dart';
import '../../core/drive/drive_controller.dart';
import '../../core/drive/gamepad_mixer.dart';
import '../../core/vision/native_camera_preview.dart';
import '../../core/vision/vision_bridge.dart';
import '../../core/vision/vision_models.dart';

class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key});

  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  final FocusNode _keyboardFocus = FocusNode();
  bool _showPreview = false;

  @override
  void dispose() {
    _keyboardFocus.dispose();
    super.dispose();
  }

  Future<void> _togglePreview(bool next) async {
    setState(() => _showPreview = next);
    final vision = context.read<VisionBridge>();
    await vision.setMode(next ? VisionMode.preview : VisionMode.idle);
  }

  @override
  Widget build(BuildContext context) {
    final drive = context.watch<DriveController>();
    final chassis = context.watch<ChassisController>();

    return KeyboardListener(
      focusNode: _keyboardFocus,
      autofocus: false,
      onKeyEvent: (event) => drive.handleHardwareKey(event),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        '操控方式',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      FilterChip(
                        label: const Text('画面预览'),
                        selected: _showPreview,
                        onSelected: (v) => unawaited(_togglePreview(v)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<DriveInputMode>(
                    segments: const [
                      ButtonSegment(
                        value: DriveInputMode.gamepad,
                        icon: Icon(Icons.gamepad_outlined, size: 18),
                        label: Text('手柄'),
                      ),
                      ButtonSegment(
                        value: DriveInputMode.joystick,
                        icon: Icon(Icons.control_camera, size: 18),
                        label: Text('摇杆'),
                      ),
                      ButtonSegment(
                        value: DriveInputMode.keys,
                        icon: Icon(Icons.keyboard_outlined, size: 18),
                        label: Text('WASD/QE'),
                      ),
                    ],
                    selected: <DriveInputMode>{drive.inputMode},
                    onSelectionChanged: (set) => drive.setInputMode(set.first),
                  ),
                  const SizedBox(height: 12),
                  _WheelMeters(
                    leftPwm: chassis.lastCommand.leftPwm,
                    rightPwm: chassis.lastCommand.rightPwm,
                    debugText: drive.debugText,
                  ),
                ],
              ),
            ),
          ),
          if (_showPreview) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: const AspectRatio(
                aspectRatio: 16 / 9,
                child: NativeCameraPreview(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          switch (drive.inputMode) {
            DriveInputMode.gamepad => _GamepadPanel(drive: drive),
            DriveInputMode.joystick => _JoystickPanel(drive: drive),
            DriveInputMode.keys => _KeysPanel(
              drive: drive,
              onRequestKeyboardFocus: () => _keyboardFocus.requestFocus(),
            ),
          },
        ],
      ),
    );
  }
}

class _WheelMeters extends StatelessWidget {
  const _WheelMeters({
    required this.leftPwm,
    required this.rightPwm,
    required this.debugText,
  });

  final int leftPwm;
  final int rightPwm;
  final String debugText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _meter('左轮', leftPwm)),
            const SizedBox(width: 12),
            Expanded(child: _meter('右轮', rightPwm)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          debugText,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _meter(String label, int pwm) {
    final norm = (pwm.abs() / 255.0).clamp(0.0, 1.0);
    final color = pwm == 0
        ? Colors.grey.shade400
        : (pwm > 0 ? OpenBeneTheme.brandSeed : OpenBeneTheme.warning);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12)),
            Text(
              'PWM $pwm',
              style: const TextStyle(
                fontSize: 12,
                fontFeatures: [FontFeature.tabularFigures()],
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: norm,
            minHeight: 7,
            backgroundColor: Colors.grey.shade200,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _GamepadPanel extends StatelessWidget {
  const _GamepadPanel({required this.drive});

  final DriveController drive;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  drive.gamepadConnected
                      ? Icons.check_circle
                      : Icons.bluetooth_searching,
                  color: drive.gamepadConnected
                      ? OpenBeneTheme.success
                      : Colors.grey,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    drive.gamepadConnected
                        ? '已识别手柄：${drive.controllerNames.isEmpty ? "Gamepad" : drive.controllerNames.join(", ")}'
                        : '未检测到物理手柄（请先在系统蓝牙配对 X3 / Xbox / PS 手柄）',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                IconButton(
                  onPressed: () => unawaited(drive.refreshGamepad()),
                  icon: const Icon(Icons.refresh),
                  tooltip: '重新检测手柄',
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('按键布局', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            SegmentedButton<GamepadLayout>(
              segments: const [
                ButtonSegment(
                  value: GamepadLayout.dualStick,
                  label: Text('双摇杆 / 扳机'),
                ),
                ButtonSegment(
                  value: GamepadLayout.dpad,
                  label: Text('方向键 / AB'),
                ),
              ],
              selected: <GamepadLayout>{drive.gamepadLayout},
              onSelectionChanged: (set) => drive.setGamepadLayout(set.first),
            ),
            const SizedBox(height: 12),
            const Text('速度档位', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: SpeedPreset.values
                  .map(
                    (preset) => ChoiceChip(
                      label: Text(preset.label),
                      selected: drive.speedPreset == preset,
                      onSelected: (_) => drive.setSpeedPreset(preset),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            Text(
              '提示：双摇杆模式下左摇杆控制转向，RT/LT 或右摇杆控制油门，B 键立即停车。',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

class _JoystickPanel extends StatelessWidget {
  const _JoystickPanel({required this.drive});

  final DriveController drive;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              children: SpeedPreset.values
                  .map(
                    (preset) => ChoiceChip(
                      label: Text(preset.label),
                      selected: drive.speedPreset == preset,
                      onSelected: (_) => drive.setSpeedPreset(preset),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _AxisPad(
                  label: '转向',
                  horizontal: true,
                  value: drive.virtualSteer,
                  onChanged: (v) => drive.updateVirtualJoystick(
                    steering: v,
                    throttle: drive.virtualThrottle,
                  ),
                  onReleased: () => drive.updateVirtualJoystick(
                    steering: 0,
                    throttle: drive.virtualThrottle,
                  ),
                ),
                _AxisPad(
                  label: '油门',
                  horizontal: false,
                  value: drive.virtualThrottle,
                  onChanged: (v) => drive.updateVirtualJoystick(
                    steering: drive.virtualSteer,
                    throttle: v,
                  ),
                  onReleased: () => drive.releaseVirtualJoystick(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AxisPad extends StatelessWidget {
  const _AxisPad({
    required this.label,
    required this.horizontal,
    required this.value,
    required this.onChanged,
    required this.onReleased,
  });

  final String label;
  final bool horizontal;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onReleased;

  @override
  Widget build(BuildContext context) {
    const size = 140.0;
    const knob = 48.0;
    return Column(
      children: [
        Text(
          '$label ${value.toStringAsFixed(2)}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onPanStart: (d) => _update(d.localPosition, size),
          onPanUpdate: (d) => _update(d.localPosition, size),
          onPanEnd: (_) => onReleased(),
          onPanCancel: onReleased,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: horizontal
                      ? Offset(value * (size - knob) / 2, 0)
                      : Offset(0, -value * (size - knob) / 2),
                  child: Container(
                    width: knob,
                    height: knob,
                    decoration: BoxDecoration(
                      color: OpenBeneTheme.brandSeed,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: OpenBeneTheme.brandSeed.withValues(alpha: 0.3),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _update(Offset pos, double size) {
    final center = size / 2;
    final norm = horizontal
        ? (pos.dx - center) / (size / 2)
        : -(pos.dy - center) / (size / 2);
    onChanged(norm.clamp(-1.0, 1.0));
  }
}

class _KeysPanel extends StatelessWidget {
  const _KeysPanel({
    required this.drive,
    required this.onRequestKeyboardFocus,
  });

  final DriveController drive;
  final VoidCallback onRequestKeyboardFocus;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  '按住即动，松开停车',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onRequestKeyboardFocus,
                  icon: const Icon(Icons.keyboard, size: 16),
                  label: const Text('启用蓝牙键盘'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _padButton(DriveKey.arcLeft),
                const SizedBox(width: 8),
                _padButton(DriveKey.forward),
                const SizedBox(width: 8),
                _padButton(DriveKey.arcRight),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _padButton(DriveKey.turnLeft),
                const SizedBox(width: 8),
                _padButton(DriveKey.reverse),
                const SizedBox(width: 8),
                _padButton(DriveKey.turnRight),
              ],
            ),
            const SizedBox(height: 12),
            _sliderRow(
              label: '直行速度',
              value: drive.speedPercent,
              onChanged: drive.setSpeedPercent,
            ),
            _sliderRow(
              label: '转向速度',
              value: drive.turnPercent,
              onChanged: drive.setTurnPercent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _padButton(DriveKey key) {
    final active = drive.activeKey == key;
    return Expanded(
      child: Listener(
        onPointerDown: (_) => drive.pressKey(key),
        onPointerUp: (_) => drive.releaseKey(key),
        onPointerCancel: (_) => drive.releaseKey(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          height: 62,
          decoration: BoxDecoration(
            color: active ? OpenBeneTheme.brandSeed : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? OpenBeneTheme.brandSeed : Colors.grey.shade300,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                key.arrow,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: active ? Colors.white : Colors.black87,
                ),
              ),
              Text(
                '${key.key.toUpperCase()} · ${key.label}',
                style: TextStyle(
                  fontSize: 10,
                  color: active ? Colors.white70 : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 10,
            max: 100,
            divisions: 18,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            '$value%',
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
