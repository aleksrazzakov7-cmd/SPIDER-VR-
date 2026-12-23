extends Node3D

@export var gyro_enabled := true
@export_range(0.1, 3.0, 0.05) var gyro_sensitivity := 1.0
@export var move_speed := 12.0
@export var gravity := 24.0
@export var web_range := 110.0
@export var swing_pull := 18.0

var camera: XRCamera3D
var xr_origin: XROrigin3D
var status_label: Label
var gyro_offset := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var city_root: Node3D
var xr_interface: XRInterface
var xr_active := false
var xr_status := "VR not initialized"

var player_velocity := Vector3.ZERO
var web_anchor := Vector3.ZERO
var web_attached := false
var rope_length := 0.0
var web_mesh: MeshInstance3D
var web_line: ImmediateMesh
var web_button: Button
var web_held := false

func _ready() -> void:
    _build_test_city()
    _build_camera()
    _build_web_visual()
    _build_hud()
    _initialize_mobile_vr()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _reset_gyro_center()

func _initialize_mobile_vr() -> void:
    xr_interface = XRServer.find_interface("Native mobile")
    if xr_interface == null:
        xr_status = "Native mobile VR interface unavailable"
        return
    if xr_interface.initialize():
        get_viewport().use_xr = true
        xr_active = true
        xr_status = "Mobile VR interface initialized"
    else:
        xr_status = "Mobile VR initialization failed; sensor fallback"

func _build_camera() -> void:
    xr_origin = XROrigin3D.new()
    xr_origin.name = "XROrigin"
    xr_origin.position = Vector3(0, 1.7, 0)
    add_child(xr_origin)
    camera = XRCamera3D.new()
    camera.name = "HeadCamera"
    camera.current = true
    xr_origin.add_child(camera)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 18)
    panel.custom_minimum_size = Vector2(390, 105)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "SPIDER VR | STARTING"
    column.add_child(status_label)
    var help := Label.new()
    help.text = "R: recenter | G: gyro | Desktop: hold left mouse to shoot web"
    column.add_child(help)
    web_button = Button.new()
    web_button.text = "HOLD TO SHOOT WEB"
    web_button.custom_minimum_size = Vector2(240, 76)
    web_button.anchor_left = 1.0
    web_button.anchor_top = 1.0
    web_button.anchor_right = 1.0
    web_button.anchor_bottom = 1.0
    web_button.offset_left = -270
    web_button.offset_top = -115
    web_button.offset_right = -24
    web_button.offset_bottom = -28
    layer.add_child(web_button)
    web_button.button_down.connect(_on_web_down)
    web_button.button_up.connect(_on_web_up)

func _build_web_visual() -> void:
    web_line = ImmediateMesh.new()
    web_mesh = MeshInstance3D.new()
    web_mesh.name = "WebLine"
    web_mesh.mesh = web_line
    add_child(web_mesh)

func _build_test_city() -> void:
    city_root = Node3D.new()
    city_root.name = "TemporaryTestCity"
    add_child(city_root)

    var ground_body := StaticBody3D.new()
    ground_body.position.y = -0.5
    var ground_shape := CollisionShape3D.new()
    var ground_box := BoxShape3D.new()
    ground_box.size = Vector3(260, 1, 260)
    ground_shape.shape = ground_box
    ground_body.add_child(ground_shape)
    var ground_visual := MeshInstance3D.new()
    var plane := BoxMesh.new()
    plane.size = Vector3(260, 0.3, 260)
    ground_visual.mesh = plane
    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.10, 0.12, 0.15)
    ground_mat.roughness = 1.0
    ground_visual.material_override = ground_mat
    ground_body.add_child(ground_visual)
    city_root.add_child(ground_body)

    var rng := RandomNumberGenerator.new()
    rng.seed = 73421
    for x in range(-5, 6):
        for z in range(-5, 6):
            if abs(x) < 2 and abs(z) < 2:
                continue
            var height := rng.randf_range(12.0, 58.0)
            var width := rng.randf_range(7.0, 12.0)
            var body := StaticBody3D.new()
            body.name = "Building_%d_%d" % [x, z]
            body.position = Vector3(x * 19.0, height * 0.5, z * 19.0)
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
            _on_web_down()
        else:
            _on_web_up()

func _physics_process(delta: float) -> void:
    if not xr_active:
        if gyro_enabled:
            _update_gyro(delta)
        camera.rotation = Vector3(pitch, yaw, 0.0)

    var move := Vector3.ZERO
    if Input.is_action_pressed("move_forward"):
        move.z -= 1.0
    if Input.is_action_pressed("move_back"):
        move.z += 1.0
    if Input.is_action_pressed("move_left"):
        move.x -= 1.0
    if Input.is_action_pressed("move_right"):
        move.x += 1.0

    if move.length_squared() > 0.0 and not web_attached:
        var direction := camera.global_basis * move.normalized()
        player_velocity += direction * move_speed * delta

    if web_held and not web_attached:
        _try_attach_web()
    if web_attached:
        _update_swing(delta)
    else:
        player_velocity.y -= gravity * delta
        xr_origin.global_position += player_velocity * delta
        if xr_origin.global_position.y < 2.0:
            xr_origin.global_position.y = 2.0
            player_velocity.y = maxf(player_velocity.y, 0.0)

    _draw_web()
    if status_label:
        status_label.text = "SPIDER VR | " + ("VR INITIALIZED" if xr_active else "SENSOR FALLBACK")
        status_label.text += "\n" + xr_status
        status_label.text += "\nWeb: " + ("ATTACHED - release to let go" if web_attached else "hold button and look at a building")
        status_label.text += " | Gyro " + ("ON" if gyro_enabled else "OFF")

func _try_attach_web() -> void:
    var origin := camera.global_position
    var end := origin - camera.global_basis.z * web_range
    var query := PhysicsRayQueryParameters3D.create(origin, end)
    query.collision_mask = 1
    query.exclude = []
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return
    web_anchor = hit.position
    var player_pos := xr_origin.global_position
    rope_length = clampf(player_pos.distance_to(web_anchor), 7.0, web_range)
    web_attached = true
    if player_velocity.length() < 5.0:
        player_velocity += -camera.global_basis.z * 5.0

func _update_swing(delta: float) -> void:
    player_velocity.y -= gravity * delta
    var position := xr_origin.global_position
    var offset := position - web_anchor
    var distance := offset.length()
    if distance > rope_length:
        var radial := offset / maxf(distance, 0.001)
        position = web_anchor + radial * rope_length
        var outward_speed := player_velocity.dot(radial)
        if outward_speed > 0.0:
            player_velocity -= radial * outward_speed
        var tangent := player_velocity - radial * player_velocity.dot(radial)
        player_velocity = tangent
        player_velocity += Vector3.DOWN * swing_pull * delta
    position += player_velocity * delta
    xr_origin.global_position = position
    if position.y < 2.0:
        web_attached = false
        player_velocity.y = maxf(player_velocity.y, 0.0)

func _draw_web() -> void:
    web_line.clear_surfaces()
    if not web_attached:
        return
    web_line.surface_begin(Mesh.PRIMITIVE_LINES)
    web_line.surface_set_color(Color(0.92, 0.96, 1.0))
    web_line.surface_add_vertex(camera.global_position)
    web_line.surface_add_vertex(web_anchor)
    web_line.surface_end()

func _on_web_down() -> void:
    web_held = true

func _on_web_up() -> void:
    web_held = false
    web_attached = false

func _update_gyro(delta: float) -> void:
    var angular_velocity: Vector3 = Input.get_gyroscope() - gyro_offset
    yaw -= angular_velocity.y * delta * gyro_sensitivity
    pitch = clampf(pitch - angular_velocity.x * delta * gyro_sensitivity, -1.50, 1.50)

func _reset_gyro_center() -> void:
    gyro_offset = Input.get_gyroscope()
    yaw = 0.0
    pitch = 0.0
