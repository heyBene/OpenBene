import 'dart:math' as math;

import 'follow_models.dart';

/// Geometric association and temporal smoothing ported from OpenBotNavKit
/// `PersonTargetTracker.swift`.
class PersonTargetTracker {
  PersonBox? _previous;
  PersonBox? _filtered;
  double _lastTime = double.negativeInfinity;

  PersonBox? matchedBox;
  double horizontalVelocityX = 0.0;

  void reset() {
    _previous = null;
    _filtered = null;
    _lastTime = double.negativeInfinity;
    matchedBox = null;
    horizontalVelocityX = 0.0;
  }

  PersonBox? update(List<PersonBox> boxes, double time) {
    if (time - _lastTime > 0.6) reset();
    matchedBox = null;

    final old = _previous;
    PersonBox? selected;
    if (old != null) {
      double bestScore = double.negativeInfinity;
      for (final candidate in boxes) {
        final dist = _distance(old, candidate);
        if (_iou(old, candidate) > 0.05 || dist < 0.30) {
          final score = 2.0 * _iou(old, candidate) - dist;
          if (score > bestScore) {
            bestScore = score;
            selected = candidate;
          }
        }
      }
    } else {
      double bestArea = double.negativeInfinity;
      for (final candidate in boxes) {
        final area = candidate.width * candidate.height;
        if (area > bestArea) {
          bestArea = area;
          selected = candidate;
        }
      }
    }

    if (selected == null) return null;

    if (old != null && time > _lastTime) {
      final dt = time - _lastTime;
      final velocity = ((selected.centreX - old.centreX) / dt).clamp(-2.0, 2.0);
      horizontalVelocityX +=
          (1.0 - math.exp(-dt / 0.12)) * (velocity - horizontalVelocityX);
    }

    final dtFilter = _lastTime.isFinite ? (time - _lastTime) : 0.05;
    final alpha = (1.0 - math.exp(-dtFilter / 0.10)).clamp(0.05, 1.0);
    final prevFiltered = _filtered;
    final result = prevFiltered != null
        ? PersonBox(
            centreX:
                prevFiltered.centreX +
                alpha * (selected.centreX - prevFiltered.centreX),
            centreY: selected.centreY,
            width: selected.width,
            height: selected.height,
          )
        : selected;

    _previous = selected;
    matchedBox = selected;
    _filtered = result;
    _lastTime = time;
    return result;
  }

  static double _distance(PersonBox a, PersonBox b) =>
      math.sqrt(
        math.pow(a.centreX - b.centreX, 2) + math.pow(a.centreY - b.centreY, 2),
      );

  static double _iou(PersonBox a, PersonBox b) {
    final w = math.max(
      0.0,
      math.min(a.centreX + a.width / 2, b.centreX + b.width / 2) -
          math.max(a.centreX - a.width / 2, b.centreX - b.width / 2),
    );
    final h = math.max(
      0.0,
      math.min(a.centreY + a.height / 2, b.centreY + b.height / 2) -
          math.max(a.centreY - a.height / 2, b.centreY - b.height / 2),
    );
    final area = w * h;
    return area / math.max(1e-9, a.width * a.height + b.width * b.height - area);
  }
}
