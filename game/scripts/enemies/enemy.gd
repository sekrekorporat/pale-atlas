## Base for Pale-born enemies: chalk-white bodies built from primitives, Health + Hurtbox,
## knockback, hit flash, death puff. Subclasses override _build_body() and _think(delta).
class_name Enemy
extends CharacterBody3D

signal defeated(enemy: Enemy)

@export var max_hp := 30.0
@export var move_speed := 3.0
@export var contact_damage := 8.0
@export var display_name := "Pale-born"

var health: Health
var hurtbox: Hurtbox
var player: Node3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var knock := Vector3.ZERO
var stagger := 0.0
var body_root: Node3D
var _mats: Array[StandardMaterial3D] = []
var _flash := 0.0
## Telegraph: while > 0 the body pulses pink before an attack, so players can read it and dodge.
var _tell := 0.0
var _punch: Tween
var _base_em: Array[Color] = []
const TELL_COLOR := Color(1.0, 0.42, 0.55)

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Layers.bit(Layers.ENEMY_BODY)
	collision_mask = Layers.mask([Layers.WORLD, Layers.ENEMY_BODY, Layers.PLAYER_BODY])
	health = Health.new()
	health.max_hp = max_hp
	add_child(health)
	health.died.connect(_on_died)
	body_root = Node3D.new()
	add_child(body_root)
	var shape := _build_body()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, _shape_height(shape) * 0.5, 0)
	add_child(cs)
	hurtbox = Hurtbox.new()
	add_child(hurtbox)
	hurtbox.setup(health, 2, shape, cs.position)
	hurtbox.hit_taken.connect(_on_hit)

func _shape_height(s: Shape3D) -> float:
	if s is CapsuleShape3D:
		return (s as CapsuleShape3D).height
	if s is SphereShape3D:
		return (s as SphereShape3D).radius * 2.0
	if s is BoxShape3D:
		return (s as BoxShape3D).size.y
	return 1.0

## Override: add meshes under body_root, return the collision shape.
func _build_body() -> Shape3D:
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.2
	return s

## Override: AI. Called every physics frame while alive and not staggered.
func _think(_delta: float) -> void:
	pass

func chalk(color := Color(0.97, 0.96, 0.92), emission := 0.15) -> StandardMaterial3D:
	var m := Fx.unshaded(color, emission)
	_mats.append(m)
	_base_em.append(m.emission)
	return m

func add_part(mesh: Mesh, pos: Vector3, rot_deg := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if mat:
		mi.material_override = mat
	body_root.add_child(mi)
	return mi

func find_player() -> Node3D:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	return player

func flat_dir_to(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3.ZERO

func face(dir: Vector3, delta: float, rate := 8.0) -> void:
	if dir.length() > 0.01:
		body_root.rotation.y = lerp_angle(body_root.rotation.y, atan2(dir.x, dir.z), clampf(rate * delta, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	if health.is_dead():
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	_flash = maxf(_flash - delta, 0.0)
	_tell = maxf(_tell - delta, 0.0)
	var pulse := 0.0
	if _tell > 0.0:
		pulse = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.04)
	for i in _mats.size():
		var m := _mats[i]
		m.emission = _base_em[i].lerp(TELL_COLOR, 1.0 if _tell > 0.0 else 0.0)
		m.emission_energy_multiplier = 0.15 + _flash * 12.0 + pulse * 1.8
	if stagger > 0.0:
		stagger -= delta
		velocity.x = knock.x
		velocity.z = knock.z
		knock = knock.lerp(Vector3.ZERO, clampf(8.0 * delta, 0.0, 1.0))
	else:
		_think(delta)
	move_and_slide()

func telegraph(seconds: float) -> void:
	_tell = maxf(_tell, seconds)

func _on_hit(amount: float, kb: Vector3, _source: Node) -> void:
	_flash = 0.25
	knock = Vector3(kb.x, 0, kb.z)
	stagger = maxf(stagger, 0.18 + kb.length() * 0.02)
	Fx.number(get_parent(), global_position + Vector3(0, 1.4, 0), amount)
	# Hit reaction: a quick squash-and-recoil punch on the body (skipped if this hit killed it).
	if not health.is_dead():
		if _punch and _punch.is_valid():
			_punch.kill()
		_punch = create_tween()
		var squash := clampf(0.1 + kb.length() * 0.015, 0.1, 0.3)
		_punch.tween_property(body_root, "scale", Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash), 0.04)
		_punch.tween_property(body_root, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_died() -> void:
	if _punch and _punch.is_valid():
		_punch.kill()
	defeated.emit(self)
	collision_layer = 0
	hurtbox.set_deferred("monitorable", false)
	Fx.puff(get_parent(), global_position + Vector3(0, 0.6, 0), Color(1, 1, 0.95, 0.9), 2.2, 0.45)
	Fx.shards(get_parent(), global_position + Vector3(0, 0.7, 0), Color(0.97, 0.96, 0.92))
	var t := create_tween()
	t.tween_property(body_root, "scale", Vector3(1.4, 0.05, 1.4), 0.3)
	t.tween_callback(queue_free)
