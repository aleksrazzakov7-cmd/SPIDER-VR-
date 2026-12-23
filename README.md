# SPIDER VR

Android-first Godot 4.3 VR web-swinging prototype for a phone in a VR Box headset.

## Current project state

- Android APK export is automated with GitHub Actions.
- A native Android CameraX + MediaPipe hand-tracking plugin is included in the Android build pipeline. The APK build checks that the model and plugin class are packaged.
- The game has a story front end with three chapter briefings, mission unlock progression, objective beacons, pause/restart and gyro settings.
- Hand gesture training is shown before a mission. A web shot is triggered by entering the configured gesture; releasing the gesture releases that hand's web.
- The current city is still procedural test geometry. It is not a finished New York environment and does not contain final licensed building, vehicle, pedestrian or character assets.
- Mission objectives currently use navigation beacons. Full NPC interactions, traffic, cutscenes, dialogue, combat and rescue gameplay are not implemented.
- Stereo VR, gyro comfort and actual rear-camera tracking must still be verified on a physical Samsung Galaxy A17 + VR Box. A successful CI export is not a device test.

## Story chapters in this prototype

1. **Первый вылет** — follow the emergency signal across three beacons.
2. **Погоня над городом** — cross the city route and reach the interception point.
3. **Чёрная паутина** — follow the signal to the final beacon.

Completed chapters are saved locally on the device. Chapters unlock in order.

## Build

Push to `main` or run the **Build SPIDER VR Android APK** workflow manually. The workflow builds the Android hand-tracking AAR, exports the Godot project and uploads an installable APK artifact.

## Controls and constraints

- Head movement uses the phone gyroscope when native XR is not active.
- Rear camera tracks hands through the native Android plugin.
- No gamepad is required.
- There is no joystick substitute for hand tracking on Android.
- The current editor-only mouse interaction is a development fallback, not the intended mobile control scheme.

## Asset policy

Do not add ripped or unlicensed game assets. Final city, suit, character and effects assets must have compatible licenses and be recorded in `ASSET_CREDITS.md`.
