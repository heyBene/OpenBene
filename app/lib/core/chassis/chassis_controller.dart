import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ble_chassis_transport.dart';
import 'chassis_models.dart';
import 'openbot_protocol.dart';
import 'usb_chassis_transport.dart';

/// Single motor command arbiter & unified BLE/USB chassis controller.
///
/// Guarantees:
/// - Only one [ControlOwner] drives the motors at any instant.
/// - Switching owners immediately emits `c0,0` first.
/// - 1.5 s deadman watchdog stops motors if no command refresh arrives.
/// - Bumper triggers a brief stop and transient warning that auto-clears
///   without locking the vehicle or requiring manual reset.
/// - Sonar polling and sonar obstacle stops are completely excluded.
class ChassisController extends ChangeNotifier {
  ChassisController({
    BleChassisTransport? ble,
    UsbChassisTransport? usb,
    this.deadmanTimeout = const Duration(milliseconds: 1500),
    this.bumperWarningDuration = const Duration(seconds: 3),
  }) : _ble = ble ?? BleChassisTransport(),
       _usb = usb ?? UsbChassisTransport() {
    _bleConnSub = _ble.connectionStream.listen((connected) {
      if (connected) {
        _activeTransport = ChassisTransportType.ble;
        _statusText = 'BLE 已连接：${_ble.connectedDeviceName ?? "OpenBot"}';
      } else if (_activeTransport == ChassisTransportType.ble) {
        _handleDisconnected('BLE 已断开');
      }
      notifyListeners();
    });
    _usbConnSub = _usb.connectionStream.listen((connected) {
      if (connected) {
        _activeTransport = ChassisTransportType.usb;
        _statusText = 'USB 已连接：${_usb.deviceName ?? "OpenBot"}';
      } else if (_activeTransport == ChassisTransportType.usb) {
        _handleDisconnected('USB 已断开');
      }
      notifyListeners();
    });
    _bleLineSub = _ble.lineStream.listen(_handleIncomingLine);
    _usbLineSub = _usb.lineStream.listen(_handleIncomingLine);
    _bleDevicesSub = _ble.devicesStream.listen((devices) {
      _bleDevices = devices;
      notifyListeners();
    });
    _bleScanSub = _ble.scanningStream.listen((scanning) {
      _isScanning = scanning;
      notifyListeners();
    });
    _watchdogTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _checkWatchdog(),
    );
  }

  static const _pwmStorageKey = 'openbene.chassis.pwm.v1';

  final BleChassisTransport _ble;
  final UsbChassisTransport _usb;
  final Duration deadmanTimeout;
  final Duration bumperWarningDuration;

  StreamSubscription<bool>? _bleConnSub;
  StreamSubscription<bool>? _usbConnSub;
  StreamSubscription<String>? _bleLineSub;
  StreamSubscription<String>? _usbLineSub;
  StreamSubscription<List<BleDeviceCandidate>>? _bleDevicesSub;
  StreamSubscription<bool>? _bleScanSub;
  Timer? _watchdogTimer;
  Timer? _bumperWarningTimer;

  ChassisTransportType _activeTransport = ChassisTransportType.none;
  ControlOwner _activeOwner = ControlOwner.none;
  ChassisPwmConfig _pwmConfig = const ChassisPwmConfig();
  ChassisTelemetry _telemetry = const ChassisTelemetry();
  MotorCommand _lastCommand = MotorCommand.zero;
  List<BleDeviceCandidate> _bleDevices = const <BleDeviceCandidate>[];
  bool _isScanning = false;
  bool _isConnecting = false;
  String _statusText = '底盘未连接';
  DateTime? _lastCommandSentAt;
  bool _disposed = false;

  ChassisTransportType get activeTransport => _activeTransport;
  bool get isConnected => _activeTransport != ChassisTransportType.none;
  bool get usbSupported => _usb.isSupported;
  bool get isScanning => _isScanning;
  bool get isConnecting => _isConnecting;
  String get statusText => _statusText;
  String? get connectedDeviceName => switch (_activeTransport) {
    ChassisTransportType.ble => _ble.connectedDeviceName,
    ChassisTransportType.usb => _usb.deviceName,
    ChassisTransportType.none => null,
  };
  ControlOwner get activeOwner => _activeOwner;
  ChassisPwmConfig get pwmConfig => _pwmConfig;
  ChassisTelemetry get telemetry => _telemetry;
  MotorCommand get lastCommand => _lastCommand;
  List<BleDeviceCandidate> get bleDevices => _bleDevices;
  bool get hasBumperWarning => _telemetry.bumper != null;

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _pwmConfig = ChassisPwmConfig.fromJsonString(
      prefs.getString(_pwmStorageKey),
    );
    notifyListeners();
  }

  Future<void> updatePwmConfig(ChassisPwmConfig next) async {
    if (!next.isValid) return;
    _pwmConfig = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pwmStorageKey, next.encode());
    notifyListeners();
  }

  Future<void> startBleScan() async {
    _statusText = '正在扫描 BLE 设备…';
    notifyListeners();
    await _ble.startScan();
    if (!_isConnectedQuietly && _statusText == '正在扫描 BLE 设备…') {
      _statusText = _bleDevices.isEmpty
          ? '未发现 BLE 设备，请确认小车已上电'
          : '扫描完成，点击设备连接';
      notifyListeners();
    }
  }

  bool get _isConnectedQuietly => _activeTransport != ChassisTransportType.none;

  Future<void> stopBleScan() => _ble.stopScan();

  Future<bool> connectBle(BleDeviceCandidate device) async {
    _isConnecting = true;
    _statusText = '正在连接 ${device.name}…';
    notifyListeners();
    try {
      await emergencyStop(reason: '切换底盘连接');
      if (_usb.isConnected) await _usb.disconnect();
      final ok = await _ble.connect(device);
      if (!ok) {
        _statusText = 'BLE 连接失败：${device.name}';
      }
      return ok;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<bool> connectUsb() async {
    if (!_usb.isSupported) {
      _statusText = 'USB 串口仅支持 Android';
      notifyListeners();
      return false;
    }
    _isConnecting = true;
    _statusText = '正在连接 USB 串口…';
    notifyListeners();
    try {
      await emergencyStop(reason: '切换底盘连接');
      if (_ble.isConnected) await _ble.disconnect();
      final ok = await _usb.connect();
      if (!ok) {
        _statusText = '未找到可用 USB 串口设备';
      }
      return ok;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    await emergencyStop(reason: '断开连接');
    await _ble.disconnect();
    await _usb.disconnect();
    _handleDisconnected('底盘已断开');
    notifyListeners();
  }

  /// Sends normalized differential drive command (`-1.0..1.0`) for [owner].
  void drive(
    ControlOwner owner,
    double left,
    double right, {
    String label = '',
  }) {
    drivePwm(
      owner,
      OpenBotProtocol.normalizedToPwm(left),
      OpenBotProtocol.normalizedToPwm(right),
      label: label,
    );
  }

  /// Sends raw PWM differential drive command (`-255..255`) for [owner].
  void drivePwm(
    ControlOwner owner,
    int leftPwm,
    int rightPwm, {
    String label = '',
  }) {
    final clampedLeft = OpenBotProtocol.clampPwm(leftPwm);
    final clampedRight = OpenBotProtocol.clampPwm(rightPwm);

    if (clampedLeft == 0 && clampedRight == 0) {
      if (_activeOwner == owner || _activeOwner == ControlOwner.none) {
        _sendStopInternal(nextOwner: owner, label: label.isEmpty ? 'Stop' : label);
      }
      return;
    }

    if (_activeOwner != ControlOwner.none && _activeOwner != owner) {
      // Explicit zero transition before handing control to a new owner.
      _sendRaw(OpenBotProtocol.encodeControlPwm(0, 0));
    }

    _activeOwner = owner;
    _lastCommand = MotorCommand(
      leftPwm: clampedLeft,
      rightPwm: clampedRight,
      owner: owner,
      label: label,
    );
    _lastCommandSentAt = DateTime.now();
    _sendRaw(_lastCommand.wireFrame);
    notifyListeners();
  }

  /// Stops motors only if [owner] currently holds control.
  void stopOwner(ControlOwner owner, {String label = 'Stop'}) {
    if (_activeOwner == owner) {
      _sendStopInternal(nextOwner: owner, label: label);
    }
  }

  /// Stops motors and releases control ownership if held by [owner].
  void releaseOwner(ControlOwner owner) {
    if (_activeOwner == owner) {
      _sendStopInternal(nextOwner: ControlOwner.none, label: 'Released');
    }
  }

  /// Global emergency stop across all modes.
  Future<void> emergencyStop({String reason = '急停'}) async {
    _sendStopInternal(nextOwner: ControlOwner.none, label: reason);
    if (isConnected) {
      await _sendRawAsync(OpenBotProtocol.encodeControlPwm(0, 0));
    }
  }

  void _checkWatchdog() {
    if (_disposed || _lastCommand.isStop || _lastCommandSentAt == null) return;
    if (DateTime.now().difference(_lastCommandSentAt!) >= deadmanTimeout) {
      _sendStopInternal(
        nextOwner: ControlOwner.none,
        label: '超时自动停车 (1.5s)',
      );
    }
  }

  void _sendStopInternal({
    required ControlOwner nextOwner,
    required String label,
  }) {
    final changed =
        !_lastCommand.isStop ||
        _activeOwner != nextOwner ||
        _lastCommand.label != label;
    _activeOwner = nextOwner;
    _lastCommand = MotorCommand(
      leftPwm: 0,
      rightPwm: 0,
      owner: nextOwner,
      label: label,
    );
    _lastCommandSentAt = null;
    _sendRaw(OpenBotProtocol.encodeControlPwm(0, 0));
    if (changed && !_disposed) notifyListeners();
  }

  void _sendRaw(String command) {
    switch (_activeTransport) {
      case ChassisTransportType.ble:
        unawaited(_ble.sendRaw(command));
      case ChassisTransportType.usb:
        unawaited(_usb.sendRaw(command));
      case ChassisTransportType.none:
        break;
    }
  }

  Future<void> _sendRawAsync(String command) async {
    switch (_activeTransport) {
      case ChassisTransportType.ble:
        await _ble.sendRaw(command);
      case ChassisTransportType.usb:
        await _usb.sendRaw(command);
      case ChassisTransportType.none:
        break;
    }
  }

  void _handleDisconnected(String message) {
    _bumperWarningTimer?.cancel();
    _bumperWarningTimer = null;
    _activeTransport = ChassisTransportType.none;
    _activeOwner = ControlOwner.none;
    _lastCommand = MotorCommand.zero;
    _lastCommandSentAt = null;
    _telemetry = const ChassisTelemetry();
    _statusText = message;
  }

  void _handleIncomingLine(String line) {
    final message = OpenBotProtocol.parseLine(line);
    final now = DateTime.now();
    switch (message) {
      case OpenBotVoltageMessage(:final voltage):
        _telemetry = _telemetry.copyWith(voltage: voltage, lastUpdatedAt: now);
        notifyListeners();
      case OpenBotVoltageLimitMessage(:final kind, :final value):
        _telemetry = switch (kind) {
          'min' => _telemetry.copyWith(voltageMin: value),
          'low' => _telemetry.copyWith(voltageLow: value),
          'max' => _telemetry.copyWith(voltageMax: value),
          _ => _telemetry,
        };
      case OpenBotWheelMessage(:final leftRpm, :final rightRpm):
        _telemetry = _telemetry.copyWith(
          leftRpm: leftRpm,
          rightRpm: rightRpm,
          lastUpdatedAt: now,
        );
        notifyListeners();
      case OpenBotBumperMessage(:final id):
        _bumperWarningTimer?.cancel();
        _telemetry = _telemetry.copyWith(bumper: id, lastUpdatedAt: now);
        _statusText = '检测到碰撞：$id（短暂提示，无需手动清除）';
        _sendStopInternal(nextOwner: ControlOwner.none, label: '碰撞短暂停车 ($id)');
        _bumperWarningTimer = Timer(bumperWarningDuration, () {
          if (_disposed) return;
          _bumperWarningTimer = null;
          _telemetry = _telemetry.copyWith(clearBumper: true);
          _statusText = switch (_activeTransport) {
            ChassisTransportType.ble =>
              'BLE 已连接：${_ble.connectedDeviceName ?? "OpenBot"}',
            ChassisTransportType.usb =>
              'USB 已连接：${_usb.deviceName ?? "OpenBot"}',
            ChassisTransportType.none => '底盘未连接',
          };
          notifyListeners();
        });
        notifyListeners();
      case OpenBotFeaturesMessage(:final robotType, :final capabilities):
        _telemetry = _telemetry.copyWith(
          robotType: robotType,
          features: capabilities,
          lastUpdatedAt: now,
        );
        notifyListeners();
      case OpenBotReadyMessage():
      case OpenBotIgnoredMessage():
      case OpenBotUnknownMessage():
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _watchdogTimer?.cancel();
    _bumperWarningTimer?.cancel();
    _bleConnSub?.cancel();
    _usbConnSub?.cancel();
    _bleLineSub?.cancel();
    _usbLineSub?.cancel();
    _bleDevicesSub?.cancel();
    _bleScanSub?.cancel();
    unawaited(_ble.dispose());
    unawaited(_usb.dispose());
    super.dispose();
  }
}
