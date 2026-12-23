# Spider VR Hand Tracking

Android-only Godot 4.3 plugin. Uses CameraX on the rear camera and Google's MediaPipe Hand Landmarker in VIDEO mode. The model is downloaded during the Android plugin build and SHA-256 verified before packaging.

The plugin emits `hands_frame` with a JSON array containing up to two hands, handedness, and 21 normalized 3D landmarks per hand. When no hand is visible, it emits an empty array. The game must release active webs when the tracking signal reports no hands.

Third-party components:
- MediaPipe Tasks Vision, Apache-2.0.
- CameraX, Apache-2.0.
- Hand Landmarker model from litert-community/MediaPipe-HandLandmarker-Full; SHA-256 verified in the Gradle build.
