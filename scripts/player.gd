extends CharacterBody3D
class_name RoninPlayer

signal health_changed(value: float)
signal stamina_changed(value: float)

@export var move_speed := 6.2
@export var max_health := 100.0
var health := 100.0
var stamina := 100.0
var gravity := 22.0
var dodge_time := 0.0
var parry_time := 0.0
var attack_cooldown := 0.0
var invulnerable := false
var facing := Vector3(0, 0, -1)
var boss: FallenBishop
var visual: Node3D
var blade: MeshInstance3D

func _ready() -> void:
    health = max_health
    var collision := CollisionShape3D.new()
    var capsule_shape := CapsuleShape3D.new()
    capsule_shape.radius = 0.42
    capsule_shape.height = 1.8
    collision.shape = capsule_shape
    collision.position.y = 0.95
    add_child(collision)
    _build_visual()

func _build_visual() -> void:
    visual = Node3D.new()
    add_child(visual)
    var body := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.65
    body.mesh = capsule
    body.position.y = 1.0
    body.material_override = _mat(Color(0.055, 0.045, 0.09), 0.82)
    visual.add_child(body)
    var helm := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.34
    sphere.height = 0.48
    helm.mesh = sphere
    helm.position = Vector3(0, 1.94, 0)
    helm.material_override = _mat(Color(0.018, 0.012, 0.035), 0.55)
    visual.add_child(helm)
    var sash := MeshInstance3D.new()
    var sash_mesh := BoxMesh.new()
    sash_mesh.size = Vector3(0.9, 0.16, 0.52)
    sash.mesh = sash_mesh
    sash.position = Vector3(0, 1.48, 0)
    sash.material_override = _mat(Color(0.62, 0.025, 0.34), 0.45, true)
    visual.add_child(sash)
    blade = MeshInstance3D.new()
    var blade_mesh := BoxMesh.new()
    blade_mesh.size = Vector3(0.075, 0.075, 1.55)
    blade.mesh = blade_mesh
    blade.position = Vector3(0.55, 1.05, -0.5)
    blade.rotation.x = -0.16
    blade.material_override = _mat(Color(0.8, 0.24, 0.88), 0.2, true)
    visual.add_child(blade)
    var aura := OmniLight3D.new()
    aura.light_color = Color(0.85, 0.04, 0.48)
    aura.light_energy = 0.65
    aura.omni_range = 4.0
    aura.position.y = 1.2
    visual.add_child(aura)

func _mat(color: Color, rough: float, glow := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = rough
    if glow:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = 2.2
    return m

func _physics_process(delta: float) -> void:
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    dodge_time = maxf(0.0, dodge_time - delta)
    parry_time = maxf(0.0, parry_time - delta)
    invulnerable = dodge_time > 0.0 or parry_time > 0.0
    var input := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var dir := Vector3(input.x, 0, input.y).normalized()
    if dir.length() > 0.1:
        facing = dir
        visual.rotation.y = atan2(-facing.x, -facing.z)
    if dodge_time > 0.0:
        velocity.x = facing.x * 14.0
        velocity.z = facing.z * 14.0
    else:
        velocity.x = dir.x * move_speed
        velocity.z = dir.z * move_speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = -0.2
    move_and_slide()
    if Input.is_action_just_pressed("attack"):
        attack()
    if Input.is_action_just_pressed("dodge"):
        dodge()
    if Input.is_action_just_pressed("parry"):
        parry()

func attack() -> void:
    if attack_cooldown > 0.0:
        return
    attack_cooldown = 0.48
    blade.scale = Vector3(1.0, 1.0, 1.65)
    var tween := create_tween()
    tween.tween_property(blade, "rotation:y", 1.5, 0.09)
    tween.tween_property(blade, "rotation:y", 0.0, 0.16)
    tween.tween_property(blade, "scale", Vector3.ONE, 0.12)
    if is_instance_valid(boss) and global_position.distance_to(boss.global_position) < 3.2:
        boss.take_damage(18.0)

func dodge() -> void:
    if stamina < 22.0 or dodge_time > 0.0:
        return
    stamina -= 22.0
    dodge_time = 0.28
    stamina_changed.emit(stamina)

func parry() -> void:
    if stamina < 15.0:
        return
    stamina -= 15.0
    parry_time = 0.32
    stamina_changed.emit(stamina)

func take_damage(amount: float) -> void:
    if invulnerable:
        if parry_time > 0.0 and is_instance_valid(boss):
            boss.stagger(1.1)
        return
    health = maxf(0.0, health - amount)
    health_changed.emit(health)
    if health <= 0.0:
        get_tree().call_group("game", "player_defeated")

func _process(delta: float) -> void:
    stamina = minf(100.0, stamina + 17.0 * delta)
    stamina_changed.emit(stamina)
