enum VisionMode {
  idle,
  preview,
  follow,
  navigate;

  String get wire => name;
}

class VisionCapabilities {
  const VisionCapabilities({
    this.depthSupported = false,
    this.arSupported = false,
    this.detectorName = 'Unknown',
    this.platform = 'unknown',
  });

  final bool depthSupported;
  final bool arSupported;
  final String detectorName;
  final String platform;

  factory VisionCapabilities.fromMap(Map<String, dynamic> map) =>
      VisionCapabilities(
        depthSupported: map['depthSupported'] == true,
        arSupported: map['arSupported'] == true,
        detectorName: map['detectorName']?.toString() ?? 'Unknown',
        platform: map['platform']?.toString() ?? 'unknown',
      );
}

class NativeDetection {
  const NativeDetection({
    required this.centreX,
    required this.centreY,
    required this.width,
    required this.height,
    required this.confidence,
    required this.className,
    this.distanceM,
  });

  final double centreX;
  final double centreY;
  final double width;
  final double height;
  final double confidence;
  final String className;
  final double? distanceM;

  factory NativeDetection.fromMap(Map<String, dynamic> map) => NativeDetection(
    centreX: (map['centreX'] as num?)?.toDouble() ?? 0.0,
    centreY: (map['centreY'] as num?)?.toDouble() ?? 0.0,
    width: (map['width'] as num?)?.toDouble() ?? 0.0,
    height: (map['height'] as num?)?.toDouble() ?? 0.0,
    confidence: (map['confidence'] as num?)?.toDouble() ?? 0.0,
    className: map['className']?.toString() ?? 'person',
    distanceM: (map['distanceM'] as num?)?.toDouble(),
  );
}

class VisionDetectionEvent {
  const VisionDetectionEvent({
    required this.timestampS,
    required this.trackingNormal,
    required this.processingMs,
    required this.detections,
    required this.detectorName,
  });

  final double timestampS;
  final bool trackingNormal;
  final double processingMs;
  final List<NativeDetection> detections;
  final String detectorName;
}

class VisionArPoseEvent {
  const VisionArPoseEvent({
    required this.timestampS,
    required this.trackingNormal,
    required this.deviceX,
    required this.deviceY,
    required this.deviceYawRad,
    this.markerId,
    this.markerX,
    this.markerY,
    this.markerYawRad,
    this.fixSource,
  });

  final double timestampS;
  final bool trackingNormal;
  final double deviceX;
  final double deviceY;
  final double deviceYawRad;
  final String? markerId;
  final double? markerX;
  final double? markerY;
  final double? markerYawRad;
  final String? fixSource;

  bool get hasMarkerFix =>
      markerId != null &&
      markerX != null &&
      markerY != null &&
      markerYawRad != null;
}
