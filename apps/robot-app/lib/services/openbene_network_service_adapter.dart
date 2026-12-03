import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'robot_network_service.dart';

class OpenBeneNetworkServiceAdapter implements RobotNetworkService {
  HttpServer? _server;
  WebSocket? _client;
  RawDatagramSocket? _discoverySocket;
  Timer? _discoveryTimer;
  final int _port = 8765;
  static const int _discoveryPort = 12345;
  static const Duration _discoveryInterval = Duration(seconds: 2);
  static const String _discoveryName = 'OpenBene Robot';
  String? _lastClientAddress;
  final StreamController<Map<String, dynamic>> _commandController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _linkStateController =
      StreamController<bool>.broadcast();

  @override
  bool get isRunning => _server != null;

  @override
  int get port => _port;

  @override
  String? get lastClientAddress => _lastClientAddress;

  @override
  bool get controllerConnected => _client != null;

  @override
  Stream<Map<String, dynamic>> get commandStream => _commandController.stream;

  @override
  Stream<bool> get linkStateStream => _linkStateController.stream;

  @override
  Future<void> initialize() async {
    // Discovery is started with the WebSocket server so PC-side auto-connect
    // can find this app without manual IP entry.
  }

  @override
  Future<void> startServer() async {
    if (_server != null) return;

    await _startDiscoveryBroadcast();

    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, _port);
      _server!.listen((request) async {
        if (!WebSocketTransformer.isUpgradeRequest(request)) {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({
            'status': 'ok',
            'service': 'robot_app',
            'port': _port,
          }));
          await request.response.close();
          return;
        }

        final socket = await WebSocketTransformer.upgrade(request);
        await _client?.close();
        _client = socket;
        _lastClientAddress = request.connectionInfo?.remoteAddress.address;
        _linkStateController.add(true);
        socket.listen(
          (data) {
            if (data is! String) return;
            try {
              final decoded = jsonDecode(data);
              if (decoded is Map<String, dynamic>) {
                _commandController.add(decoded);
              }
            } catch (_) {
              // Ignore malformed controller payloads for now.
            }
          },
          onDone: () {
            _client = null;
            _lastClientAddress = null;
            _linkStateController.add(false);
          },
          onError: (_) {
            _client = null;
            _lastClientAddress = null;
            _linkStateController.add(false);
          },
        );
      });
    } catch (_) {
      await _stopDiscoveryBroadcast();
      rethrow;
    }
  }

  @override
  Future<void> sendStatus(Map<String, dynamic> payload) async {
    if (_client == null) return;
    _client!.add(jsonEncode(payload));
  }

  @override
  Future<void> stopServer() async {
    await _stopDiscoveryBroadcast();
    await _client?.close();
    _client = null;
    _lastClientAddress = null;
    _linkStateController.add(false);
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _startDiscoveryBroadcast() async {
    if (_discoverySocket != null) return;

    try {
      _discoverySocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _discoverySocket!.broadcastEnabled = true;
      await _sendDiscoveryPacket();
      _discoveryTimer = Timer.periodic(_discoveryInterval, (_) {
        unawaited(_sendDiscoveryPacket());
      });
    } catch (_) {
      await _stopDiscoveryBroadcast();
    }
  }

  Future<void> _sendDiscoveryPacket() async {
    final socket = _discoverySocket;
    if (socket == null) return;

    try {
      final localIp = await _getLocalIpAddress();
      if (localIp == null) return;

      final parts = localIp.split('.');
      if (parts.length != 4) return;

      final message = jsonEncode({
        'type': 'discovery',
        'name': _discoveryName,
        'ip': localIp,
        'port': _port,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      final subnetBroadcast = '${parts[0]}.${parts[1]}.${parts[2]}.255';
      socket.send(
        utf8.encode(message),
        InternetAddress(subnetBroadcast),
        _discoveryPort,
      );
    } catch (_) {
      // Discovery is best-effort.
    }
  }

  Future<String?> _getLocalIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );

      bool isCellular(String name) {
        final lower = name.toLowerCase();
        return lower.startsWith('rmnet') ||
            lower.startsWith('pdp_ip') ||
            lower.startsWith('ccmni') ||
            lower.startsWith('utun') ||
            lower.startsWith('tun');
      }

      String? preferred;
      String? fallback;
      for (final iface in interfaces) {
        for (final address in iface.addresses) {
          if (address.address.startsWith('127.')) continue;
          if (isCellular(iface.name)) {
            fallback ??= address.address;
          } else {
            preferred ??= address.address;
          }
        }
      }
      return preferred ?? fallback;
    } catch (_) {
      return null;
    }
  }

  Future<void> _stopDiscoveryBroadcast() async {
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    _discoverySocket?.close();
    _discoverySocket = null;
  }
}
