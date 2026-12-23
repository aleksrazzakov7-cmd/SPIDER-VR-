# SPIDER VR

Mobile VR web-swinging prototype for Android phones and VR Box headsets.

## Project goals
- Android-first Godot 4 prototype.
- Phone motion sensor is a required feature, not an optional extra.
- Split stereo view for a phone-in-headset experience.
- Rear-camera two-hand tracking is a planned native Android integration.
- Temporary test geometry is allowed only for the first mechanics prototype. Final city, hands, suit and effects should use third-party 3D assets and textures with compatible licenses.

## Current status
This repository contains the initial Godot project scaffold. It is **not yet a verified Android build**. Gyroscope behavior must be tested on a physical Android device before it can be called working. Rear-camera hand tracking is not implemented yet; it needs a native Android camera/hand-tracking bridge and device testing.

## Open in Godot
Open the repository folder in Godot 4.x. The main scene is `res://scenes/main.tscn`.

## Controls in editor
- Mouse: look around.
- WASD: move the temporary test camera.
- R: recalibrate the gyro center.
- G: enable/disable gyro input.

## Planned milestones
1. Test city and gyro sensor integration.
2. Stereo VR layout and headset calibration.
3. Android camera bridge and two-hand tracking.
4. Web shooting, attachment and swing physics.
5. Replace temporary geometry with licensed third-party city, character, hand and effect assets.

## Asset policy
Do not add random ripped or unlicensed game assets. Record the source URL and license for every imported asset in `ASSET_CREDITS.md`.
