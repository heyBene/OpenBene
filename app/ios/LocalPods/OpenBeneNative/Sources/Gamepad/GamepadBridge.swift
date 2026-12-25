import Flutter
import Foundation
import GameController

/// Physical gamepad bridge on iOS using GameController (`GCController`),
/// emitting the exact same `axes` / `button` / `connection` events as Android.
public final class GamepadBridge: NSObject, FlutterStreamHandler {
    public static let methodChannelName = "io.openbene.app/gamepad/methods"
    public static let eventChannelName = "io.openbene.app/gamepad/events"

    private var eventSink: FlutterEventSink?
    private var observers: [NSObjectProtocol] = []

    public func register(with registrar: FlutterPluginRegistrar) {
        let methodChannel = FlutterMethodChannel(
            name: Self.methodChannelName,
            binaryMessenger: registrar.messenger()
        )
        methodChannel.setMethodCallHandler { [weak self] call, result in
            guard let self else { return }
            switch call.method {
            case "hasConnectedController":
                result(!GCController.controllers().isEmpty)
            case "connectedControllerNames":
                result(GCController.controllers().map { $0.vendorName ?? "Controller" })
            default:
                result(FlutterMethodNotImplemented)
            }
        }
        let eventChannel = FlutterEventChannel(
            name: Self.eventChannelName,
            binaryMessenger: registrar.messenger()
        )
        eventChannel.setStreamHandler(self)
        startObserving()
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        GCController.controllers().forEach { attachHandlers(to: $0) }
        emitConnectionState()
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    private func startObserving() {
        let center = NotificationCenter.default
        observers.append(
            center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
                if let controller = note.object as? GCController {
                    self?.attachHandlers(to: controller)
                }
                self?.emitConnectionState()
            }
        )
        observers.append(
            center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
                self?.emitConnectionState()
            }
        )
        GCController.controllers().forEach { attachHandlers(to: $0) }
    }

    private func attachHandlers(to controller: GCController) {
        if let pad = controller.extendedGamepad {
            pad.valueChangedHandler = { [weak self] gamepad, element in
                self?.handleExtendedGamepad(gamepad, element: element)
            }
        }
    }

    private func handleExtendedGamepad(_ pad: GCExtendedGamepad, element: GCControllerElement) {
        if element === pad.buttonA {
            emitButton("a", pressed: pad.buttonA.isPressed)
        } else if element === pad.buttonB {
            emitButton("b", pressed: pad.buttonB.isPressed)
        } else if element === pad.buttonX {
            emitButton("x", pressed: pad.buttonX.isPressed)
        } else if element === pad.buttonY {
            emitButton("y", pressed: pad.buttonY.isPressed)
        } else if element === pad.leftShoulder {
            emitButton("l1", pressed: pad.leftShoulder.isPressed)
        } else if element === pad.rightShoulder {
            emitButton("r1", pressed: pad.rightShoulder.isPressed)
        } else if element === pad.dpad {
            emitButton("dpad_up", pressed: pad.dpad.up.isPressed)
            emitButton("dpad_down", pressed: pad.dpad.down.isPressed)
            emitButton("dpad_left", pressed: pad.dpad.left.isPressed)
            emitButton("dpad_right", pressed: pad.dpad.right.isPressed)
        }

        emit([
            "event": "axes",
            "timestampMs": Int64(Date().timeIntervalSince1970 * 1000),
            "axes": [
                "lx": Double(pad.leftThumbstick.xAxis.value),
                "ly": Double(-pad.leftThumbstick.yAxis.value),
                "rx": Double(pad.rightThumbstick.xAxis.value),
                "ry": Double(-pad.rightThumbstick.yAxis.value),
                "lt": Double(pad.leftTrigger.value),
                "rt": Double(pad.rightTrigger.value),
                "hatX": Double(pad.dpad.xAxis.value),
                "hatY": Double(-pad.dpad.yAxis.value),
            ],
        ])
    }

    private func emitButton(_ name: String, pressed: Bool) {
        emit([
            "event": "button",
            "button": name,
            "pressed": pressed,
        ])
    }

    private func emitConnectionState() {
        let controllers = GCController.controllers()
        emit([
            "event": "connection",
            "connected": !controllers.isEmpty,
            "names": controllers.map { $0.vendorName ?? "Controller" },
        ])
    }

    private func emit(_ payload: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(payload)
        }
    }
}
