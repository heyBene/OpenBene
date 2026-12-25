import 'package:flutter_test/flutter_test.dart';
import 'package:openbene_app/core/tracking/follow_executor.dart';
import 'package:openbene_app/core/tracking/follow_models.dart';
import 'package:openbene_app/core/tracking/person_target_tracker.dart';

void main() {
  group('PersonTargetTracker', () {
    test('picks largest box initially then associates nearest box', () {
      final tracker = PersonTargetTracker();
      const small = PersonBox(centreX: 0.2, centreY: 0.5, width: 0.1, height: 0.2);
      const large = PersonBox(centreX: 0.7, centreY: 0.5, width: 0.25, height: 0.5);

      final first = tracker.update([small, large], 1.0);
      expect(first, equals(large));

      // Move previous large target slightly; a bigger box far away must not hijack it.
      const largeMoved = PersonBox(centreX: 0.72, centreY: 0.5, width: 0.24, height: 0.48);
      const distractor = PersonBox(centreX: 0.15, centreY: 0.5, width: 0.3, height: 0.7);
      tracker.update([distractor, largeMoved], 1.1);
      expect(tracker.matchedBox, equals(largeMoved));
    });

    test('resets association after 0.6s gap', () {
      final tracker = PersonTargetTracker();
      const a = PersonBox(centreX: 0.2, centreY: 0.5, width: 0.2, height: 0.4);
      const b = PersonBox(centreX: 0.8, centreY: 0.5, width: 0.3, height: 0.6);
      tracker.update([a], 1.0);
      tracker.update([b], 2.0);
      expect(tracker.matchedBox, equals(b));
    });
  });

  group('FollowExecutor', () {
    test('lidarMetric holds when distance is unknown or below threshold', () {
      double lastLeft = 0;
      double lastRight = 0;
      final exec = FollowExecutor(
        onDrive: (l, r, _) {
          lastLeft = l;
          lastRight = r;
        },
        onStop: () {
          lastLeft = 0;
          lastRight = 0;
        },
        hasBumperWarning: () => false,
      );
      exec.applyOptions(
        const FollowOptions(
          distanceMode: DistanceControlMode.lidarMetric,
          stopDistanceM: 1.0,
          pauseBeforeReversal: false,
        ),
      );

      const box = PersonBox(centreX: 0.5, centreY: 0.5, width: 0.2, height: 0.4);
      exec.observeDetections([const PersonDetection(box: box, confidence: 0.9, distanceM: 0.8)], 1.0);
      exec.requestStart(nowS: 1.0, delayS: 0.0);
      exec.tick(nowS: 1.05, trackingNormal: true, linkAvailable: true);
      expect(exec.active, isTrue);
      expect(exec.nearHolding, isTrue);
      expect(lastLeft, 0.0);
      expect(lastRight, 0.0);

      // Clear hysteresis requires distance > stopDistanceM + 0.2 for >=3 frames and >=0.4s (gap <= 0.3s).
      exec.observeDetections([const PersonDetection(box: box, confidence: 0.9, distanceM: 1.5)], 1.2);
      exec.observeDetections([const PersonDetection(box: box, confidence: 0.9, distanceM: 1.5)], 1.4);
      exec.observeDetections([const PersonDetection(box: box, confidence: 0.9, distanceM: 1.5)], 1.65);
      exec.tick(nowS: 1.67, trackingNormal: true, linkAvailable: true);
      expect(exec.nearHolding, isFalse);
      expect(lastLeft, greaterThan(0.0));
      expect(lastRight, greaterThan(0.0));
    });

    test('visualScale holds when box height exceeds threshold and drives when smaller', () {
      double lastLeft = 0;
      double lastRight = 0;
      final exec = FollowExecutor(
        onDrive: (l, r, _) {
          lastLeft = l;
          lastRight = r;
        },
        onStop: () {
          lastLeft = 0;
          lastRight = 0;
        },
        hasBumperWarning: () => false,
      );
      exec.applyOptions(
        const FollowOptions(
          distanceMode: DistanceControlMode.visualScale,
          targetBoxHeight: 0.55,
          heightDeadband: 0.15,
          pauseBeforeReversal: false,
        ),
      );

      // Threshold = 0.55 * 0.85 = 0.4675
      const nearBox = PersonBox(centreX: 0.5, centreY: 0.5, width: 0.3, height: 0.52);
      exec.observeDetections([const PersonDetection(box: nearBox, confidence: 0.9)], 1.0);
      exec.requestStart(nowS: 1.0, delayS: 0.0);
      exec.tick(nowS: 1.05, trackingNormal: true, linkAvailable: true);
      expect(exec.nearHolding, isTrue);
      expect(lastLeft, 0.0);

      const farBox = PersonBox(centreX: 0.5, centreY: 0.5, width: 0.15, height: 0.30);
      exec.observeDetections([const PersonDetection(box: farBox, confidence: 0.9)], 1.2);
      exec.observeDetections([const PersonDetection(box: farBox, confidence: 0.9)], 1.3);
      exec.tick(nowS: 1.32, trackingNormal: true, linkAvailable: true);
      expect(exec.nearHolding, isFalse);
      expect(lastLeft, greaterThan(0.0));
      expect(lastRight, greaterThan(0.0));
    });

    test('bumper warning pauses follow temporarily and auto-resumes when cleared', () {
      var warning = false;
      double lastLeft = 0;
      double lastRight = 0;
      final exec = FollowExecutor(
        onDrive: (l, r, _) {
          lastLeft = l;
          lastRight = r;
        },
        onStop: () {
          lastLeft = 0;
          lastRight = 0;
        },
        hasBumperWarning: () => warning,
      );
      exec.applyOptions(
        const FollowOptions(distanceMode: DistanceControlMode.continuous),
      );
      const box = PersonBox(centreX: 0.5, centreY: 0.5, width: 0.2, height: 0.3);
      exec.observeDetections([const PersonDetection(box: box, confidence: 0.9)], 1.0);
      exec.requestStart(nowS: 1.0, delayS: 0.0);
      exec.tick(nowS: 1.05, trackingNormal: true, linkAvailable: true);
      expect(exec.active, isTrue);
      expect(lastLeft, greaterThan(0.0));

      warning = true;
      exec.tick(nowS: 1.1, trackingNormal: true, linkAvailable: true);
      expect(exec.active, isTrue);
      expect(lastLeft, 0.0);
      expect(lastRight, 0.0);

      warning = false;
      exec.observeDetections([const PersonDetection(box: box, confidence: 0.9)], 1.2);
      exec.tick(nowS: 1.25, trackingNormal: true, linkAvailable: true);
      expect(exec.active, isTrue);
      expect(lastLeft, greaterThan(0.0));
      expect(lastRight, greaterThan(0.0));
    });
  });

  group('TargetClass', () {
    test('defines all 80 unique COCO classes and quick presets', () {
      expect(TargetClass.values.length, 80);
      expect(TargetClass.values.map((e) => e.wire).toSet().length, 80);
      expect(TargetClass.quickPresets.toSet().length, TargetClass.quickPresets.length);
      expect(
        TargetClass.quickPresets,
        containsAll(<TargetClass>[
          TargetClass.person,
          TargetClass.dog,
          TargetClass.cat,
          TargetClass.sportsBall,
          TargetClass.car,
          TargetClass.bicycle,
          TargetClass.bottle,
          TargetClass.backpack,
          TargetClass.chair,
          TargetClass.teddyBear,
        ]),
      );
    });

    test('resolves exact wire names and falls back to person', () {
      expect(TargetClass.fromWire('sports ball'), TargetClass.sportsBall);
      expect(TargetClass.fromWire('hair drier'), TargetClass.hairDrier);
      expect(TargetClass.fromWire('nonexistent'), TargetClass.person);
    });

    test('supports Chinese, English, alias, and category search', () {
      expect(TargetClass.search('球'), contains(TargetClass.sportsBall));
      expect(TargetClass.search('bottle'), contains(TargetClass.bottle));
      expect(TargetClass.search('书包'), contains(TargetClass.backpack));
      expect(
        TargetClass.search('动物'),
        containsAll(<TargetClass>[TargetClass.dog, TargetClass.cat]),
      );
    });
  });
}
