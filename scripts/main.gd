extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const BOSS_SCRIPT = preload("res://scripts/boss.gd")
var player: RoninPlayer
var boss: FallenBishop
var camera: Camera3D
var hud: CanvasLayer
var boss_bar: ProgressBar
var player_bar: ProgressBar
var stamina_bar: ProgressBar
var status_label: Label
var ended := false

func _ready() -> void:
    add_to_group("game")
    _setup_input()
    _build_arena()
    _spawn_combatants()
    _build_camera()
    _build_hud()

func _setup_input() -> void:
    _bind("move_forward", KEY_W)
    _bind("move_back", KEY_S)
    _bind("move_left", KEY_A)
    _bind("move_right", KEY_D)
    _bind("attack", KEY_J)
    _bind("dodge", KEY_K)
    _bind("parry", KEY_L)
    var mouse_attack := InputEventMouseButton.new()
    mouse_attack.button_index = MOUSE_BUTTON_LEFT
    InputMap.action_add_event("attack", mouse_attack)

func _bind(action: String, keycode: int) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var event := InputEventKey.new()
    if keycode < 10:
        event.keycode = keycode
    else:
        event.physical_keycode = keycode
    InputMap.action_add_event(action, event)

func _mat(color: Color, rough := 0.8, glow := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = rough
    if glow:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = 2.4
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.position = pos
    node.rotation = rot
    node.material_override = material
    parent.add_child(node)
    return node

func _build_arena() -> void:
    var floor_mat := _mat(Color(0.055, 0.035, 0.075), 0.3)
    var floor_body := StaticBody3D.new()
    floor_body.position.y = -0.55
    add_child(floor_body)
    var floor_collision := CollisionShape3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = Vector3(34, 0.8, 34)
    floor_collision.shape = floor_shape
    floor_body.add_child(floor_collision)
    _box(floor_body, Vector3(34, 0.8, 34), Vector3.ZERO, floor_mat)
    var ring_mat := _mat(Color(0.75, 0.015, 0.35), 0.35, true)
    for i in range(24):
        var angle := TAU * float(i) / 24.0
        var marker := _box(self, Vector3(0.22, 0.035, 0.85), Vector3(cos(angle) * 9.0, -0.1, sin(angle) * 9.0), ring_mat)
        marker.rotation.y = -angle
    var stone := _mat(Color(0.075, 0.055, 0.1), 0.95)
    var neon := _mat(Color(0.08, 0.6, 0.85), 0.4, true)
    for x in [-13.0, -8.0, 8.0, 13.0]:
        for z in [-13.0, 13.0]:
            _box(self, Vector3(1.8, 11, 1.8), Vector3(x, 5.2, z), stone)
            _box(self, Vector3(2.0, 0.22, 2.0), Vector3(x, 10.8, z), neon)
    for side in [-1.0, 1.0]:
        for z in [-7.0, 0.0, 7.0]:
            _box(self, Vector3(1.2, 7.0, 1.2), Vector3(side * 15.0, 3.3, z), stone)
            _box(self, Vector3(1.35, 0.16, 1.35), Vector3(side * 15.0, 6.9, z), ring_mat)
    var moon := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 4.0
    sphere.height = 8.0
    moon.mesh = sphere
    moon.position = Vector3(0, 13, -17)
    moon.material_override = _mat(Color(0.8, 0.015, 0.28), 0.25, true)
    add_child(moon)
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.19, 0.11, 0.27)
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.glow_enabled = true
    env.glow_intensity = 0.8
    env.glow_bloom = 0.12
    world.environment = env
    add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_color = Color(0.55, 0.45, 0.8)
    sun.light_energy = 1.1
    add_child(sun)
    for p in [Vector3(-11, 4, 0), Vector3(11, 4, 0), Vector3(0, 5, -12)]:
        var light := OmniLight3D.new()
        light.position = p
        light.light_color = Color(0.95, 0.025, 0.42) if p.x == 0 else Color(0.02, 0.55, 0.95)
        light.light_energy = 3.0
        light.omni_range = 13.0
        add_child(light)

func _spawn_combatants() -> void:
    player = PLAYER_SCRIPT.new()
    player.position = Vector3(0, 0.2, 7)
    add_child(player)
    boss = BOSS_SCRIPT.new()
    boss.position = Vector3(0, 0.2, -4)
    add_child(boss)
    player.boss = boss
    boss.player = player
    player.health_changed.connect(_on_player_health)
    player.stamina_changed.connect(_on_stamina)
    boss.health_changed.connect(_on_boss_health)
    boss.phase_changed.connect(_on_phase)
    boss.attack_telegraph.connect(_on_telegraph)

func _build_camera() -> void:
    camera = Camera3D.new()
    camera.position = Vector3(0, 9.5, 17)
    camera.rotation_degrees = Vector3(-22, 0, 0)
    camera.fov = 58
    add_child(camera)
    camera.current = true

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var title := Label.new()
    title.text = "MARPERWORLD  /  LAS DIEZ PRUEBAS"
    title.position = Vector2(28, 22)
    title.add_theme_font_size_override("font_size", 22)
    title.add_theme_color_override("font_color", Color(0.95, 0.72, 0.91))
    hud.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "LITURGIA  ·  DELIRIO  ·  CINISMO"
    subtitle.position = Vector2(30, 52)
    subtitle.add_theme_font_size_override("font_size", 12)
    subtitle.add_theme_color_override("font_color", Color(0.3, 0.82, 0.95))
    hud.add_child(subtitle)
    var boss_name := Label.new()
    boss_name.text = "EL OBISPO CAÍDO"
    boss_name.position = Vector2(470, 22)
    boss_name.size = Vector2(340, 26)
    boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    boss_name.add_theme_font_size_override("font_size", 17)
    hud.add_child(boss_name)
    boss_bar = _bar(Vector2(400, 52), Vector2(480, 17), Color(0.9, 0.02, 0.34))
    hud.add_child(boss_bar)
    var player_name := Label.new()
    player_name.text = "RONIN"
    player_name.position = Vector2(28, 620)
    hud.add_child(player_name)
    player_bar = _bar(Vector2(28, 648), Vector2(260, 16), Color(0.8, 0.04, 0.36))
    hud.add_child(player_bar)
    stamina_bar = _bar(Vector2(28, 670), Vector2(210, 10), Color(0.02, 0.68, 0.9))
    hud.add_child(stamina_bar)
    status_label = Label.new()
    status_label.text = "J atacar   K esquivar   L parry   WASD moverse"
    status_label.position = Vector2(390, 675)
    status_label.size = Vector2(500, 25)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_color_override("font_color", Color(0.78, 0.68, 0.82))
    hud.add_child(status_label)
    _touch_button("ATACAR", Vector2(1080, 590), "attack")
    _touch_button("ESQUIVA", Vector2(970, 645), "dodge")
    _touch_button("PARRY", Vector2(1110, 665), "parry")

func _bar(pos: Vector2, size: Vector2, color: Color) -> ProgressBar:
    var bar := ProgressBar.new()
    bar.position = pos
    bar.size = size
    bar.max_value = 100
    bar.value = 100
    bar.show_percentage = false
    var fill := StyleBoxFlat.new()
    fill.bg_color = color
    bar.add_theme_stylebox_override("fill", fill)
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color(0.035, 0.02, 0.05, 0.9)
    bar.add_theme_stylebox_override("background", bg)
    return bar

func _touch_button(label: String, pos: Vector2, action: String) -> void:
    var button := Button.new()
    button.text = label
    button.position = pos
    button.size = Vector2(92, 48)
    button.modulate = Color(1, 0.72, 0.9, 0.88)
    button.pressed.connect(func():
        if action == "attack": player.attack()
        elif action == "dodge": player.dodge()
        else: player.parry()
    )
    hud.add_child(button)

func _on_player_health(value: float) -> void:
    player_bar.value = value

func _on_stamina(value: float) -> void:
    stamina_bar.value = value

func _on_boss_health(value: float) -> void:
    boss_bar.value = value / boss.max_health * 100.0

func _on_phase(value: int) -> void:
    status_label.text = "FASE II — EL OBISPO DESATA SUS ALAS"

func _on_telegraph(kind: String) -> void:
    status_label.text = "¡" + kind.to_upper() + "!  PREPARA EL PARRY O LA ESQUIVA"

func player_defeated() -> void:
    _finish("HAS CAÍDO", Color(0.95, 0.08, 0.25))

func boss_defeated() -> void:
    _finish("EL OBISPO HA SIDO SILENCIADO", Color(0.95, 0.2, 0.75))

func _finish(message: String, color: Color) -> void:
    if ended:
        return
    ended = true
    var panel := ColorRect.new()
    panel.color = Color(0.01, 0.005, 0.02, 0.82)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(panel)
    var label := Label.new()
    label.text = message + "\n\nPulsa R para repetir la prueba"
    label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    label.position = Vector2(-260, -55)
    label.size = Vector2(520, 110)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 28)
    label.add_theme_color_override("font_color", color)
    panel.add_child(label)

func _process(delta: float) -> void:
    if is_instance_valid(player) and is_instance_valid(camera):
        var desired := player.global_position + Vector3(0, 9.5, 17.0)
        camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 3.5))
        camera.look_at(player.global_position + Vector3(0, 1.1, -2.0), Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
    if ended and event is InputEventKey and event.pressed and event.keycode == KEY_R:
        get_tree().reload_current_scene()
