import 'dart:convert';

class ZenohCaptureOptions {
  const ZenohCaptureOptions({
    this.width = 1280,
    this.height = 720,
    this.fps = 15,
    this.sendRgb = true,
    this.sendDepth = true,
    this.sendConfidence = true,
    this.sendPose = true,
    this.sendImu = true,
    this.sendBattery = true,
    this.legacyVideo = false,
    this.useSynthetic = false,
  });

  final int width;
  final int height;
  final int fps;
  final bool sendRgb;
  final bool sendDepth;
  final bool sendConfidence;
  final bool sendPose;
  final bool sendImu;
  final bool sendBattery;
  final bool legacyVideo;
  final bool useSynthetic;

  ZenohCaptureOptions copyWith({
    int? width,
    int? height,
    int? fps,
    bool? sendRgb,
    bool? sendDepth,
    bool? sendConfidence,
    bool? sendPose,
    bool? sendImu,
    bool? sendBattery,
    bool? legacyVideo,
    bool? useSynthetic,
  }) => ZenohCaptureOptions(
    width: width ?? this.width,
    height: height ?? this.height,
    fps: fps ?? this.fps,
    sendRgb: sendRgb ?? this.sendRgb,
    sendDepth: sendDepth ?? this.sendDepth,
    sendConfidence: sendConfidence ?? this.sendConfidence,
    sendPose: sendPose ?? this.sendPose,
    sendImu: sendImu ?? this.sendImu,
    sendBattery: sendBattery ?? this.sendBattery,
    legacyVideo: legacyVideo ?? this.legacyVideo,
    useSynthetic: useSynthetic ?? this.useSynthetic,
  );

  Map<String, dynamic> toMap() => <String, dynamic>{
    'width': width,
    'height': height,
    'fps': fps,
    'sendRgb': sendRgb,
    'sendDepth': sendDepth,
    'sendConfidence': sendConfidence,
    'sendPose': sendPose,
    'sendImu': sendImu,
    'sendBattery': sendBattery,
    'legacyVideo': legacyVideo,
    'useSynthetic': useSynthetic,
  };

  String encode() => jsonEncode(toMap());

  static ZenohCaptureOptions fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const ZenohCaptureOptions();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const ZenohCaptureOptions();
      return ZenohCaptureOptions(
        width: (decoded['width'] as num?)?.toInt() ?? 1280,
        height: (decoded['height'] as num?)?.toInt() ?? 720,
        fps: (decoded['fps'] as num?)?.toInt() ?? 15,
        sendRgb: decoded['sendRgb'] != false,
        sendDepth: decoded['sendDepth'] != false,
        sendConfidence: decoded['sendConfidence'] != false,
        sendPose: decoded['sendPose'] != false,
        sendImu: decoded['sendImu'] != false,
        sendBattery: decoded['sendBattery'] != false,
        legacyVideo: decoded['legacyVideo'] == true,
        useSynthetic: decoded['useSynthetic'] == true,
      );
    } catch (_) {
      return const ZenohCaptureOptions();
    }
  }
}

class ZenohStats {
  const ZenohStats({
    this.measuredFps = 0.0,
    this.megabytesPerSecond = 0.0,
    this.framesSent = 0,
    this.framesDropped = 0,
    this.width = 0,
    this.height = 0,
    this.intrinsicsSource = 'none',
    this.encodeMs = 0.0,
  });

  final double measuredFps;
  final double megabytesPerSecond;
  final int framesSent;
  final int framesDropped;
  final int width;
  final int height;
  final String intrinsicsSource;
  final double encodeMs;

  factory ZenohStats.fromMap(Map<String, dynamic> map) => ZenohStats(
    measuredFps: (map['measuredFps'] as num?)?.toDouble() ?? 0.0,
    megabytesPerSecond: (map['megabytesPerSecond'] as num?)?.toDouble() ?? 0.0,
    framesSent: (map['framesSent'] as num?)?.toInt() ?? 0,
    framesDropped: (map['framesDropped'] as num?)?.toInt() ?? 0,
    width: (map['width'] as num?)?.toInt() ?? 0,
    height: (map['height'] as num?)?.toInt() ?? 0,
    intrinsicsSource: map['intrinsicsSource']?.toString() ?? 'none',
    encodeMs: (map['encodeMs'] as num?)?.toDouble() ?? 0.0,
  );
}
