extends CanvasLayer

const BG := Color(0.018, 0.025, 0.043, 0.98)
const PANEL := Color(0.045, 0.060, 0.090, 0.98)
const ACCENT := Color(0.88, 0.12, 0.18)
const TEXT := Color(0.93, 0.95, 1.0)
const MUTED := Color(0.62, 0.68, 0.77)

var game: Node
var screen_root: Control
var content_box: VBoxContainer
var active_mission: Dictionary = {}
var selected_mission_id := 1
var current_objective := 0
var mission_marker: Node3D
var mission_hud: Label
var mission_active := false
var completed_missions: Dictionary = {}
var progress_path := "user://spider_vr_progress.cfg"
var pause_panel: PanelContainer

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 20
    game = get_parent()
    _load_progress()
    _build_shell()
    _show_main_menu()

func _process(_delta: float) -> void:
    if not mission_active or get_tree().paused or active_mission.is_empty():
        return
    var player := game.get("player_body") as Node3D
    if player == null:
        return
    var points: Array = active_mission.get("waypoints", [])
    if current_objective >= points.size():
        return
    var target: Vector3 = points[current_objective]
    if player.global_position.distance_to(target) <= 5.0:
        current_objective += 1
        if current_objective >= points.size():
            _complete_mission()
        else:
            _place_marker()
            _update_mission_hud()

func _build_shell() -> void:
    screen_root = Control.new()
    screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(screen_root)

    var backdrop := ColorRect.new()
    backdrop.color = BG
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    screen_root.add_child(backdrop)

    var glow := ColorRect.new()
    glow.color = Color(0.20, 0.025, 0.055, 0.18)
    glow.anchor_left = 0.0
    glow.anchor_right = 1.0
    glow.anchor_top = 0.0
    glow.anchor_bottom = 0.32
    screen_root.add_child(glow)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    screen_root.add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(560, 0)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel", _panel_style())
    center.add_child(panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 30)
    margin.add_theme_constant_override("margin_right", 30)
    margin.add_theme_constant_override("margin_top", 26)
    margin.add_theme_constant_override("margin_bottom", 26)
    panel.add_child(margin)

    content_box = VBoxContainer.new()
    content_box.add_theme_constant_override("separation", 13)
    margin.add_child(content_box)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = PANEL
    style.border_color = Color(0.34, 0.09, 0.14, 0.95)
    style.set_border_width_all(2)
    style.set_corner_radius_all(18)
    style.content_margin_left = 18
    style.content_margin_right = 18
    style.content_margin_top = 18
    style.content_margin_bottom = 18
    return style

func _clear_screen() -> void:
    for child in content_box.get_children():
        child.queue_free()

func _add_title(kicker: String, heading: String, subtitle: String) -> void:
    var top := Label.new()
    top.text = kicker
    top.add_theme_color_override("font_color", ACCENT)
    top.add_theme_font_size_override("font_size", 15)
    content_box.add_child(top)

    var title := Label.new()
    title.text = heading
    title.add_theme_color_override("font_color", TEXT)
    title.add_theme_font_size_override("font_size", 38)
    content_box.add_child(title)

    var desc := Label.new()
    desc.text = subtitle
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    desc.add_theme_color_override("font_color", MUTED)
    desc.add_theme_font_size_override("font_size", 16)
    content_box.add_child(desc)

func _make_button(caption: String, callback: Callable, primary := false) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0, 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 18)
    var normal := StyleBoxFlat.new()
    normal.bg_color = ACCENT if primary else Color(0.09, 0.12, 0.17)
    normal.border_color = Color(1.0, 0.34, 0.39, 0.9) if primary else Color(0.20, 0.25, 0.33)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(10)
    normal.content_margin_left = 16
    normal.content_margin_right = 16
    button.add_theme_stylebox_override("normal", normal)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(1.0, 0.18, 0.25) if primary else Color(0.14, 0.18, 0.25)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_color_override("font_color", TEXT)
    button.pressed.connect(callback)
    content_box.add_child(button)
    return button

func _add_back_button(callback: Callable) -> void:
    _make_button("← НАЗАД", callback)

func _show_main_menu() -> void:
    get_tree().paused = false
    _clear_screen()
    _add_title("ANDROID VR • STORY CAMPAIGN", "SPIDER VR", "Город ждёт. Надень VR-гарнитуру, откалибруй взгляд и научись управлять паутиной.")
    var spacer := Control.new()
    spacer.custom_minimum_size.y = 10
    content_box.add_child(spacer)
    _make_button("НАЧАТЬ ИСТОРИЮ", _start_story, true)
    _make_button("СЮЖЕТ И МИССИИ", _show_missions)
    _make_button("НАСТРОЙКИ", _show_settings)
    _make_button("УПРАВЛЕНИЕ", _show_controls)
    var footer := Label.new()
    footer.text = "ПРОТОТИП • СЮЖЕТ И МИССИИ ДОРАБАТЫВАЮТСЯ"
    footer.add_theme_color_override("font_color", MUTED)
    footer.add_theme_font_size_override("font_size", 12)
    content_box.add_child(footer)

func _mission_catalog() -> Array:
    return [
        {
            "id": 1,
            "title": "Первый вылет",
            "subtitle": "Глава 01 • Сигнал с крыши",
            "story": "Над городом пропадает связь. На крыше соседнего здания загорается аварийный маяк. Это первый настоящий вылет: проверь паутину, удержи высоту и доберись до сигнала.",
            "objectives": ["Доберись до первого маяка над улицей.", "Пройди через второй воздушный ориентир.", "Достигни крыши аварийного здания."],
            "waypoints": [Vector3(42, 61, -22), Vector3(67, 47, -45), Vector3(21, 63, -63)]
        },
        {
            "id": 2,
            "title": "Погоня над городом",
            "subtitle": "Глава 02 • Не дать уйти",
            "story": "После сигнала замечен подозрительный транспорт. След ведёт через кварталы. Нужно пересечь город по верхнему маршруту и выйти к последней точке перехвата.",
            "objectives": ["Пересечь первый квартал.", "Пролететь над центральной улицей.", "Добраться до точки перехвата."],
            "waypoints": [Vector3(-21, 58, -42), Vector3(-63, 42, -63), Vector3(-84, 61, -21)]
        },
        {
            "id": 3,
            "title": "Чёрная паутина",
            "subtitle": "Глава 03 • Источник помех",
            "story": "В городе появляется неизвестная сеть устройств, создающая помехи и опасные зоны. След приводит к высотному комплексу. Это финальная глава текущей сюжетной демоверсии.",
            "objectives": ["Найти первый источник сигнала.", "Пересечь район высоток.", "Добраться до последнего маяка."],
            "waypoints": [Vector3(0, 66, 42), Vector3(63, 52, 63), Vector3(105, 68, 21)]
        }
    ]

func _show_missions() -> void:
    get_tree().paused = false
    _clear_screen()
    _add_title("STORY MODE", "СЮЖЕТ И МИССИИ", "Главы открываются по мере прохождения. Выбери доступную миссию.")
    for mission in _mission_catalog():
        var mission_id: int = mission["id"]
        var unlocked := mission_id == 1 or bool(completed_missions.get(mission_id - 1, false))
        var done := bool(completed_missions.get(mission_id, false))
        var status := "ПРОЙДЕНА" if done else ("ДОСТУПНА" if unlocked else "ЗАКРЫТА")
        var caption := str(mission["subtitle"]) + "\n" + str(mission["title"]) + "  •  " + status
        var button := _make_button(caption, func(): _show_briefing(mission_id), unlocked)
        button.disabled = not unlocked
        button.custom_minimum_size.y = 68
    _add_back_button(_show_main_menu)

func _show_briefing(mission_id: int) -> void:
    var mission := _get_mission(mission_id)
    if mission.is_empty():
        return
    selected_mission_id = mission_id
    _clear_screen()
    _add_title(str(mission["subtitle"]), str(mission["title"]), str(mission["story"]))
    var objective_title := Label.new()
    objective_title.text = "ЗАДАЧИ"
    objective_title.add_theme_color_override("font_color", ACCENT)
    objective_title.add_theme_font_size_override("font_size", 17)
    content_box.add_child(objective_title)
    for i in range(mission["objectives"].size()):
        var item := Label.new()
        item.text = "%d. %s" % [i + 1, mission["objectives"][i]]
        item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        item.add_theme_color_override("font_color", TEXT)
        item.add_theme_font_size_override("font_size", 16)
        content_box.add_child(item)
    _make_button("НАЧАТЬ МИССИЮ", _start_selected_mission, true)
    _add_back_button(_show_missions)

func _get_mission(mission_id: int) -> Dictionary:
    for mission in _mission_catalog():
        if int(mission["id"]) == mission_id:
            return mission
    return {}

func _start_story() -> void:
    var next_id := 1
    for mission in _mission_catalog():
        var mission_id: int = mission["id"]
        if not bool(completed_missions.get(mission_id, false)):
            next_id = mission_id
            break
        next_id = mission_id
    _show_briefing(next_id)

func _start_selected_mission() -> void:
    active_mission = _get_mission(selected_mission_id)
    if active_mission.is_empty():
        return
    current_objective = 0
    mission_active = false
    _clear_screen()
    _add_title("ПОДГОТОВКА", "ОБУЧЕНИЕ УПРАВЛЕНИЮ", "Покажи руку задней камере. Согни средний и безымянный пальцы, затем разожми их. На Android запуск миссии откроется после распознавания жеста.")
    _make_button("ОТКРЫТЬ ОБУЧЕНИЕ", _open_hand_training, true)
    _add_back_button(_show_missions)

func _open_hand_training() -> void:
    screen_root.visible = false
    game.call("open_hand_training")

func on_training_completed() -> void:
    screen_root.visible = true
    _start_active_mission()

func _start_active_mission() -> void:
    mission_active = true
    current_objective = 0
    _build_mission_hud()
    _place_marker()
    _update_mission_hud()
    get_tree().paused = false

func _build_mission_hud() -> void:
    _clear_screen()
    var top := HBoxContainer.new()
    content_box.add_child(top)
    mission_hud = Label.new()
    mission_hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mission_hud.add_theme_color_override("font_color", TEXT)
    mission_hud.add_theme_font_size_override("font_size", 17)
    top.add_child(mission_hud)
    var pause := Button.new()
    pause.text = "Ⅱ"
    pause.custom_minimum_size = Vector2(58, 48)
    pause.pressed.connect(_toggle_pause)
    top.add_child(pause)
    var hint := Label.new()
    hint.text = "Лети к красному маяку. Приблизься к нему, чтобы выполнить задачу."
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.add_theme_color_override("font_color", MUTED)
    content_box.add_child(hint)

func _update_mission_hud() -> void:
    if mission_hud == null:
        return
    var objectives: Array = active_mission.get("objectives", [])
    var total := objectives.size()
    var current_text := "Миссия завершена"
    if current_objective < total:
        current_text = str(objectives[current_objective])
    mission_hud.text = str(active_mission.get("title", "МИССИЯ")) + "\nЗАДАЧА %d/%d: %s" % [min(current_objective + 1, total), total, current_text]

func _place_marker() -> void:
    if is_instance_valid(mission_marker):
        mission_marker.queue_free()
    var points: Array = active_mission.get("waypoints", [])
    if current_objective >= points.size():
        return
    mission_marker = Node3D.new()
    mission_marker.name = "StoryObjectiveBeacon"
    game.add_child(mission_marker)
    mission_marker.global_position = points[current_objective]

    var orb := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.72
    sphere.height = 1.44
    orb.mesh = sphere
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.12, 0.18)
    mat.emission_enabled = true
    mat.emission = Color(1.0, 0.025, 0.04)
    mat.emission_energy_multiplier = 2.4
    orb.material_override = mat
    mission_marker.add_child(orb)

    var ring := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 1.15
    torus.outer_radius = 1.35
    ring.mesh = torus
    ring.rotation_degrees.x = 90
    ring.material_override = mat
    mission_marker.add_child(ring)

    var light := OmniLight3D.new()
    light.light_color = Color(1.0, 0.08, 0.12)
    light.light_energy = 1.8
    light.omni_range = 9.0
    mission_marker.add_child(light)

func _complete_mission() -> void:
    mission_active = false
    if is_instance_valid(mission_marker):
        mission_marker.queue_free()
    completed_missions[int(active_mission["id"])] = true
    _save_progress()
    get_tree().paused = true
    _clear_screen()
    _add_title("MISSION COMPLETE", "МИССИЯ ПРОЙДЕНА", "Ты выполнил все задачи главы «%s»." % active_mission["title"])
    _make_button("СЛЕДУЮЩАЯ ГЛАВА", _next_mission, true)
    _make_button("К СПИСКУ МИССИЙ", _show_missions)
    _make_button("ГЛАВНОЕ МЕНЮ", _show_main_menu)

func _next_mission() -> void:
    get_tree().paused = false
    var next_id := int(active_mission.get("id", 1)) + 1
    if _get_mission(next_id).is_empty():
        _show_missions()
    else:
        _show_briefing(next_id)

func _toggle_pause() -> void:
    if get_tree().paused:
        get_tree().paused = false
        _build_mission_hud()
        _update_mission_hud()
    else:
        get_tree().paused = true
        _show_pause_screen()

func _show_pause_screen() -> void:
    _clear_screen()
    _add_title("PAUSED", "ПАУЗА", "Игра остановлена.")
    _make_button("ПРОДОЛЖИТЬ", _toggle_pause, true)
    _make_button("ПЕРЕЗАПУСТИТЬ МИССИЮ", _restart_mission)
    _make_button("ВЫЙТИ В МЕНЮ", _leave_to_menu)

func _restart_mission() -> void:
    get_tree().paused = false
    if is_instance_valid(mission_marker):
        mission_marker.queue_free()
    _start_active_mission()

func _leave_to_menu() -> void:
    get_tree().paused = false
    mission_active = false
    if is_instance_valid(mission_marker):
        mission_marker.queue_free()
    _show_main_menu()

func _show_settings() -> void:
    _clear_screen()
    _add_title("OPTIONS", "НАСТРОЙКИ", "Настройки управления. VR-стереорежим пока требует отдельной проверки на устройстве.")
    var gyro_button := _make_button("ГИРОСКОП: " + ("ВКЛ" if bool(game.get("gyro_enabled")) else "ВЫКЛ"), _toggle_gyro)
    gyro_button.name = "GyroToggle"
    var sensitivity_title := Label.new()
    sensitivity_title.text = "ЧУВСТВИТЕЛЬНОСТЬ ГИРОСКОПА"
    sensitivity_title.add_theme_color_override("font_color", TEXT)
    content_box.add_child(sensitivity_title)
    var sensitivity := HSlider.new()
    sensitivity.min_value = 0.3
    sensitivity.max_value = 2.5
    sensitivity.step = 0.05
    sensitivity.value = float(game.get("gyro_sensitivity"))
    sensitivity.custom_minimum_size.y = 34
    sensitivity.value_changed.connect(func(value: float): game.set("gyro_sensitivity", value))
    content_box.add_child(sensitivity)
    _make_button("ОТКАЛИБРОВАТЬ ГИРОСКОП", func(): game.call("_reset_gyro_center"))
    _make_button("УПРАВЛЕНИЕ И ЖЕСТЫ", _show_controls)
    _add_back_button(_show_main_menu)

func _toggle_gyro() -> void:
    game.set("gyro_enabled", not bool(game.get("gyro_enabled")))
    _show_settings()

func _show_controls() -> void:
    _clear_screen()
    _add_title("HOW TO PLAY", "УПРАВЛЕНИЕ", "Игра рассчитана на телефон в VR Box без геймпада.")
    var text := Label.new()
    text.text = "• Поворачивай голову — осматривай город.\n• Покажи ладони задней камере: появятся чёрные перчатки и веб-шутеры.\n• Указательный палец задаёт направление выстрела.\n• Согни указательный и безымянный пальцы, оставив средний и мизинец вытянутыми — выстрел паутиной.\n• Разогни указательный палец или раскрой ладонь — отпусти паутину.\n• Вторая рука может держать вторую паутину.\n• Пока трос закреплён, сохраняй боковую скорость для раскачивания; трос постепенно подтягивает тебя к точке.\n• Если рука пропала из кадра, её паутина отпускается."
    text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    text.add_theme_color_override("font_color", TEXT)
    text.add_theme_font_size_override("font_size", 17)
    content_box.add_child(text)
    _add_back_button(_show_main_menu)

func _load_progress() -> void:
    var config := ConfigFile.new()
    if config.load(progress_path) == OK:
        completed_missions = config.get_value("story", "completed", {})

func _save_progress() -> void:
    var config := ConfigFile.new()
    config.set_value("story", "completed", completed_missions)
    config.save(progress_path)
