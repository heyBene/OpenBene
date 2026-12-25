import 'dart:convert';
import 'dart:typed_data';

/// OpenBot chassis wire protocol helpers.
///
/// Matches ESP32/Arduino OpenBot firmware:
/// - `c<left>,<right>\n` where left/right are PWM integers in [-255, 255]
/// - `h<intervalMs>\n` heartbeat
/// - `f\n` request robot type and feature capabilities
/// - `v<intervalMs>\n` voltage reporting interval
/// - `w<intervalMs>\n` wheel RPM reporting interval
///
/// Sonar polling (`s<ms>`) is intentionally omitted because sonar readings on
/// OpenBot 520 hardware are inaccurate and sonar safety protection is disabled.
class OpenBotProtocol {
  OpenBotProtocol._();

  static const String serviceUuid = '61653dc3-4021-4d1e-ba83-8b4eec61d613';
  static const String rxUuid = '06386c14-86ea-4d71-811c-48f97c58f8c9';
  static const String txUuid = '9bf1103b-834c-47cf-b149-c9e4bcf778a7';

  static const String hm10ServiceSuffix = 'ffe0';
  static const String hm10CharSuffix = 'ffe1';

  static const int maxPwm = 255;
  static const int bleChunkBytes = 20;

  static int clampPwm(int value) => value.clamp(-maxPwm, maxPwm);

  static int normalizedToPwm(double value) {
    if (!value.isFinite) return 0;
    return (value.clamp(-1.0, 1.0) * maxPwm).round();
  }

  static String encodeControlPwm(int left, int right) =>
      'c${clampPwm(left)},${clampPwm(right)}';

  static String encodeControlNormalized(double left, double right) =>
      encodeControlPwm(normalizedToPwm(left), normalizedToPwm(right));

  static String encodeHeartbeat(int intervalMs) => 'h$intervalMs';

  static String encodeVoltageInterval(int intervalMs) => 'v$intervalMs';

  static String encodeWheelInterval(int intervalMs) => 'w$intervalMs';

  static const String commandFeatures = 'f';

  /// Initial setup commands sent after connecting to a chassis.
  /// Intentionally excludes `s<ms>` (sonar).
  static List<String> initialSetupCommands({
    int voltageMs = 500,
    int wheelMs = 500,
  }) => <String>[
    commandFeatures,
    encodeVoltageInterval(voltageMs),
    encodeWheelInterval(wheelMs),
  ];

  /// Splits `<command>\n` into UTF-8 chunks of at most [bleChunkBytes] bytes.
  static List<Uint8List> bleChunks(String command) {
    final normalized = command.endsWith('\n') ? command : '$command\n';
    final bytes = utf8.encode(normalized);
    final chunks = <Uint8List>[];
    for (var i = 0; i < bytes.length; i += bleChunkBytes) {
      final end = (i + bleChunkBytes < bytes.length)
          ? i + bleChunkBytes
          : bytes.length;
      chunks.add(Uint8List.fromList(bytes.sublist(i, end)));
    }
    return chunks;
  }

  static OpenBotIncomingMessage parseLine(String raw) {
    final line = raw.replaceAll('\u0000', '').trim();
    if (line.isEmpty) return const OpenBotUnknownMessage('');

    final header = line[0];
    final body = line.length > 1 ? line.substring(1) : '';

    switch (header) {
      case 'f':
        return _parseFeatures(body);
      case 'v':
        if (body.startsWith('min:')) {
          final v = double.tryParse(body.substring(4));
          return v != null
              ? OpenBotVoltageLimitMessage('min', v)
              : OpenBotUnknownMessage(line);
        }
        if (body.startsWith('low:')) {
          final v = double.tryParse(body.substring(4));
          return v != null
              ? OpenBotVoltageLimitMessage('low', v)
              : OpenBotUnknownMessage(line);
        }
        if (body.startsWith('max:')) {
          final v = double.tryParse(body.substring(4));
          return v != null
              ? OpenBotVoltageLimitMessage('max', v)
              : OpenBotUnknownMessage(line);
        }
        final voltage = double.tryParse(body);
        return voltage != null
            ? OpenBotVoltageMessage(voltage)
            : OpenBotUnknownMessage(line);
      case 'w':
        final parts = body.split(',');
        if (parts.length >= 2) {
          final left = double.tryParse(parts[0].trim());
          final right = double.tryParse(parts[1].trim());
          if (left != null && right != null) {
            return OpenBotWheelMessage(left, right);
          }
        }
        return OpenBotUnknownMessage(line);
      case 'b':
        return OpenBotBumperMessage(body.isEmpty ? 'bumper' : body);
      case 'r':
        return const OpenBotReadyMessage();
      case 's':
        // Sonar readings are intentionally ignored in this consolidated app.
        return const OpenBotIgnoredMessage('sonar');
      default:
        return OpenBotUnknownMessage(line);
    }
  }

  static OpenBotFeaturesMessage _parseFeatures(String body) {
    final normalized = body.startsWith(':') ? body.substring(1) : body;
    final parts = normalized.split(':').where((p) => p.isNotEmpty).toList();
    final robotType = parts.isNotEmpty ? parts.first : 'unknown';
    final flags = parts.length > 1 ? parts.sublist(1) : const <String>[];
    return OpenBotFeaturesMessage(
      robotType: robotType,
      capabilities: <String, bool>{
        'voltage': flags.contains('v'),
        'indicators': flags.contains('i'),
        'bumper': flags.contains('b'),
        'wheel_front': flags.contains('wf'),
        'wheel_back': flags.contains('wb'),
        'wheel_middle': flags.contains('wm'),
        'leds_front': flags.contains('lf'),
        'leds_back': flags.contains('lb'),
        'leds_status': flags.contains('ls'),
      },
    );
  }
}

sealed class OpenBotIncomingMessage {
  const OpenBotIncomingMessage();
}

final class OpenBotVoltageMessage extends OpenBotIncomingMessage {
  const OpenBotVoltageMessage(this.voltage);
  final double voltage;
}

final class OpenBotVoltageLimitMessage extends OpenBotIncomingMessage {
  const OpenBotVoltageLimitMessage(this.kind, this.value);
  final String kind;
  final double value;
}

final class OpenBotWheelMessage extends OpenBotIncomingMessage {
  const OpenBotWheelMessage(this.leftRpm, this.rightRpm);
  final double leftRpm;
  final double rightRpm;
}

final class OpenBotBumperMessage extends OpenBotIncomingMessage {
  const OpenBotBumperMessage(this.id);
  final String id;
}

final class OpenBotFeaturesMessage extends OpenBotIncomingMessage {
  const OpenBotFeaturesMessage({
    required this.robotType,
    required this.capabilities,
  });
  final String robotType;
  final Map<String, bool> capabilities;
}

final class OpenBotReadyMessage extends OpenBotIncomingMessage {
  const OpenBotReadyMessage();
}

final class OpenBotIgnoredMessage extends OpenBotIncomingMessage {
  const OpenBotIgnoredMessage(this.reason);
  final String reason;
}

final class OpenBotUnknownMessage extends OpenBotIncomingMessage {
  const OpenBotUnknownMessage(this.raw);
  final String raw;
}
