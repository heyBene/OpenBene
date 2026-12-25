import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openbene_app/core/nav/guidance.dart';
import 'package:openbene_app/core/nav/map_model.dart';
import 'package:openbene_app/core/nav/pose2d.dart';
import 'package:openbene_app/core/nav/pose_estimator.dart';
import 'package:openbene_app/core/nav/route_executor.dart';
import 'package:openbene_app/core/nav/router.dart';

void main() {
  late MapData mapData;

  setUpAll(() {
    final json = File('assets/maps/demo_floor.json').readAsStringSync();
    mapData = MapData.parse(json);
  });

  group('Nav kernel (demo_floor.json)', () {
    test('routes entrance to Room 101 and Room 102 with expected distances', () {
      final router = NavRouter(mapData);
      final to101 = router.routeToRoom(
        startLocationId: 'loc_entrance',
        roomName: 'Room 101',
      );
      expect(to101, isNotNull);
      expect(
        to101!.locationSequence(),
        equals(['loc_entrance', 'loc_junction', 'loc_room101']),
      );
      expect(to101.totalDistanceM, closeTo(10.0, 1e-6));

      final steps101 = GuidanceBuilder(mapData).build(to101);
      expect(steps101.length, 2);
      expect(steps101.first.kind, StepKind.turnLeft);

      final to102 = router.routeToRoom(
        startLocationId: 'loc_entrance',
        roomName: 'Room 102',
      );
      expect(to102, isNotNull);
      expect(to102!.totalDistanceM, closeTo(12.0, 1e-6));
    });

    test('PoseEstimator aligns on marker and clears drift', () {
      final estimator = PoseEstimator(mapData);
      final pose = estimator.align(
        const ArObservation(
          markerId: 'mk_entrance',
          markerInAr: Pose2D(x: 1.0, y: 0.0, yawRad: 0.0),
          deviceInAr: Pose2D(x: 0.0, y: 0.0, yawRad: 0.0),
          timestampS: 1.0,
        ),
      );
      expect(estimator.aligned, isTrue);
      expect(pose.x, closeTo(0.0, 1e-6));
      expect(pose.y, closeTo(0.0, 1e-6));
      expect(estimator.driftM, 0.0);
    });

    test('RouteExecutor drives without sonar blocking and pauses transiently on bumper', () {
      var warning = false;
      var driveCalls = 0;
      var stopCalls = 0;
      final estimator = PoseEstimator(mapData);
      estimator.align(
        const ArObservation(
          markerId: 'mk_entrance',
          markerInAr: Pose2D(x: 1.0, y: 0.0, yawRad: 0.0),
          deviceInAr: Pose2D(x: 0.0, y: 0.0, yawRad: 0.0),
        ),
      );
      final route = NavRouter(mapData).routeToRoom(
        startLocationId: 'loc_entrance',
        roomName: 'Room 102',
      )!;
      final exec = RouteExecutor(
        mapData: mapData,
        estimator: estimator,
        onDrive: (_, __, ___) => driveCalls += 1,
        onStop: () => stopCalls += 1,
        hasBumperWarning: () => warning,
      );

      exec.start(route);
      // First tick clears waypoint 0 (robot is already at (0, 0)).
      exec.tick(1.0);
      final status = exec.tick(1.1);
      expect(status.state, ExecutorState.driving);
      expect(driveCalls, greaterThan(0));

      final drivesBeforeWarning = driveCalls;
      final stopsBeforeWarning = stopCalls;
      warning = true;
      final pausedStatus = exec.tick(1.2);
      expect(pausedStatus.state, isNot(ExecutorState.failed));
      expect(stopCalls, greaterThan(stopsBeforeWarning));
      expect(driveCalls, drivesBeforeWarning);

      warning = false;
      final resumedStatus = exec.tick(1.3);
      expect(resumedStatus.state, ExecutorState.driving);
      expect(driveCalls, greaterThan(drivesBeforeWarning));
    });
  });
}
