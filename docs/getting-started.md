# 🤖 OpenBene Beginner Guide

<p align="center"><strong>Language:</strong> <a href="getting-started.zh-CN.md">简体中文</a> · <strong>English</strong></p>

<p align="center"><a href="../README.md">Home</a> · <strong>Beginner Guide</strong> · <a href="../demos/README.en.md">Demos</a> · <a href="guides/README.en.md">Guides</a></p>

> For a first-time OpenBot owner with no prior experience
>
> Goal: use the official OpenBot App to go from unboxing to gamepad driving

This guide uses the **official OpenBot App** on Android and iOS. Differences between the RTR_TT and RTR_520 chassis are explained in the relevant steps. Follow the six steps in order; step 3 can be skipped when the factory firmware is already installed.

| Step | What you do | Time |
| --- | --- | --- |
| [1. Unbox and check](#step-1) | Check what is in the box | 2 min |
| [2. Charge the battery](#step-2) | Turn on the battery switch and connect the charger | 10 min or more |
| [3. Flash firmware](#step-3) | Usually preinstalled; reflash only when needed | Optional |
| [4. Install the app and connect](#step-4) | Install the official app and connect over USB or Bluetooth | 5 min or more |
| [5. Test motion](#step-5) | Raise the wheels and test forward and backward | 3 min |
| [6. Control with a gamepad](#step-6) | Pair the gamepad to the phone and drive | 5 min |

> **Remember one rule throughout: raise the car so all four wheels are off the ground when testing motion.** Move the car to the floor only after direction and speed are confirmed.

<a id="step-1"></a>

## Step 1: Unbox and check

### The box should contain three items

| Item | Purpose |
| --- | --- |
| OpenBot car | Four-wheel chassis with a driver board on top |
| Charger | Charges the battery on the car |
| Gamepad | Pairs with the phone for remote control |

![OpenBot car in the box](images/beginner-openbot-car.jpg)

The car sits in protective foam. Do not pull the battery and switch wires when taking it out.

![Gamepad and accessories](images/beginner-unboxing-contents.jpg)

The red box contains the wireless gamepad; the small black box beside it contains the battery and wiring.

### Check these parts before continuing

1. All four wheels turn freely without sticking.
2. The power switch is at “O” (off); move it to “—” when charging.
3. The battery wires are firmly connected to the board.

Once everything is present and undamaged, charge the battery first.

<a id="step-2"></a>

## Step 2: Charge the battery

### What to do

1. Find the power switch on the car. It has two positions: “—” and “O”.
2. Move the switch to **“—”**, the on position required for charging.
3. Plug the charger into the charging port on the car and the other end into a wall socket.
4. Check the charger indicator: **a red light means charging**.

![Battery wires and power switch](images/beginner-battery-switch.jpg)

The two black cables are the battery wires. The small “— / O” switch is on the right.

### How long to charge

- The battery is full when the indicator changes from red to green or turns off.
- **The 520 version needs a little more charging time, to 10 minutes.**

### Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| No light | The switch is still at “O” | Move it to “—” and reconnect |
| Switch is correct but the light is still off | The plug is not fully inserted | Unplug it and reconnect |
| Still red after a long charge | Loose battery wires or an old battery | Check the wires and replace the battery if needed |

After charging, connect the phone and test first. Factory cars usually already have firmware installed, so you can skip the next step and install the official app. If you later see “connected but wheels do not turn” or “motion commands do nothing”, return here and reflash.

<a id="step-3"></a>

## Step 3: Flash firmware (optional)

Factory cars already have firmware installed, so **skip this step and connect the phone first**. Return and reflash only if you see problems such as “connected but wheels do not turn” or “motion commands do nothing”.

### What to do

1. Connect the car to a **computer** with a USB data cable.
2. Open Arduino and follow the official firmware instructions: <https://tools.openbot.org/firmware/>
3. Select the model that matches your chassis:

   | Model | Matching chassis |
   | --- | --- |
   | RTR_TT | TT-motor version |
   | RTR_520 | 520-motor version |

4. Disconnect the cable and power the car on again after flashing.

### If you are unsure which model you have

After connecting the app, the top of the Robot Info page shows Robot Type, for example `RTR_520`.

Once firmware is confirmed, install the official app and connect the phone to the car.

<a id="step-4"></a>

## Step 4: Install the app and connect

### Install the official OpenBot App

This guide uses the OpenBot App from the official repository <https://github.com/isl-org/OpenBot> (Android package `org.openbot.app.robot`). Follow the official repository README and this repository's [official app notes](../demos/01-gamepad/2-app/README.md) for installation details. If the official OpenBot App is already installed, continue to the next section.

- **Android:** install Android Studio on a computer, open `android/` from the official repository, build the app, and install it on the phone over USB.
- **iOS:** on a Mac, open `ios/` from the official repository in Xcode, connect a physical iPhone, and run the app.

On first launch, allow camera, storage, location, nearby devices, and microphone permissions when prompted.

### Connection options differ by chassis

| Chassis | USB serial | Bluetooth | Bluetooth name |
| --- | --- | --- | --- |
| RTR_520 | Yes | Yes | `OpenBot_520` |
| RTR_TT | Yes | No | — |

Use USB for the first connection: it is stable and does not require pairing.

### Choose the connection type

Open the app and tap the gear in the upper-right corner to open Settings. Find **Connection Type → Connectivity Mode** and choose Bluetooth or USB.

![Connection Type in Settings](images/beginner-settings-connection-type.jpg)

![Choose Bluetooth or USB](images/beginner-connection-mode-dialog.jpg)

Return to the home page. The connection status appears at the top right; a lit Bluetooth or USB icon means the link is active.

### Connect over Bluetooth (520 only)

1. Power on the car and move the switch to “—”.
2. Open Bluetooth in the phone's system settings and wait for `OpenBot_520` or `OpenBot: RTR_520` to appear.
3. Return to the app and tap **Connect** on the right side of the device list.

![Bluetooth device list](images/beginner-bluetooth-device-list.jpg)

### Connect over USB

1. Connect one end of the USB cable to the phone and the other to the car's USB port. If the phone asks “Allow access to USB device?”, tap Allow.
2. Open Settings → USB, confirm **USB Serial** is on, and confirm Baud Rate is **115200**.

![USB settings](images/beginner-usb-settings.jpg)

3. Return to the home page and wait for the USB icon at the top right to light up.

### Check both battery wires on the 520

The RTR_520 has two battery connections. **Both must be connected** for normal operation; with only one connected, the car may have power but not move.

![Both battery wires on the 520](images/beginner-battery-switch.jpg)

### Confirm the connection

Tap **Robot Info** on the home page, the card outlined in red in the image.

![Robot Info on the home page](images/beginner-home-robot-info.png)

Inside Robot Info, Voltage Divider, Sonar, and Bumpers should all be checked under Sensors, and Readings should show voltage, wheel speed, and sonar values. That confirms the phone is connected.

![Sensors and readings in Robot Info](images/beginner-robot-info-sensors.jpg)

### Troubleshooting

| Symptom | Check first | Fix |
| --- | --- | --- |
| The car is missing from the Bluetooth list | Is the car off or is the switch still at “O”? | Move the switch to “—”, restart the app, and scan again |
| Tapping Connect does nothing | The car is too far away or another phone is connected | Move closer and disconnect other phones |
| USB will not connect | The cable may be charge-only | Try a USB data cable |
| Voltage is shown but there is no wheel speed | Only one battery wire is connected on the 520 | Connect both wires |

Once the connection is confirmed, you can test motion. Read the safety reminder in the next step first.

<a id="step-5"></a>

## Step 5: Test motion

### Raise the car first

Keep all four wheels off the ground throughout the motion test. If you test on a tabletop, the car can drive off and fall.

### How to test

1. Open Robot Info.
2. Under **Send Commands → Motors**, tap **Forward** and check that the wheels turn forward.
3. Tap **Backward** and check that the wheels turn backward.
4. Tap **Stop** and check that the wheels stop immediately.

![Motion commands in Robot Info](images/beginner-robot-info-sensors.jpg)

### Test the bump sensors

Move the front or rear bumper flap by hand. The matching red indicator should light up, confirming that the sensor works.

### What you should see

| Action | Expected result |
| --- | --- |
| Forward | All four wheels turn forward together |
| Backward | All four wheels turn backward together |
| Stop | The wheels stop immediately |
| Move a bumper flap | Its indicator lights up |

### Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| Commands do nothing | The connection dropped | Return to [Step 4](#step-4) and reconnect |
| Only one wheel turns | A motor wire is loose | Check the wiring |
| Direction is reversed | Motor wires are reversed | Swap the two wires on that motor |
| The wheels turn weakly | Low battery | Charge the battery |

Once motion passes, connect the gamepad to control the car.

<a id="step-6"></a>

## Step 6: Control with a gamepad

The gamepad connects to the **phone**, not the car. The path is: gamepad → phone → USB or Bluetooth → car.

### Pair the gamepad

| Phone | Power-on combination | Bluetooth name |
| --- | --- | --- |
| Android | Hold **X + Home** | `X3` |
| iPhone | Hold **B + Home** | `X3` |

Hold the combination until the indicator flashes, then pair `X3` in the phone's system Bluetooth settings.

### Switch the app to the gamepad

1. Open the Controller page from Controller Mapping on the home page or from the Controller button at the bottom.
2. Choose **Gamepad** as the control type, joystick mode, and **High** speed.
3. Move the joystick and check whether the car responds.

![Wheel speed at the bottom right of Controller](images/beginner-controller-wheel-speed.jpg)

The two numbers at the bottom right are left and right wheel speeds. They normally change as you move the joystick.

### If the gamepad does nothing, check the wheel speeds first

| Bottom-right display | Meaning | Fix |
| --- | --- | --- |
| **Wheel speeds change, car does not move** | The gamepad is connected to the phone; the break is between the phone and the car | Reconnect USB and follow [Step 4](#step-4) to confirm USB mode |
| **No wheel speed** | The gamepad is not connected to the phone | Remove the gamepad pairing and pair `X3` again |

USB settings should look like this:

![USB settings](images/beginner-usb-settings.jpg)

## When you are done

Confirm these three checks in order:

- [ ] The phone is connected to the chassis, and Robot Info shows voltage, wheel speed, and sonar values.
- [ ] Forward turns the wheels forward and Stop stops them immediately.
- [ ] The gamepad is paired, and the car follows the joystick direction.

Once all three pass, put the car on the floor and try driving one meter at low speed.

## Related pages

- Detailed official-app walkthrough: [demos/01-gamepad/3-docs/README.en.md](../demos/01-gamepad/3-docs/README.en.md)
- Official app installation notes: [demos/01-gamepad/2-app/README.md](../demos/01-gamepad/2-app/README.md)
- Setup checklist and timing: [demos/01-gamepad/1-setup/README.md](../demos/01-gamepad/1-setup/README.md)
- Official OpenBot project: <https://github.com/isl-org/OpenBot>
