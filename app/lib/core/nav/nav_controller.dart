import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../chassis/chassis_controller.dart';
import '../chassis/chassis_models.dart';
import '../vision/vision_bridge.dart';
import '../vision/vision_models.dart';
import 'guidance.dart';
import 'map_model.dart';
import 'pose2d.dart';
import 'pose_estimator.dart';
import 'route_executor.dart';
import 'router.dart';

/// Connects bundled/custom floor maps, [VisionBridge] AR events, and [RouteExecutor].
class NavController extends ChangeNotifier {
  NavController({
    required this.chassis,
    required this.vision,
  }) {
    _poseSub = vision.arPoses.listen(_onArPose);
  }

  static const String bundledMapAsset = 'assets/maps/demo_floor.json';
  static const double maxFixJumpM = 3.0;

  final ChassisController chassis;
  final VisionBridge vision;

  StreamSubscription<VisionArPoseEvent>? _poseSub;
  MapData? _mapData;
  PoseEstimator? _estimator;
  RouteExecutor? _executor;
  NavRoute? _route;
  List<GuidanceStep> _guidanceSteps = const <GuidanceStep>[];
  ExecutorStatus? _status;
  String? _selectedRoomName;
  String _startLocationId = 'loc_entrance';
  bool _mockMode = true;
  bool _armed = false;
  bool _trackingNormal = false;
  String? _lastError;
  double _mockLeft = 0.0;
  double _mockRight = 0.0;

  MapData? get mapData => _mapData;
  NavRoute? get route => _route;
  List<GuidanceStep> get guidanceSteps => _guidanceSteps;
  ExecutorStatus? get status => _status;
  String? get selectedRoomName => _selectedRoomName;
  String get startLocationId => _startLocationId;
  bool get mockMode => _mockMode;
  bool get armed => _armed;
  bool get aligned => _estimator?.aligned ?? false;
  bool get trackingNormal => _trackingNormal;
  Pose2D? get currentPose => _estimator?.pose;
  String? get lastMarkerId => _estimator?.lastMarkerId;
  int get arFixes => _estimator?.arUpdates ?? 0;
  String? get lastError => _lastError;
  double get mockLeft => _mockLeft;
  double get mockRight => _mockRight;

  List<String> get availableRoomNames =>
      _mapData?.roomNames() ?? const <String>[];

  String get currentGuidance {
    final active = _route;
    if (active == null || _guidanceSteps.isEmpty) return '请选择目的地房间';
    final remaining = _status?.distanceRemainingM ?? active.totalDistanceM;
    final travelled = (active.totalDistanceM - remaining).clamp(
      0.0,
      active.totalDistanceM,
    );
    var cumulative = 0.0;
    for (final step in _guidanceSteps) {
      cumulative += step.distanceM;
      if (cumulative >= travelled) return step.message;
    }
    return _guidanceSteps.last.message;
  }

  Future<void> loadBundledMap() async {
    try {
      final raw = await rootBundle.loadString(bundledMapAsset);
      loadMapJson(raw);
    } catch (error) {
      _lastError = '加载内置地图失败：$error';
      notifyListeners();
    }
  }

  void loadMapJson(String rawJson) {
    try {
      final parsed = MapData.parse(rawJson);
      stop();
      _mapData = parsed;
      _startLocationId = parsed.locations.isNotEmpty
          ? parsed.locations.first.id
          : 'loc_entrance';
      final rooms = parsed.roomNames();
      _selectedRoomName = rooms.isNotEmpty ? rooms.first : null;
      _rebuildPipeline();
      _lastError = null;
    } catch (error) {
      _lastError = '地图解析失败：$error';
    }
    notifyListeners();
  }

  void selectRoom(String roomName) {
    if (_selectedRoomName == roomName) return;
    stop();
    _selectedRoomName = roomName;
    _rebuildRoute();
    notifyListeners();
  }

  void setMockMode(bool enabled) {
    if (_mockMode == enabled) return;
    stop();
    _mockMode = enabled;
    notifyListeners();
  }

  Future<void> enterNavigateView() async {
    if (_mapData == null) await loadBundledMap();
    await vision.setMode(VisionMode.navigate);
    notifyListeners();
  }

  Future<void> leaveNavigateView() async {
    stop();
    if (vision.mode == VisionMode.navigate) {
      await vision.stop();
    }
    notifyListeners();
  }

  void start() {
    final exec = _executor;
    final activeRoute = _route;
    if (exec == null || activeRoute == null) return;
    if (!_mockMode && !chassis.isConnected) {
      _lastError = '请先连接底盘或开启演练模式（Mock）';
      notifyListeners();
      return;
    }
    _lastError = null;
    exec.config = _executorConfigFromPwm();
    exec.start(activeRoute, startLocationId: _startLocationId);
    _armed = true;
    _status = exec.status();
    notifyListeners();
  }

  void stop() {
    _armed = false;
    _mockLeft = 0.0;
    _mockRight = 0.0;
    _executor?.stop();
    _status = _executor?.status();
    chassis.releaseOwner(ControlOwner.navigate);
    notifyListeners();
  }

  void resetAlignment() {
    stop();
    _estimator?.reset();
    _status = _executor?.status();
    notifyListeners();
  }

  ExecutorConfig _executorConfigFromPwm() {
    final pwm = chassis.pwmConfig;
    return ExecutorConfig(
      cruiseSpeed: (pwm.drivePwm / 255.0).clamp(0.15, 0.70),
      turnSpeed: (mathMax(pwm.leftTurnPwm, pwm.rightTurnPwm) / 255.0)
          .clamp(0.15, 0.60),
    );
  }

  int mathMax(int a, int b) => a >= b ? a : b;

  void _rebuildPipeline() {
    final map = _mapData;
    if (map == null) return;
    final estimator = PoseEstimator(map);
    _estimator = estimator;
    _executor = RouteExecutor(
      mapData: map,
      estimator: estimator,
      onDrive: (left, right, action) {
        if (_mockMode) {
          _mockLeft = left;
          _mockRight = right;
        } else {
          chassis.drive(ControlOwner.navigate, left, right, label: action);
        }
      },
      onStop: () {
        _mockLeft = 0.0;
        _mockRight = 0.0;
        if (!_mockMode) {
          chassis.stopOwner(ControlOwner.navigate, label: 'Nav stop');
        }
      },
      hasBumperWarning: () => !_mockMode && chassis.hasBumperWarning,
      config: _executorConfigFromPwm(),
    );
    _rebuildRoute();
  }

  void _rebuildRoute() {
    final map = _mapData;
    final room = _selectedRoomName;
    if (map == null || room == null) {
      _route = null;
      _guidanceSteps = const <GuidanceStep>[];
      return;
    }
    final built = NavRouter(map).routeToRoom(
      startLocationId: _startLocationId,
      roomName: room,
    );
    _route = built;
    _guidanceSteps = built != null
        ? GuidanceBuilder(map).build(built)
        : const <GuidanceStep>[];
    _status = _executor?.status();
  }

  void _onArPose(VisionArPoseEvent event) {
    _trackingNormal = event.trackingNormal;
    final estimator = _estimator;
    final exec = _executor;
    if (estimator == null || exec == null) return;

    if (!event.trackingNormal) {
      _mockLeft = 0.0;
      _mockRight = 0.0;
      if (!_mockMode) {
        chassis.stopOwner(ControlOwner.navigate, label: 'AR 跟踪受限');
      }
      notifyListeners();
      return;
    }

    final devicePose = Pose2D(
      x: event.deviceX,
      y: event.deviceY,
      yawRad: event.deviceYawRad,
    );

    if (event.hasMarkerFix) {
      final obs = ArObservation(
        markerId: event.markerId!,
        markerInAr: Pose2D(
          x: event.markerX!,
          y: event.markerY!,
          yawRad: event.markerYawRad!,
        ),
        deviceInAr: devicePose,
        timestampS: event.timestampS,
      );
      if (_isFixPlausible(estimator, obs)) {
        estimator.align(obs);
        exec.noteMarker(obs.markerId);
      }
    } else if (estimator.aligned) {
      estimator.updateFromAr(devicePose, timestampS: event.timestampS);
    }

    if (_armed) {
      _status = exec.tick(event.timestampS);
      if (_status!.state == ExecutorState.arrived ||
          _status!.state == ExecutorState.failed) {
        _armed = false;
      }
    } else {
      _status = exec.status();
    }
    notifyListeners();
  }

  bool _isFixPlausible(PoseEstimator estimator, ArObservation obs) {
    final mapFromAr = estimator.mapFromAr;
    final current = estimator.pose;
    if (mapFromAr == null || current == null) return true;
    final predicted = mapFromAr.compose(obs.deviceInAr);
    return current.distanceTo(predicted) <= maxFixJumpM;
  }

  @override
  void dispose() {
    _poseSub?.cancel();
    super.dispose();
  }
}
