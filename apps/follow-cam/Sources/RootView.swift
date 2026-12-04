import ARKit
import SwiftUI

/// One screen. The camera fills the display; a tap brings up a slim strip and
/// it disappears again by itself. No detection box, no telemetry readout.
struct RootView: View {
    @StateObject private var session = FollowSession()
    @State private var showSettings = false

    var body: some View {
        ZStack(alignment: .bottom) {
            CameraSurface(session: session)
                .ignoresSafeArea()

            Color.white.opacity(0.001)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { session.toggleControls() }

            if let count = session.countdown {
                Text("\(count)")
                    .font(.system(size: 132, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(radius: 18)
                    .allowsHitTesting(false)
            }

            if session.controlsVisible {
                VStack(spacing: 10) {
                    if !session.statusText.isEmpty {
                        Text(session.statusText)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.35), in: Capsule())
                    }
                    ControlsStrip(session: session, showSettings: $showSettings)
                }
                .padding(.bottom, 16)
            }
        }
        .onAppear { session.prepare() }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(session: session)
        }
    }
}

struct CameraSurface: UIViewRepresentable {
    let session: FollowSession

    func makeUIView(context: Context) -> ARSCNView {
        session.sceneView
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

struct ControlsStrip: View {
    @ObservedObject var session: FollowSession
    @Binding var showSettings: Bool

    var body: some View {
        HStack(spacing: 10) {
            ForEach(TargetClass.allCases) { target in
                Button {
                    session.setTarget(target)
                } label: {
                    Label(target.label, systemImage: target.symbol)
                }
                .buttonStyle(PillButtonStyle(active: session.settings.target == target, tint: .white))
            }

            Button {
                if session.following || session.pending {
                    session.stopFollowing()
                } else {
                    session.startFollowing()
                }
            } label: {
                Label(session.following ? "停止" : (session.pending ? "取消" : "开始"),
                      systemImage: session.following ? "stop.fill" : "play.fill")
            }
            .buttonStyle(PillButtonStyle(active: session.following, tint: Color(red: 1, green: 0.35, blue: 0.32)))

            Button {
                session.reconnect()
                session.showControls()
            } label: {
                Label(session.connected ? session.robotName : "连接", systemImage: session.connected ? "dot.radiowaves.left.and.right" : "bolt.horizontal.circle")
            }
            .buttonStyle(PillButtonStyle(active: session.connected, tint: Color(red: 0.55, green: 0.95, blue: 0.65)))

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(PillButtonStyle(active: false, tint: .white))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial, in: Capsule())
    }
}

struct PillButtonStyle: ButtonStyle {
    var active: Bool
    var tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .foregroundStyle(active ? Color.black : Color.white.opacity(0.92))
            .background(active ? tint : Color.white.opacity(0.12), in: Capsule())
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

struct SettingsSheet: View {
    @ObservedObject var session: FollowSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("速度") {
                    Stepper("前进 PWM  \(session.settings.drivePwm)", value: $session.settings.drivePwm, in: 40...255, step: 10)
                    Stepper("转向 PWM  \(session.settings.turnPwm)", value: $session.settings.turnPwm, in: 40...255, step: 10)
                }
                Section("跟随") {
                    Stepper("保持距离  \(session.settings.stopDistanceM, specifier: "%.1f") m",
                            value: $session.settings.stopDistanceM, in: 0.6...1.6, step: 0.1)
                    Stepper("置信度  \(session.settings.confidence, specifier: "%.2f")",
                            value: $session.settings.confidence, in: 0.15...0.8, step: 0.05)
                    Toggle("左右反向", isOn: $session.settings.mirrorSteering)
                }
                Section("设备") {
                    LabeledContent("模型", value: session.modelText)
                    LabeledContent("深度测距", value: session.depthSupported ? "可用（LiDAR）" : "不可用")
                    LabeledContent("底盘", value: session.robotName)
                    Text("改了速度或距离会先停车，需要重新点「开始」。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("跟随设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onChange(of: session.settings) { _ in
                session.applySettings()
            }
        }
    }
}
