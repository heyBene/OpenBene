# Architecture

This repo is easiest to understand if we keep the boundaries explicit:

- `openbene_sdk/` is the PC-side Python SDK.
- `demos/02-mobile-control/2-app/` is the Flutter mobile app that talks to the PC over WebSocket.
- `demos/03-robot-app/2-app/` is the robot-side Flutter app.
- `demos/06-indoor-nav/2-app/` holds the AR indoor navigation demos for Android and iOS.
- `demos/05-zenoh-capture/2-app/android/` and `demos/05-zenoh-capture/2-app/ios/` are the Zenoh transport prototypes.
- `openbot/` is the firmware baseline.

## Current Structure

```text
OpenBene/
- openbene_sdk/     PC-side Python SDK
- openbot/          firmware baseline
- demos/           one folder per demo: 1-setup, 2-app, 3-docs, 4-video
  - 01-gamepad/          official app, gamepad drive
  - 02-mobile-control/   Flutter phone app, WebSocket control path
  - 03-robot-app/        robot-side Flutter app
  - 04-follow-cam/       clean follow cam (iOS)
  - 05-zenoh-capture/    Zenoh SDKs, probe apps and PC console
  - 06-indoor-nav/       AR navigation demos (android, android-arindoornav, ios, shared)
  - 07-voice-control/    voice control prototype (paused)
- docs/             repository-level documentation
```

## Message Flow

The phone and the PC talk over WebSocket JSON messages.

- PC -> phone: drive commands, stop commands, and control requests.
- phone -> PC: status, telemetry, and session state.

Keep those transport concerns out of UI code and SDK helpers.

For the feasibility, tradeoffs, and staged evaluation of replacing this
phone-to-PC link with Zenoh, see
[ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md](ZENOH_TRANSPORT_ASSESSMENT_AND_PLAN.md).

## Future Shape

The long-term goal is not to collapse the apps into one folder.
Instead:

- keep `demos/02-mobile-control/2-app/` as the existing app until it is intentionally replaced
- keep `demos/03-robot-app/2-app/` as a self-contained app with its own README, assets, and platform bridges
- place any future app under `demos/<number>-<name>/2-app/`
- keep transport prototypes inside the demo that uses them, under `2-app/`
- keep shared protocol helpers in `openbene_sdk/`, not inside the UI trees

## Repository Boundaries

- Keep Flutter code in the mobile app tree.
- Keep Python code in `openbene_sdk/`.
- Keep protocol notes small and explicit.
- If a compatibility path must remain, document it clearly instead of mixing it into the main newcomer path.
- Keep auxiliary local workspaces (`openbene_local/`, `openbene_mobility/`) untracked and out of the main newcomer path.

## New Contributor Path

- PC control and scripting: `openbene_sdk/README.md`
- Current phone/mobile app: `demos/02-mobile-control/2-app/README.md`
- Imported robot app: `demos/03-robot-app/2-app/README.md`
- Repo map and migration boundaries: this file
