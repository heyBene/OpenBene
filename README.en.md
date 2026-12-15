# OpenBene

<p align="center">
  <img alt="Python Version" src="https://img.shields.io/badge/python-3.8%2B-blue">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-green">
  <a href="https://github.com/HeyBene/OpenBene/discussions">
    <img alt="GitHub Discussions" src="https://img.shields.io/github/discussions/HeyBene/OpenBene">
  </a>
</p>

<p align="center"><strong>Language:</strong> <a href="README.md">简体中文</a> · <strong>English</strong></p>

<p align="center">
  <a href="#overview"><strong>Overview</strong></a> ·
  <a href="#beginner-guide"><strong>Beginner Guide</strong></a> ·
  <a href="demos/README.en.md"><strong>Demos</strong></a> ·
  <a href="docs/guides/README.en.md"><strong>Guides & Docs</strong></a>
</p>

<p align="center"><strong>Phone as Body, PC as Brain</strong> — a public platform-layer toolkit for OpenBot-style robot workflows.</p>

> **Scope note**
> `OpenBene` is the public platform-layer repository. ROS2, mapping, localization, and other internal mobility work are promoted here selectively after cleanup.
> See [docs/OPENBENE_SCOPE.md](docs/OPENBENE_SCOPE.md) for the boundary.

## Overview

OpenBene connects phones, PCs, OpenBot chassis, and multiple apps in one runnable workflow:

| Area | What you get | Entry point |
| --- | --- | --- |
| Getting started | Unbox, charge, connect, and drive with the official OpenBot App | [Beginner guide](docs/新手入门教程.en.md) |
| Phone apps and demos | Gamepad driving, phone control, robot-side app, and clean follow filming | [Demos](demos/README.en.md) |
| Python control | Connect through a phone, read sensors, show video, and record data | [Python SDK](openbene_sdk/README.md) |
| Data transport | WebSocket control plus Zenoh for high-rate RGB, depth, and pose | [Zenoh capture](demos/05-zenoh-capture/2-app/) |
| Indoor navigation | Android map version, Android node-chain version, and iOS ARKit anchors | [AR indoor navigation](demos/06-indoor-nav/2-app/README.md) |
| Chassis firmware | OpenBot firmware baseline for motors, sensors, and BLE / USB communication | [openbot/](openbot/) |

## Beginner Guide

New to the robot? Start with the **[OpenBene Beginner Guide](docs/新手入门教程.en.md)**. The Chinese guide is the default, and both pages have a language switch at the top.

It uses the official OpenBot App on Android and iOS and walks through:

1. Unboxing and charging
2. Checking or reflashing the official firmware
3. Installing the official app and connecting over USB or Bluetooth
4. Testing forward, backward, and stop with the wheels off the ground
5. Pairing a gamepad and driving

If the official app is already installed, you can also use the detailed [six-step illustrated OpenBot guide](demos/01-gamepad/3-docs/README.en.md) or the [setup checklist](demos/01-gamepad/1-setup/README.md).

## Demos

Choose a demo below by what you want to do. Launch commands, platform notes, and folder conventions are in **[demos/README.en.md](demos/README.en.md)**.

| Demo | What you get | Platform | Guide / code |
| --- | --- | --- | --- |
| Gamepad drive | Gamepad paired to the phone, manual driving, and first-person view | Android / iOS (official app) | [Guide](demos/01-gamepad/3-docs/README.en.md) |
| Phone control app | Connect to the robot, stream video, control, and read sensors from a phone | Flutter | [Code and notes](demos/02-mobile-control/2-app/README.md) |
| Robot-side app | Drive / Auto / Track modes with HUD and recording | Flutter | [Code and notes](demos/03-robot-app/2-app/README.md) |
| Clean follow cam | Full-screen follow for person / dog / cat, no box, no HUD | iOS 16+ / Android 11+ | [iOS](demos/04-follow-cam/2-app/README.md) · [Android](demos/04-follow-cam/2-app/android/README.md) |
| Zenoh capture | Phone RGB, depth, and pose streamed to a PC for preview and MCAP recording | Android / iOS + PC | [Android](demos/05-zenoh-capture/2-app/android/README.md) · [iOS](demos/05-zenoh-capture/2-app/ios/README.md) |
| AR indoor navigation | Map planning, node-chain replay, and ARKit anchors | Android / iOS | [Notes](demos/06-indoor-nav/2-app/README.md) |
| Voice control (paused) | PC-side voice-to-command prototype; recognition is not wired yet | Python | [Code and notes](demos/07-voice-control/2-app/README.md) |

For per-app walkthroughs and goal-based routes, see the **[guides index](docs/guides/README.en.md)**.

## App Showcase

<p align="center">
  <img alt="OpenBene app showcase" src="docs/showcase/robot_app-showcase.svg" width="100%">
</p>

This preview shows the robot-side app in `demos/03-robot-app/2-app/`:

- connection state and `Server Address`
- live `Camera Preview`
- `Sensor Data` with `Frames Sent`, `Sensor Updates`, `Battery Level`, `Accelerometer`, and `Gyroscope`
- WebSocket, UDP auto-discovery, and BLE / USB control paths

## Indoor Navigation (AR)

`demos/06-indoor-nav/2-app/` holds three phone-side demos that drive an OpenBot chassis to a fixed indoor destination. They share one floor map, one set of printable markers, and the same BLE protocol; they differ in how the phone locates itself.

| Variant | Path | How it navigates | Stack |
| --- | --- | --- | --- |
| Map-driven | `demos/06-indoor-nav/2-app/android/` | Imports a floor-map JSON, picks a room, plans with Dijkstra, and corrects drift on every anchor sighting | Kotlin, ARCore, ML Kit |
| Node chain | `demos/06-indoor-nav/2-app/android-arindoornav/` | Records a node chain on site and replays it with one anchor plus VIO, without a map | Kotlin, ARCore, Flutter shell |
| iOS | `demos/06-indoor-nav/2-app/ios/` | Uses the same map format and routing, with ARKit image anchors and a follow mode | Swift, ARKit, OpenBotNavKit |

Shared assets live in `demos/06-indoor-nav/2-app/shared/`: the demo floor map, four printable 200 mm markers, and `navcore`, a Python reference implementation of routing, pose estimation, the execution state machine, following, and simulation.

See [demos/06-indoor-nav/2-app/README.md](demos/06-indoor-nav/2-app/README.md) for the map format, anchor conventions, and per-platform build notes.

## Zenoh Transport (preview)

Zenoh is a second data plane for high-rate robot traffic. The WebSocket path stays available; Zenoh carries synchronized RGB, depth, confidence, pose, and metadata in one message and records the session to MCAP.

<p align="center">
  <img alt="OpenBene Zenoh console" src="docs/showcase/zenoh-console.svg" width="100%">
</p>

| Piece | Location | Stack |
| --- | --- | --- |
| Android SDK and probe app | `demos/05-zenoh-capture/2-app/android/` | Kotlin, official `zenoh-kotlin-android` 1.10.2 JNI, Android 11+ |
| iOS SDK and demo app | `demos/05-zenoh-capture/2-app/ios/` | Swift Package and SwiftUI, `zenoh-pico` 1.1.0, iOS 16+ |
| PC console | `demos/05-zenoh-capture/2-app/ios/pc` | Python 3.10+, `eclipse-zenoh`, MCAP |

Both SDKs use the same keys and binary frames, so one console can serve an Android phone and an iPhone at the same time:

```text
openbene/{robot}/cmd        PC -> phone   drive / stop
openbene/{robot}/status     phone -> PC   presence, 2 s heartbeat
openbene/{robot}/sensors    phone -> PC   accelerometer, gyroscope, battery
openbene/{robot}/telemetry  phone -> PC   voltage, wheel RPM, sonar
openbene/{robot}/video      phone -> PC   ZFRM: 20-byte header + JPEG
openbene/{robot}/frame      phone -> PC   ZPKD: RGB + depth + confidence + pose + metadata
openbene/{robot}/session    phone -> PC   recording start / stop
```

Install the probe app on the phone and point it at the PC address printed by the console (for example `10.160.3.246:7447`). Start the router, console, and preview page on the PC with one command:

```powershell
demos/05-zenoh-capture/2-app/ios\scripts\run-pc.cmd
```

```bash
python demos/05-zenoh-capture/2-app/ios/scripts/run_pc.py
```

The console at <http://127.0.0.1:8080/> shows:

- live RGB at the arrival rate, with depth and confidence planes beside it
- `FPS`, `MB/s`, received frames, and `frame_id` gaps
- `W A S D` to drive, `Q E` to arc, and `Space` to stop; the on-screen pad and speed / turn sliders are equivalent
- `Start` / `Stop` recording, writing MCAP plus a `*.mcap.meta.json` summary into `demos/05-zenoh-capture/2-app/ios/runs`

To ship this inside a Flutter app, wrap the native transports behind a platform channel: `MethodChannel` for commands and `EventChannel` for frames.

## Quick Start: Python SDK

The beginner guide above covers the official app workflow. To control the robot with Python, use the phone-side control app in `demos/02-mobile-control/2-app/`.

Before you start:

- Python `3.8+`
- phone and PC on the same local network
- the phone app shows `Waiting for PC...`
- the phone app shows a valid `Server Address`

### 1. Prepare the phone app

When working from source, the phone-control app lives in `demos/02-mobile-control/2-app/`, and the robot-side app lives in `demos/03-robot-app/2-app/`.

If an Android build is included for your release, start with [demos/02-mobile-control/2-app/releases/README.md](demos/02-mobile-control/2-app/releases/README.md).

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

The demo covers manual phone-IP connection, auto-discovery, motion control, video preview, sensor reading, and data recording.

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

For Windows BLE manual control with ESP32 / OpenBot firmware, see [docs/WINDOWS_BLE_CONTROL_RUNBOOK.md](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md).

### 5. Quick troubleshooting

1. Confirm the phone and PC are on the same subnet.
2. Use the app's displayed `Server Address`; do not guess the IP manually.
3. On Windows, check the WebSocket port:

```powershell
Test-NetConnection -ComputerName <phone_ip> -Port 8765
```

4. If `PingSucceeded=True` but `TcpTestSucceeded=False`, disable VPN/proxy/TUN and retry.
5. On iOS, check `Settings -> Privacy & Security -> Local Network -> OpenBene` is on.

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
  - 04-follow-cam/         #   Clean follow cam for filming (iOS / Android)
  - 05-zenoh-capture/      #   Zenoh transport: Android, iOS, PC console
  - 06-indoor-nav/         #   AR indoor navigation demos
  - 07-voice-control/      #   Voice control prototype (paused)
                           # Each demo: 1-setup / 2-app / 3-docs / 4-video
- docs/                    # Repository docs, indexes, and runbooks
```

## Documentation

- [Beginner guide](docs/新手入门教程.en.md) - From unboxing to gamepad driving with the official app
- [Detailed six-step OpenBot guide](demos/01-gamepad/3-docs/README.en.md) - Photos, steps, and troubleshooting
- [Demos index](demos/README.en.md) - Runnable demos, platforms, and folder conventions
- [Guides index](docs/guides/README.en.md) - Choose a route by what you want to do
- [Architecture and repo map](docs/architecture.md) - Architecture rules and newcomer map
- [Python SDK](openbene_sdk/README.md) - PC-side control, sensors, video, and recording
- [Public scope](docs/OPENBENE_SCOPE.md) - What belongs in the public OpenBene mainline
- [Windows BLE control runbook](docs/WINDOWS_BLE_CONTROL_RUNBOOK.md) - Manual control workflow on Windows
- [Zenoh assessment and plan](docs/ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md) - Why Zenoh, tradeoffs, and migration steps
- [Product notes](docs/product/) - Positioning, brief, and fleet roadmap
- [Changelog](CHANGELOG.md) - Version history

## Contributing

We welcome issues and improvements:

- [Report a bug](https://github.com/HeyBene/OpenBene/issues/new?template=bug_report.yml)
- [Request a feature](https://github.com/HeyBene/OpenBene/issues/new?template=feature_request.yml)
- [Contributing guide](CONTRIBUTING.md)
- [GitHub Discussions](https://github.com/HeyBene/OpenBene/discussions)

## Acknowledgments

This project builds on [OpenBot](https://github.com/isl-org/OpenBot), the open-source robot platform from Intel ISL.

## License

MIT License. See [LICENSE](LICENSE).
