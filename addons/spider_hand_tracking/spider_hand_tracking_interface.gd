class_name SpiderHandTrackingInterface extends RefCounted

signal hands_frame(hands: Array)
signal tracking_error(message: String)

var _plugin: Object

func _init() -> void:
    if Engine.has_singleton("SpiderHandTracking"):
        _plugin = Engine.get_singleton("SpiderHandTracking")
        _plugin.connect("hands_frame", _on_hands_frame)
        _plugin.connect("tracking_error", _on_tracking_error)

func available() -> bool:
    return _plugin != null and _plugin.isAvailable()

func start() -> bool:
    return _plugin != null and _plugin.startTracking()

func stop() -> void:
    if _plugin != null:
        _plugin.stopTracking()

func _on_hands_frame(json_text: String) -> void:
    var parsed = JSON.parse_string(json_text)
    if parsed is Array:
        hands_frame.emit(parsed)

func _on_tracking_error(message: String) -> void:
    tracking_error.emit(message)
