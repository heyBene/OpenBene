import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chassis/chassis_controller.dart';
import '../chassis/chassis_models.dart';
import '../vision/vision_bridge.dart';
import '../vision/vision_models.dart';
import 'follow_executor.dart';
import 'follow_models.dart';

/// Connects [VisionBridge] detections + [FollowExecutor] + [ChassisController].
class FollowController extends ChangeNotifier {
  FollowController({
    required this.chassis,
    required this.vision,
  }) {
    _executor = FollowExecutor(
      onDrive: (left, right, action) {
        chassis.drive(ControlOwner.follow, left, right, label: action);
      },
      onStop: () {
        chassis.stopOwner(ControlOwner.follow, label: 'Follow hold');
      },
      hasBumperWarning: () => chassis.hasBumperWarning,
      pwm: chassis.pwmConfig,
    );
    _detectionSub = vision.detections.listen(_onDetectionEvent);
  }

  static const _optionsKey = 'openbene.follow.options.v1';
  static const _targetKey = 'openbene.follow.target.v1';

  final ChassisController chassis;
  final VisionBridge vision;

  late final FollowExecutor _executor;
  StreamSubscription<VisionDetectionEvent>? _detectionSub;
  Timer? _tickTimer;

  TargetClass _targetClass = TargetClass.person;
  FollowOptions _options = const FollowOptions();
  bool _enabled = false;
  double _lastFrameTimeS = 0.0;
  DateTime? _lastFrameWallAt;
  bool _trackingNormal = false;
  double _lastProcessingMs = 0.0;
  String _detectorName = '—';
  ChassisPwmConfig? _lastPwm;

  TargetClass get targetClass => _targetClass;
  FollowOptions get options => _options;
  bool get depthSupported => vision.capabilities.depthSupported;
  bool get enabled => _enabled;
  bool get active => _executor.active;
  bool get pending => _executor.pending != null;
  String get status => _executor.status;
  String get targetState => _executor.targetState;
  String get gateReason => _executor.gateReason;
  PersonBox? get box => _executor.box;
  double? get distanceM => _executor.distanceM;
  int get detectionCount => _executor.detectionCount;
  FollowCommand get lastCommand => _executor.lastCommand;
  double get lastProcessingMs => _lastProcessingMs;
  String get detectorName => _detectorName;
  int? get countdownSeconds {
    final deadline = _executor.deadlineS;
    if (deadline == null) return null;
    final rem = (deadline - _predictedNow()).ceil();
    return rem < 0 ? 0 : rem;
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _targetClass = TargetClass.fromWire(prefs.getString(_targetKey));
    var loaded = FollowOptions.fromJsonString(prefs.getString(_optionsKey));
    await vision.refreshCapabilities();
    if (!vision.capabilities.depthSupported &&
        loaded.distanceMode == DistanceControlMode.lidarMetric) {
      loaded = loaded.copyWith(distanceMode: DistanceControlMode.visualScale);
    } else if (vision.capabilities.depthSupported &&
        prefs.getString(_optionsKey) == null) {
      loaded = loaded.copyWith(distanceMode: DistanceControlMode.lidarMetric);
    }
    _options = loaded;
    _executor.applyPwm(chassis.pwmConfig);
    _executor.applyOptions(_options);
    _lastPwm = chassis.pwmConfig;
    notifyListeners();
  }

  Future<void> enterFollowView() async {
    _enabled = true;
    _syncPwmIfNeeded();
    await vision.setMode(
      VisionMode.follow,
      targetClass: _targetClass.wire,
      mirrorSteering: _options.mirrorSteering,
    );
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _tick(),
    );
    notifyListeners();
  }

  Future<void> leaveFollowView() async {
    _enabled = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    _executor.clearTarget();
    chassis.releaseOwner(ControlOwner.follow);
    if (vision.mode == VisionMode.follow) {
      await vision.stop();
    }
    notifyListeners();
  }

  Future<void> setTargetClass(TargetClass target) async {
    if (_targetClass == target) return;
    _executor.stop(reason: '目标已切换为${target.label}，请重新开始。');
    _targetClass = target;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_targetKey, target.wire);
    } catch (_) {
      // Ignore storage failures in headless tests.
    }
    await vision.updateFollowConfig(
      targetClass: target.wire,
      mirrorSteering: _options.mirrorSteering,
    );
    notifyListeners();
  }

  Future<void> updateOptions(FollowOptions next) async {
    final safe =
        (!vision.capabilities.depthSupported &&
            next.distanceMode == DistanceControlMode.lidarMetric)
        ? next.copyWith(distanceMode: DistanceControlMode.visualScale)
        : next;
    _options = safe;
    _executor.applyOptions(safe);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_optionsKey, safe.encode());
    await vision.updateFollowConfig(
      targetClass: _targetClass.wire,
      mirrorSteering: safe.mirrorSteering,
    );
    notifyListeners();
  }

  void startFollowing({double delayS = 3.0}) {
    if (!chassis.isConnected) {
      _executor.stop(reason: '请先在「设备与传输」连接底盘。');
      notifyListeners();
      return;
    }
    _syncPwmIfNeeded();
    _executor.applyOptions(_options);
    _executor.requestStart(nowS: _predictedNow(), delayS: delayS);
    notifyListeners();
  }

  void stopFollowing({String reason = '已停车'}) {
    _executor.stop(reason: reason);
    chassis.releaseOwner(ControlOwner.follow);
    notifyListeners();
  }

  void _syncPwmIfNeeded() {
    if (_lastPwm != chassis.pwmConfig) {
      _lastPwm = chassis.pwmConfig;
      _executor.applyPwm(chassis.pwmConfig);
    }
  }

  void _onDetectionEvent(VisionDetectionEvent event) {
    _lastFrameTimeS = event.timestampS;
    _lastFrameWallAt = DateTime.now();
    _trackingNormal = event.trackingNormal;
    _lastProcessingMs = event.processingMs;
    _detectorName = event.detectorName;

    final converted = event.detections
        .where((d) => d.className == _targetClass.wire)
        .map(
          (d) => PersonDetection(
            box: PersonBox(
              centreX: d.centreX,
              centreY: d.centreY,
              width: d.width,
              height: d.height,
            ),
            confidence: d.confidence,
            distanceM: d.distanceM,
          ),
        )
        .toList();

    _executor.observeDetections(converted, event.timestampS);
    if (_enabled) notifyListeners();
  }

  void _tick() {
    if (!_enabled) return;
    _syncPwmIfNeeded();
    final now = DateTime.now();
    final fresh =
        _lastFrameWallAt != null &&
        now.difference(_lastFrameWallAt!).inMilliseconds <= 600;
    _executor.tick(
      nowS: _predictedNow(),
      trackingNormal: fresh && _trackingNormal,
      linkAvailable: chassis.isConnected,
    );
    notifyListeners();
  }

  double _predictedNow() {
    if (_lastFrameWallAt == null) {
      return DateTime.now().millisecondsSinceEpoch / 1000.0;
    }
    final deltaS =
        DateTime.now().difference(_lastFrameWallAt!).inMicroseconds / 1e6;
    return _lastFrameTimeS + (deltaS > 0 ? deltaS : 0.0);
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _detectionSub?.cancel();
    super.dispose();
  }
}
