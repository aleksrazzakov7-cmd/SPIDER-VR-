extends Node3D

@export var gyro_enabled := true
@export_range(0.1, 3.0, 0.05) var gyro_sensitivity := 1.0
@export var gravity := 24.0
@export var web_range := 110.0
@export var web_reel_speed := 0.28
@export var web_pull_acceleration := 3.5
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
    _request_camera_permission()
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
    startup_panel.offset_left = -300
    startup_panel.offset_right = 300
    startup_panel.offset_top = -205
    startup_panel.offset_bottom = 205
    layer.add_child(startup_panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    startup_panel.add_child(column)
    var title := Label.new()
    title.text = "SPIDER VR — УПРАВЛЕНИЕ"
    title.add_theme_font_size_override("font_size", 25)
    column.add_child(title)

    var controls := Label.new()
    controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    controls.text = "ВЗГЛЯД: гироскоп телефона.\nR: заново выставить центр гироскопа.\nG: включить/выключить гироскоп (тест).\nПК: удерживай левую кнопку мыши для тестового выстрела, отпусти для сброса паутины.\n\nПЛАНИРУЕМОЕ УПРАВЛЕНИЕ: средний + безымянный палец — выстрел; разжать — отпустить; другая рука — круглое меню режимов.\n\nОТСЛЕЖИВАНИЕ РУК ПОКА НЕ ПОДКЛЮЧЕНО. Разрешение камеры само по себе пальцы не распознаёт."
    controls.add_theme_font_size_override("font_size", 17)
    column.add_child(controls)

    var close_button := Button.new()
    close_button.text = "ПОНЯТНО"
    close_button.custom_minimum_size.y = 48
    close_button.pressed.connect(func(): startup_panel.visible = false)
    column.add_child(close_button)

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
        status_label.text += "\nHand tracking: NOT CONNECTED | Aim: temporary head-ray test"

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

func _draw_web() -> void:
    web_line.clear_surfaces()
    if not web_visible:
        return
    web_line.surface_begin(Mesh.PRIMITIVE_LINES)
    web_line.surface_set_color(Color(0.92, 0.96, 1.0))
    web_line.surface_add_vertex(camera.global_position)
    web_line.surface_add_vertex(web_anchor if web_attached else web_end)
    web_line.surface_end()

func _release_web() -> void:
    web_attached = false
    web_visible = false

func _update_gyro(delta: float) -> void:
    var angular_velocity: Vector3 = Input.get_gyroscope() - gyro_offset
    yaw -= angular_velocity.y * delta * gyro_sensitivity
    pitch = clampf(pitch - angular_velocity.x * delta * gyro_sensitivity, -1.50, 1.50)

func _reset_gyro_center() -> void:
    gyro_offset = Input.get_gyroscope()
    yaw = 0.0
    pitch = 0.0
