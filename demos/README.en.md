# Demos

<p align="center"><strong>Language:</strong> <a href="README.md">简体中文</a> · <strong>English</strong></p>

<p align="center"><a href="../README.md">Home</a> · <a href="../docs/getting-started.md">Beginner Guide</a> · <strong>Demos</strong> · <a href="../docs/guides/README.en.md">Guides</a></p>

Each demo has its own folder with the same four layers. The numbers show the intended order:

| Folder | What goes here |
| --- | --- |
| `1-setup/` | Before you start: hardware, software, permissions, and time needed |
| `2-app/` | Demo code or installation files |
| `3-docs/` | Hands-on walkthroughs, images, and architecture notes |
| `4-video/` | Shot plans, camera positions, and messaging for the demo video |

New here? Start with the [guides index](../docs/guides/README.en.md) and choose a route by what you want to do.

## All demos

| Demo | In one sentence | Platform | Setup | Code | Guide | Video |
| --- | --- | --- | --- | --- | --- | --- |
| 01 Gamepad drive | Pair a gamepad to the phone and drive the car manually | Android / iOS (official app) | [1-setup](01-gamepad/1-setup/README.md) | [2-app](01-gamepad/2-app/README.md) | [3-docs](01-gamepad/3-docs/README.en.md) | [4-video](01-gamepad/4-video/README.md) |
| 02 Phone control | Use the phone as a bridge and drive from code on a PC | Flutter | [1-setup](02-mobile-control/1-setup/README.md) | [2-app](02-mobile-control/2-app/README.md) | [3-docs](02-mobile-control/3-docs/README.md) | [4-video](02-mobile-control/4-video/README.md) |
| 03 Robot app | Robot / Controller roles with Drive, Auto, and Track modes | Flutter | [1-setup](03-robot-app/1-setup/README.md) | [2-app](03-robot-app/2-app/README.md) | [3-docs](03-robot-app/3-docs/README.md) | [4-video](03-robot-app/4-video/README.md) |
| 04 Clean follow cam | Full-screen follow for people, dogs, or cats, with no box or HUD | iOS / Android | [1-setup](04-follow-cam/1-setup/README.md) | [2-app](04-follow-cam/2-app/README.md) | [3-docs](04-follow-cam/3-docs/README.md) | [4-video](04-follow-cam/4-video/README.md) |
| 05 Zenoh capture | Stream phone video and depth to a PC and record them | Android / iOS + PC | [1-setup](05-zenoh-capture/1-setup/README.md) | [2-app](05-zenoh-capture/2-app/) | [3-docs](05-zenoh-capture/3-docs/README.md) | [4-video](05-zenoh-capture/4-video/README.md) |
| 06 AR navigation | Map, node-chain, and ARKit anchor approaches | Android / iOS | [1-setup](06-indoor-nav/1-setup/README.md) | [2-app](06-indoor-nav/2-app/) | [3-docs](06-indoor-nav/3-docs/README.md) | [4-video](06-indoor-nav/4-video/README.md) |
| 07 Voice control | Voice-to-command prototype, currently paused | Python | [1-setup](07-voice-control/1-setup/README.md) | [2-app](07-voice-control/2-app/README.md) | [3-docs](07-voice-control/3-docs/README.md) | [4-video](07-voice-control/4-video/README.md) |
| 08 Find + Follow | Photo-based category selection and following | Android | [1-setup](08-find-follow/1-setup/README.md) | [2-app](08-find-follow/2-app/README.md) | [3-docs](08-find-follow/3-docs/README.md) | — |
| 09 PhotoBot | Group countdown, three-frame burst and sharpest-frame selection | Android | [1-setup](09-photo-bot/1-setup/README.md) | [2-app](09-photo-bot/2-app/README.md) | [3-docs](09-photo-bot/3-docs/README.md) | — |
| 10 Dual-camera Photo | LAN scheduled preview capture with paired save confirmation | Two Android phones | [1-setup](10-dual-camera-photo/1-setup/README.md) | [2-app](10-dual-camera-photo/2-app/README.md) | [3-docs](10-dual-camera-photo/3-docs/README.md) | — |
| 11 3DGS Scan | Nerfstudio pipeline, training environment needs repair | PC / NVIDIA | [1-setup](11-3dgs-scan/1-setup/README.md) | [2-app](11-3dgs-scan/2-app/README.md) | [3-docs](11-3dgs-scan/3-docs/README.md) | — |

Demos 09–10 are fixed-camera preview prototypes. Demo 11 includes the pipeline and checks, while local CUDA training remains blocked. Current limits and manual acceptance steps are in each demo’s docs.

## Which demo should I use?

| What you want to do | Demo to open |
| --- | --- |
| Just got the car and want it moving first | 01 Gamepad drive |
| Use a second phone as a remote and view live video | 03 Robot app |
| Control the robot from Python on a PC | 02 Phone control |
| Film a follow shot | 04 Clean follow cam |
| Send video and depth to a PC | 05 Zenoh capture |
| Have the car drive itself to a room | 06 AR navigation |
| Experiment with voice commands | 07 (paused); use a third-party app for filming |

## Notes

- The 01 APK is not stored in the repository; it belongs in `01-gamepad/2-app/`, and `*.apk` is ignored.
- The 05 PC side lives in `05-zenoh-capture/2-app/ios/pc`, with the one-command launcher in `2-app/ios/scripts/run-pc.cmd`.
- The three 06 variants share the anchors and map in `06-indoor-nav/2-app/shared/`.
- The overall shot plan for the four showcase videos is in [docs/showcase/video-shooting-plan.zh-CN.md](../docs/showcase/video-shooting-plan.zh-CN.md).
