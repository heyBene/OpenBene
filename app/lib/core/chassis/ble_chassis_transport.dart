import 'dart:async';
import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;

import 'chassis_models.dart';
import 'openbot_protocol.dart';

/// BLE chassis transport for OpenBot ESP32 and HM-10 compatible robots.
class BleChassisTransport {
  fbp.BluetoothDevice? _device;
  fbp.BluetoothCharacteristic? _writeChar;
  fbp.BluetoothCharacteristic? _notifyChar;
  StreamSubscription<fbp.BluetoothConnectionState>? _connectionSub;
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<List<fbp.ScanResult>>? _scanSub;
  Timer? _heartbeatTimer;
  String _lineBuffer = '';
  bool _isConnected = false;
  bool _isScanning = false;

  final _connectionController = StreamController<bool>.broadcast();
  final _lineController = StreamController<String>.broadcast();
  final _devicesController =
      StreamController<List<BleDeviceCandidate>>.broadcast();
  final _scanningController = StreamController<bool>.broadcast();

  bool get isConnected => _isConnected;
  bool get isScanning => _isScanning;
  String? get connectedDeviceName {
    final name = _device?.platformName;
    if (name == null || name.isEmpty) return _device?.remoteId.str;
    return name;
  }

  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<String> get lineStream => _lineController.stream;
  Stream<List<BleDeviceCandidate>> get devicesStream =>
      _devicesController.stream;
  Stream<bool> get scanningStream => _scanningController.stream;

  Future<void> startScan({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await stopScan();
    _isScanning = true;
    _scanningController.add(true);
    _devicesController.add(const <BleDeviceCandidate>[]);

    _scanSub = fbp.FlutterBluePlus.scanResults.listen((results) {
      final seen = <String>{};
      final list = <BleDeviceCandidate>[];
      for (final result in results) {
        final id = result.device.remoteId.str;
        if (!seen.add(id)) continue;
        final advertised = result.advertisementData.advName;
        final platformName = result.device.platformName;
        final name = advertised.isNotEmpty
            ? advertised
            : (platformName.isNotEmpty ? platformName : id);
        final serviceUuids = result.advertisementData.serviceUuids
            .map((u) => u.str.toLowerCase())
            .toList();
        final likely =
            serviceUuids.contains(OpenBotProtocol.serviceUuid) ||
            name.toLowerCase().contains('openbot') ||
            name.toLowerCase().contains('rtr') ||
            name.toLowerCase().contains('esp32');
        list.add(
          BleDeviceCandidate(
            id: id,
            name: name,
            rssi: result.rssi,
            isLikelyOpenBot: likely,
            rawDevice: result.device,
          ),
        );
      }
      list.sort((a, b) {
        if (a.isLikelyOpenBot != b.isLikelyOpenBot) {
          return a.isLikelyOpenBot ? -1 : 1;
        }
        return b.rssi.compareTo(a.rssi);
      });
      _devicesController.add(list);
    });

    try {
      await fbp.FlutterBluePlus.startScan(timeout: timeout);
    } finally {
      _isScanning = false;
      _scanningController.add(false);
    }
  }

  Future<void> stopScan() async {
    await _scanSub?.cancel();
    _scanSub = null;
    try {
      await fbp.FlutterBluePlus.stopScan();
    } catch (_) {}
    if (_isScanning) {
      _isScanning = false;
      _scanningController.add(false);
    }
  }

  Future<bool> connect(BleDeviceCandidate candidate) async {
    final raw = candidate.rawDevice;
    if (raw is! fbp.BluetoothDevice) return false;
    return connectDevice(raw);
  }

  Future<bool> connectDevice(fbp.BluetoothDevice device) async {
    try {
      await disconnect();
      await stopScan();
      _device = device;
      await device.connect(timeout: const Duration(seconds: 10));

      final services = await device.discoverServices();
      _writeChar = _findWriteCharacteristic(services);
      _notifyChar = _findNotifyCharacteristic(services);
      if (_writeChar == null) {
        await device.disconnect();
        _device = null;
        return false;
      }

      await _setupNotifications();
      _connectionSub = device.connectionState.listen(_onConnectionState);
      _isConnected = true;
      _connectionController.add(true);

      // Initialize firmware reporting (voltage + wheels; intentionally no sonar).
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

  fbp.BluetoothCharacteristic? _findWriteCharacteristic(
    List<fbp.BluetoothService> services,
  ) {
    for (final service in services) {
      if (service.uuid.str.toLowerCase() == OpenBotProtocol.serviceUuid) {
        for (final c in service.characteristics) {
          if (c.uuid.str.toLowerCase() == OpenBotProtocol.rxUuid) return c;
        }
      }
    }
    for (final service in services) {
      if (!service.uuid.str.toLowerCase().contains(
        OpenBotProtocol.hm10ServiceSuffix,
      )) {
        continue;
      }
      for (final c in service.characteristics) {
        if (c.uuid.str.toLowerCase().contains(OpenBotProtocol.hm10CharSuffix)) {
          return c;
        }
      }
    }
    for (final service in services) {
      for (final c in service.characteristics) {
        if (c.properties.write || c.properties.writeWithoutResponse) return c;
      }
    }
    return null;
  }

  fbp.BluetoothCharacteristic? _findNotifyCharacteristic(
    List<fbp.BluetoothService> services,
  ) {
    for (final service in services) {
      if (service.uuid.str.toLowerCase() != OpenBotProtocol.serviceUuid) {
        continue;
      }
      for (final c in service.characteristics) {
        if (c.uuid.str.toLowerCase() == OpenBotProtocol.txUuid &&
            (c.properties.notify || c.properties.indicate)) {
          return c;
        }
      }
    }
    for (final service in services) {
      if (!service.uuid.str.toLowerCase().contains(
        OpenBotProtocol.hm10ServiceSuffix,
      )) {
        continue;
      }
      for (final c in service.characteristics) {
        if (c.uuid.str.toLowerCase().contains(OpenBotProtocol.hm10CharSuffix) &&
            (c.properties.notify || c.properties.indicate)) {
          return c;
        }
      }
    }
    for (final service in services) {
      for (final c in service.characteristics) {
        if (c.properties.notify || c.properties.indicate) return c;
      }
    }
    return null;
  }

  Future<void> _setupNotifications() async {
    await _notifySub?.cancel();
    _notifySub = null;
    final notifyChar = _notifyChar;
    if (notifyChar == null) return;
    if (!(notifyChar.properties.notify || notifyChar.properties.indicate)) {
      return;
    }
    await notifyChar.setNotifyValue(true);
    _notifySub = notifyChar.lastValueStream.listen(_handleBytes);
  }

  void _handleBytes(List<int> bytes) {
    if (bytes.isEmpty) return;
    _lineBuffer += utf8.decode(bytes, allowMalformed: true).replaceAll('\u0000', '');
    final lines = _lineBuffer.split('\n');
    _lineBuffer = lines.last;
    for (var i = 0; i < lines.length - 1; i++) {
      final line = lines[i].replaceAll('\r', '').trim();
      if (line.isNotEmpty) _lineController.add(line);
    }
    // Some firmwares emit single-line notify chunks without trailing '\n'.
    final residual = _lineBuffer.replaceAll('\r', '').trim();
    if (residual.isNotEmpty &&
        !_lineBuffer.contains('\n') &&
        bytes.length < OpenBotProtocol.bleChunkBytes) {
      _lineController.add(residual);
      _lineBuffer = '';
    }
  }

  void _onConnectionState(fbp.BluetoothConnectionState state) {
    final connected = state == fbp.BluetoothConnectionState.connected;
    if (!connected && _isConnected) {
      _clearState();
      _connectionController.add(false);
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (_isConnected) {
        unawaited(sendRaw(OpenBotProtocol.encodeHeartbeat(300)));
      }
    });
  }

  Future<void> sendRaw(String command) async {
    final writeChar = _writeChar;
    if (!_isConnected || writeChar == null) return;
    final useWithoutResponse = writeChar.properties.writeWithoutResponse;
    try {
      for (final chunk in OpenBotProtocol.bleChunks(command)) {
        await writeChar.write(chunk, withoutResponse: useWithoutResponse);
      }
    } catch (_) {
      // Errors surface via connection state listener when link drops.
    }
  }

  Future<void> disconnect() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    await _notifySub?.cancel();
    _notifySub = null;
    final device = _device;
    _clearState();
    if (device != null) {
      try {
        await device.disconnect();
      } catch (_) {}
    }
    _connectionController.add(false);
  }

  void _clearState() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _device = null;
    _writeChar = null;
    _notifyChar = null;
    _lineBuffer = '';
    _isConnected = false;
  }

  Future<void> dispose() async {
    await stopScan();
    await disconnect();
    await _connectionController.close();
    await _lineController.close();
    await _devicesController.close();
    await _scanningController.close();
  }
}
