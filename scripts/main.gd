extends Node3D

# Prototype note:
# Godot exposes the Android gyroscope as angular velocity in radians/second.
# This is a first sensor-integration pass, not a claim of hardware validation.
# The on-device test is still required to confirm axis mapping, permissions,
# drift and headset comfort on the target Samsung phone.

@export var gyro_enabled := true
@export_range(0.1, 3.0, 0.05) var gyro_sensitivity := 1.0
@export var move_speed := 12.0

var camera: XRCamera3D
var xr_origin: XROrigin3D
var status_label: Label
var gyro_offset := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var sensor_seen := false
var city_root: Node3D
var xr_interface: XRInterface
var xr_active := false
var xr_status := "VR not initialized"

func _ready() -> void:
    _build_test_city()
    _build_camera()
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
        xr_status = "Mobile VR active: headset tracking"
    else:
        xr_status = "Mobile VR initialization failed; sensor fallback"

func _build_camera() -> void:
    xr_origin = XROrigin3D.new()
    xr_origin.name = "XROrigin"
    xr_origin.position = Vector3(0, 1.7, 0)
    add_child(xr_origin)

    camera = XRCamera3D.new()
    camera.name = "HeadCamera"
    camera.position = Vector3.ZERO
    camera.current = true
    xr_origin.add_child(camera)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 18)
    panel.custom_minimum_size = Vector2(360, 116)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    status_label = Label.new()
    status_label.text = "SPIDER VR | SENSOR STARTING"
    column.add_child(status_label)
    var help := Label.new()
    help.text = "Editor: WASD + mouse | R: gyro center | G: gyro on/off"
    column.add_child(help)
    var note := Label.new()
    note.text = "Temporary test city. Android sensor validation pending."
    column.add_child(note)

func _build_test_city() -> void:
    city_root = Node3D.new()
    city_root.name = "TemporaryTestCity"
    add_child(city_root)

    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(260, 260)
    ground.mesh = plane
    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.10, 0.12, 0.15)
    ground_mat.roughness = 1.0
    ground.material_override = ground_mat
    ground.position.y = -0.15
    city_root.add_child(ground)

    var rng := RandomNumberGenerator.new()
    rng.seed = 73421
    var building_mat := StandardMaterial3D.new()
    building_mat.albedo_color = Color(0.22, 0.27, 0.34)
    building_mat.metallic = 0.18
    building_mat.roughness = 0.72

    for x in range(-5, 6):
        for z in range(-5, 6):
            if abs(x) < 2 and abs(z) < 2:
                continue
            var height := rng.randf_range(12.0, 58.0)
            var width := rng.randf_range(7.0, 12.0)
            var building := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = Vector3(width, height, width)
            building.mesh = mesh
            building.material_override = building_mat
            building.position = Vector3(x * 19.0, height * 0.5, z * 19.0)
            city_root.add_child(building)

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
    elif event is InputEventMouseButton and event.pressed:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
    if not xr_active:
        if gyro_enabled:
            _update_gyro(delta)
        else:
            _update_keyboard_look(delta)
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
    if move.length_squared() > 0.0:
        move = camera.global_basis * move.normalized()
        camera.position += move * move_speed * delta

    if status_label:
        var gyro := Input.get_gyroscope()
        status_label.text = "SPIDER VR | GYRO " + ("ON" if gyro_enabled else "OFF")
        status_label.text += "\nSensor: " + ("receiving data" if gyro.length_squared() > 0.000001 else "no motion data")
        status_label.text += "\\n" + xr_status
        status_label.text += " | R recalibrate | G toggle"

func _update_gyro(delta: float) -> void:
    var angular_velocity: Vector3 = Input.get_gyroscope()
    if angular_velocity.length_squared() > 0.000001:
        sensor_seen = true
    var corrected := angular_velocity - gyro_offset
    # Integrate angular velocity. Axis mapping and sign must be verified on device.
    yaw -= corrected.y * delta * gyro_sensitivity
    pitch = clampf(pitch - corrected.x * delta * gyro_sensitivity, -1.50, 1.50)

func _update_keyboard_look(_delta: float) -> void:
    pass

func _reset_gyro_center() -> void:
    gyro_offset = Input.get_gyroscope()
    yaw = 0.0
    pitch = 0.0
