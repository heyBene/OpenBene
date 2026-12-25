import 'dart:async';

import 'package:flutter/services.dart';

/// Unified native physical gamepad bridge for Android (InputDevice) and iOS (GameController).
class GamepadBridge {
  static const MethodChannel _methodChannel = MethodChannel(
    'io.openbene.app/gamepad/methods',
  );
  static const EventChannel _eventChannel = EventChannel(
    'io.openbene.app/gamepad/events',
  );

  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  StreamSubscription<dynamic>? _eventSub;
  bool _initialized = false;
  bool _connected = false;
  List<String> _controllerNames = const <String>[];

  bool get connected => _connected;
  List<String> get controllerNames => _controllerNames;
  Stream<Map<String, dynamic>> get events => _eventController.stream;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await refreshConnectionState();
    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      _onEvent,
      onError: (_) {
        _connected = false;
        _controllerNames = const <String>[];
      },
    );
  }

  Future<bool> refreshConnectionState() async {
    try {
      _connected =
          await _methodChannel.invokeMethod<bool>('hasConnectedController') ??
          false;
      final names = await _methodChannel.invokeListMethod<String>(
        'connectedControllerNames',
      );
      _controllerNames = names ?? const <String>[];
    } on MissingPluginException {
      _connected = false;
      _controllerNames = const <String>[];
    } catch (_) {
      // Keep prior state on transient platform errors.
    }
    return _connected;
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final payload = raw.map((key, value) => MapEntry(key.toString(), value));
    final type = payload['event'] as String?;
    if (type == 'connection') {
      _connected = payload['connected'] == true;
      final names = payload['names'];
      if (names is List) {
        _controllerNames = names.map((e) => e.toString()).toList();
      }
    } else if (type == 'axes' || type == 'button') {
      _connected = true;
    }
    _eventController.add(payload);
  }

  Future<void> dispose() async {
    await _eventSub?.cancel();
    _eventSub = null;
    await _eventController.close();
  }
}
