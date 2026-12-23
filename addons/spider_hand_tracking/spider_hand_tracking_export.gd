@tool
extends EditorPlugin

var export_plugin: AndroidExportPlugin

func _enter_tree() -> void:
    export_plugin = AndroidExportPlugin.new()
    add_export_plugin(export_plugin)

func _exit_tree() -> void:
    if export_plugin:
        remove_export_plugin(export_plugin)
        export_plugin = null

class AndroidExportPlugin extends EditorExportPlugin:
    func _supports_platform(platform: EditorExportPlatform) -> bool:
        return platform is EditorExportPlatformAndroid

    func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
        if debug:
            return PackedStringArray(["addons/spider_hand_tracking/bin/debug/SpiderHandTracking.debug.aar"])
        return PackedStringArray(["addons/spider_hand_tracking/bin/release/SpiderHandTracking.release.aar"])

    func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
        return PackedStringArray([
            "androidx.camera:camera-camera2:1.4.2",
            "androidx.camera:camera-lifecycle:1.4.2",
            "androidx.camera:camera-core:1.4.2",
            "com.google.mediapipe:tasks-vision:0.10.21"
        ])

    func _get_name() -> String:
        return "Spider VR Hand Tracking"
