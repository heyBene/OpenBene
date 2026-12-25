import 'dart:math' as math;

import 'map_model.dart';
import 'pose2d.dart';

class ArObservation {
  const ArObservation({
    required this.markerId,
    required this.markerInAr,
    required this.deviceInAr,
    this.timestampS = 0.0,
  });

  final String markerId;
  final Pose2D markerInAr;
  final Pose2D deviceInAr;
  final double timestampS;
}

/// AR anchor alignment + optional wheel-odometry dead reckoning.
class PoseEstimator {
  PoseEstimator(
    this.mapData, {
    this.wheelBaseM = 0.30,
    this.wheelRadiusM = 0.0325,
  });

  final MapData mapData;
  final double wheelBaseM;
  final double wheelRadiusM;

  bool aligned = false;
  Pose2D? mapFromAr;
  Pose2D? pose;
  String? lastMarkerId;
  double lastFixTimeS = 0.0;
  double driftM = 0.0;
  int arUpdates = 0;
  int odometryUpdates = 0;

  Pose2D align(ArObservation observation) {
    final marker = mapData.marker(observation.markerId);
    final transform = marker.pose.compose(observation.markerInAr.inverse());
    mapFromAr = transform;
    aligned = true;
    lastMarkerId = observation.markerId;
    lastFixTimeS = observation.timestampS;
    final updated = transform.compose(observation.deviceInAr);
    pose = updated;
    driftM = 0.0;
    arUpdates += 1;
    return updated;
  }

  Pose2D? updateFromAr(Pose2D deviceInAr, {double timestampS = 0.0}) {
    final transform = mapFromAr;
    if (!aligned || transform == null) return null;
    final updated = transform.compose(deviceInAr);
    pose = updated;
    driftM = 0.0;
    lastFixTimeS = timestampS;
    arUpdates += 1;
    return updated;
  }

  Pose2D? integrateOdometry({
    required double rpmLeft,
    required double rpmRight,
    required double dtS,
  }) {
    final current = pose;
    if (current == null || dtS <= 0.0) return current;
    final circumference = 2.0 * math.pi * wheelRadiusM;
    final vLeft = rpmLeft / 60.0 * circumference;
    final vRight = rpmRight / 60.0 * circumference;
    final linear = 0.5 * (vLeft + vRight);
    final angular = (vRight - vLeft) / wheelBaseM;
    final moved = current.translated(forwardM: linear * dtS);
    pose = Pose2D(
      x: moved.x,
      y: moved.y,
      yawRad: wrapRad(current.yawRad + angular * dtS),
    );
    driftM += (linear * dtS).abs();
    odometryUpdates += 1;
    return pose;
  }

  void reset() {
    aligned = false;
    mapFromAr = null;
    pose = null;
    lastMarkerId = null;
    driftM = 0.0;
  }
}
