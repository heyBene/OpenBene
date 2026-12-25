import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chassis/chassis_controller.dart';
import '../chassis/chassis_models.dart';
import '../vision/vision_bridge.dart';
import 'zenoh_models.dart';

/// Flutter controller wrapping native Android (`zenoh-kotlin-android`) and iOS
/// (`zenoh-pico`) Zenoh transport bridges on `io.openbene.app/zenoh/*`.
///
/// Always emits `sonar_cm: null` in telemetry JSON for wire compatibility with
/// `demos/05-zenoh-capture/2-app/ios/pc/openbene_receiver`.
class ZenohController extends ChangeNotifier {
  ZenohController({
    required this.chassis,
    required this.vision,
  }) {
    vision.onCameraClaimed = _onVisionClaimedCamera;
  }

  static const MethodChannel _methodChannel = MethodChannel(
    'io.openbene.app/zenoh/methods',
  );
  static const EventChannel _eventChannel = EventChannel(
    'io.openbene.app/zenoh/events',
  );

  static const _endpointKey = 'openbene.zenoh.endpoint.v1';
  static const _robotIdKey = 'openbene.zenoh.robot.v1';
  static const _captureKey = 'openbene.zenoh.capture.v1';
  static const _remoteDriveKey = 'openbene.zenoh.remoteDrive.v1';

  final ChassisController chassis;
  final VisionBridge vision;

  StreamSubscription<dynamic>? _eventSub;
  Timer? _telemetryTimer;
  Timer? _remoteWatchdog;
  DateTime? _lastRemoteAt;

  String _endpoint = '';
  String _robotId = 'rtr520';
  ZenohCaptureOptions _captureOptions = const ZenohCaptureOptions();
  ZenohStats _stats = const ZenohStats();
  bool _connected = false;
  bool _capturing = false;
  bool _recording = false;
  bool _remoteControlEnabled = true;
  String _statusText = '未连接';
  String _lastCommandText = '—';
  String? _lastError;
  bool _initialized = false;

  String get endpoint => _endpoint;
  String get robotId => _robotId;
  ZenohCaptureOptions get captureOptions => _captureOptions;
  ZenohStats get stats => _stats;
  bool get connected => _connected;
  bool get capturing => _capturing;
  bool get recording => _recording;
  bool get remoteControlEnabled => _remoteControlEnabled;
  String get statusText => _statusText;
  String get lastCommandText => _lastCommandText;
  String? get lastError => _lastError;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    _endpoint = prefs.getString(_endpointKey) ?? '';
    _robotId = prefs.getString(_robotIdKey) ?? 'rtr520';
    _captureOptions = ZenohCaptureOptions.fromJsonString(
      prefs.getString(_captureKey),
    );
    _remoteControlEnabled = prefs.getBool(_remoteDriveKey) ?? true;
    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      _onEvent,
      onError: (Object error) {
        _lastError = error.toString();
        notifyListeners();
      },
    );
    notifyListeners();
  }

  Future<void> setEndpoint(String value) async {
    _endpoint = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_endpointKey, _endpoint);
    notifyListeners();
  }

  Future<void> setRobotId(String value) async {
    _robotId = value.trim().isEmpty ? 'rtr520' : value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_robotIdKey, _robotId);
    notifyListeners();
  }

  Future<void> setRemoteControlEnabled(bool enabled) async {
    _remoteControlEnabled = enabled;
    if (!enabled) {
      _remoteWatchdog?.cancel();
      chassis.releaseOwner(ControlOwner.zenohRemote);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_remoteDriveKey, enabled);
    notifyListeners();
  }

  Future<void> updateCaptureOptions(ZenohCaptureOptions next) async {
    _captureOptions = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_captureKey, next.encode());
    notifyListeners();
    if (_capturing && _connected) {
      await stopCapture();
      await startCapture();
    }
  }

  Future<void> connect() async {
    final trimmed = _endpoint.trim();
    if (trimmed.isEmpty) {
      _lastError = '请先填写 PC Zenoh 地址（如 192.168.1.20:7447）';
      notifyListeners();
      return;
    }
    _lastError = null;
    _statusText = '正在连接 $trimmed…';
    notifyListeners();
    try {
      await _methodChannel.invokeMethod<void>('connect', <String, dynamic>{
        'endpoint': trimmed,
        'robotId': _robotId,
      });
    } on MissingPluginException {
      _lastError = '原生 Zenoh 桥接不可用';
      _statusText = '未连接';
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      _statusText = '连接失败';
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    await stopCapture();
    _telemetryTimer?.cancel();
    _telemetryTimer = null;
    _remoteWatchdog?.cancel();
    _remoteWatchdog = null;
    chassis.releaseOwner(ControlOwner.zenohRemote);
    try {
      await _methodChannel.invokeMethod<void>('disconnect');
    } catch (_) {}
    _connected = false;
    _recording = false;
    _statusText = '已断开';
    notifyListeners();
  }

  Future<void> startCapture() async {
    if (!_connected) {
      _lastError = '请先连接 Zenoh PC 端';
      notifyListeners();
      return;
    }
    _lastError = null;
    // Arbitrate physical camera ownership: request camera permission and stop
    // Vision preview/AR before opening real camera capture on Zenoh.
    if (_captureOptions.sendRgb && !_captureOptions.useSynthetic) {
      try {
        var status = await Permission.camera.status;
        if (!status.isGranted) {
          status = await Permission.camera.request();
        }
        if (!status.isGranted) {
          _lastError = status.isPermanentlyDenied
              ? '相机权限已被永久拒绝，请前往系统设置开启'
              : '未授予相机权限，无法采集画面';
          notifyListeners();
          return;
        }
      } on MissingPluginException {
        // Ignore in headless tests.
      }
      await vision.stop();
    }
    try {
      await _methodChannel.invokeMethod<void>(
        'startCapture',
        _captureOptions.toMap(),
      );
      _capturing = true;
    } on MissingPluginException {
      _lastError = '原生采集桥接不可用';
    } catch (error) {
      _lastError = error.toString();
    }
    notifyListeners();
  }

  Future<void> stopCapture() async {
    if (!_capturing) return;
    _capturing = false;
    try {
      await _methodChannel.invokeMethod<void>('stopCapture');
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setRecording(bool start) async {
    if (!_connected) return;
    try {
      await _methodChannel.invokeMethod<void>(
        start ? 'startSession' : 'stopSession',
      );
      _recording = start;
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  Future<void> sendLoopbackDrive({
    double left = 0.4,
    double right = 0.4,
  }) async {
    if (!_connected) return;
    try {
      await _methodChannel.invokeMethod<void>('loopbackDrive', <String, dynamic>{
        'left': left,
        'right': right,
      });
    } catch (_) {}
  }

  Future<void> sendLoopbackStop() async {
    if (!_connected) return;
    try {
      await _methodChannel.invokeMethod<void>('loopbackStop');
    } catch (_) {}
  }

  void _onVisionClaimedCamera() {
    if (_capturing && _captureOptions.sendRgb && !_captureOptions.useSynthetic) {
      unawaited(stopCapture());
      _statusText = '相机已切换至跟随/导航，Zenoh 采集已暂停';
      notifyListeners();
    }
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final map = raw.map((k, v) => MapEntry(k.toString(), v));
    final type = map['event']?.toString();
    switch (type) {
      case 'state':
        final message = map['message']?.toString() ?? '';
        _statusText = message;
        if (map.containsKey('connected')) {
          _connected = map['connected'] == true;
          if (_connected) {
            _startTelemetryLoop();
          } else {
            _telemetryTimer?.cancel();
            _telemetryTimer = null;
            _capturing = false;
            _recording = false;
            chassis.releaseOwner(ControlOwner.zenohRemote);
          }
        }
        notifyListeners();
      case 'command':
        final cmd = map['cmd']?.toString() ?? 'unknown';
        if (cmd == 'drive') {
          final left = (map['left'] as num?)?.toDouble() ?? 0.0;
          final right = (map['right'] as num?)?.toDouble() ?? 0.0;
          final seq = (map['seq'] as num?)?.toInt() ?? -1;
          final sentAt = (map['sentAtMs'] as num?)?.toInt() ?? 0;
          final ttlMs = (map['ttlMs'] as num?)?.toInt() ?? 0;
          _lastCommandText =
              'drive ${left.toStringAsFixed(2)} / ${right.toStringAsFixed(2)} #$seq';
          if (_remoteControlEnabled && !_isExpired(sentAt, ttlMs)) {
            _applyRemoteDrive(left, right);
          }
        } else if (cmd == 'stop') {
          final seq = (map['seq'] as num?)?.toInt() ?? -1;
          _lastCommandText = 'stop #$seq';
          _remoteWatchdog?.cancel();
          if (_remoteControlEnabled) {
            chassis.stopOwner(ControlOwner.zenohRemote, label: 'PC Stop');
          }
        } else {
          _lastCommandText = 'unknown: ${map['reason'] ?? ''}';
        }
        notifyListeners();
      case 'stats':
        _stats = ZenohStats.fromMap(map);
        notifyListeners();
      case 'error':
        _lastError = map['message']?.toString() ?? 'Zenoh 错误';
        notifyListeners();
    }
  }

  bool _isExpired(int sentAtMs, int ttlMs) {
    if (sentAtMs <= 0 || ttlMs <= 0) return false;
    final age = DateTime.now().millisecondsSinceEpoch - sentAtMs;
    // Allow generous skew tolerance for phone vs PC wall clocks.
    return age > ttlMs + 5000;
  }

  void _applyRemoteDrive(double left, double right) {
    if (left.abs() <= 0.005 && right.abs() <= 0.005) {
      _remoteWatchdog?.cancel();
      chassis.stopOwner(ControlOwner.zenohRemote, label: 'PC Stop');
      return;
    }
    _lastRemoteAt = DateTime.now();
    chassis.drive(ControlOwner.zenohRemote, left, right, label: 'PC Remote');
    _remoteWatchdog?.cancel();
    _remoteWatchdog = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) {
        final last = _lastRemoteAt;
        if (last != null &&
            DateTime.now().difference(last).inMilliseconds >= 1500) {
          _remoteWatchdog?.cancel();
          chassis.stopOwner(ControlOwner.zenohRemote, label: 'PC 命令超时停车');
        }
      },
    );
  }

  void _startTelemetryLoop() {
    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _publishChassisTelemetry(),
    );
  }

  void _publishChassisTelemetry() {
    if (!_connected) return;
    final t = chassis.telemetry;
    unawaited(
      _methodChannel
          .invokeMethod<void>('publishTelemetry', <String, dynamic>{
            'voltage': t.voltage ?? 0.0,
            'leftRpm': t.leftRpm ?? 0.0,
            'rightRpm': t.rightRpm ?? 0.0,
            // Sonar intentionally omitted/null for PC receiver schema compatibility.
            'sonarCm': null,
          })
          .catchError((_) {}),
    );
  }

  @override
  void dispose() {
    _telemetryTimer?.cancel();
    _remoteWatchdog?.cancel();
    _eventSub?.cancel();
    super.dispose();
  }
}
