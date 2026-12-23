extends Node3D

@export var gyro_enabled := true
@export_range(0.1, 3.0, 0.05) var gyro_sensitivity := 1.0
@export var gravity := 12.0
@export var web_range := 110.0
@export var web_reel_speed := 0.28
@export var web_pull_acceleration := 5.5
@export var player_radius := 0.38
@export var player_height := 1.7

var camera: XRCamera3D
var xr_origin: XROrigin3D
var player_body: CharacterBody3D
var status_label: Label
var gyro_offset := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var city_root: Node3D
var xr_interface: XRInterface
var xr_active := false
var xr_status := "VR interface not verified"
var camera_permission_status := "Camera permission not checked"
var hand_tracking_plugin: Object
var hand_tracking_started := false
var hand_tracking_waiting_permission := false
var hand_rigs: Dictionary = {}
var tracked_hands: Dictionary = {}
var hand_smoothed_points: Dictionary = {}
var hand_last_seen: Dictionary = {}
var hand_pose_state: Dictionary = {}
var hand_webs: Dictionary = {}
var training_hand_seen := false
var training_pose_seen := false
var training_release_seen := false
var training_complete := false
var training_status_label: Label
var training_start_button: Button
var web_owner := ""
var web_origin := Vector3.ZERO

const HAND_BONE_PAIRS := [
    [0, 1], [1, 2], [2, 3], [3, 4],
    [0, 5], [5, 6], [6, 7], [7, 8],
    [5, 9], [9, 10], [10, 11], [11, 12],
    [9, 13], [13, 14], [14, 15], [15, 16],
    [13, 17], [17, 18], [18, 19], [19, 20],
    [0, 17]
]

var web_anchor := Vector3.ZERO
var web_attached := false
var web_visible := false
var rope_length := 0.0
var web_flight_left := 0.0
var web_end := Vector3.ZERO
var web_mesh: MeshInstance3D
var web_line: ImmediateMesh
var aim_dot: MeshInstance3D
var aim_valid := false
var aim_point := Vector3.ZERO
var startup_panel: PanelContainer
var startup_timer: Timer

const SPAWN_BUILDING_X := 2
const SPAWN_BUILDING_Z := 0
const SPAWN_BUILDING_HEIGHT := 60.0
const SPAWN_BUILDING_WIDTH := 14.0

func _ready() -> void:
    _build_test_city()
    _build_player()
    _build_web_visual()
    _build_aim_dot()
    _build_status()
    _build_startup_controls()
    _setup_hand_tracking()
    _initialize_mobile_vr()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _reset_gyro_center()

func _request_camera_permission() -> void:
    if OS.get_name() != "Android":
        camera_permission_status = "Android camera is required for future hand tracking"
        return
    var granted := OS.get_granted_permissions()
    if "android.permission.CAMERA" in granted:
        camera_permission_status = "Camera permission granted; hand tracking plugin is not installed"
    else:
        var requested := OS.request_permissions()
        camera_permission_status = "Camera permission request: " + str(requested) + "; hand tracking plugin is not installed"

func _initialize_mobile_vr() -> void:
    xr_interface = XRServer.find_interface("Native mobile")
    if xr_interface == null:
        xr_status = "Native mobile XR interface unavailable"
        return
    if xr_interface.initialize():
        get_viewport().use_xr = true
        xr_active = true
        xr_status = "Native mobile XR initialized; stereo needs device test"
    else:
        xr_status = "Native mobile XR initialization failed"

func _build_player() -> void:
    player_body = CharacterBody3D.new()
    player_body.name = "PlayerCollisionBody"
    player_body.position = Vector3(SPAWN_BUILDING_X * 21.0, SPAWN_BUILDING_HEIGHT + player_height * 0.5 + 0.08, SPAWN_BUILDING_Z * 21.0)
    add_child(player_body)

    var capsule := CapsuleShape3D.new()
    capsule.radius = player_radius
    capsule.height = player_height
    var collision := CollisionShape3D.new()
    collision.shape = capsule
    player_body.add_child(collision)

    xr_origin = XROrigin3D.new()
    xr_origin.name = "XROrigin"
    player_body.add_child(xr_origin)

    camera = XRCamera3D.new()
    camera.name = "HeadCamera"
    camera.position = Vector3(0, player_height * 0.43, 0)
    camera.current = true
    xr_origin.add_child(camera)

func _build_status() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 16)
    panel.custom_minimum_size = Vector2(540, 160)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "SPIDER VR | STARTING"
    column.add_child(status_label)

func _build_startup_controls() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 5
    add_child(layer)
    startup_panel = PanelContainer.new()
    startup_panel.anchor_left = 0.5
    startup_panel.anchor_right = 0.5
    startup_panel.anchor_top = 0.5
    startup_panel.anchor_bottom = 0.5
    startup_panel.offset_left = -310
    startup_panel.offset_right = 310
    startup_panel.offset_top = -250
    startup_panel.offset_bottom = 250
    layer.add_child(startup_panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    startup_panel.add_child(column)
    var title := Label.new()
    title.text = "SPIDER VR — ОБУЧЕНИЕ РУКАМ"
    title.add_theme_font_size_override("font_size", 25)
    column.add_child(title)

    var controls := Label.new()
    controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    controls.text = "1. Поднеси одну или обе руки к ЗАДНЕЙ камере. На каждой появится чёрная перчатка с веб-шутером.\n2. Прицел направлен туда, куда указывает вытянутый указательный палец.\n3. Согни СРЕДНИЙ и БЕЗЫМЯННЫЙ пальцы, оставив указательный и мизинец вытянутыми. Каждый переход в этот жест даёт один выстрел.\n4. Разожми пальцы, чтобы отпустить свою паутину.\n5. Пока паутина держится, двигай рукой и телом для раскачивания. Трос одновременно медленно подтягивает тебя к точке крепления.\n6. Вторая рука может держать отдельную паутину. Если одна рука пропадёт из кадра, отпустится только её трос."
    controls.add_theme_font_size_override("font_size", 17)
    column.add_child(controls)

    training_status_label = Label.new()
    training_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    training_status_label.text = "Запуск распознавания рук..."
    training_status_label.add_theme_font_size_override("font_size", 16)
    column.add_child(training_status_label)

    training_start_button = Button.new()
    training_start_button.text = "НАЧАТЬ ИГРУ"
    training_start_button.custom_minimum_size.y = 52
    training_start_button.disabled = true
    training_start_button.pressed.connect(_finish_hand_training)
    column.add_child(training_start_button)
    startup_panel.visible = false

func open_hand_training() -> void:
    if startup_panel:
        startup_panel.visible = true

func _finish_hand_training() -> void:
    if OS.get_name() == "Android" and not training_release_seen:
        return
    training_complete = true
    startup_panel.visible = false
    var frontend := get_node_or_null("GameFrontend")
    if frontend and frontend.has_method("on_training_completed"):
        frontend.on_training_completed()

func _setup_hand_tracking() -> void:
    if OS.get_name() != "Android":
        camera_permission_status = "Hand tracking runs on Android; PC mouse is only a development test"
        training_status_label.text = "Для проверки камеры собери APK и запусти на телефоне."
        training_start_button.disabled = false
        return
    if not Engine.has_singleton("SpiderHandTracking"):
        camera_permission_status = "SpiderHandTracking Android plugin is missing"
        training_status_label.text = "Модуль распознавания не загрузился. Игра не запустится без трекера рук."
        return
    hand_tracking_plugin = Engine.get_singleton("SpiderHandTracking")
    hand_tracking_plugin.connect("hands_frame", _on_hands_frame)
    hand_tracking_plugin.connect("tracking_error", _on_hand_tracking_error)
    var permissions := OS.get_granted_permissions()
    if "android.permission.CAMERA" in permissions:
        _start_hand_tracking()
    else:
        hand_tracking_waiting_permission = true
        camera_permission_status = "Requesting rear camera permission"
        OS.request_permissions()
        training_status_label.text = "Разреши доступ к камере, чтобы включить распознавание рук."

func _start_hand_tracking() -> void:
    if hand_tracking_started or hand_tracking_plugin == null:
        return
    if hand_tracking_plugin.startTracking():
        hand_tracking_started = true
        hand_tracking_waiting_permission = false
        camera_permission_status = "MediaPipe hand tracking started; waiting for camera frames"
        training_status_label.text = "Камера включена. Покажи одну руку задней камере."
    else:
        camera_permission_status = "Could not start CameraX / MediaPipe"
        training_status_label.text = "Не удалось запустить камеру или модель распознавания."

func _on_hand_tracking_error(message: String) -> void:
    camera_permission_status = message
    if training_status_label:
        training_status_label.text = message

func _process(_delta: float) -> void:
    if hand_tracking_waiting_permission and not hand_tracking_started:
        if "android.permission.CAMERA" in OS.get_granted_permissions():
            _start_hand_tracking()

    var now := Time.get_ticks_msec()
    for side in hand_last_seen.keys():
        if now - int(hand_last_seen[side]) > 260:
            if hand_rigs.has(side):
                (hand_rigs[side]["root"] as Node3D).visible = false
            tracked_hands.erase(side)
            hand_smoothed_points.erase(side)
            _release_hand_web(str(side))
            hand_pose_state[side] = false
            hand_last_seen.erase(side)

func _on_hands_frame(json_text: String) -> void:
    var parsed = JSON.parse_string(json_text)
    if parsed is Array:
        _process_hands(parsed)

func _process_hands(hands: Array) -> void:
    var now := Time.get_ticks_msec()
    var seen: Dictionary = {}
    for hand_data in hands:
        if not (hand_data is Dictionary):
            continue
        var side := str(hand_data.get("side", "Unknown"))
        if side == "Unknown":
            side = "Hand" + str(seen.size())
        var raw_points = hand_data.get("landmarks", [])
        if not (raw_points is Array) or raw_points.size() != 21:
            continue
        var points: Array[Vector3] = []
        for point in raw_points:
            points.append(_landmark_to_camera(point))
        if hand_smoothed_points.has(side):
            var previous: Array[Vector3] = hand_smoothed_points[side]
            if previous.size() == points.size():
                for point_index in range(points.size()):
                    points[point_index] = previous[point_index].lerp(points[point_index], 0.78)
        hand_smoothed_points[side] = points.duplicate()
        seen[side] = true
        tracked_hands[side] = points
        hand_last_seen[side] = now
        _update_hand_rig(side, points)

        var pose := _is_web_pose(points)
        var was_pose := bool(hand_pose_state.get(side, false))
        hand_pose_state[side] = pose
        if pose:
            training_hand_seen = true
            training_pose_seen = true
            if not was_pose and training_status_label:
                training_status_label.text = "Жест паутины распознан. Разогни указательный палец или раскрой ладонь, чтобы отпустить трос."
        elif was_pose:
            _release_hand_web(side)
            if training_pose_seen:
                training_release_seen = true

        if pose and not was_pose and training_complete:
            _fire_from_hand(side, points)

    for side in hand_rigs.keys():
        if not seen.has(side) and now - int(hand_last_seen.get(side, 0)) > 260:
            (hand_rigs[side]["root"] as Node3D).visible = false
            tracked_hands.erase(side)
            hand_smoothed_points.erase(side)
            _release_hand_web(str(side))
            hand_pose_state[side] = false

    if training_hand_seen and not training_pose_seen and training_status_label:
        training_status_label.text = "Рука найдена. Согни указательный и безымянный пальцы, оставив средний и мизинец вытянутыми."
    elif training_pose_seen and not training_release_seen and training_status_label:
        training_status_label.text = "Жест распознан. Разожми пальцы, чтобы завершить обучение."
    elif training_release_seen and training_status_label:
        training_status_label.text = "Отлично! Жест и отпускание распознаны. Можно начинать."
        training_start_button.disabled = false

func _landmark_to_camera(point: Dictionary) -> Vector3:
    var x := (float(point.get("x", 0.5)) - 0.5) * 0.82
    var y := (0.5 - float(point.get("y", 0.5))) * 0.62
    var z := -0.62 + clampf(float(point.get("z", 0.0)) * 0.35, -0.18, 0.18)
    return Vector3(x, y, z)

func _create_hand_rig(side: String) -> Dictionary:
    var root := Node3D.new()
    root.name = "SpiderGlove_" + side
    camera.add_child(root)

    var glove_mat := StandardMaterial3D.new()
    glove_mat.albedo_color = Color(0.012, 0.014, 0.019)
    glove_mat.roughness = 0.82
    var seam_mat := StandardMaterial3D.new()
    seam_mat.albedo_color = Color(0.18, 0.025, 0.035)
    seam_mat.metallic = 0.25
    var joints: Array[MeshInstance3D] = []
    for i in range(21):
        var joint := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 0.009 if i > 0 else 0.014
        sphere.height = sphere.radius * 2.0
        joint.mesh = sphere
        joint.material_override = glove_mat
        root.add_child(joint)
        joints.append(joint)

    var bones: Array[MeshInstance3D] = []
    for pair in HAND_BONE_PAIRS:
        var bone := MeshInstance3D.new()
        var segment := CapsuleMesh.new()
        segment.radius = 0.011
        segment.height = 1.0
        segment.radial_segments = 8
        segment.rings = 4
        bone.mesh = segment
        bone.material_override = glove_mat
        root.add_child(bone)
        bones.append(bone)

    var palm := MeshInstance3D.new()
    var palm_mesh := SphereMesh.new()
    palm_mesh.radius = 0.052
    palm_mesh.height = 0.08
    palm.mesh = palm_mesh
    palm.scale = Vector3(1.25, 1.0, 0.42)
    palm.material_override = glove_mat
    root.add_child(palm)

    var palm_plate := MeshInstance3D.new()
    var palm_plate_mesh := BoxMesh.new()
    palm_plate_mesh.size = Vector3(0.092, 0.102, 0.016)
    palm_plate.mesh = palm_plate_mesh
    palm_plate.material_override = glove_mat
    root.add_child(palm_plate)

    var knuckle_marks: Array[MeshInstance3D] = []
    for i in range(4):
        var mark := MeshInstance3D.new()
        var mark_mesh := SphereMesh.new()
        mark_mesh.radius = 0.009
        mark_mesh.height = 0.012
        mark.mesh = mark_mesh
        mark.material_override = seam_mat
        root.add_child(mark)
        knuckle_marks.append(mark)

    var cuff := MeshInstance3D.new()
    var cuff_mesh := CylinderMesh.new()
    cuff_mesh.top_radius = 0.034
    cuff_mesh.bottom_radius = 0.039
    cuff_mesh.height = 0.06
    cuff.mesh = cuff_mesh
    cuff.material_override = seam_mat
    root.add_child(cuff)

    var shooter := MeshInstance3D.new()
    var shooter_mesh := BoxMesh.new()
    shooter_mesh.size = Vector3(0.05, 0.018, 0.06)
    shooter.mesh = shooter_mesh
    shooter.material_override = seam_mat
    root.add_child(shooter)
    return {"root": root, "joints": joints, "bones": bones, "palm": palm, "palm_plate": palm_plate, "knuckle_marks": knuckle_marks, "cuff": cuff, "shooter": shooter}

func _update_hand_rig(side: String, points: Array[Vector3]) -> void:
    var rig: Dictionary
    if not hand_rigs.has(side):
        rig = _create_hand_rig(side)
        hand_rigs[side] = rig
    else:
        rig = hand_rigs[side]
    (rig["root"] as Node3D).visible = true

    var joints: Array = rig["joints"]
    for i in range(21):
        joints[i].position = points[i]

    var bones: Array = rig["bones"]
    for i in range(HAND_BONE_PAIRS.size()):
        var pair: Array = HAND_BONE_PAIRS[i]
        var start: Vector3 = points[pair[0]]
        var finish: Vector3 = points[pair[1]]
        var direction := finish - start
        bones[i].position = (start + finish) * 0.5
        if direction.length() > 0.001:
            bones[i].scale = Vector3(1.0, direction.length(), 1.0)
            bones[i].quaternion = Quaternion(Vector3.UP, direction.normalized())

    var palm_center := (points[0] + points[5] + points[9] + points[17]) * 0.25
    (rig["palm"] as MeshInstance3D).position = palm_center
    var across_palm := (points[5] - points[17]).normalized()
    var finger_axis := (points[9] - points[0]).normalized()
    var palm_normal := across_palm.cross(finger_axis).normalized()
    if palm_normal.length() < 0.1:
        palm_normal = Vector3(0, 0, 1)
    var palm_basis := Basis(across_palm, finger_axis, palm_normal).orthonormalized()
    var palm_plate := rig["palm_plate"] as MeshInstance3D
    palm_plate.position = palm_center + palm_normal * 0.012
    palm_plate.basis = palm_basis
    var knuckle_marks: Array = rig["knuckle_marks"]
    for i in range(4):
        var finger_base: Vector3 = points[[5, 9, 13, 17][i]]
        knuckle_marks[i].position = finger_base + palm_normal * 0.014
    var forearm_direction := (points[9] - points[0]).normalized()
    (rig["cuff"] as MeshInstance3D).position = points[0] - forearm_direction * 0.035
    (rig["cuff"] as MeshInstance3D).quaternion = Quaternion(Vector3.UP, forearm_direction)
    (rig["shooter"] as MeshInstance3D).position = points[0] - forearm_direction * 0.005 + Vector3(0, 0.035, 0.012)

func _is_web_pose(points: Array[Vector3]) -> bool:
    # Web-shooter pose: curl index + ring, keep middle + pinky extended.
    # Compare each fingertip to its PIP joint to reduce hand-size sensitivity.
    var index_folded := points[8].distance_to(points[6]) < points[6].distance_to(points[5]) * 1.08
    var ring_folded := points[16].distance_to(points[14]) < points[14].distance_to(points[13]) * 1.08
    var middle_extended := points[12].distance_to(points[10]) > points[10].distance_to(points[9]) * 1.12
    var pinky_extended := points[20].distance_to(points[18]) > points[18].distance_to(points[17]) * 1.10
    return index_folded and ring_folded and middle_extended and pinky_extended

func _hand_palm_direction(points: Array[Vector3]) -> Vector3:
    # The index finger is held extended in the web-shooting pose, so its
    # tracked direction is the most stable hand-controlled aiming vector.
    var direction := (points[8] - points[5]).normalized()
    if direction.length() < 0.1:
        direction = (points[8] - points[0]).normalized()
    if direction.length() < 0.1:
        direction = Vector3(0, 0, -1)
    return direction

func _fire_from_hand(side: String, points: Array[Vector3]) -> void:
    var origin := camera.to_global(points[0])
    var direction := (camera.global_basis * _hand_palm_direction(points)).normalized()
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * web_range)
    query.collision_mask = 1
    query.exclude = [player_body.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        hand_webs[side] = {
            "attached": false,
            "anchor": Vector3.ZERO,
            "end": origin + direction * web_range,
            "length": 0.0,
            "flight": 0.35
        }
        return
    var anchor: Vector3 = hit.position
    hand_webs[side] = {
        "attached": true,
        "anchor": anchor,
        "end": anchor,
        "length": clampf(origin.distance_to(anchor), 3.2, web_range),
        "flight": 0.0
    }

func _release_hand_web(side: String) -> void:
    hand_webs.erase(side)
    if web_owner == side:
        web_owner = ""


func _update_hand_aim() -> void:
    if tracked_hands.is_empty():
        aim_valid = false
        aim_dot.visible = false
        return
    var side = "Right" if tracked_hands.has("Right") else tracked_hands.keys()[0]
    for candidate in tracked_hands.keys():
        if bool(hand_pose_state.get(candidate, false)):
            side = candidate
            break
    var points: Array[Vector3] = tracked_hands[side]
    var origin := camera.to_global(points[0])
    var direction := (camera.global_basis * _hand_palm_direction(points)).normalized()
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * web_range)
    query.collision_mask = 1
    query.exclude = [player_body.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    aim_valid = not hit.is_empty()
    aim_dot.visible = true
    aim_dot.global_position = hit.position if aim_valid else origin + direction * web_range
    (aim_dot.material_override as StandardMaterial3D).albedo_color = Color(0.20, 1.0, 0.35) if aim_valid else Color(1.0, 0.25, 0.18)


func _build_web_visual() -> void:
    web_line = ImmediateMesh.new()
    web_mesh = MeshInstance3D.new()
    web_mesh.name = "DebugWebLine"
    web_mesh.mesh = web_line
    add_child(web_mesh)

func _build_aim_dot() -> void:
    aim_dot = MeshInstance3D.new()
    aim_dot.name = "DebugAimReticle"
    var sphere := SphereMesh.new()
    sphere.radius = 0.10
    sphere.height = 0.20
    aim_dot.mesh = sphere
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(1.0, 0.25, 0.18)
    aim_dot.material_override = mat
    add_child(aim_dot)

func _make_building_material(rng: RandomNumberGenerator) -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
uniform vec3 wall_color : source_color = vec3(0.12, 0.17, 0.24);
uniform vec3 window_color : source_color = vec3(0.75, 0.86, 1.0);
uniform vec2 window_grid = vec2(7.0, 18.0);
uniform float night_factor = 0.42;
void fragment() {
    vec2 grid_uv = UV * window_grid;
    vec2 cell = fract(grid_uv);
    vec2 edge_dist = min(cell, vec2(1.0) - cell);
    float frame = step(0.10, edge_dist.x) * step(0.12, edge_dist.y);
    float row_id = floor(grid_uv.y);
    float col_id = floor(grid_uv.x);
    float hash_value = fract(sin(dot(vec2(row_id, col_id), vec2(12.9898, 78.233))) * 43758.5453);
    float lit = step(0.34, hash_value);
    float window_mask = frame * mix(0.18, 1.0, lit);
    ALBEDO = mix(wall_color, window_color, window_mask * 0.88);
    METALLIC = 0.16;
    ROUGHNESS = 0.72;
    EMISSION = window_color * window_mask * night_factor;
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    mat.set_shader_parameter("wall_color", Color(0.10 + rng.randf() * 0.09, 0.15 + rng.randf() * 0.10, 0.22 + rng.randf() * 0.13))
    mat.set_shader_parameter("window_color", Color(0.72, 0.84, 1.0))
    mat.set_shader_parameter("window_grid", Vector2(7.0, 18.0))
    return mat

func _build_test_city() -> void:
    city_root = Node3D.new()
    city_root.name = "TemporaryCollisionTestCity"
    add_child(city_root)

    var ground_body := StaticBody3D.new()
    ground_body.name = "Ground"
    ground_body.position.y = -0.25
    var ground_shape_node := CollisionShape3D.new()
    var ground_shape := BoxShape3D.new()
    ground_shape.size = Vector3(420, 0.5, 420)
    ground_shape_node.shape = ground_shape
    ground_body.add_child(ground_shape_node)
    var ground_visual := MeshInstance3D.new()
    var ground_box := BoxMesh.new()
    ground_box.size = ground_shape.size
    ground_visual.mesh = ground_box
    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.10, 0.12, 0.15)
    ground_mat.roughness = 1.0
    ground_visual.material_override = ground_mat
    ground_body.add_child(ground_visual)
    city_root.add_child(ground_body)

    var rng := RandomNumberGenerator.new()
    rng.seed = 73421
    for x in range(-7, 8):
        for z in range(-7, 8):
            if abs(x) < 2 and abs(z) < 2:
                continue
            var height := rng.randf_range(14.0, 64.0)
            var width := rng.randf_range(8.0, 12.0)
            if x == SPAWN_BUILDING_X and z == SPAWN_BUILDING_Z:
                height = SPAWN_BUILDING_HEIGHT
                width = SPAWN_BUILDING_WIDTH
            var body := StaticBody3D.new()
            body.name = "Building_%d_%d" % [x, z]
            body.position = Vector3(x * 21.0, height * 0.5, z * 21.0)
            var shape_node := CollisionShape3D.new()
            var shape := BoxShape3D.new()
            shape.size = Vector3(width, height, width)
            shape_node.shape = shape
            body.add_child(shape_node)
            var visual := MeshInstance3D.new()
            var box := BoxMesh.new()
            box.size = shape.size
            visual.mesh = box
            visual.material_override = _make_building_material(rng)
            body.add_child(visual)
            city_root.add_child(body)

    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = ProceduralSkyMaterial.new()
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.62, 0.72)
    env.ambient_light_energy = 0.65
    world_env.environment = env
    add_child(world_env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.15
    add_child(sun)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("recalibrate_gyro"):
        _reset_gyro_center()
    elif event.is_action_pressed("toggle_gyro"):
        gyro_enabled = not gyro_enabled
    elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not gyro_enabled:
        yaw -= event.relative.x * 0.0025
        pitch = clampf(pitch - event.relative.y * 0.0025, -1.45, 1.45)
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
            _debug_fire_web()
        else:
            _release_web()

func _physics_process(delta: float) -> void:
    if not training_complete:
        return
    if not xr_active:
        if gyro_enabled:
            _update_gyro(delta)
        camera.rotation = Vector3(pitch, yaw, 0.0)

    if hand_tracking_started:
        _update_hand_aim()
    else:
        _update_aim()
    var has_hand_tether := false
    for side in hand_webs.keys():
        var tether: Dictionary = hand_webs[side]
        if bool(tether.get("attached", false)):
            has_hand_tether = true
        else:
            tether["flight"] = float(tether.get("flight", 0.0)) - delta
            if float(tether["flight"]) <= 0.0:
                hand_webs.erase(side)
            else:
                hand_webs[side] = tether

    if has_hand_tether:
        _update_multi_web_swing(delta)
    elif web_attached:
        _update_swing(delta)
    else:
        player_body.velocity.y -= gravity * delta
        player_body.move_and_slide()

    if web_visible and not web_attached:
        web_flight_left -= delta
        if web_flight_left <= 0.0:
            web_visible = false

    _draw_web()
    if status_label:
        status_label.text = "SPIDER VR | " + ("XR ACTIVE (unverified)" if xr_active else "XR NOT ACTIVE")
        status_label.text += "\n" + xr_status
        status_label.text += "\n" + camera_permission_status
        status_label.text += "\nSpawn: rooftop | Building collision: ON | Procedural window facade: ON"
        status_label.text += "\nHand tracking: " + ("MEDIAPIPE ACTIVE" if hand_tracking_started else "WAITING") + " | tracked: " + str(tracked_hands.size())

func _update_aim() -> void:
    var mat := aim_dot.material_override as StandardMaterial3D
    var origin := camera.global_position
    var end := origin - camera.global_basis.z * web_range
    var query := PhysicsRayQueryParameters3D.create(origin, end)
    query.collision_mask = 1
    query.exclude = [player_body.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    aim_valid = not hit.is_empty()
    if aim_valid:
        aim_point = hit.position
        aim_dot.global_position = aim_point
        mat.albedo_color = Color(0.20, 1.0, 0.35)
        aim_dot.visible = true
    else:
        aim_point = end
        aim_dot.global_position = end
        mat.albedo_color = Color(1.0, 0.25, 0.18)
        aim_dot.visible = true

func _debug_fire_web() -> void:
    web_end = aim_point
    web_origin = camera.global_position
    web_owner = ""
    web_visible = true
    if not aim_valid:
        web_attached = false
        web_flight_left = 0.28
        return
    web_anchor = aim_point
    var head_pos := camera.global_position
    rope_length = clampf(head_pos.distance_to(web_anchor), 5.0, web_range)
    web_attached = true

func _update_swing(delta: float) -> void:
    # The web behaves like a real tether: gravity creates the pendulum swing,
    # while a slow winch continuously shortens the rope and draws the player in.
    var camera_offset := camera.global_position - player_body.global_position
    var head_pos := player_body.global_position + camera_offset
    var offset := head_pos - web_anchor
    var distance := offset.length()
    var radial := offset.normalized() if distance > 0.001 else Vector3.UP

    # Slow, steady pull-in. This must not cancel the sideways swing momentum.
    rope_length = maxf(3.2, rope_length - web_reel_speed * delta)
    player_body.velocity += Vector3.DOWN * gravity * delta
    player_body.velocity += -radial * web_pull_acceleration * delta

    # Predict the next head position and keep the tether taut.
    var predicted_head := head_pos + player_body.velocity * delta
    var predicted_offset := predicted_head - web_anchor
    var predicted_distance := predicted_offset.length()
    if predicted_distance > rope_length:
        var direction := predicted_offset / maxf(predicted_distance, 0.001)
        var extension := predicted_distance - rope_length
        var corrected_head := web_anchor + direction * rope_length
        player_body.global_position = corrected_head - camera_offset

        # Remove only outward velocity. Tangential velocity remains, so the
        # player keeps swinging instead of being glued motionless to the anchor.
        var radial_speed := player_body.velocity.dot(direction)
        if radial_speed > 0.0:
            player_body.velocity -= direction * radial_speed

        # Gentle rope tension, scaled to how far the tether stretched.
        var tension_accel := minf(7.0, extension * 5.0)
        player_body.velocity -= direction * tension_accel * delta

    player_body.move_and_slide()

    # Re-check after collision resolution so the rope cannot silently go slack.
    var final_head := camera.global_position
    var final_offset := final_head - web_anchor
    var final_distance := final_offset.length()
    if final_distance > rope_length:
        var direction := final_offset / maxf(final_distance, 0.001)
        var corrected_head := web_anchor + direction * rope_length
        player_body.global_position -= final_head - corrected_head
        var outward_speed := player_body.velocity.dot(direction)
        if outward_speed > 0.0:
            player_body.velocity -= direction * outward_speed

func _update_multi_web_swing(delta: float) -> void:
    player_body.velocity += Vector3.DOWN * gravity * delta
    var attached_count := 0
    for side in hand_webs.keys():
        var tether: Dictionary = hand_webs[side]
        if bool(tether.get("attached", false)):
            attached_count += 1
    for side in hand_webs.keys():
        var tether: Dictionary = hand_webs[side]
        if not bool(tether.get("attached", false)):
            continue
        tether["length"] = maxf(3.2, float(tether["length"]) - web_reel_speed * delta)
        hand_webs[side] = tether
        var anchor: Vector3 = tether["anchor"]
        var tether_point := camera.global_position
        if tracked_hands.has(side):
            tether_point = camera.to_global(tracked_hands[side][0])
        var offset := tether_point - anchor
        if offset.length() > 0.001:
            player_body.velocity += -offset.normalized() * (web_pull_acceleration * delta / maxf(1.0, float(attached_count)))

    # Solve both ropes iteratively. Tangential velocity survives, so two lines
    # can constrain the body without turning the player into a motionless point.
    for iteration in range(3):
        for side in hand_webs.keys():
            var tether: Dictionary = hand_webs[side]
            if not bool(tether.get("attached", false)):
                continue
            var anchor: Vector3 = tether["anchor"]
            var length := float(tether["length"])
            var tether_point := camera.global_position
            if tracked_hands.has(side):
                tether_point = camera.to_global(tracked_hands[side][0])
            var offset := tether_point - anchor
            var distance := offset.length()
            if distance <= length or distance < 0.001:
                continue
            var direction := offset / distance
            var extension := distance - length
            var corrected_hand := anchor + direction * length
            player_body.move_and_collide(corrected_hand - tether_point, false)
            var radial_speed := player_body.velocity.dot(direction)
            if radial_speed > 0.0:
                player_body.velocity -= direction * radial_speed
            player_body.velocity -= direction * minf(7.0, extension * 5.0) * delta

    player_body.move_and_slide()

func _draw_web() -> void:
    web_line.clear_surfaces()
    var has_lines := web_visible or not hand_webs.is_empty()
    if not has_lines:
        return
    web_line.surface_begin(Mesh.PRIMITIVE_LINES)
    web_line.surface_set_color(Color(0.92, 0.96, 1.0))
    if web_visible:
        web_line.surface_add_vertex(web_origin if web_owner != "" else camera.global_position)
        web_line.surface_add_vertex(web_anchor if web_attached else web_end)
    for side in hand_webs.keys():
        var tether: Dictionary = hand_webs[side]
        var line_start := camera.global_position
        if tracked_hands.has(side):
            line_start = camera.to_global(tracked_hands[side][0])
        var line_end: Vector3 = tether["anchor"] if bool(tether.get("attached", false)) else tether["end"]
        web_line.surface_add_vertex(line_start)
        web_line.surface_add_vertex(line_end)
    web_line.surface_end()

func _release_web() -> void:
    web_attached = false
    web_visible = false
    web_owner = ""
    hand_webs.clear()

func _update_gyro(delta: float) -> void:
    var angular_velocity: Vector3 = Input.get_gyroscope() - gyro_offset
    yaw -= angular_velocity.y * delta * gyro_sensitivity
    pitch = clampf(pitch - angular_velocity.x * delta * gyro_sensitivity, -1.50, 1.50)

func _reset_gyro_center() -> void:
    gyro_offset = Input.get_gyroscope()
    yaw = 0.0
    pitch = 0.0
