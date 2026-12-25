import 'dart:convert';

import 'pose2d.dart';

class NavMarker {
  const NavMarker({
    required this.id,
    required this.kind,
    required this.payload,
    required this.arImage,
    required this.sizeM,
    required this.pose,
  });

  final String id;
  final String kind;
  final String payload;
  final String arImage;
  final double sizeM;
  final Pose2D pose;
}

class NavLocation {
  const NavLocation({
    required this.id,
    required this.name,
    required this.pose,
    this.markerId,
  });

  final String id;
  final String name;
  final Pose2D pose;
  final String? markerId;
}

class NavEdge {
  const NavEdge({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.path,
    required this.bidirectional,
    required this.direction,
  });

  final String id;
  final String fromId;
  final String toId;
  final List<Pose2D> path;
  final bool bidirectional;
  final String direction;

  double distanceM() {
    var total = 0.0;
    for (var i = 0; i < path.length - 1; i++) {
      total += path[i].distanceTo(path[i + 1]);
    }
    return total;
  }

  List<Pose2D> pathFrom(String startLocationId) {
    if (startLocationId == fromId) return path;
    if (startLocationId == toId) return path.reversed.toList();
    throw MapException('$startLocationId is not part of edge $id');
  }

  String otherEnd(String locationId) {
    if (locationId == fromId) return toId;
    if (locationId == toId) return fromId;
    throw MapException('$locationId is not part of edge $id');
  }
}

class NavRoom {
  const NavRoom({
    required this.id,
    required this.name,
    required this.locationId,
  });

  final String id;
  final String name;
  final String locationId;
}

class MapException implements Exception {
  const MapException(this.message);
  final String message;

  @override
  String toString() => 'MapException: $message';
}

class MapData {
  MapData({
    required this.mapId,
    required this.name,
    required this.markers,
    required this.locations,
    required this.edges,
    required this.rooms,
  }) : _markersById = <String, NavMarker>{for (final m in markers) m.id: m},
       _markersByPayload = <String, NavMarker>{
         for (final m in markers) m.payload: m,
       },
       _locationsById = <String, NavLocation>{
         for (final l in locations) l.id: l,
       },
       _roomsById = <String, NavRoom>{for (final r in rooms) r.id: r},
       _adjacency = _buildAdjacency(locations, edges);

  final String mapId;
  final String name;
  final List<NavMarker> markers;
  final List<NavLocation> locations;
  final List<NavEdge> edges;
  final List<NavRoom> rooms;

  final Map<String, NavMarker> _markersById;
  final Map<String, NavMarker> _markersByPayload;
  final Map<String, NavLocation> _locationsById;
  final Map<String, NavRoom> _roomsById;
  final Map<String, List<NavEdge>> _adjacency;

  static Map<String, List<NavEdge>> _buildAdjacency(
    List<NavLocation> locations,
    List<NavEdge> edges,
  ) {
    final map = <String, List<NavEdge>>{
      for (final loc in locations) loc.id: <NavEdge>[],
    };
    for (final edge in edges) {
      map.putIfAbsent(edge.fromId, () => <NavEdge>[]).add(edge);
      if (edge.bidirectional) {
        map.putIfAbsent(edge.toId, () => <NavEdge>[]).add(edge);
      }
    }
    return map;
  }

  static MapData parse(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic>) {
      throw const MapException('root is not a JSON object');
    }

    final markers = <NavMarker>[];
    for (final raw in (decoded['markers'] as List<dynamic>? ?? const [])) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id']?.toString();
      final poseRaw = raw['pose'];
      if (id == null || poseRaw is! Map<String, dynamic>) continue;
      markers.add(
        NavMarker(
          id: id,
          kind: raw['kind']?.toString() ?? 'qr',
          payload: raw['payload']?.toString() ?? 'openbene:$id',
          arImage: raw['ar_image']?.toString() ?? id,
          sizeM: _toDouble(raw['size_m']) ?? 0.2,
          pose: _parsePose(poseRaw),
        ),
      );
    }

    final locations = <NavLocation>[];
    for (final raw in (decoded['locations'] as List<dynamic>? ?? const [])) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id']?.toString();
      final poseRaw = raw['pose'];
      if (id == null || poseRaw is! Map<String, dynamic>) continue;
      final markerId = raw['marker_id']?.toString();
      locations.add(
        NavLocation(
          id: id,
          name: raw['name']?.toString() ?? id,
          pose: _parsePose(poseRaw),
          markerId: (markerId == null || markerId.isEmpty) ? null : markerId,
        ),
      );
    }

    final edges = <NavEdge>[];
    for (final raw in (decoded['edges'] as List<dynamic>? ?? const [])) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id']?.toString();
      final fromId = raw['from']?.toString();
      final toId = raw['to']?.toString();
      final pathRaw = raw['path'];
      if (id == null ||
          fromId == null ||
          toId == null ||
          pathRaw is! List<dynamic>) {
        continue;
      }
      final path = pathRaw
          .whereType<Map<String, dynamic>>()
          .map(_parsePose)
          .toList();
      if (path.length < 2) {
        throw MapException('edge $id needs at least two path points');
      }
      edges.add(
        NavEdge(
          id: id,
          fromId: fromId,
          toId: toId,
          path: path,
          bidirectional: raw['bidirectional'] as bool? ?? true,
          direction: raw['direction']?.toString() ?? 'forward',
        ),
      );
    }

    final rooms = <NavRoom>[];
    for (final raw in (decoded['rooms'] as List<dynamic>? ?? const [])) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id']?.toString();
      final name = raw['name']?.toString();
      final locationId = raw['location_id']?.toString();
      if (id == null || name == null || locationId == null) continue;
      rooms.add(NavRoom(id: id, name: name, locationId: locationId));
    }

    return MapData(
      mapId: decoded['map_id']?.toString() ?? 'map',
      name: decoded['name']?.toString() ?? 'map',
      markers: markers,
      locations: locations,
      edges: edges,
      rooms: rooms,
    );
  }

  NavMarker marker(String id) {
    final result = _markersById[id];
    if (result == null) throw MapException('unknown marker $id');
    return result;
  }

  NavMarker? markerForPayload(String payload) =>
      _markersByPayload[payload.trim()];

  NavLocation location(String id) {
    final result = _locationsById[id];
    if (result == null) throw MapException('unknown location $id');
    return result;
  }

  NavRoom room(String id) {
    final result = _roomsById[id];
    if (result == null) throw MapException('unknown room $id');
    return result;
  }

  List<NavRoom> roomsNamed(String name) {
    final target = name.trim().toLowerCase();
    return rooms.where((r) => r.name.toLowerCase() == target).toList();
  }

  List<String> roomNames() =>
      rooms.map((r) => r.name).toSet().toList()..sort();

  List<NavEdge> edgesFrom(String locationId) =>
      _adjacency[locationId] ?? const <NavEdge>[];

  bool hasLocation(String locationId) => _locationsById.containsKey(locationId);

  NavLocation? nearestLocation(Pose2D pose) {
    if (locations.isEmpty) return null;
    NavLocation best = locations.first;
    var bestDist = best.pose.distanceTo(pose);
    for (final loc in locations.skip(1)) {
      final d = loc.pose.distanceTo(pose);
      if (d < bestDist) {
        best = loc;
        bestDist = d;
      }
    }
    return best;
  }

  static Pose2D _parsePose(Map<String, dynamic> raw) => Pose2D.fromDeg(
    x: _toDouble(raw['x']) ?? 0.0,
    y: _toDouble(raw['y']) ?? 0.0,
    yawDeg: _toDouble(raw['yaw_deg']) ?? 0.0,
  );

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}
