import Flutter
import Foundation

public final class OpenBenePluginRegistrar {
    private static let gamepadBridge = GamepadBridge()
    private static let zenohBridge = ZenohBridge()
    private static let visionArBridge = VisionArBridge()

    public static func register(with registrar: FlutterPluginRegistrar) {
        gamepadBridge.register(with: registrar)
        zenohBridge.register(with: registrar)
        visionArBridge.register(with: registrar)
    }
}
