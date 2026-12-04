# OpenBene

<p align="center">
  <img alt="Python Version" src="https://img.shields.io/badge/python-3.8%2B-blue">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-green">
  <a href="https://github.com/HeyBene/OpenBene/discussions">
    <img alt="GitHub Discussions" src="https://img.shields.io/github/discussions/HeyBene/OpenBene">
  </a>
</p>

<p align="center"><strong>Languages:</strong> English | <a href="README.zh-CN.md">Simplified Chinese</a></p>

<p align="center">
  <a href="docs/demos.md"><strong>Demos</strong></a> ·
  <a href="docs/guides/">Guides</a> ·
  <a href="docs/showcase/video-shooting-plan.zh-CN.md">Showcase plan</a>
</p>

<p align="center"><strong>Phone as Body, PC as Brain</strong> - a public platform-layer toolkit for OpenBot-style robots.</p>

> Scope note:
> `OpenBene` is the public platform-layer repository.
> ROS2, mapping, localization, and other internal mobility work are promoted here selectively after cleanup.
> See [docs/OPENBENE_SCOPE.md](docs/OPENBENE_SCOPE.md) for the boundary.

## Overview

OpenBene focuses on reusable platform capabilities:

- Python SDK for robot control
- Phone app workflows for OpenBot-style robots
- WebSocket connectivity and discovery
- Video, sensor, and recording support
- BLE manual-control utilities for ESP32/OpenBot workflows
- Zenoh transport preview: Android and iOS SDKs plus a PC console for high-rate frames
- AR indoor navigation demos for Android and iOS
- Firmware baseline for the OpenBot chassis

## Demos

Jump straight into something that runs. Each entry links to the code and a walkthrough.
Run commands and platform notes for all of them are in **[docs/demos.md](docs/demos.md)**.

| Demo | What you get | Platform | Code |
| --- | --- | --- | --- |
| Gamepad drive | Gamepad paired to the phone, manual driving, first-person view | Android APK | [guide](docs/guides/openbot-app-beginner-guide.zh-CN.md) |
| Phone control app | Connect, stream video and read sensors from a phone | Flutter | [apps/mobile-control/](apps/mobile-control/README.md) |
| Robot-side app | Drive / Auto / Track modes with HUD and recording | Flutter | [apps/robot-app/](apps/robot-app/README.md) |
| Clean follow cam | Full-screen follow for person / dog / cat, no box, no HUD | iOS 16+ | [apps/follow-cam/](apps/follow-cam/README.md) |
| Zenoh capture | Phone RGB and depth to a PC console, recorded as MCAP | Android / iOS + PC | [apps/zenoh-android/](apps/zenoh-android/README.md), [apps/zenoh-ios/](apps/zenoh-ios/README.md) |
| AR indoor navigation | Map planning, node-chain replay, ARKit anchors | Android / iOS | [apps/indoor-nav/](apps/indoor-nav/README.md) |
| Voice control (paused) | PC-side voice-to-command prototype, recognition not wired yet | Python | [apps/voice-control/](apps/voice-control/README.md) |

Chinese walkthroughs for every app: [docs/guides/](docs/guides/).

## App Showcase

<p align="center">
  <img alt="OpenBene app showcase" src="docs/showcase/robot_app-showcase.svg" width="100%">
</p>

This preview shows the imported robot app now living in `apps/robot-app/`:

- connection state and `Server Address`
- live `Camera Preview`
- `Sensor Data` with `Frames Sent`, `Sensor Updates`, `Battery Level`, `Accelerometer`, and `Gyroscope`
- WebSocket, UDP auto-discovery, and BLE / USB control paths

## Indoor Navigation (AR)

`apps/indoor-nav/` holds three phone-side demos that drive an OpenBot chassis to a fixed
indoor destination. All of them share one floor map, one set of printable markers and the
same BLE protocol, and only differ in how they locate the phone.

| Variant | Path | How it navigates | Stack |
| --- | --- | --- | --- |
| Map-driven | `apps/indoor-nav/android/` | Imports a floor-map JSON, picks a room, plans with Dijkstra, corrects drift on every anchor sighting | Kotlin, ARCore, ML Kit |
| Node chain | `apps/indoor-nav/android-arindoornav/` | Records a node chain on site, then replays it; single anchor plus VIO, no map | Kotlin, ARCore, Flutter shell |
| iOS | `apps/indoor-nav/ios/` | Same map format and route planning, ARKit image anchors, plus a follow mode | Swift, ARKit, OpenBotNavKit |

Shared assets live in `apps/indoor-nav/shared/`: the demo floor map, four printable 200 mm
markers, and `navcore`, a Python reference implementation of routing, pose estimation,
the execution state machine, following and simulation.

Start with [apps/indoor-nav/README.md](apps/indoor-nav/README.md) for the map format,
anchor conventions and per-platform build notes.

## Zenoh Transport (preview)

A second data plane for high-rate robot traffic. The WebSocket path above stays in
place; Zenoh carries synchronized RGB, depth, confidence, pose and metadata in one
message and records the whole session to MCAP.

<p align="center">
  <img alt="OpenBene Zenoh console" src="docs/showcase/zenoh-console.svg" width="100%">
</p>

| Piece | Location | Stack |
| --- | --- | --- |
| Android SDK and probe app | `apps/zenoh-android/` | Kotlin, official `zenoh-kotlin-android` 1.10.2 JNI, Android 11+ |
| iOS SDK and demo app | `apps/zenoh-ios/` | Swift Package and SwiftUI, `zenoh-pico` 1.1.0, iOS 16+ |
| PC console | `apps/zenoh-ios/pc` | Python 3.10+, `eclipse-zenoh`, MCAP |

Both SDKs use the same keys and the same binary frames, so a single console serves
an Android phone and an iPhone at the same time:

```text
openbene/{robot}/cmd        PC -> phone   drive / stop
openbene/{robot}/status     phone -> PC   presence, 2 s heartbeat
openbene/{robot}/sensors    phone -> PC   accelerometer, gyroscope, battery
openbene/{robot}/telemetry  phone -> PC   voltage, wheel RPM, sonar
openbene/{robot}/video      phone -> PC   ZFRM: 20-byte header + JPEG
openbene/{robot}/frame      phone -> PC   ZPKD: RGB + depth + confidence + pose + metadata
openbene/{robot}/session    phone -> PC   recording start / stop
```

Start the phone side by installing the probe app, then point it at the PC address
the console prints (for example `10.160.3.246:7447`). Start the PC side with one
command, which launches the router, the console and the preview page:

```powershell
apps/zenoh-ios\scripts\run-pc.cmd
```

```bash
python apps/zenoh-ios/scripts/run_pc.py
```

The console serves <http://127.0.0.1:8080/> and shows:

- a live RGB preview streamed at the arrival rate, with depth and confidence planes beside it
- `FPS`, `MB/s`, received frames and `frame_id` gaps, so link quality is visible at a glance
- `W A S D` to drive, `Q E` to arc, `Space` to stop; the on-screen pad and the speed / turn sliders do the same
- `Start` / `Stop` recording, writing MCAP plus a `*.mcap.meta.json` summary into `apps/zenoh-ios/runs`

To ship this inside the Flutter app, wrap the native transports behind a platform
channel: `MethodChannel` for commands and `EventChannel` for frames.

## Start Here

- PC-side Python control: [openbene_sdk/README.md](openbene_sdk/README.md)
- Mobile app UI: [apps/mobile-control/README.md](apps/mobile-control/README.md)
- Imported robot app: [apps/robot-app/README.md](apps/robot-app/README.md)
- AR indoor navigation: [apps/indoor-nav/README.md](apps/indoor-nav/README.md)
- Beginner guide to the OpenBot app (AI reading version, Chinese): [docs/guides/openbot-app-beginner-guide.zh-CN.md](docs/guides/openbot-app-beginner-guide.zh-CN.md)
- All app guides (AI reading versions): [docs/guides/README.md](docs/guides/README.md)
- Repo map and migration boundaries: [docs/architecture.md](docs/architecture.md)

## Workspace Areas

- Mainline public surfaces: `openbene_sdk/`, `apps/`, `openbot/`, `docs/`
- App area: `apps/` holds every runnable app and transport prototype (Flutter, Kotlin, Swift)
- Auxiliary local workspaces: `openbene_mobility/`, `openbene_local/`

## Architecture

```text
PC (Python SDK) -> WebSocket -> Phone App -> USB/BLE -> Robot Controller -> Motors
```

## Quick Start

Before you start:

- Python `3.8+`
- phone and PC on the same local network
- the phone app shows `Waiting for PC...`
- the phone app shows a valid `Server Address`

### 1. Prepare the phone app

If you are working from source, the existing Flutter app lives in `apps/mobile-control/`, and the imported robot app lives in `apps/robot-app/`.

If an Android build is included for your release, start here:

- [apps/mobile-control/releases/README.md](apps/mobile-control/releases/README.md)

Important:

- Always use the server address shown inside the app UI.
- On iOS, confirm Local Network permission is enabled for the app.

### 2. Install the Python SDK

```bash
cd openbene_sdk
pip install -e .
```

### 3. Run the full demo

```bash
cd openbene_sdk/examples
python full_demo.py
```

The demo can guide you through:

- manual phone IP connection
- auto-discovery connection
- motion control
- video preview
- sensor reading
- data recording

### 4. Try the basic examples

```bash
python basic_control.py
python interactive_control.py
python video_display.py
python video_recording_demo.py
python data_collection.py
python test_udp_discovery.py
python diagnose.py <phone_ip>
```

For Windows BLE manual control to ESP32/OpenBot firmware:

- [docs/WINDOWS_BLE_CONTROL_RUNBOOK.md](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md)

### 5. Quick troubleshooting

1. Confirm the phone and PC are on the same subnet.
2. Use the app's displayed `Server Address`; do not guess the IP manually.
3. On Windows, verify the WebSocket port:

```powershell
Test-NetConnection -ComputerName <phone_ip> -Port 8765
```

4. If `PingSucceeded=True` but `TcpTestSucceeded=False`, disable VPN/proxy/TUN and retry.
5. On iOS, check:
   `Settings -> Privacy & Security -> Local Network -> OpenBene = ON`

## Project Structure

```text
OpenBene/
- openbene_sdk/            # PC-side Python SDK
  - src/                   #   core SDK code
  - examples/              #   example scripts
  - tests/                 #   SDK tests
- openbot/                 # Firmware baseline (openbot.ino)
- apps/                    # Every app and transport prototype
  - mobile-control/        #   Flutter mobile app (WebSocket control)
  - robot-app/             #   Robot-side Flutter app
  - follow-cam/            #   Clean landscape follow app for filming (iOS)
  - indoor-nav/            #   AR indoor navigation demos
    - android/             #     Android + ARCore, map planning
    - android-arindoornav/ #     Android node-chain variant
    - ios/                 #     iOS + ARKit, OpenBotNavKit
    - shared/              #     maps, printable markers, navcore reference
    - docs/                #     demo-specific notes
  - zenoh-android/         #   Zenoh transport SDK, Android probe app
  - zenoh-ios/             #   Zenoh transport SDK, iOS demo app, PC console
- docs/                    # Repository-level documentation and runbooks
```

## Documentation

- [docs/architecture.md](docs/architecture.md) - Canonical architecture and newcomer map
- [docs/demos.md](docs/demos.md) - Runnable demos with launch commands and platform notes
- [openbene_sdk/README.md](openbene_sdk/README.md) - SDK documentation
- [apps/robot-app/README.md](apps/robot-app/README.md) - Imported robot app documentation
- [apps/mobile-control/releases/README.md](apps/mobile-control/releases/README.md) - Android build and release notes
- [docs/WINDOWS_BLE_CONTROL_RUNBOOK.md](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md) - Windows BLE control workflow
- [docs/OPENBENE_SCOPE.md](docs/OPENBENE_SCOPE.md) - Public scope boundary
- [docs/MOBILITY_SYNC_RULES.md](docs/MOBILITY_SYNC_RULES.md) - Rules for promoting internal mobility work into public OpenBene
- [apps/zenoh-android/README.md](apps/zenoh-android/README.md) - Android Zenoh SDK, probe app and Windows console launcher
- [apps/zenoh-ios/README.md](apps/zenoh-ios/README.md) - iOS Zenoh SDK, demo app and PC console
- [docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md](docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md) - Why Zenoh, the tradeoffs and the migration plan
- [apps/indoor-nav/README.md](apps/indoor-nav/README.md) - AR indoor navigation demos for Android and iOS
- [apps/follow-cam/README.md](apps/follow-cam/README.md) - Clean full-screen follow app (person / dog / cat) for filming
- [docs/guides/openbot-app-beginner-guide.zh-CN.md](docs/guides/openbot-app-beginner-guide.zh-CN.md) - OpenBot app button-by-button guide, AI reading version (Chinese)
- [docs/guides/](docs/guides/) - Guides for every app and demo, AI reading versions (Chinese)
- [docs/showcase/video-shooting-plan.zh-CN.md](docs/showcase/video-shooting-plan.zh-CN.md) - Shot-by-shot plan for the four showcase videos (Chinese)
- [apps/voice-control/README.md](apps/voice-control/README.md) - Standalone PC-side voice control project
- [docs/product/](docs/product/) - RTR product brief, positioning, and fleet roadmap
- [docs/BRANCH_CONSOLIDATION_PLAN.md](docs/BRANCH_CONSOLIDATION_PLAN.md) - How the branches were merged into one layout
- [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) - Compatibility pointer
- [CHANGELOG.md](CHANGELOG.md) - Changelog

## Contributing

We welcome contributions.

- [Report Bug](https://github.com/HeyBene/OpenBene/issues/new?template=bug_report.yml)
- [Feature Request](https://github.com/HeyBene/OpenBene/issues/new?template=feature_request.yml)
- [Contributing Guide](CONTRIBUTING.md)
- [GitHub Discussions](https://github.com/HeyBene/OpenBene/discussions)

## Acknowledgments

This project builds on:

- [OpenBot](https://github.com/isl-org/OpenBot) - open-source robot platform by Intel ISL

## License

MIT License. See [LICENSE](LICENSE).
