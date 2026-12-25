import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'vision_models.dart';

/// Unified native camera / detector / AR bridge + camera ownership arbiter.
///
/// Requests runtime camera permission before starting native preview, follow,
/// or navigate sessions, and guarantees only one subsystem owns the camera.
class VisionBridge extends ChangeNotifier {
  static const MethodChannel _methodChannel = MethodChannel(
    'io.openbene.app/vision/methods',
  );
  static const EventChannel _eventChannel = EventChannel(
    'io.openbene.app/vision/events',
  );

  final _detectionController =
      StreamController<VisionDetectionEvent>.broadcast();
  final _arPoseController = StreamController<VisionArPoseEvent>.broadcast();

  StreamSubscription<dynamic>? _eventSub;
  VisionCapabilities _capabilities = const VisionCapabilities();
  VisionMode _mode = VisionMode.idle;
  String _targetClass = 'person';
  bool _mirrorSteering = false;
  bool _initialized = false;
  bool _cameraPermissionDenied = false;
  bool _cameraPermissionPermanentlyDenied = false;
  String _statusMessage = '相机待机';
  String? _lastError;

  /// Invoked when Vision claims the camera so Zenoh can stop real camera capture.
  VoidCallback? onCameraClaimed;

  VisionCapabilities get capabilities => _capabilities;
  VisionMode get mode => _mode;
  String get targetClass => _targetClass;
  bool get mirrorSteering => _mirrorSteering;
  bool get cameraPermissionDenied => _cameraPermissionDenied;
  bool get cameraPermissionPermanentlyDenied =>
      _cameraPermissionPermanentlyDenied;
  String get statusMessage => _statusMessage;
  String? get lastError => _lastError;

  Stream<VisionDetectionEvent> get detections => _detectionController.stream;
  Stream<VisionArPoseEvent> get arPoses => _arPoseController.stream;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      _onEvent,
      onError: (Object error) {
        _lastError = error.toString();
        notifyListeners();
      },
    );
    await refreshCapabilities();
  }

  Future<VisionCapabilities> refreshCapabilities() async {
    try {
      final result = await _methodChannel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      if (result != null) {
        _capabilities = VisionCapabilities.fromMap(result);
        notifyListeners();
      }
    } on MissingPluginException {
      _capabilities = const VisionCapabilities();
    } catch (_) {}
    return _capabilities;
  }

  Future<bool> ensureCameraPermission() async {
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      _cameraPermissionDenied = !status.isGranted;
      _cameraPermissionPermanentlyDenied = status.isPermanentlyDenied;
      if (!status.isGranted) {
        _lastError = status.isPermanentlyDenied
            ? '相机权限已被永久拒绝，请前往系统设置开启'
            : '需要相机权限才能打开预览与视觉识别';
        _statusMessage = _lastError!;
        notifyListeners();
        return false;
      }
      _lastError = null;
      return true;
    } on MissingPluginException {
      // Headless / desktop tests without permission_handler native impl.
      _cameraPermissionDenied = false;
      _cameraPermissionPermanentlyDenied = false;
      return true;
    } catch (error) {
      _lastError = '请求相机权限失败：$error';
      _statusMessage = _lastError!;
      notifyListeners();
      return false;
    }
  }

  Future<void> openSettings() async {
    try {
      await openAppSettings();
    } on MissingPluginException {
      // Ignored in tests.
    } catch (_) {}
  }

  Future<void> retryCurrentMode() => setMode(_mode, forceRestart: true);

  Future<void> setMode(
    VisionMode mode, {
    String? targetClass,
    bool? mirrorSteering,
    bool forceRestart = false,
  }) async {
    final target = targetClass ?? _targetClass;
    final mirror = mirrorSteering ?? _mirrorSteering;
    _mode = mode;
    _targetClass = target;
    _mirrorSteering = mirror;

    if (mode != VisionMode.idle) {
      onCameraClaimed?.call();
      final granted = await ensureCameraPermission();
      if (!granted) return;
      _lastError = null;
      _statusMessage = '正在启动相机…';
      notifyListeners();
    } else {
      _cameraPermissionDenied = false;
      _cameraPermissionPermanentlyDenied = false;
      _lastError = null;
      _statusMessage = '相机待机';
      notifyListeners();
    }

    try {
      await _methodChannel.invokeMethod<void>('setMode', <String, dynamic>{
        'mode': mode.wire,
        'targetClass': target,
        'mirrorSteering': mirror,
        'forceRestart': forceRestart,
      });
    } on MissingPluginException {
      _statusMessage = '原生视觉桥接不可用';
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  Future<void> updateFollowConfig({
    required String targetClass,
    required bool mirrorSteering,
  }) async {
    _targetClass = targetClass;
    _mirrorSteering = mirrorSteering;
    notifyListeners();
    try {
      await _methodChannel.invokeMethod<void>(
        'setFollowConfig',
        <String, dynamic>{
          'targetClass': targetClass,
          'mirrorSteering': mirrorSteering,
        },
      );
    } on MissingPluginException {
      // Ignored in tests / unsupported platforms.
    } catch (_) {}
  }

  Future<void> stop() => setMode(VisionMode.idle);

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final map = raw.map((k, v) => MapEntry(k.toString(), v));
    final type = map['event']?.toString();
    switch (type) {
      case 'detections':
        final rawList = map['detections'];
        final items = <NativeDetection>[];
        if (rawList is List) {
          for (final entry in rawList) {
            if (entry is Map) {
              items.add(
                NativeDetection.fromMap(
                  entry.map((k, v) => MapEntry(k.toString(), v)),
                ),
              );
            }
          }
        }
        _detectionController.add(
          VisionDetectionEvent(
            timestampS: (map['timestampS'] as num?)?.toDouble() ?? 0.0,
            trackingNormal: map['trackingNormal'] != false,
            processingMs: (map['processingMs'] as num?)?.toDouble() ?? 0.0,
            detections: items,
            detectorName:
                map['detectorName']?.toString() ?? _capabilities.detectorName,
          ),
        );
      case 'ar_pose':
        _arPoseController.add(
          VisionArPoseEvent(
            timestampS: (map['timestampS'] as num?)?.toDouble() ?? 0.0,
            trackingNormal: map['trackingNormal'] == true,
            deviceX: (map['deviceX'] as num?)?.toDouble() ?? 0.0,
            deviceY: (map['deviceY'] as num?)?.toDouble() ?? 0.0,
            deviceYawRad: (map['deviceYawRad'] as num?)?.toDouble() ?? 0.0,
            markerId: map['markerId']?.toString(),
            markerX: (map['markerX'] as num?)?.toDouble(),
            markerY: (map['markerY'] as num?)?.toDouble(),
            markerYawRad: (map['markerYawRad'] as num?)?.toDouble(),
            fixSource: map['fixSource']?.toString(),
          ),
        );
      case 'status':
        _statusMessage = map['message']?.toString() ?? '';
        notifyListeners();
      case 'error':
        _lastError = map['message']?.toString() ?? '未知视觉错误';
        _statusMessage = _lastError!;
        notifyListeners();
    }
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _eventSub = null;
    unawaited(_detectionController.close());
    unawaited(_arPoseController.close());
    super.dispose();
  }
}
