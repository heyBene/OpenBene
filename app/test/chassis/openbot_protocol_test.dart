import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:openbene_app/core/chassis/ble_chassis_transport.dart';
import 'package:openbene_app/core/chassis/chassis_controller.dart';
import 'package:openbene_app/core/chassis/chassis_models.dart';
import 'package:openbene_app/core/chassis/openbot_protocol.dart';

class _FakeBleTransport extends BleChassisTransport {
  final connController = StreamController<bool>.broadcast();
  final lineController = StreamController<String>.broadcast();
  final devicesController =
      StreamController<List<BleDeviceCandidate>>.broadcast();
  final scanningController = StreamController<bool>.broadcast();
  final List<String> sentCommands = <String>[];

  @override
  Stream<bool> get connectionStream => connController.stream;

  @override
  Stream<String> get lineStream => lineController.stream;

  @override
  Stream<List<BleDeviceCandidate>> get devicesStream =>
      devicesController.stream;

  @override
  Stream<bool> get scanningStream => scanningController.stream;

  @override
  String? get connectedDeviceName => 'FakeOpenBot';

  @override
  Future<void> sendRaw(String command) async {
    sentCommands.add(command);
  }

  @override
  Future<void> stopScan() async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> dispose() async {
    await connController.close();
    await lineController.close();
    await devicesController.close();
    await scanningController.close();
  }
}

void main() {
  group('OpenBotProtocol', () {
    test('encodes PWM control commands clamped to [-255, 255]', () {
      expect(OpenBotProtocol.encodeControlPwm(120, -120), 'c120,-120');
      expect(OpenBotProtocol.encodeControlPwm(999, -999), 'c255,-255');
      expect(OpenBotProtocol.encodeControlNormalized(0.5, -1.5), 'c128,-255');
      expect(
        OpenBotProtocol.encodeControlNormalized(double.nan, 0.2),
        'c0,51',
      );
    });

    test('initial setup excludes sonar polling command', () {
      final commands = OpenBotProtocol.initialSetupCommands();
      expect(commands, contains('f'));
      expect(commands, contains('v500'));
      expect(commands, contains('w500'));
      expect(commands.any((c) => c.startsWith('s')), isFalse);
    });

    test('bleChunks splits UTF-8 payloads at 20 bytes with newline', () {
      final chunks = OpenBotProtocol.bleChunks('c123,-234');
      expect(utf8.decode(chunks.expand((c) => c).toList()), 'c123,-234\n');
      expect(chunks.every((c) => c.length <= 20), isTrue);

      final longChunks = OpenBotProtocol.bleChunks('abcdefghijklmnopqrstuvwxyz');
      expect(longChunks.length, 2);
      expect(longChunks.first.length, 20);
      expect(longChunks.last.length, 7);
    });

    test('parses voltage, wheel, bumper, features and ignores sonar', () {
      final voltage = OpenBotProtocol.parseLine('v11.82');
      expect(voltage, isA<OpenBotVoltageMessage>());
      expect((voltage as OpenBotVoltageMessage).voltage, closeTo(11.82, 1e-6));

      final wheel = OpenBotProtocol.parseLine('w42.5,-18.0');
      expect(wheel, isA<OpenBotWheelMessage>());
      expect((wheel as OpenBotWheelMessage).leftRpm, closeTo(42.5, 1e-6));
      expect(wheel.rightRpm, closeTo(-18.0, 1e-6));

      final bumper = OpenBotProtocol.parseLine('bfront');
      expect(bumper, isA<OpenBotBumperMessage>());
      expect((bumper as OpenBotBumperMessage).id, 'front');

      final features = OpenBotProtocol.parseLine('fRTR_520:v:b:wf:wb:s');
      expect(features, isA<OpenBotFeaturesMessage>());
      final fm = features as OpenBotFeaturesMessage;
      expect(fm.robotType, 'RTR_520');
      expect(fm.capabilities['voltage'], isTrue);
      expect(fm.capabilities['bumper'], isTrue);
      expect(fm.capabilities.containsKey('sonar'), isFalse);

      final sonar = OpenBotProtocol.parseLine('s12');
      expect(sonar, isA<OpenBotIgnoredMessage>());
    });

    test('ChassisPwmConfig round-trips JSON safely', () {
      const config = ChassisPwmConfig(
        drivePwm: 180,
        leftTurnPwm: 145,
        rightTurnPwm: 155,
      );
      final decoded = ChassisPwmConfig.fromJsonString(config.encode());
      expect(decoded, equals(config));
      expect(decoded.isValid, isTrue);
    });
  });

  group('ChassisController bumper warning', () {
    test('stops briefly, never locks drivePwm, and auto-clears warning', () async {
      final ble = _FakeBleTransport();
      final controller = ChassisController(
        ble: ble,
        bumperWarningDuration: const Duration(milliseconds: 60),
      );
      addTearDown(controller.dispose);

      ble.connController.add(true);
      await Future<void>.delayed(Duration.zero);

      controller.drivePwm(ControlOwner.manualDrive, 150, 150);
      expect(controller.lastCommand.leftPwm, 150);

      ble.lineController.add('bfront');
      await Future<void>.delayed(Duration.zero);

      expect(controller.hasBumperWarning, isTrue);
      expect(controller.lastCommand.isStop, isTrue);
      expect(ble.sentCommands.last, 'c0,0');

      // Immediately driving again is NOT locked out.
      controller.drivePwm(ControlOwner.manualDrive, 120, 120);
      expect(controller.lastCommand.leftPwm, 120);
      expect(ble.sentCommands.last, 'c120,120');

      // Warning clears automatically without manual clear.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(controller.hasBumperWarning, isFalse);
      expect(controller.telemetry.bumper, isNull);
    });
  });
}
