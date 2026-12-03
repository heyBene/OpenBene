# Architecture

This repo is easiest to understand if we keep the boundaries explicit:

- `openbene_sdk/` is the PC-side Python SDK.
- `apps/mobile-control/` is the Flutter mobile app that talks to the PC over WebSocket.
- `apps/robot-app/` is the robot-side Flutter app.
- `apps/indoor-nav/` holds the AR indoor navigation demos for Android and iOS.
- `apps/zenoh-android/` and `apps/zenoh-ios/` are the Zenoh transport prototypes.
- `openbot/` is the firmware baseline.

## Current Structure

```text
OpenBene/
- openbene_sdk/     PC-side Python SDK
- openbot/          firmware baseline
- apps/
  - mobile-control/ Flutter phone app, WebSocket control path
  - robot-app/      robot-side Flutter app
  - indoor-nav/     AR navigation demos (android, android-arindoornav, ios, shared)
  - zenoh-android/  Zenoh SDK and Android probe app
  - zenoh-ios/      Zenoh SDK, iOS demo app and PC console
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

- keep `apps/mobile-control/` as the existing app until it is intentionally replaced
- keep `apps/robot-app/` as a self-contained app with its own README, assets, and platform bridges
- place any future Flutter app under `apps/<name>/`
- keep transport prototypes beside the apps that use them, under `apps/`
- keep shared protocol helpers in `openbene_sdk/`, not inside the UI trees

## Repository Boundaries

- Keep Flutter code in the mobile app tree.
- Keep Python code in `openbene_sdk/`.
- Keep protocol notes small and explicit.
- If a compatibility path must remain, document it clearly instead of mixing it into the main newcomer path.
- Keep auxiliary local workspaces (`openbene_local/`, `openbene_mobility/`) untracked and out of the main newcomer path.

## New Contributor Path

- PC control and scripting: `openbene_sdk/README.md`
- Current phone/mobile app: `apps/mobile-control/README.md`
- Imported robot app: `apps/robot-app/README.md`
- Repo map and migration boundaries: this file
