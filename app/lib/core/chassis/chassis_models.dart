import 'dart:convert';

import 'openbot_protocol.dart';

enum ChassisTransportType { none, ble, usb }

enum ControlOwner {
  none,
  manualDrive,
  zenohRemote,
  follow,
  navigate,
  benchTest;

  String get displayLabel => switch (this) {
    ControlOwner.none => '待机',
    ControlOwner.manualDrive => '手动驾驶',
    ControlOwner.zenohRemote => 'PC 远程',
    ControlOwner.follow => '目标跟随',
    ControlOwner.navigate => '室内导航',
    ControlOwner.benchTest => '架空自检',
  };
}

class ChassisPwmConfig {
  const ChassisPwmConfig({
    this.drivePwm = 160,
    this.leftTurnPwm = 160,
    this.rightTurnPwm = 160,
  });

  final int drivePwm;
  final int leftTurnPwm;
  final int rightTurnPwm;

  bool get isValid =>
      drivePwm >= 0 &&
      drivePwm <= 255 &&
      leftTurnPwm >= 0 &&
      leftTurnPwm <= 255 &&
      rightTurnPwm >= 0 &&
      rightTurnPwm <= 255;

  ChassisPwmConfig copyWith({
    int? drivePwm,
    int? leftTurnPwm,
    int? rightTurnPwm,
  }) => ChassisPwmConfig(
    drivePwm: (drivePwm ?? this.drivePwm).clamp(0, 255),
    leftTurnPwm: (leftTurnPwm ?? this.leftTurnPwm).clamp(0, 255),
    rightTurnPwm: (rightTurnPwm ?? this.rightTurnPwm).clamp(0, 255),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'drivePwm': drivePwm,
    'leftTurnPwm': leftTurnPwm,
    'rightTurnPwm': rightTurnPwm,
  };

  String encode() => jsonEncode(toJson());

  static ChassisPwmConfig fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const ChassisPwmConfig();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const ChassisPwmConfig();
      return ChassisPwmConfig(
        drivePwm: ((decoded['drivePwm'] as num?)?.round() ?? 160).clamp(0, 255),
        leftTurnPwm:
            ((decoded['leftTurnPwm'] as num?)?.round() ?? 160).clamp(0, 255),
        rightTurnPwm:
            ((decoded['rightTurnPwm'] as num?)?.round() ?? 160).clamp(0, 255),
      );
    } catch (_) {
      return const ChassisPwmConfig();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChassisPwmConfig &&
          drivePwm == other.drivePwm &&
          leftTurnPwm == other.leftTurnPwm &&
          rightTurnPwm == other.rightTurnPwm;

  @override
  int get hashCode => Object.hash(drivePwm, leftTurnPwm, rightTurnPwm);
}

class ChassisTelemetry {
  const ChassisTelemetry({
    this.voltage,
    this.voltageMin,
    this.voltageLow,
    this.voltageMax,
    this.leftRpm,
    this.rightRpm,
    this.bumper,
    this.robotType,
    this.features = const <String, bool>{},
    this.lastUpdatedAt,
  });

  final double? voltage;
  final double? voltageMin;
  final double? voltageLow;
  final double? voltageMax;
  final double? leftRpm;
  final double? rightRpm;
  final String? bumper;
  final String? robotType;
  final Map<String, bool> features;
  final DateTime? lastUpdatedAt;

  ChassisTelemetry copyWith({
    double? voltage,
    double? voltageMin,
    double? voltageLow,
    double? voltageMax,
    double? leftRpm,
    double? rightRpm,
    String? bumper,
    bool clearBumper = false,
    String? robotType,
    Map<String, bool>? features,
    DateTime? lastUpdatedAt,
  }) => ChassisTelemetry(
    voltage: voltage ?? this.voltage,
    voltageMin: voltageMin ?? this.voltageMin,
    voltageLow: voltageLow ?? this.voltageLow,
    voltageMax: voltageMax ?? this.voltageMax,
    leftRpm: leftRpm ?? this.leftRpm,
    rightRpm: rightRpm ?? this.rightRpm,
    bumper: clearBumper ? null : (bumper ?? this.bumper),
    robotType: robotType ?? this.robotType,
    features: features ?? this.features,
    lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
  );
}

class MotorCommand {
  const MotorCommand({
    required this.leftPwm,
    required this.rightPwm,
    required this.owner,
    this.label = '',
  });

  final int leftPwm;
  final int rightPwm;
  final ControlOwner owner;
  final String label;

  double get leftNormalized => leftPwm / OpenBotProtocol.maxPwm;
  double get rightNormalized => rightPwm / OpenBotProtocol.maxPwm;
  bool get isStop => leftPwm == 0 && rightPwm == 0;

  String get wireFrame => OpenBotProtocol.encodeControlPwm(leftPwm, rightPwm);

  static const MotorCommand zero = MotorCommand(
    leftPwm: 0,
    rightPwm: 0,
    owner: ControlOwner.none,
    label: 'Stop',
  );
}

class BleDeviceCandidate {
  const BleDeviceCandidate({
    required this.id,
    required this.name,
    required this.rssi,
    required this.isLikelyOpenBot,
    required this.rawDevice,
  });

  final String id;
  final String name;
  final int rssi;
  final bool isLikelyOpenBot;
  final Object rawDevice;
}
