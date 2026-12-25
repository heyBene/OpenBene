import 'map_model.dart';
import 'pose2d.dart';

class RouteLeg {
  const RouteLeg({
    required this.edge,
    required this.fromId,
    required this.toId,
    required this.path,
  });

  final NavEdge edge;
  final String fromId;
  final String toId;
  final List<Pose2D> path;

  double get distanceM {
    var total = 0.0;
    for (var i = 0; i < path.length - 1; i++) {
      total += path[i].distanceTo(path[i + 1]);
    }
    return total;
  }
}

class NavRoute {
  const NavRoute({
    required this.startLocationId,
    required this.destinationLocationId,
    required this.room,
    required this.legs,
    required this.polyline,
    required this.totalDistanceM,
  });

  final String startLocationId;
  final String destinationLocationId;
  final NavRoom room;
  final List<RouteLeg> legs;
  final List<Pose2D> polyline;
  final double totalDistanceM;

  List<String> locationSequence() => <String>[
    startLocationId,
    ...legs.map((l) => l.toId),
  ];
}

/// Dijkstra shortest-path router over [MapData].
class NavRouter {
  const NavRouter(this.mapData);

  final MapData mapData;

  NavRoute? routeToRoom({
    required String startLocationId,
    required String roomName,
  }) {
    NavRoute? best;
    for (final room in mapData.roomsNamed(roomName)) {
      final candidate = routeToLocation(
        startLocationId: startLocationId,
        destinationLocationId: room.locationId,
        room: room,
      );
      if (candidate == null) continue;
      if (best == null || candidate.totalDistanceM < best.totalDistanceM) {
        best = candidate;
      }
    }
    return best;
  }

  NavRoute? routeToLocation({
    required String startLocationId,
    required String destinationLocationId,
    NavRoom? room,
  }) {
    if (!mapData.hasLocation(startLocationId)) {
      throw MapException('unknown location $startLocationId');
    }
    if (!mapData.hasLocation(destinationLocationId)) {
      throw MapException('unknown location $destinationLocationId');
    }

    final resolvedRoom =
        room ??
        NavRoom(
          id: destinationLocationId,
          name: mapData.location(destinationLocationId).name,
          locationId: destinationLocationId,
        );

    if (startLocationId == destinationLocationId) {
      return NavRoute(
        startLocationId: startLocationId,
        destinationLocationId: destinationLocationId,
        room: resolvedRoom,
        legs: const <RouteLeg>[],
        polyline: <Pose2D>[mapData.location(startLocationId).pose],
        totalDistanceM: 0.0,
      );
    }

    final (:previous, :distance) = _dijkstra(startLocationId);
    if (!distance.containsKey(destinationLocationId)) return null;

    final ordered = <String>[destinationLocationId];
    var cursor = destinationLocationId;
    while (cursor != startLocationId) {
      final parent = previous[cursor];
      if (parent == null) return null;
      ordered.insert(0, parent);
      cursor = parent;
    }

    final legs = <RouteLeg>[];
    for (var i = 0; i < ordered.length - 1; i++) {
      final fromId = ordered[i];
      final toId = ordered[i + 1];
      NavEdge? matched;
      for (final edge in mapData.edgesFrom(fromId)) {
        if (edge.otherEnd(fromId) == toId) {
          matched = edge;
          break;
        }
      }
      if (matched == null) {
        throw MapException('no edge between $fromId and $toId');
      }
      legs.add(
        RouteLeg(
          edge: matched,
          fromId: fromId,
          toId: toId,
          path: matched.pathFrom(fromId),
        ),
      );
    }

    final polyline = <Pose2D>[];
    for (final leg in legs) {
      var points = List<Pose2D>.from(leg.path);
      if (polyline.isNotEmpty &&
          points.isNotEmpty &&
          polyline.last.distanceTo(points.first) < 1e-6) {
        points = points.sublist(1);
      }
      polyline.addAll(points);
    }

    var total = 0.0;
    for (var i = 0; i < polyline.length - 1; i++) {
      total += polyline[i].distanceTo(polyline[i + 1]);
    }

    return NavRoute(
      startLocationId: startLocationId,
      destinationLocationId: destinationLocationId,
      room: resolvedRoom,
      legs: legs,
      polyline: polyline,
      totalDistanceM: total,
    );
  }

  ({Map<String, String> previous, Map<String, double> distance}) _dijkstra(
    String startLocationId,
  ) {
    final distance = <String, double>{startLocationId: 0.0};
    final previous = <String, String>{};
    final settled = <String>{};

    while (true) {
      String? current;
      var best = double.infinity;
      for (final entry in distance.entries) {
        if (!settled.contains(entry.key) && entry.value < best) {
          best = entry.value;
          current = entry.key;
        }
      }
      if (current == null) break;
      settled.add(current);

      for (final edge in mapData.edgesFrom(current)) {
        final neighbour = edge.otherEnd(current);
        final candidate = best + edge.distanceM();
        if (candidate < (distance[neighbour] ?? double.infinity)) {
          distance[neighbour] = candidate;
          previous[neighbour] = current;
        }
      }
    }

    return (previous: previous, distance: distance);
  }
}
