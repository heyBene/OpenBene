import 'dart:math' as math;

import 'pose2d.dart';

class CameraIntrinsics {
  const CameraIntrinsics({
    required this.fx,
    required this.fy,
    required this.cx,
    required this.cy,
    required this.width,
    required this.height,
  });

  final double fx;
  final double fy;
  final double cx;
  final double cy;
  final int width;
  final int height;

  static CameraIntrinsics fromHorizontalFov({
    required int width,
    required int height,
    double hfovDeg = 60.0,
  }) {
    final focal = 0.5 * width / math.tan(hfovDeg * math.pi / 180.0 * 0.5);
    return CameraIntrinsics(
      fx: focal,
      fy: focal,
      cx: 0.5 * width,
      cy: 0.5 * height,
      width: width,
      height: height,
    );
  }
}

class RigidTransform {
  const RigidTransform({
    required this.x,
    required this.y,
    required this.z,
    required this.rotation,
  });

  final double x;
  final double y;
  final double z;
  final List<double> rotation; // row-major 3x3

  factory RigidTransform.fromColumnMajor4x4(List<double> m) => RigidTransform(
    x: m[12],
    y: m[13],
    z: m[14],
    rotation: <double>[
      m[0], m[4], m[8],
      m[1], m[5], m[9],
      m[2], m[6], m[10],
    ],
  );

  List<double> rotate(List<double> v) => <double>[
    rotation[0] * v[0] + rotation[1] * v[1] + rotation[2] * v[2],
    rotation[3] * v[0] + rotation[4] * v[1] + rotation[5] * v[2],
    rotation[6] * v[0] + rotation[7] * v[1] + rotation[8] * v[2],
  ];

  List<double> get position => <double>[x, y, z];
}

/// Pure Dart marker pose geometry ported from OpenBotNavKit `MarkerGeometry.swift`.
class MarkerGeometry {
  MarkerGeometry._();

  static const double defaultCodeQuadSizeM = 0.12;
  static const double defaultCameraHeightM = 0.40;
  static const double codeCentreOffsetAlongYM = -0.0033;
  static const double defaultYawGateDeg = 60.0;

  static List<double> pixelRay(CameraIntrinsics k, double u, double v) {
    final dx = (u - k.cx) / k.fx;
    final dy = -(v - k.cy) / k.fy;
    final len = math.sqrt(dx * dx + dy * dy + 1.0);
    return <double>[dx / len, dy / len, -1.0 / len];
  }

  static List<double>? intersectFloor(
    List<double> origin,
    List<double> direction,
    double floorY,
  ) {
    if (direction[1] > -1e-3) return null;
    final distance = (floorY - origin[1]) / direction[1];
    if (distance <= 0.0) return null;
    return <double>[
      origin[0] + distance * direction[0],
      origin[1] + distance * direction[1],
      origin[2] + distance * direction[2],
    ];
  }

  static double planarYaw(List<double> direction) =>
      math.atan2(-direction[2], direction[0]);

  static Pose2D planarPose(List<double> position, double yawRad) =>
      Pose2D(x: position[0], y: -position[2], yawRad: wrapRad(yawRad));

  static Pose2D deviceInAr(RigidTransform cameraPose) {
    final forward = cameraPose.rotate(const <double>[0, 0, -1]);
    final horizontal = math.sqrt(
      forward[0] * forward[0] + forward[2] * forward[2],
    );
    final yaw = horizontal < 1e-6
        ? 0.0
        : planarYaw(<double>[forward[0], 0, forward[2]]);
    return planarPose(cameraPose.position, yaw);
  }

  static Pose2D? navigationDeviceInAr(RigidTransform cameraPose) {
    final forward = cameraPose.rotate(const <double>[0, 0, -1]);
    if (!forward.every((v) => v.isFinite)) return null;
    final horizontal = math.sqrt(
      forward[0] * forward[0] + forward[2] * forward[2],
    );
    if (horizontal < 0.25) return null;
    return deviceInAr(cameraPose);
  }

  static Pose2D markerInArFromImageAnchor(RigidTransform anchor) {
    final arrow = anchor.rotate(const <double>[0, 0, -1]);
    final horizontal = math.sqrt(arrow[0] * arrow[0] + arrow[2] * arrow[2]);
    final yaw = horizontal < 1e-6
        ? 0.0
        : planarYaw(<double>[arrow[0], 0, arrow[2]]);
    return planarPose(anchor.position, yaw);
  }
}
