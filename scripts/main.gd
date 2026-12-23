extends Node3D

@export var gyro_enabled := true
@export_range(0.1, 3.0, 0.05) var gyro_sensitivity := 1.0
@export var gravity := 24.0
@export var web_range := 110.0
@export var swing_pull := 18.0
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

var web_anchor := Vector3.ZERO
var web_attached := false
var rope_length := 0.0
var web_mesh: MeshInstance3D
var web_line: ImmediateMesh
var aim_dot: MeshInstance3D
var aim_valid := false
var aim_point := Vector3.ZERO
var debug_web_held := false

func _ready() -> void:
    _build_test_city()
    _build_player()
    _build_web_visual()
    _build_aim_dot()
    _build_status()
    _request_camera_permission()
    _initialize_mobile_vr()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _reset_gyro_center()

func _request_camera_permission() -> void:
    if OS.get_name() != "Android":
        camera_permission_status = "Camera tracking needs Android hand-tracking bridge"
        return
    var granted := OS.get_granted_permissions()
    if "android.permission.CAMERA" in granted:
        camera_permission_status = "Android camera permission granted"
    else:
        var requested := OS.request_permissions()
        camera_permission_status = "Permission request sent: " + str(requested)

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
    player_body.position = Vector3(0, player_height * 0.5 + 0.03, 0)
    add_child(player_body)

    var capsule := CapsuleShape3D.new()
    capsule.radius = player_radius
    capsule.height = player_height
    var collision := CollisionShape3D.new()
    collision.shape = capsule
    player_body.add_child(collision)

    xr_origin = XROrigin3D.new()
    xr_origin.name = "XROrigin"
    xr_origin.position = Vector3(0, 0, 0)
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
    panel.custom_minimum_size = Vector2(470, 150)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "SPIDER VR | STARTING"
    column.add_child(status_label)
    var help := Label.new()
    help.text = "Desktop debug: mouse click shoots/releases; R recenters gyro; G toggles gyro."
    column.add_child(help)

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
            var mat := StandardMaterial3D.new()
            mat.albedo_color = Color(0.16 + rng.randf() * 0.12, 0.20 + rng.randf() * 0.12, 0.28 + rng.randf() * 0.12)
            mat.metallic = 0.18
            mat.roughness = 0.72
            visual.material_override = mat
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
    if not xr_active:
        if gyro_enabled:
            _update_gyro(delta)
        camera.rotation = Vector3(pitch, yaw, 0.0)

    _update_aim()
    if web_attached:
        _update_swing(delta)
    else:
        player_body.velocity.y -= gravity * delta
        player_body.move_and_slide()

    _draw_web()
    if status_label:
        status_label.text = "SPIDER VR | " + ("XR ACTIVE (unverified)" if xr_active else "XR NOT ACTIVE")
        status_label.text += "\n" + xr_status
        status_label.text += "\n" + camera_permission_status
        status_label.text += "\nCollision body: ON | Buildings: temporary test geometry"
        status_label.text += "\nHand tracking: NOT CONNECTED | Aim dot: debug head-ray only"

func _update_aim() -> void:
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
        var mat := aim_dot.material_override as StandardMaterial3D
        mat.albedo_color = Color(0.20, 1.0, 0.35)
        aim_dot.visible = true
    else:
        aim_point = end
        aim_dot.global_position = end
        var mat := aim_dot.material_override as StandardMaterial3D
        mat.albedo_color = Color(1.0, 0.25, 0.18)
        aim_dot.visible = true

func _debug_fire_web() -> void:
    if not aim_valid:
        return
    web_anchor = aim_point
    var head_pos := player_body.global_position + Vector3.UP * player_height * 0.43
    rope_length = clampf(head_pos.distance_to(web_anchor), 5.0, web_range)
    web_attached = true
    if player_body.velocity.length() < 5.0:
        player_body.velocity += -camera.global_basis.z * 5.0

func _update_swing(delta: float) -> void:
    player_body.velocity.y -= gravity * delta
    var head_pos := player_body.global_position + Vector3.UP * player_height * 0.43
    var offset := head_pos - web_anchor
    var distance := offset.length()
    if distance > rope_length:
        var radial := offset / maxf(distance, 0.001)
        var corrected_head := web_anchor + radial * rope_length
        var corrected_body := corrected_head - Vector3.UP * player_height * 0.43
        player_body.global_position = corrected_body
        var outward_speed := player_body.velocity.dot(radial)
        if outward_speed > 0.0:
            player_body.velocity -= radial * outward_speed
        player_body.velocity += Vector3.DOWN * swing_pull * delta
    player_body.move_and_slide()

func _draw_web() -> void:
    web_line.clear_surfaces()
    if not web_attached:
        return
    web_line.surface_begin(Mesh.PRIMITIVE_LINES)
    web_line.surface_set_color(Color(0.92, 0.96, 1.0))
    web_line.surface_add_vertex(camera.global_position)
    web_line.surface_add_vertex(web_anchor)
    web_line.surface_end()

func _release_web() -> void:
    web_attached = false

func _update_gyro(delta: float) -> void:
    var angular_velocity: Vector3 = Input.get_gyroscope() - gyro_offset
    yaw -= angular_velocity.y * delta * gyro_sensitivity
    pitch = clampf(pitch - angular_velocity.x * delta * gyro_sensitivity, -1.50, 1.50)

func _reset_gyro_center() -> void:
    gyro_offset = Input.get_gyroscope()
    yaw = 0.0
    pitch = 0.0
