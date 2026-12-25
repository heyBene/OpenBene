import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../core/chassis/chassis_controller.dart';
import '../../core/chassis/chassis_models.dart';
import '../../core/zenoh/zenoh_controller.dart';

class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  final TextEditingController _endpointController = TextEditingController();
  final TextEditingController _robotIdController = TextEditingController();
  bool _showAllBleDevices = false;
  bool _controllersSeeded = false;

  @override
  void dispose() {
    _endpointController.dispose();
    _robotIdController.dispose();
    super.dispose();
  }

  Future<void> _requestBlePermissions() async {
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
  }

  @override
  Widget build(BuildContext context) {
    final chassis = context.watch<ChassisController>();
    final zenoh = context.watch<ZenohController>();

    if (!_controllersSeeded) {
      _endpointController.text = zenoh.endpoint;
      _robotIdController.text = zenoh.robotId;
      _controllersSeeded = true;
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildChassisCard(chassis),
        const SizedBox(height: 14),
        _buildZenohCard(zenoh),
      ],
    );
  }

  Widget _buildChassisCard(ChassisController chassis) {
    final t = chassis.telemetry;
    final devices = _showAllBleDevices
        ? chassis.bleDevices
        : chassis.bleDevices.where((d) => d.isLikelyOpenBot).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.directions_car_outlined, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'OpenBot 底盘与校准',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (chassis.isConnected)
                  TextButton(
                    onPressed: () => unawaited(chassis.disconnect()),
                    child: const Text('断开'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              chassis.statusText,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: chassis.isScanning
                      ? () => unawaited(chassis.stopBleScan())
                      : () async {
                          await _requestBlePermissions();
                          await chassis.startBleScan();
                        },
                  icon: Icon(
                    chassis.isScanning ? Icons.stop : Icons.bluetooth_searching,
                    size: 18,
                  ),
                  label: Text(chassis.isScanning ? '停止扫描' : '扫描 BLE 底盘'),
                ),
                OutlinedButton.icon(
                  onPressed: chassis.usbSupported
                      ? () => unawaited(chassis.connectUsb())
                      : null,
                  icon: const Icon(Icons.usb, size: 18),
                  label: Text(chassis.usbSupported ? '连接 USB 串口' : 'USB (仅 Android)'),
                ),
              ],
            ),
            if (chassis.bleDevices.isNotEmpty && !chassis.isConnected) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '发现 ${devices.length} 个设备',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const Spacer(),
                  FilterChip(
                    label: const Text('显示全部 BLE'),
                    selected: _showAllBleDevices,
                    onSelected: (v) => setState(() => _showAllBleDevices = v),
                  ),
                ],
              ),
              for (final d in devices)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.name),
                  subtitle: Text('${d.id} · RSSI ${d.rssi}'),
                  trailing: FilledButton.tonal(
                    onPressed: chassis.isConnecting
                        ? null
                        : () => unawaited(chassis.connectBle(d)),
                    child: const Text('连接'),
                  ),
                ),
            ],
            const Divider(height: 22),
            Row(
              children: [
                _metricTile(
                  '车型',
                  t.robotType ?? '—',
                ),
                _metricTile(
                  '电压',
                  t.voltage != null ? '${t.voltage!.toStringAsFixed(2)} V' : '—',
                ),
                _metricTile(
                  '左 / 右轮速',
                  (t.leftRpm != null && t.rightRpm != null)
                      ? '${t.leftRpm!.round()} / ${t.rightRpm!.round()}'
                      : '—',
                ),
              ],
            ),
            if (chassis.hasBumperWarning) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: OpenBeneTheme.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: OpenBeneTheme.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '碰撞提示：${t.bumper}（3 秒后自动消失，不锁车）',
                        style: const TextStyle(
                          color: OpenBeneTheme.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                '架空电机自检与全局 PWM 校准',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: OpenBeneTheme.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '安全提醒：请先将小车四轮架空离地后再进行电机测试！',
                    style: TextStyle(
                      fontSize: 12,
                      color: OpenBeneTheme.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _benchButton(chassis, '前进', chassis.pwmConfig.drivePwm, chassis.pwmConfig.drivePwm),
                    _benchButton(chassis, '后退', -chassis.pwmConfig.drivePwm, -chassis.pwmConfig.drivePwm),
                    _benchButton(chassis, '左转', -chassis.pwmConfig.leftTurnPwm, chassis.pwmConfig.leftTurnPwm),
                    _benchButton(chassis, '右转', chassis.pwmConfig.rightTurnPwm, -chassis.pwmConfig.rightTurnPwm),
                    FilledButton.tonal(
                      onPressed: () => chassis.stopOwner(ControlOwner.benchTest),
                      child: const Text('停止'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _pwmSlider(
                  label: '直行 PWM',
                  value: chassis.pwmConfig.drivePwm,
                  onChanged: (v) => unawaited(
                    chassis.updatePwmConfig(
                      chassis.pwmConfig.copyWith(drivePwm: v),
                    ),
                  ),
                ),
                _pwmSlider(
                  label: '左转 PWM',
                  value: chassis.pwmConfig.leftTurnPwm,
                  onChanged: (v) => unawaited(
                    chassis.updatePwmConfig(
                      chassis.pwmConfig.copyWith(leftTurnPwm: v),
                    ),
                  ),
                ),
                _pwmSlider(
                  label: '右转 PWM',
                  value: chassis.pwmConfig.rightTurnPwm,
                  onChanged: (v) => unawaited(
                    chassis.updatePwmConfig(
                      chassis.pwmConfig.copyWith(rightTurnPwm: v),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZenohCard(ZenohController zenoh) {
    final opts = zenoh.captureOptions;
    final stats = zenoh.stats;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.router_outlined, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Zenoh PC 传输与录制',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: zenoh.connected ? OpenBeneTheme.success : Colors.grey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '纯 Zenoh 数据面（ZPKD / ZFRM 兼容 openbene_receiver，已移除 WebSocket）',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _endpointController,
                    decoration: const InputDecoration(
                      labelText: 'PC 地址',
                      hintText: '192.168.1.20:7447',
                    ),
                    onChanged: (v) => unawaited(zenoh.setEndpoint(v)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _robotIdController,
                    decoration: const InputDecoration(
                      labelText: 'Robot ID',
                      hintText: 'rtr520',
                    ),
                    onChanged: (v) => unawaited(zenoh.setRobotId(v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: zenoh.connected
                          ? OpenBeneTheme.danger
                          : OpenBeneTheme.brandSeed,
                    ),
                    onPressed: () {
                      if (zenoh.connected) {
                        unawaited(zenoh.disconnect());
                      } else {
                        unawaited(zenoh.setEndpoint(_endpointController.text));
                        unawaited(zenoh.setRobotId(_robotIdController.text));
                        unawaited(zenoh.connect());
                      }
                    },
                    icon: Icon(zenoh.connected ? Icons.link_off : Icons.link),
                    label: Text(zenoh.connected ? '断开 Zenoh' : '连接 PC'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: !zenoh.connected
                      ? null
                      : () async {
                          await Permission.camera.request();
                          if (zenoh.capturing) {
                            await zenoh.stopCapture();
                          } else {
                            await zenoh.startCapture();
                          }
                        },
                  icon: Icon(
                    zenoh.capturing ? Icons.videocam_off : Icons.videocam,
                  ),
                  label: Text(zenoh.capturing ? '停止采集' : '开始采集'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${zenoh.statusText}\n最近命令：${zenoh.lastCommandText}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            if (zenoh.lastError != null) ...[
              const SizedBox(height: 4),
              Text(
                zenoh.lastError!,
                style: const TextStyle(color: OpenBeneTheme.danger, fontSize: 12),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'FPS ${stats.measuredFps.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  '${stats.megabytesPerSecond.toStringAsFixed(2)} MB/s',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  '已发 ${stats.framesSent} / 丢 ${stats.framesDropped}',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  '内参 ${stats.intrinsicsSource}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: opts.height,
                    decoration: const InputDecoration(labelText: '分辨率'),
                    items: const [
                      DropdownMenuItem(value: 480, child: Text('640×480')),
                      DropdownMenuItem(value: 720, child: Text('1280×720')),
                      DropdownMenuItem(value: 1080, child: Text('1920×1080')),
                    ],
                    onChanged: (h) {
                      if (h == null) return;
                      final w = h == 480 ? 640 : (h == 720 ? 1280 : 1920);
                      unawaited(
                        zenoh.updateCaptureOptions(
                          opts.copyWith(width: w, height: h),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: opts.fps,
                    decoration: const InputDecoration(labelText: '帧率'),
                    items: const [5, 10, 15, 20, 30]
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text('$f fps'),
                          ),
                        )
                        .toList(),
                    onChanged: (fps) {
                      if (fps == null) return;
                      unawaited(
                        zenoh.updateCaptureOptions(opts.copyWith(fps: fps)),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _planeChip('RGB', opts.sendRgb, (v) => zenoh.updateCaptureOptions(opts.copyWith(sendRgb: v))),
                _planeChip('深度(iOS)', opts.sendDepth, (v) => zenoh.updateCaptureOptions(opts.copyWith(sendDepth: v))),
                _planeChip('置信度(iOS)', opts.sendConfidence, (v) => zenoh.updateCaptureOptions(opts.copyWith(sendConfidence: v))),
                _planeChip('位姿(iOS)', opts.sendPose, (v) => zenoh.updateCaptureOptions(opts.copyWith(sendPose: v))),
                _planeChip('IMU', opts.sendImu, (v) => zenoh.updateCaptureOptions(opts.copyWith(sendImu: v))),
                _planeChip('电量', opts.sendBattery, (v) => zenoh.updateCaptureOptions(opts.copyWith(sendBattery: v))),
                _planeChip('兼容ZFRM', opts.legacyVideo, (v) => zenoh.updateCaptureOptions(opts.copyWith(legacyVideo: v))),
                _planeChip('合成测试帧', opts.useSynthetic, (v) => zenoh.updateCaptureOptions(opts.copyWith(useSynthetic: v))),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('允许 PC 远程控车'),
              value: zenoh.remoteControlEnabled,
              onChanged: (v) => unawaited(zenoh.setRemoteControlEnabled(v)),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: !zenoh.connected
                        ? null
                        : () => unawaited(zenoh.setRecording(!zenoh.recording)),
                    icon: Icon(
                      zenoh.recording
                          ? Icons.stop_circle
                          : Icons.fiber_manual_record,
                      color: zenoh.recording ? OpenBeneTheme.danger : null,
                    ),
                    label: Text(zenoh.recording ? '停止 MCAP 录制' : '开始 MCAP 录制'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: !zenoh.connected
                      ? null
                      : () => unawaited(zenoh.sendLoopbackDrive()),
                  child: const Text('环回前'),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: !zenoh.connected
                      ? null
                      : () => unawaited(zenoh.sendLoopbackStop()),
                  child: const Text('环回停'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricTile(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _benchButton(
    ChassisController chassis,
    String label,
    int leftPwm,
    int rightPwm,
  ) {
    return OutlinedButton(
      onPressed: () => chassis.drivePwm(
        ControlOwner.benchTest,
        leftPwm,
        rightPwm,
        label: '自检:$label',
      ),
      child: Text(label),
    );
  }

  Widget _pwmSlider({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 40,
            max: 255,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _planeChip(
    String label,
    bool selected,
    Future<void> Function(bool) onSelected,
  ) {
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      onSelected: (v) => unawaited(onSelected(v)),
    );
  }
}
