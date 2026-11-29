extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
var player
var hud: CanvasLayer
var score := 0
const TOTAL_CORES := 12
var orbs: Array[Area3D] = []
var orb_base_heights: Dictionary = {}
var gate_area: Area3D
var gate_parts: Array[MeshInstance3D] = []
var score_label: Label
var message_label: Label
var joy_base: Panel
var joy_knob: Panel
var jump_button: Button
var run_button: Button
var pause_overlay: ColorRect
var victory_overlay: ColorRect
var joystick_touch := -1
var joystick_radius := 65.0
var game_won := false

func _ready() -> void:
    _input_setup()
    _build_world()
    _build_level()
    _spawn_player()
    _build_hud()
    _message("COLLECT ALL 12 ENERGY CORES", 4.0)

func _input_setup() -> void:
    for action in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    var keys := {"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],"move_forward":[KEY_W,KEY_UP],"move_back":[KEY_S,KEY_DOWN],"jump":[KEY_SPACE]}
    for action in keys:
        for code in keys[action]:
            var event := InputEventKey.new()
            event.physical_keycode = code
            if not InputMap.action_has_event(action, event):
                InputMap.action_add_event(action, event)

func _material(color: Color, glow := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.65
    if glow > 0.0:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = glow
    return m

func _build_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.18, 0.48, 0.78)
    sky_mat.sky_horizon_color = Color(0.78, 0.86, 0.96)
    sky.sky_material = sky_mat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.75, 0.82, 0.95)
    env.ambient_light_energy = 1.25
    env.tonemap_exposure = 1.2
    world.environment = env
    add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 2.0
    sun.shadow_enabled = true
    add_child(sun)

func _box(pos: Vector3, size: Vector3, color: Color, collision := true, glow := 0.0) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.position = pos
    instance.material_override = _material(color, glow)
    add_child(instance)
    if collision:
        var body := StaticBody3D.new()
        body.position = pos
        var shape := CollisionShape3D.new()
        var box_shape := BoxShape3D.new()
        box_shape.size = size
        shape.shape = box_shape
        body.add_child(shape)
        add_child(body)
    return instance

func _platform(pos: Vector3, size: Vector3, color: Color) -> void:
    _box(pos, size, color)
    _box(pos + Vector3(0, size.y * 0.5 + 0.06, 0), Vector3(size.x * 0.94, 0.12, size.z * 0.94), Color(0.06, 0.65, 0.78), false, 0.25)

func _build_level() -> void:
    _platform(Vector3(0,-0.5,8), Vector3(15,1,15), Color(0.30,0.36,0.44))
    _platform(Vector3(0,0,-5), Vector3(8,1,7), Color(0.40,0.44,0.50))
    _platform(Vector3(5,1.2,-13), Vector3(6,1,6), Color(0.34,0.43,0.52))
    _platform(Vector3(-2,2.3,-21), Vector3(7,1,6), Color(0.40,0.44,0.50))
    _platform(Vector3(-7,3.4,-29), Vector3(6,1,6), Color(0.34,0.43,0.52))
    _platform(Vector3(-7,3.4,-37), Vector3(3,0.6,10), Color(0.18,0.42,0.52))
    _platform(Vector3(0,4.4,-45), Vector3(8,1,8), Color(0.38,0.46,0.54))
    _platform(Vector3(0,5.2,-54), Vector3(10,1,8), Color(0.34,0.42,0.50))
    for i in range(18):
        var h := 8.0 + float((i * 7) % 13)
        var building := _box(Vector3(-30.0 + i * 3.6, h * 0.5 - 2, -22.0 - float((i * 11) % 34)), Vector3(2.8,h,2.8), Color(0.16,0.23,0.32), false)
    var core_positions := [Vector3(-4,1,5),Vector3(0,1.1,1),Vector3(4,1,5),Vector3(-1.8,1.5,-5),Vector3(1.8,1.5,-6),Vector3(5,2.7,-13),Vector3(7,2.7,-14),Vector3(-2,3.8,-21),Vector3(-4,3.8,-22),Vector3(-7,4.9,-29),Vector3(-7,4.9,-36),Vector3(0,6.1,-53)]
    for p in core_positions:
        _make_orb(p)
    gate_parts.append(_box(Vector3(-3.5,7.2,-55),Vector3(0.5,4.5,0.5),Color(0.05,0.55,0.9),false,1.4))
    gate_parts.append(_box(Vector3(3.5,7.2,-55),Vector3(0.5,4.5,0.5),Color(0.05,0.55,0.9),false,1.4))
    gate_parts.append(_box(Vector3(0,9.35,-55),Vector3(7.5,0.5,0.5),Color(0.05,0.75,1.0),false,1.4))
    for part in gate_parts:
        part.visible = false
    gate_area = Area3D.new()
    gate_area.position = Vector3(0,6.8,-55)
    gate_area.monitoring = false
    var gate_shape := CollisionShape3D.new()
    var gate_box := BoxShape3D.new()
    gate_box.size = Vector3(6,4,1.8)
    gate_shape.shape = gate_box
    gate_area.add_child(gate_shape)
    gate_area.body_entered.connect(_on_gate_entered)
    add_child(gate_area)
    _make_hazard(Vector3(0,0.12,-5),Vector3(1.8,0.18,2.0))
    _make_hazard(Vector3(5,1.32,-13),Vector3(1.6,0.18,1.8))

func _make_orb(pos: Vector3) -> void:
    var area := Area3D.new()
    area.position = pos
    var mesh := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.38
    sphere.height = 0.76
    mesh.mesh = sphere
    mesh.material_override = _material(Color(0.1,0.95,1.0),2.0)
    area.add_child(mesh)
    var shape := CollisionShape3D.new()
    var sphere_shape := SphereShape3D.new()
    sphere_shape.radius = 0.8
    shape.shape = sphere_shape
    area.add_child(shape)
    area.body_entered.connect(_on_orb_entered.bind(area))
    add_child(area)
    orbs.append(area)
    orb_base_heights[area] = pos.y

func _make_hazard(pos: Vector3, size: Vector3) -> void:
    var area := Area3D.new()
    area.position = pos
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.material_override = _material(Color(1,0.08,0.08),1.5)
    area.add_child(mesh)
    var shape := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = size
    shape.shape = box_shape
    area.add_child(shape)
    area.body_entered.connect(_on_hazard_entered)
    add_child(area)

func _spawn_player() -> void:
    player = PLAYER_SCRIPT.new()
    player.position = Vector3(0,1,8)
    add_child(player)
    player.fell.connect(_respawn)

func _build_hud() -> void:
    hud = CanvasLayer.new()
    hud.layer = 10
    hud.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(hud)
    score_label = Label.new()
    score_label.position = Vector2(22,18)
    score_label.size = Vector2(240,42)
    score_label.text = "ENERGY  0 / 12"
    score_label.add_theme_font_size_override("font_size",22)
    score_label.add_theme_color_override("font_color",Color(0.55,0.98,1))
    hud.add_child(score_label)
    message_label = Label.new()
    message_label.position = Vector2(10,68)
    message_label.size = Vector2(700,54)
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size",18)
    message_label.add_theme_color_override("font_color",Color.WHITE)
    hud.add_child(message_label)
    joy_base = Panel.new()
    joy_base.size = Vector2(150,150)
    joy_base.anchor_top = 1
    joy_base.anchor_bottom = 1
    joy_base.position = Vector2(22,-172)
    joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var base_style := StyleBoxFlat.new()
    base_style.bg_color = Color(0.05,0.22,0.34,0.82)
    base_style.border_color = Color(0.35,0.88,1)
    base_style.set_border_width_all(4)
    base_style.set_corner_radius_all(75)
    joy_base.add_theme_stylebox_override("panel",base_style)
    hud.add_child(joy_base)
    joy_knob = Panel.new()
    joy_knob.position = Vector2(48,48)
    joy_knob.size = Vector2(54,54)
    joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(0.25,0.82,1)
    knob_style.set_corner_radius_all(27)
    joy_knob.add_theme_stylebox_override("panel",knob_style)
    joy_base.add_child(joy_knob)
    var move_label := Label.new()
    move_label.text = "MOVE"
    move_label.position = Vector2(0,112)
    move_label.size = Vector2(150,28)
    move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    move_label.add_theme_color_override("font_color",Color.WHITE)
    joy_base.add_child(move_label)
    jump_button = _button("JUMP",Vector2(-112,-150),Vector2(104,104))
    jump_button.pressed.connect(func(): player.request_jump())
    run_button = _button("RUN",Vector2(-226,-116),Vector2(88,88))
    run_button.button_down.connect(func(): player.sprinting = true)
    run_button.button_up.connect(func(): player.sprinting = false)
    var pause := _button("Ⅱ",Vector2(-72,16),Vector2(56,56),true)
    pause.pressed.connect(_toggle_pause)
    _build_pause()

func _button(caption: String, pos: Vector2, size: Vector2, top := false) -> Button:
    var b := Button.new()
    b.text = caption
    b.size = size
    b.anchor_left = 1
    b.anchor_right = 1
    if not top:
        b.anchor_top = 1
        b.anchor_bottom = 1
    b.position = pos
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size",19)
    b.add_theme_color_override("font_color",Color.WHITE)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.02,0.36,0.55,0.96)
    style.border_color = Color(0.35,0.9,1)
    style.set_border_width_all(3)
    style.set_corner_radius_all(22)
    b.add_theme_stylebox_override("normal",style)
    b.add_theme_stylebox_override("hover",style)
    var pressed_style := StyleBoxFlat.new()
    pressed_style.bg_color = Color(0.08,0.68,0.82,1.0)
    pressed_style.border_color = Color(0.75,0.98,1.0)
    pressed_style.set_border_width_all(4)
    pressed_style.set_corner_radius_all(22)
    b.add_theme_stylebox_override("pressed",pressed_style)
    hud.add_child(b)
    return b

func _build_pause() -> void:
    pause_overlay = ColorRect.new()
    pause_overlay.color = Color(0.01,0.025,0.06,0.9)
    pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_overlay.visible = false
    pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    hud.add_child(pause_overlay)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_overlay.add_child(center)
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation",14)
    center.add_child(stack)
    var label := Label.new()
    label.text = "GAME PAUSED"
    label.add_theme_font_size_override("font_size",28)
    stack.add_child(label)
    var resume := Button.new()
    resume.text = "RESUME"
    resume.pressed.connect(_toggle_pause)
    stack.add_child(resume)
    var restart := Button.new()
    restart.text = "RESTART"
    restart.pressed.connect(_restart)
    stack.add_child(restart)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.48 and event.position.y > get_viewport().get_visible_rect().size.y * 0.45 and joystick_touch == -1:
            joystick_touch = event.index
            _update_joystick(event.position)
        elif not event.pressed and event.index == joystick_touch:
            joystick_touch = -1
            player.set_move(Vector2.ZERO)
            joy_knob.position = Vector2(48,48)
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        _update_joystick(event.position)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.48 and event.position.y > get_viewport().get_visible_rect().size.y * 0.45:
            joystick_touch = 0
            _update_joystick(event.position)
        elif not event.pressed and joystick_touch == 0:
            joystick_touch = -1
            player.set_move(Vector2.ZERO)
            joy_knob.position = Vector2(48,48)
    elif event is InputEventMouseMotion and joystick_touch == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        _update_joystick(event.position)
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        _toggle_pause()

func _update_joystick(pos: Vector2) -> void:
    var center := joy_base.global_position + joy_base.size * 0.5
    var delta := (pos - center).limit_length(joystick_radius)
    joy_knob.position = Vector2(48,48) + delta
    player.set_move(delta / joystick_radius)

func _process(delta: float) -> void:
    for orb in orbs:
        if is_instance_valid(orb):
            orb.rotation.y += delta * 1.6
            var base_y: float = float(orb_base_heights.get(orb, orb.position.y))
            orb.position.y = base_y + sin(Time.get_ticks_msec() * 0.002 + orb.position.z) * 0.22

func _on_orb_entered(body: Node3D, orb: Area3D) -> void:
    if body != player or not is_instance_valid(orb):
        return
    score += 1
    score_label.text = "ENERGY  %d / %d" % [score,TOTAL_CORES]
    orbs.erase(orb)
    orb_base_heights.erase(orb)
    orb.queue_free()
    if score == TOTAL_CORES:
        for part in gate_parts:
            part.visible = true
        gate_area.monitoring = true
        _message("ALL CORES FOUND — THE GATE IS OPEN!",4.0)
        call_deferred("_check_gate_overlap")
    else:
        _message("ENERGY CORE COLLECTED!",1.0)

func _check_gate_overlap() -> void:
    if not is_instance_valid(gate_area):
        return
    for body in gate_area.get_overlapping_bodies():
        _on_gate_entered(body)

func _on_gate_entered(body: Node3D) -> void:
    if body == player and score >= TOTAL_CORES and not game_won:
        game_won = true
        get_tree().paused = true
        pause_overlay.visible = false
        _show_victory()

func _show_victory() -> void:
    victory_overlay = ColorRect.new()
    victory_overlay.name = "VictoryOverlay"
    victory_overlay.color = Color(0.01,0.025,0.06,0.92)
    victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    victory_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    hud.add_child(victory_overlay)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    victory_overlay.add_child(center)
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation",20)
    stack.alignment = BoxContainer.ALIGNMENT_CENTER
    center.add_child(stack)
    var title := Label.new()
    title.text = "VICTORY!"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",42)
    title.add_theme_color_override("font_color",Color(0.55,0.98,1.0))
    stack.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "ROOFTOP MASTER"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size",24)
    subtitle.add_theme_color_override("font_color",Color.WHITE)
    stack.add_child(subtitle)
    var restart := Button.new()
    restart.text = "PLAY AGAIN"
    restart.custom_minimum_size = Vector2(220,64)
    restart.pressed.connect(_restart)
    stack.add_child(restart)

func _on_hazard_entered(body: Node3D) -> void:
    if body == player:
        _respawn()

func _respawn() -> void:
    player.global_position = Vector3(0,1,8)
    player.velocity = Vector3.ZERO
    player.jump_requested = false
    player.jump_buffer_time = 0.0
    player.coyote_time = 0.0
    player.visual.rotation = Vector3.ZERO
    _message("RETRY — KEEP MOVING!",1.5)

func _message(value: String, duration: float) -> void:
    message_label.text = value
    await get_tree().create_timer(duration).timeout
    if is_instance_valid(message_label) and message_label.text == value:
        message_label.text = ""

func _toggle_pause() -> void:
    if game_won:
        return
    get_tree().paused = not get_tree().paused
    pause_overlay.visible = get_tree().paused

func _restart() -> void:
    get_tree().paused = false
    get_tree().reload_current_scene()
