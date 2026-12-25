import 'dart:math' as math;

import 'map_model.dart';
import 'pose2d.dart';
import 'router.dart';

enum StepKind { forward, turnLeft, turnRight, turnBack, arrive }

class GuidanceStep {
  const GuidanceStep({
    required this.kind,
    required this.distanceM,
    required this.message,
    this.atLocationId,
    this.atLocationName,
  });

  final StepKind kind;
  final double distanceM;
  final String? atLocationId;
  final String? atLocationName;
  final String message;
}

class GuidanceBuilder {
  const GuidanceBuilder(this.mapData, {this.turnThresholdDeg = 25.0});

  final MapData mapData;
  final double turnThresholdDeg;

  List<GuidanceStep> build(NavRoute route) {
    final polyline = route.polyline;
    if (polyline.length < 2) {
      final dest = mapData.location(route.destinationLocationId);
      return <GuidanceStep>[
        GuidanceStep(
          kind: StepKind.arrive,
          distanceM: 0.0,
          atLocationId: dest.id,
          atLocationName: dest.name,
          message: '已在 ${route.room.name}',
        ),
      ];
    }

    final steps = <GuidanceStep>[];
    var pendingDistance = 0.0;
    double? heading;

    for (var i = 0; i < polyline.length - 1; i++) {
      final start = polyline[i];
      final end = polyline[i + 1];
      final segmentHeading = start.bearingTo(end);
      final segmentLength = start.distanceTo(end);

      if (heading != null) {
        final turn = wrapDeg((segmentHeading - heading) * 180.0 / math.pi);
        if (turn.abs() >= turnThresholdDeg) {
          final kind = _turnKind(turn);
          final loc = _closestLocation(start);
          steps.add(
            GuidanceStep(
              kind: kind,
              distanceM: pendingDistance,
              atLocationId: loc?.id,
              atLocationName: loc?.name,
              message: _turnMessage(kind, loc?.name, pendingDistance),
            ),
          );
          pendingDistance = 0.0;
        }
      }
      pendingDistance += segmentLength;
      heading = segmentHeading;
    }

    final dest = mapData.location(route.destinationLocationId);
    steps.add(
      GuidanceStep(
        kind: StepKind.arrive,
        distanceM: pendingDistance,
        atLocationId: dest.id,
        atLocationName: dest.name,
        message: '直行 ${pendingDistance.toStringAsFixed(1)} m，到达 ${route.room.name}',
      ),
    );
    return steps;
  }

  StepKind _turnKind(double turnDeg) {
    if (turnDeg.abs() >= 150.0) return StepKind.turnBack;
    return turnDeg > 0 ? StepKind.turnLeft : StepKind.turnRight;
  }

  String _turnMessage(StepKind kind, String? locationName, double distanceM) {
    final where = locationName != null ? '（$locationName）' : '';
    final d = distanceM.toStringAsFixed(1);
    return switch (kind) {
      StepKind.turnLeft => '直行 $d m 后左转$where',
      StepKind.turnRight => '直行 $d m 后右转$where',
      StepKind.turnBack => '直行 $d m 后掉头$where',
      StepKind.forward => '直行 $d m',
      StepKind.arrive => '到达目的地',
    };
  }

  NavLocation? _closestLocation(Pose2D pose) {
    final nearest = mapData.nearestLocation(pose);
    if (nearest == null || nearest.pose.distanceTo(pose) > 1.5) return null;
    return nearest;
  }
}
