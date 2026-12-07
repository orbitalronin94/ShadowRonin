extends CharacterBody3D
class_name FallenBishop

signal health_changed(value: float)
signal phase_changed(value: int)
signal attack_telegraph(kind: String)

var max_health := 420.0
var health := 420.0
var player: RoninPlayer
var phase := 1
var timer := 2.0
var attack_kind := 0
var telegraph := false
var stagger_time := 0.0
var gravity := 20.0
var core: MeshInstance3D
var wings: Node3D
var alive := true

func _ready() -> void:
    add_to_group("boss")
    var collision := CollisionShape3D.new()
    var capsule_shape := CapsuleShape3D.new()
    capsule_shape.radius = 0.85
    capsule_shape.height = 3.8
    collision.shape = capsule_shape
    collision.position.y = 1.9
    add_child(collision)
    _build_visual()

func _build_visual() -> void:
    var robe := MeshInstance3D.new()
    var m := CylinderMesh.new()
    m.top_radius = 0.48
    m.bottom_radius = 1.05
    m.height = 2.9
    robe.mesh = m
    robe.position.y = 1.55
    robe.material_override = _mat(Color(0.035, 0.012, 0.045), 0.9)
    add_child(robe)
    var head := MeshInstance3D.new()
    var h := SphereMesh.new()
    h.radius = 0.43
    h.height = 0.8
    head.mesh = h
    head.position.y = 3.35
    head.material_override = _mat(Color(0.72, 0.64, 0.68), 0.65)
    add_child(head)
    core = MeshInstance3D.new()
    var c := SphereMesh.new()
    c.radius = 0.3
    c.height = 0.6
    core.mesh = c
    core.position = Vector3(0, 2.25, -0.52)
    core.material_override = _mat(Color(1.0, 0.015, 0.48), 0.2, true)
    add_child(core)
    wings = Node3D.new()
    add_child(wings)
    for side in [-1.0, 1.0]:
        var wing := MeshInstance3D.new()
        var wm := BoxMesh.new()
        wm.size = Vector3(2.8, 0.16, 1.1)
        wing.mesh = wm
        wing.position = Vector3(side * 1.45, 2.7, 0.15)
        wing.rotation.z = side * -0.22
        wing.rotation.y = side * 0.18
        wing.material_override = _mat(Color(0.09, 0.008, 0.08), 0.95)
        wings.add_child(wing)
    var halo := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 0.65
    torus.outer_radius = 0.78
    halo.mesh = torus
    halo.position.y = 4.0
    halo.rotation.x = 1.2
    halo.material_override = _mat(Color(0.9, 0.015, 0.42), 0.3, true)
    add_child(halo)
    var light := OmniLight3D.new()
    light.light_color = Color(0.9, 0.015, 0.35)
    light.light_energy = 2.0
    light.omni_range = 7.0
    light.position.y = 2.5
    add_child(light)

func _mat(color: Color, rough: float, glow := false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = rough
    if glow:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 3.0
    return material

func _physics_process(delta: float) -> void:
    if not alive:
        return
    if stagger_time > 0.0:
        stagger_time -= delta
        return
    if is_instance_valid(player):
        var target := player.global_position
        var flat := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
        if flat.length() > 0.1:
            rotation.y = atan2(flat.x, flat.z)
    timer -= delta
    if timer <= 0.0:
        if not telegraph:
            telegraph = true
            attack_kind = (attack_kind + 1) % 3
            var names := ["Corte de alas", "Lluvia de espinas", "Onda sacramental"]
            attack_telegraph.emit(names[attack_kind])
            timer = 0.85
        else:
            _execute_attack()
            telegraph = false
            timer = 2.8 if phase == 1 else 2.0
    if health <= max_health * 0.5 and phase == 1:
        phase = 2
        phase_changed.emit(phase)
        wings.scale = Vector3(1.35, 1.35, 1.35)

func _execute_attack() -> void:
    if not is_instance_valid(player):
        return
    var distance := global_position.distance_to(player.global_position)
    match attack_kind:
        0:
            if distance < 4.8:
                player.take_damage(18.0)
        1:
            if distance < 8.0:
                player.take_damage(13.0)
        2:
            if distance < 6.5:
                player.take_damage(22.0)

func take_damage(amount: float) -> void:
    if not alive:
        return
    health = maxf(0.0, health - amount)
    health_changed.emit(health)
    if health <= 0.0:
        alive = false
        get_tree().call_group("game", "boss_defeated")

func stagger(duration: float) -> void:
    stagger_time = duration
