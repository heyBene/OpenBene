import 'dart:math' as math;

double wrapDeg(double angleDeg) {
  var wrapped = angleDeg.remainder(360.0);
  if (wrapped <= -180.0) wrapped += 360.0;
  if (wrapped > 180.0) wrapped -= 360.0;
  return wrapped;
}

double wrapRad(double angleRad) {
  const twoPi = 2.0 * math.pi;
  var wrapped = angleRad.remainder(twoPi);
  if (wrapped <= -math.pi) wrapped += twoPi;
  if (wrapped > math.pi) wrapped -= twoPi;
  return wrapped;
}

/// Planar pose in the floor map frame: x east, y north, yaw CCW from +x.
class Pose2D {
  const Pose2D({
    required this.x,
    required this.y,
    this.yawRad = 0.0,
  });

  factory Pose2D.fromDeg({
    required double x,
    required double y,
    double yawDeg = 0.0,
  }) => Pose2D(x: x, y: y, yawRad: yawDeg * math.pi / 180.0);

  final double x;
  final double y;
  final double yawRad;

  double get yawDeg => yawRad * 180.0 / math.pi;

  Pose2D compose(Pose2D other) {
    final c = math.cos(yawRad);
    final s = math.sin(yawRad);
    return Pose2D(
      x: x + c * other.x - s * other.y,
      y: y + s * other.x + c * other.y,
      yawRad: wrapRad(yawRad + other.yawRad),
    );
  }

  Pose2D inverse() {
    final c = math.cos(yawRad);
    final s = math.sin(yawRad);
    return Pose2D(
      x: -c * x - s * y,
      y: s * x - c * y,
      yawRad: wrapRad(-yawRad),
    );
  }

  Pose2D translated({required double forwardM, double leftM = 0.0}) {
    final c = math.cos(yawRad);
    final s = math.sin(yawRad);
    return Pose2D(
      x: x + c * forwardM - s * leftM,
      y: y + s * forwardM + c * leftM,
      yawRad: yawRad,
    );
  }

  double distanceTo(Pose2D other) =>
      math.sqrt(math.pow(other.x - x, 2) + math.pow(other.y - y, 2));

  double bearingTo(Pose2D other) => math.atan2(other.y - y, other.x - x);

  double headingErrorTo(Pose2D other) => wrapRad(bearingTo(other) - yawRad);

  static Pose2D lerp(Pose2D a, Pose2D b, double t) => Pose2D(
    x: a.x + (b.x - a.x) * t,
    y: a.y + (b.y - a.y) * t,
    yawRad: wrapRad(a.yawRad + wrapRad(b.yawRad - a.yawRad) * t),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Pose2D && x == other.x && y == other.y && yawRad == other.yawRad;

  @override
  int get hashCode => Object.hash(x, y, yawRad);
}
