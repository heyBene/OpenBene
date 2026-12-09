import Foundation
import OpenBotNavKit

/// What the detector is asked to look for. YOLO11n is trained on COCO, whose
/// label strings for these three classes are exactly the raw values below.
enum TargetClass: String, CaseIterable, Identifiable {
    case person
    case dog
    case cat

    var id: String { rawValue }

    var label: String {
        switch self {
        case .person: return "人"
        case .dog: return "狗"
        case .cat: return "猫"
        }
    }

    var symbol: String {
        switch self {
        case .person: return "figure.walk"
        case .dog: return "pawprint"
        case .cat: return "pawprint"
        }
    }
}

/// Only what a shoot actually needs to change. Everything is persisted so a
/// rebooted phone comes back with the same target and wheel power.
struct FollowCamSettings: Equatable {
    var target: TargetClass = .person
    var drivePwm: Int = 160
    var turnPwm: Int = 160
    var stopDistanceM: Double = 1.0
    var mirrorSteering: Bool = false
    var confidence: Double = 0.35

    var pwm: NavigationPwmSettings {
        NavigationPwmSettings(drivePwm: drivePwm, leftTurnPwm: turnPwm, rightTurnPwm: turnPwm)
    }

    private enum Key {
        static let target = "followcam.target.v1"
        static let drivePwm = "followcam.drivePwm.v1"
        static let turnPwm = "followcam.turnPwm.v1"
        static let stopDistance = "followcam.stopDistance.v1"
        static let mirror = "followcam.mirror.v1"
        static let confidence = "followcam.confidence.v1"
    }

    static func load() -> FollowCamSettings {
        let defaults = UserDefaults.standard
        var value = FollowCamSettings()
        if let raw = defaults.string(forKey: Key.target), let target = TargetClass(rawValue: raw) {
            value.target = target
        }
        if defaults.object(forKey: Key.drivePwm) != nil {
            value.drivePwm = min(255, max(0, defaults.integer(forKey: Key.drivePwm)))
        }
        if defaults.object(forKey: Key.turnPwm) != nil {
            value.turnPwm = min(255, max(0, defaults.integer(forKey: Key.turnPwm)))
        }
        if defaults.object(forKey: Key.stopDistance) != nil {
            let distance = defaults.double(forKey: Key.stopDistance)
            if distance.isFinite, (0.5...2.0).contains(distance) { value.stopDistanceM = distance }
        }
        if defaults.object(forKey: Key.mirror) != nil {
            value.mirrorSteering = defaults.bool(forKey: Key.mirror)
        }
        if defaults.object(forKey: Key.confidence) != nil {
            let confidence = defaults.double(forKey: Key.confidence)
            if confidence.isFinite, (0.1...0.9).contains(confidence) { value.confidence = confidence }
        }
        return value
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(target.rawValue, forKey: Key.target)
        defaults.set(drivePwm, forKey: Key.drivePwm)
        defaults.set(turnPwm, forKey: Key.turnPwm)
        defaults.set(stopDistanceM, forKey: Key.stopDistance)
        defaults.set(mirrorSteering, forKey: Key.mirror)
        defaults.set(confidence, forKey: Key.confidence)
    }
}
