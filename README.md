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
  <a href="demos/README.md"><strong>Demos</strong></a> ·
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
Run commands and platform notes for all of them are in **[demos/README.md](demos/README.md)**.

| Demo | What you get | Platform | Code |
| --- | --- | --- | --- |
| Gamepad drive | Gamepad paired to the phone, manual driving, first-person view | Android / iOS (official app) | [guide](demos/01-gamepad/3-docs/README.md) |
| Phone control app | Connect, stream video and read sensors from a phone | Flutter | [demos/02-mobile-control/2-app/](demos/02-mobile-control/2-app/README.md) |
| Robot-side app | Drive / Auto / Track modes with HUD and recording | Flutter | [demos/03-robot-app/2-app/](demos/03-robot-app/2-app/README.md) |
| Clean follow cam | Full-screen follow for person / dog / cat, no box, no HUD | iOS 16+ | [demos/04-follow-cam/2-app/](demos/04-follow-cam/2-app/README.md) |
| Zenoh capture | Phone RGB and depth to a PC console, recorded as MCAP | Android / iOS + PC | [demos/05-zenoh-capture/2-app/android/](demos/05-zenoh-capture/2-app/android/README.md), [demos/05-zenoh-capture/2-app/ios/](demos/05-zenoh-capture/2-app/ios/README.md) |
| AR indoor navigation | Map planning, node-chain replay, ARKit anchors | Android / iOS | [demos/06-indoor-nav/2-app/](demos/06-indoor-nav/2-app/README.md) |
| Voice control (paused) | PC-side voice-to-command prototype, recognition not wired yet | Python | [demos/07-voice-control/2-app/](demos/07-voice-control/2-app/README.md) |

Chinese walkthroughs for every app: [docs/guides/](docs/guides/).

## App Showcase

<p align="center">
  <img alt="OpenBene app showcase" src="docs/showcase/robot_app-showcase.svg" width="100%">
</p>

This preview shows the imported robot app now living in `demos/03-robot-app/2-app/`:

- connection state and `Server Address`
- live `Camera Preview`
- `Sensor Data` with `Frames Sent`, `Sensor Updates`, `Battery Level`, `Accelerometer`, and `Gyroscope`
- WebSocket, UDP auto-discovery, and BLE / USB control paths

## Indoor Navigation (AR)

`demos/06-indoor-nav/2-app/` holds three phone-side demos that drive an OpenBot chassis to a fixed
indoor destination. All of them share one floor map, one set of printable markers and the
same BLE protocol, and only differ in how they locate the phone.

| Variant | Path | How it navigates | Stack |
| --- | --- | --- | --- |
| Map-driven | `demos/06-indoor-nav/2-app/android/` | Imports a floor-map JSON, picks a room, plans with Dijkstra, corrects drift on every anchor sighting | Kotlin, ARCore, ML Kit |
| Node chain | `demos/06-indoor-nav/2-app/android-arindoornav/` | Records a node chain on site, then replays it; single anchor plus VIO, no map | Kotlin, ARCore, Flutter shell |
| iOS | `demos/06-indoor-nav/2-app/ios/` | Same map format and route planning, ARKit image anchors, plus a follow mode | Swift, ARKit, OpenBotNavKit |

Shared assets live in `demos/06-indoor-nav/2-app/shared/`: the demo floor map, four printable 200 mm
markers, and `navcore`, a Python reference implementation of routing, pose estimation,
the execution state machine, following and simulation.

Start with [demos/06-indoor-nav/2-app/README.md](demos/06-indoor-nav/2-app/README.md) for the map format,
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
| Android SDK and probe app | `demos/05-zenoh-capture/2-app/android/` | Kotlin, official `zenoh-kotlin-android` 1.10.2 JNI, Android 11+ |
| iOS SDK and demo app | `demos/05-zenoh-capture/2-app/ios/` | Swift Package and SwiftUI, `zenoh-pico` 1.1.0, iOS 16+ |
| PC console | `demos/05-zenoh-capture/2-app/ios/pc` | Python 3.10+, `eclipse-zenoh`, MCAP |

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
demos/05-zenoh-capture/2-app/ios\scripts\run-pc.cmd
```

```bash
python demos/05-zenoh-capture/2-app/ios/scripts/run_pc.py
```

The console serves <http://127.0.0.1:8080/> and shows:

- a live RGB preview streamed at the arrival rate, with depth and confidence planes beside it
- `FPS`, `MB/s`, received frames and `frame_id` gaps, so link quality is visible at a glance
- `W A S D` to drive, `Q E` to arc, `Space` to stop; the on-screen pad and the speed / turn sliders do the same
- `Start` / `Stop` recording, writing MCAP plus a `*.mcap.meta.json` summary into `demos/05-zenoh-capture/2-app/ios/runs`

To ship this inside the Flutter app, wrap the native transports behind a platform
channel: `MethodChannel` for commands and `EventChannel` for frames.

## Start Here

- PC-side Python control: [openbene_sdk/README.md](openbene_sdk/README.md)
- Mobile app UI: [demos/02-mobile-control/2-app/README.md](demos/02-mobile-control/2-app/README.md)
- Imported robot app: [demos/03-robot-app/2-app/README.md](demos/03-robot-app/2-app/README.md)
- AR indoor navigation: [demos/06-indoor-nav/2-app/README.md](demos/06-indoor-nav/2-app/README.md)
- Beginner walkthrough from unboxing to gamepad driving (Chinese, with photos): [demos/01-gamepad/3-docs/README.md](demos/01-gamepad/3-docs/README.md)
- All app guides (AI reading versions): [docs/guides/README.md](docs/guides/README.md)
- Repo map and migration boundaries: [docs/architecture.md](docs/architecture.md)

## Workspace Areas

- Mainline public surfaces: `openbene_sdk/`, `demos/`, `openbot/`, `docs/`
- Demo area: `demos/` holds one folder per demo, each with setup, app, docs and video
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

If you are working from source, the existing Flutter app lives in `demos/02-mobile-control/2-app/`, and the imported robot app lives in `demos/03-robot-app/2-app/`.

If an Android build is included for your release, start here:

- [demos/02-mobile-control/2-app/releases/README.md](demos/02-mobile-control/2-app/releases/README.md)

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
- demos/                   # One folder per demo
  - 01-gamepad/            #   Official app, gamepad driving
  - 02-mobile-control/     #   Phone bridge for the Python SDK
  - 03-robot-app/          #   Robot / controller Flutter app
  - 04-follow-cam/         #   Clean follow cam for filming (iOS)
  - 05-zenoh-capture/      #   Zenoh transport: Android, iOS, PC console
  - 06-indoor-nav/         #   AR indoor navigation demos
  - 07-voice-control/      #   Voice control prototype (paused)
                           # Each demo: 1-setup / 2-app / 3-docs / 4-video
- docs/                    # Repository-level documentation and runbooks
```

## Documentation

- [docs/architecture.md](docs/architecture.md) - Canonical architecture and newcomer map
- [demos/README.md](demos/README.md) - Runnable demos with launch commands and platform notes
- [openbene_sdk/README.md](openbene_sdk/README.md) - SDK documentation
- [demos/03-robot-app/2-app/README.md](demos/03-robot-app/2-app/README.md) - Imported robot app documentation
- [demos/02-mobile-control/2-app/releases/README.md](demos/02-mobile-control/2-app/releases/README.md) - Android build and release notes
- [docs/WINDOWS_BLE_CONTROL_RUNBOOK.md](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md) - Windows BLE control workflow
- [docs/OPENBENE_SCOPE.md](docs/OPENBENE_SCOPE.md) - Public scope boundary
- [docs/MOBILITY_SYNC_RULES.md](docs/MOBILITY_SYNC_RULES.md) - Rules for promoting internal mobility work into public OpenBene
- [demos/05-zenoh-capture/2-app/android/README.md](demos/05-zenoh-capture/2-app/android/README.md) - Android Zenoh SDK, probe app and Windows console launcher
- [demos/05-zenoh-capture/2-app/ios/README.md](demos/05-zenoh-capture/2-app/ios/README.md) - iOS Zenoh SDK, demo app and PC console
- [docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md](docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md) - Why Zenoh, the tradeoffs and the migration plan
- [demos/06-indoor-nav/2-app/README.md](demos/06-indoor-nav/2-app/README.md) - AR indoor navigation demos for Android and iOS
- [demos/04-follow-cam/2-app/README.md](demos/04-follow-cam/2-app/README.md) - Clean full-screen follow app (person / dog / cat) for filming
- [demos/01-gamepad/3-docs/README.md](demos/01-gamepad/3-docs/README.md) - Six illustrated steps from unboxing to gamepad driving (Chinese)
- [docs/guides/](docs/guides/) - Guides for every app and demo, AI reading versions (Chinese)
- [docs/showcase/video-shooting-plan.zh-CN.md](docs/showcase/video-shooting-plan.zh-CN.md) - Shot-by-shot plan for the four showcase videos (Chinese)
- [demos/07-voice-control/2-app/README.md](demos/07-voice-control/2-app/README.md) - Standalone PC-side voice control project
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
