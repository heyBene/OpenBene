import 'dart:math' as math;

import 'map_model.dart';
import 'pose2d.dart';
import 'pose_estimator.dart';
import 'router.dart';

enum ExecutorState {
  idle('待机'),
  needAnchor('等待锚点'),
  scanning('扫描锚点'),
  driving('行驶中'),
  arrived('已到达'),
  failed('故障停车');

  const ExecutorState(this.label);
  final String label;
}

class ExecutorConfig {
  const ExecutorConfig({
    this.waypointToleranceM = 0.30,
    this.arrivalToleranceM = 0.40,
    this.headingToleranceDeg = 15.0,
    this.cruiseSpeed = 0.35,
    this.turnSpeed = 0.22,
    this.steerGain = 1.6,
    this.reanchorAtWaypoints = true,
    this.reanchorDriftM = 4.0,
    this.markerScanRadiusM = 1.0,
    this.markerScanHeadingDeg = 40.0,
    this.holdTimeoutS = 2.5,
    this.allowScanRotation = true,
    this.scanSpeed = 0.25,
    this.scanTimeoutS = 30.0,
  });

  final double waypointToleranceM;
  final double arrivalToleranceM;
  final double headingToleranceDeg;
  final double cruiseSpeed;
  final double turnSpeed;
  final double steerGain;
  final bool reanchorAtWaypoints;
  final double reanchorDriftM;
  final double markerScanRadiusM;
  final double markerScanHeadingDeg;
  final double holdTimeoutS;
  final bool allowScanRotation;
  final double scanSpeed;
  final double scanTimeoutS;
}

class ExecutorStatus {
  const ExecutorStatus({
    required this.state,
    required this.message,
    required this.legIndex,
    required this.pointIndex,
    required this.distanceToTargetM,
    required this.distanceRemainingM,
    required this.driftM,
    required this.driftWarning,
    required this.usedMarkers,
    this.target,
    this.pose,
    this.expectedMarkerId,
  });

  final ExecutorState state;
  final String message;
  final int legIndex;
  final int pointIndex;
  final Pose2D? target;
  final double distanceToTargetM;
  final double distanceRemainingM;
  final Pose2D? pose;
  final double driftM;
  final bool driftWarning;
  final String? expectedMarkerId;
  final List<String> usedMarkers;
}

/// AR indoor navigation state machine ported from OpenBotNavKit `RouteExecutor.swift`.
/// Sonar obstacle blocking is intentionally removed; bumper triggers a brief pause.
class RouteExecutor {
  RouteExecutor({
    required this.mapData,
    required this.estimator,
    required this.onDrive,
    required this.onStop,
    required this.hasBumperWarning,
    this.config = const ExecutorConfig(),
  });

  final MapData mapData;
  final PoseEstimator estimator;
  final void Function(double left, double right, String action) onDrive;
  final void Function() onStop;
  final bool Function() hasBumperWarning;
  ExecutorConfig config;

  NavRoute? route;
  ExecutorState state = ExecutorState.idle;
  String message = '待机';
  int legIndex = 0;
  int pointIndex = 0;
  String? expectedMarkerId;
  final List<String> usedMarkers = <String>[];

  String? _legArrivalMarkerId;
  bool _legMarkerFixed = false;
  bool _driftWarning = false;
  double? _scanStartedS;

  void start(NavRoute nextRoute, {String? startLocationId}) {
    route = nextRoute;
    legIndex = 0;
    pointIndex = 0;
    usedMarkers.clear();
    _scanStartedS = null;
    _driftWarning = false;
    _beginLeg();
    if (estimator.aligned) {
      state = ExecutorState.driving;
      message = '已定位，开始沿路线行驶';
      return;
    }
    final loc = mapData.location(startLocationId ?? nextRoute.startLocationId);
    _requestAnchor(loc.markerId, '请识别 ${loc.name} 的定位锚点');
  }

  void stop() {
    onStop();
    state = ExecutorState.idle;
    message = '已停止';
  }

  ExecutorStatus tick(double nowS) {
    final activeRoute = route;
    if (activeRoute == null) {
      onStop();
      return status();
    }

    if (hasBumperWarning()) {
      onStop();
      message = '检测到碰撞，短暂停车，提示结束后自动恢复';
      return status();
    }

    if (state == ExecutorState.arrived || state == ExecutorState.failed) {
      onStop();
      return status();
    }

    if (!estimator.aligned ||
        state == ExecutorState.needAnchor ||
        state == ExecutorState.scanning) {
      _handleAnchorWait(nowS);
      return status();
    }

    if (estimator.driftM > config.reanchorDriftM) {
      final nearby = _reachableMarker();
      if (nearby != null) {
        _requestAnchor(
          nearby.id,
          '漂移 ${estimator.driftM.toStringAsFixed(1)} m，请在 ${nearby.id} 重新定位',
        );
        _handleAnchorWait(nowS);
        return status();
      }
      _driftWarning = true;
    }

    _driveRoute(activeRoute);
    return status();
  }

  void noteMarker(String markerId) {
    if (!usedMarkers.contains(markerId)) usedMarkers.add(markerId);
    if (markerId == _legArrivalMarkerId) _legMarkerFixed = true;

    if (state == ExecutorState.scanning) {
      if (markerId == expectedMarkerId) {
        legIndex += 1;
        pointIndex = 0;
        _beginLeg();
        state = ExecutorState.driving;
        message = '已在 $markerId 重新定位';
        _scanStartedS = null;
      }
      return;
    }
    if (state == ExecutorState.needAnchor) {
      state = ExecutorState.driving;
      message = '已在 $markerId 定位';
      _scanStartedS = null;
    }
  }

  void _beginLeg() {
    final activeRoute = route;
    if (activeRoute == null || legIndex >= activeRoute.legs.length) {
      _legArrivalMarkerId = null;
      _legMarkerFixed = false;
      return;
    }
    final arrival = mapData.location(activeRoute.legs[legIndex].toId);
    _legArrivalMarkerId = arrival.markerId;
    _legMarkerFixed = false;
  }

  void _driveRoute(NavRoute activeRoute) {
    if (legIndex >= activeRoute.legs.length) {
      _finish(activeRoute);
      return;
    }
    final leg = activeRoute.legs[legIndex];
    final target = leg.path[pointIndex];
    final pose = estimator.pose;
    if (pose == null) {
      state = ExecutorState.needAnchor;
      return;
    }
    final distance = pose.distanceTo(target);
    final lastPoint = pointIndex == leg.path.length - 1;
    final lastLeg = legIndex == activeRoute.legs.length - 1;
    final tolerance = (lastPoint && lastLeg)
        ? config.arrivalToleranceM
        : config.waypointToleranceM;

    if (distance <= tolerance) {
      if (!lastPoint) {
        pointIndex += 1;
        return;
      }
      if (!lastLeg) {
        _advanceLeg(activeRoute);
        return;
      }
      _finish(activeRoute);
      return;
    }

    state = ExecutorState.driving;
    message = '驶向航点 ${pointIndex + 1}（${distance.toStringAsFixed(1)} m）';
    _steerTowards(target, pose);
  }

  void _advanceLeg(NavRoute activeRoute) {
    final arrival = mapData.location(activeRoute.legs[legIndex].toId);
    if (config.reanchorAtWaypoints &&
        arrival.markerId != null &&
        !_legMarkerFixed) {
      _requestAnchor(arrival.markerId, '请在 ${arrival.name} 重新识别锚点');
      state = ExecutorState.scanning;
      return;
    }
    legIndex += 1;
    pointIndex = 0;
    _beginLeg();
    state = ExecutorState.driving;
  }

  void _finish(NavRoute activeRoute) {
    onStop();
    state = ExecutorState.arrived;
    message = '已到达 ${activeRoute.room.name}';
  }

  void _requestAnchor(String? markerId, String text) {
    onStop();
    state = ExecutorState.needAnchor;
    expectedMarkerId = markerId;
    message = text;
    _scanStartedS = null;
  }

  void _handleAnchorWait(double nowS) {
    expectedMarkerId ??= _nearestMarkerId();
    final wanted = expectedMarkerId;
    if (wanted == null) {
      onStop();
      state = ExecutorState.failed;
      message = '没有可用锚点用于定位';
      return;
    }
    _scanStartedS ??= nowS;
    final elapsed = nowS - _scanStartedS!;
    if (elapsed > config.scanTimeoutS) {
      onStop();
      state = ExecutorState.failed;
      message = '${config.scanTimeoutS.toInt()} 秒内未找到锚点 $wanted';
      return;
    }
    if (_facingWantedMarker() && elapsed < config.holdTimeoutS) {
      onStop();
      message = '保持静止，正在识别锚点 $wanted';
    } else if (config.allowScanRotation) {
      onDrive(-config.scanSpeed, config.scanSpeed, 'scan anchor');
      message = '旋转寻找锚点 $wanted';
    } else {
      onStop();
      message = '等待锚点 $wanted 进入视野';
    }
  }

  void _steerTowards(Pose2D target, Pose2D pose) {
    final error = pose.headingErrorTo(target);
    if (error.abs() > config.headingToleranceDeg * math.pi / 180.0) {
      if (error > 0) {
        onDrive(-config.turnSpeed, config.turnSpeed, 'pivot left');
      } else {
        onDrive(config.turnSpeed, -config.turnSpeed, 'pivot right');
      }
      return;
    }
    final steer = (config.steerGain * error).clamp(-1.0, 1.0);
    var left = config.cruiseSpeed * (1.0 - steer);
    var right = config.cruiseSpeed * (1.0 + steer);
    final scale = math.max(math.max(left.abs(), right.abs()), 1e-6);
    if (scale > 1.0) {
      left /= scale;
      right /= scale;
    }
    onDrive(left, right, 'route drive');
  }

  NavMarker? _markerById(String? id) {
    if (id == null) return null;
    for (final marker in mapData.markers) {
      if (marker.id == id) return marker;
    }
    return null;
  }

  bool _facingWantedMarker() {
    final pose = estimator.pose;
    final marker = _markerById(expectedMarkerId);
    if (pose == null || marker == null) return false;
    return pose.headingErrorTo(marker.pose).abs() <=
        config.markerScanHeadingDeg * math.pi / 180.0;
  }

  NavMarker? _reachableMarker() {
    final pose = estimator.pose;
    if (pose == null) return null;
    final candidates = mapData.markers
        .where((m) => pose.distanceTo(m.pose) <= config.markerScanRadiusM)
        .toList()
      ..sort((a, b) => pose.distanceTo(a.pose).compareTo(pose.distanceTo(b.pose)));
    return candidates.isEmpty ? null : candidates.first;
  }

  String? _nearestMarkerId() {
    final pose = estimator.pose;
    if (pose != null) {
      final loc = mapData.nearestLocation(pose);
      if (loc != null) return loc.markerId;
    }
    final activeRoute = route;
    if (activeRoute == null) return null;
    return mapData.location(activeRoute.startLocationId).markerId;
  }

  double _remainingDistance() {
    final activeRoute = route;
    final pose = estimator.pose;
    if (activeRoute == null || pose == null || state == ExecutorState.arrived) {
      return 0.0;
    }
    var remaining = 0.0;
    for (var i = legIndex; i < activeRoute.legs.length; i++) {
      final leg = activeRoute.legs[i];
      final startIndex = i == legIndex ? pointIndex : 0;
      var prev = i == legIndex ? pose : leg.path.first;
      for (var j = startIndex; j < leg.path.length; j++) {
        final pt = leg.path[j];
        remaining += prev.distanceTo(pt);
        prev = pt;
      }
    }
    return remaining;
  }

  ExecutorStatus status() {
    final activeRoute = route;
    final pose = estimator.pose;
    Pose2D? target;
    var distanceToTarget = 0.0;
    if (activeRoute != null && legIndex < activeRoute.legs.length) {
      final leg = activeRoute.legs[legIndex];
      if (pointIndex < leg.path.length) {
        target = leg.path[pointIndex];
        if (pose != null) distanceToTarget = pose.distanceTo(target);
      }
    }
    return ExecutorStatus(
      state: state,
      message: message,
      legIndex: legIndex,
      pointIndex: pointIndex,
      target: target,
      distanceToTargetM: distanceToTarget,
      distanceRemainingM: _remainingDistance(),
      pose: pose,
      driftM: estimator.driftM,
      driftWarning: _driftWarning,
      expectedMarkerId: expectedMarkerId,
      usedMarkers: List<String>.unmodifiable(usedMarkers),
    );
  }
}
