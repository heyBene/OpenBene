# Start Here

<p align="center"><strong>Language:</strong> <a href="README.md">简体中文</a> · <strong>English</strong></p>

<p align="center"><a href="../../README.md">Home</a> · <a href="../getting-started.md">Beginner Guide</a> · <a href="../../demos/README.en.md">Demos</a> · <strong>Guides</strong></p>

> This index is organized by the result you want, rather than by a list of buttons.
> Each guide follows the same structure: what this is → what to prepare → step by step → what success looks like → troubleshooting.

## Understand the pieces in one minute

Most setups have three parts:

| Part | What it does | Analogy |
| --- | --- | --- |
| OpenBot car | Four wheels, motors, and the battery; follows commands | Body |
| Phone | Camera, compute, and Bluetooth; sees and decides | Eyes and brain |
| PC | Code, data inspection, and model execution | Desk |

Every demo decides **who sees the path and who sends commands**. If the phone drives itself, that is follow mode. If the phone recognizes anchors and follows a map, that is indoor navigation. If the phone only captures data and the PC processes it, that is capture.

Terms used throughout the guides:

| Term | Meaning |
| --- | --- |
| Chassis | The robot body: wheels, motors, and board |
| Firmware | The program on the chassis board that interprets commands |
| PWM | Motor output from 0 to 255; higher values mean more speed and torque |
| Anchor | A printed image on the floor that tells the phone where it is |
| Streaming | The phone continuously sends camera frames to the PC |
| Zenoh | A transport for low-latency high-rate video and sensor data |
| Robot / Controller | The two roles in robot-app: the phone on the car and the phone in your hand |

## Choose your route

| What you want to do | Start here | Time | Difficulty |
| --- | --- | --- | --- |
| First time with the robot; just want it moving | [OpenBot Beginner Guide](../getting-started.md) · [Detailed illustrated version](../../demos/01-gamepad/3-docs/README.en.md) | 20–30 min | ★ |
| Use another phone as a remote and see live video | [Robot app guide](../../demos/03-robot-app/3-docs/README.md) | 40–60 min | ★★ |
| Control the car from code on a PC | [Phone-control app guide](../../demos/02-mobile-control/3-docs/README.md) | 30–40 min | ★★ |
| Film the car following a person, dog, or cat with a clean image | [FollowCam guide](../../demos/04-follow-cam/3-docs/README.md) | Install the app first | ★★ |
| Have the car drive to a room by itself | [Android map](../../demos/06-indoor-nav/3-docs/android-map.md) · [Android node chain](../../demos/06-indoor-nav/3-docs/android-node-chain.md) · [iOS ARKit](../../demos/06-indoor-nav/3-docs/ios.md) | 1–2 hours | ★★★ |
| Capture video and depth on a phone and receive it on a PC | [Zenoh Android](../../demos/05-zenoh-capture/3-docs/android.md) · [Zenoh iOS](../../demos/05-zenoh-capture/3-docs/ios.md) | 1 hour | ★★★ |
| Connect the robot to ROS 2 | [ROS 2 host guide](ros2-host-guide.zh-CN.md) | Half a day or more | ★★★★ |

## What each route looks like

**Just want the car moving**

1. Install the official app and grant permissions.
2. Raise the wheels and connect the chassis over USB.
3. Confirm that Robot Info shows voltage, which means the phone is connected.
4. Drive gently in the app and watch the wheels respond.
5. Lower the car and drive one meter.

**Use a phone as the remote**

1. Put one phone on the car, choose Robot, and connect it to the chassis.
2. Choose Controller on the phone in your hand and connect over Bluetooth or Wi-Fi.
3. Test direction in DRIVE mode with the wheels raised.
4. Lower the car and drive.

**Film a follow shot**

1. Mount the phone horizontally at the front of the car.
2. Open FollowCam and wait for it to connect to the chassis.
3. Select a person, dog, or cat on screen and start.
4. Let it follow while recording a clean image without a box.

**Indoor navigation**

1. Print the anchors and place them on the floor.
2. Teach the app to recognize the anchors.
3. Record a route as a node chain or load a map.
4. Put the car back at the start and run it.

## How to read a guide

- **What this is:** one sentence about the problem it solves.
- **Before you start:** what you need and how to confirm it is ready.
- **Step N:** do one task and check the expected result before continuing.
- **First success:** once this works, you have finished onboarding.
- **Quick reference:** explanations for every control when you need them.
- **Stuck?:** match the symptom to a cause and fix.

## All guides

| App | Location | Platform | Guide |
| --- | --- | --- | --- |
| Official OpenBot App | `org.openbot.app.robot` | Android / iOS | [Beginner guide](../getting-started.md) · [Detailed illustrated version](../../demos/01-gamepad/3-docs/README.en.md) |
| Phone-control app | `demos/02-mobile-control/2-app/` | Flutter (Android / iOS) | [mobile-control-guide.zh-CN.md](../../demos/02-mobile-control/3-docs/README.md) |
| Robot / controller app | `demos/03-robot-app/2-app/` | Flutter (Android / iOS) | [robot-app-guide.zh-CN.md](../../demos/03-robot-app/3-docs/README.md) |
| Clean follow cam | `demos/04-follow-cam/2-app/` | iOS 16+ / Android 11+ | [follow-cam-guide.zh-CN.md](../../demos/04-follow-cam/3-docs/README.md) |
| AR anchor navigation (map version) | `demos/06-indoor-nav/2-app/android/` | Kotlin + ARCore | [indoor-nav-android-guide.zh-CN.md](../../demos/06-indoor-nav/3-docs/android-map.md) |
| AR node-chain navigation (Android) | `demos/06-indoor-nav/2-app/android-arindoornav/` | Kotlin + ARCore | [indoor-nav-android-arindoornav-guide.zh-CN.md](../../demos/06-indoor-nav/3-docs/android-node-chain.md) |
| AR anchor navigation (iOS) | `demos/06-indoor-nav/2-app/ios/` | Swift + ARKit | [indoor-nav-ios-guide.zh-CN.md](../../demos/06-indoor-nav/3-docs/ios.md) |
| Zenoh Android probe app | `demos/05-zenoh-capture/2-app/android/` | Kotlin | [zenoh-android-guide.zh-CN.md](../../demos/05-zenoh-capture/3-docs/android.md) |
| Zenoh iOS probe app | `demos/05-zenoh-capture/2-app/ios/` | SwiftUI | [zenoh-ios-guide.zh-CN.md](../../demos/05-zenoh-capture/3-docs/ios.md) |
| ROS 2 host integration | `docs/guides/ros2-host-guide.zh-CN.md` | Linux / Windows PC | [ros2-host-guide.zh-CN.md](ros2-host-guide.zh-CN.md) |

For launch commands and code locations across all demos, see [demos/README.en.md](../../demos/README.en.md).
