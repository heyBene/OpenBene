import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:usb_serial/usb_serial.dart';

import 'openbot_protocol.dart';

/// USB Serial chassis transport for Android OpenBot boards (115200 8N1).
/// Safe no-op on iOS and non-USB platforms.
class UsbChassisTransport {
  UsbPort? _port;
  StreamSubscription<Uint8List>? _sub;
  Timer? _heartbeatTimer;
  String _lineBuffer = '';
  bool _isConnected = false;
  String? _deviceName;

  final _connectionController = StreamController<bool>.broadcast();
  final _lineController = StreamController<String>.broadcast();

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get isConnected => _isConnected;
  String? get deviceName => _deviceName;
  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<String> get lineStream => _lineController.stream;

  Future<List<UsbDevice>> listDevices() async {
    if (!isSupported) return const <UsbDevice>[];
    return UsbSerial.listDevices();
  }

  Future<bool> connect({UsbDevice? device}) async {
    if (!isSupported) return false;
    try {
      await disconnect();
      final devices = await UsbSerial.listDevices();
      if (devices.isEmpty) return false;

      final target = device ?? devices.first;
      final port = await target.create();
      if (port == null) return false;
      final opened = await port.open();
      if (!opened) return false;

      await port.setDTR(true);
      await port.setRTS(true);
      await port.setPortParameters(
        115200,
        UsbPort.DATABITS_8,
        UsbPort.STOPBITS_1,
        UsbPort.PARITY_NONE,
      );

      _port = port;
      _deviceName = target.productName ?? target.deviceName;
      _sub = port.inputStream?.listen(_onData);
      _isConnected = true;
      _connectionController.add(true);

      await Future<void>.delayed(const Duration(milliseconds: 400));
      for (final command in OpenBotProtocol.initialSetupCommands()) {
        await sendRaw(command);
      }
      _startHeartbeat();
      return true;
    } catch (_) {
      _clearState();
      _connectionController.add(false);
      return false;
    }
  }

  void _onData(Uint8List data) {
    try {
      _lineBuffer += utf8.decode(data, allowMalformed: true);
      final lines = _lineBuffer.split('\n');
      _lineBuffer = lines.last;
      for (var i = 0; i < lines.length - 1; i++) {
        final line = lines[i].replaceAll('\r', '').trim();
        if (line.isNotEmpty) _lineController.add(line);
      }
    } catch (_) {
      _lineBuffer = '';
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_isConnected) {
        unawaited(sendRaw(OpenBotProtocol.encodeHeartbeat(1000)));
      }
    });
  }

  Future<void> sendRaw(String command) async {
    final port = _port;
    if (!isSupported || !_isConnected || port == null) return;
    try {
      final line = command.endsWith('\n') ? command : '$command\n';
      await port.write(Uint8List.fromList(utf8.encode(line)));
    } catch (_) {}
  }

  Future<void> disconnect() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await _sub?.cancel();
    _sub = null;
    final port = _port;
    _clearState();
    if (port != null) {
      try {
        await port.close();
      } catch (_) {}
    }
    _connectionController.add(false);
  }

  void _clearState() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _port = null;
    _deviceName = null;
    _lineBuffer = '';
    _isConnected = false;
  }

  Future<void> dispose() async {
    await disconnect();
    await _connectionController.close();
    await _lineController.close();
  }
}
