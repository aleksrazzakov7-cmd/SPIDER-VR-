# SPIDER VR — approved game direction

This document records the gameplay direction approved for the project. It is a design target, not a claim that the features are already implemented.

## Core experience
A first-person stereoscopic mobile VR Spider-Man-inspired game for a Samsung Galaxy A17 in a VR Box headset. The phone gyroscope controls head direction. The display must be calibrated for the two headset lenses, with proper lens alignment and adjustable IPD/lens spacing where practical; it must not be a pair of arbitrary flat squares.

## Hand tracking
- Track both hands using the rear camera.
- Render two animated human hands wearing red Spider-Man-style gloves.
- No touch-button substitute for hand tracking in the intended game.
- If hand tracking loses the required finger pose, release the web and let the player fall naturally.
- Camera permission must be requested at runtime and its denial/error shown clearly. Camera tracking requires a tested Android camera/hand-tracking bridge; a Godot scene script alone is not sufficient.

## Web shooter and aiming
- A web shot is triggered once on the transition into the pose where the middle and ring fingers are both held down.
- The web direction comes from the tracked hand orientation, not the head/camera direction.
- Show a reticle/aim dot at the projected impact point. Change its color when a valid attachment surface is found.
- The web only attaches after a valid finger-pose shot; merely looking at a building must not attach it.
- Buildings have physical collision: the player cannot pass through them, can collide with them, attach webs to their surfaces, and climb their walls.
- Releasing the pose releases the web.
- Both hands can hold separate webs simultaneously.
- If aimed into open sky, the web travels away and does not attach.
- Preserve momentum after release; the player should descend smoothly rather than stop or drop abruptly.

## Web modes and movement
- A circular wrist/web-shooter menu is opened with the other hand.
- Menu modes: swing on a web, and pull/launch toward the selected aim point.
- Target movement gestures: pulling with the hands, climbing walls, and wall/ceiling crawling. These require explicit gesture design and real-device testing; do not present placeholders as completed hand controls.
- No conventional gamepad/joystick is required for the intended experience.

## World and visuals
- Setting: a very large modern New York-style city with skyscrapers and distinct districts.
- Use third-party 3D assets and textures with compatible licenses, not placeholder cubes as final art. Keep an asset credits register with source and license for every imported asset.
- Add cars, pedestrians, traffic lights and other moving world elements.
- Support day/night, rain and changing weather.
- Aim for a large explorable city while measuring performance on the target phone; use streaming/LOD/occlusion rather than assuming an unlimited world.

## Future content
Plan the project for story missions, objectives, side activities, unlocks and additional game modes. Keep these systems extensible rather than hard-coding the prototype as a single swinging demo.

## Implementation order
1. Stabilize Android build, gyroscope, stereo VR and headset calibration on the target phone.
2. Integrate and test rear-camera hand tracking and runtime permission handling.
3. Build the two tracked glove hands, finger-pose detection, hand-directed aiming and reticle.
4. Implement dual web anchors, swing physics, smooth release and web modes.
5. Add gesture locomotion, climbing and wall/ceiling crawling.
6. Replace test geometry with licensed city assets, materials and environment streaming.
7. Add traffic, pedestrians, weather, day/night and story mission systems.

## Current prototype limitations
The current prototype uses generated box buildings and a temporary touch web button. It does not yet include rear-camera hand tracking, animated glove hands, hand-directed web aiming, the circular wrist menu, final city assets, traffic, pedestrians, weather or story missions. Gyroscope and stereo VR behavior still need physical-device verification.
