## The player's magic: a small ember that flies forward and bends toward the lock-on target.
## art17b B2: drawn like the enemy shots (shaders/shot_orb.gdshader: core, rim, halo to 3x the core) in AMBER, which
## stays Teo's colour only, + the same flat floor glow (shot_floor.gdshader). Its small omni light stays.
class_name EmberShot
extends Area3D

var velocity := Vector3.ZERO
var target: Node3D
var damage := 8.0
var life := 2.5
var turn_rate := 5.0
var _done := false
const CORE_R := 0.16
const CORE := Color(1.0, 0.86, 0.6)
const GLOW := Color(1.0, 0.62, 0.25) # amber (Teo's colour only)
static var _mat: ShaderMaterial
var _disc: MeshInstance3D
var _disc_t := 0.0
var _floor_y := NAN

static func _orb_mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/shot_orb.gdshader")
		_mat.set_shader_parameter("core_col", CORE)
		_mat.set_shader_parameter("glow_col", GLOW)
		_mat.set_shader_parameter("hairline", 0.0)
	return _mat

static func spawn(parent: Node, pos: Vector3, dir: Vector3, p_target: Node3D) -> EmberShot:
	var s := EmberShot.new()
	s.velocity = dir.normalized() * 20.0
	s.target = p_target
	parent.add_child(s)
	s.global_position = pos
	return s

func _ready() -> void:
	collision_layer = 0
	collision_mask = Layers.mask([Layers.ENEMY_HURT, Layers.WORLD])
	monitoring = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.22
	cs.shape = sh
	add_child(cs)
	var m := MeshInstance3D.new()
	m.name = "Orb"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CORE_R * 6.0
	m.mesh = q
	m.material_override = _orb_mat()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_disc = MeshInstance3D.new()
	_disc.name = "FloorGlow"
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * CORE_R * 5.0
	_disc.mesh = pm
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/shot_floor.gdshader")
	dm.set_shader_parameter("glow_col", GLOW)
	dm.set_shader_parameter("peak", 0.22)
	_disc.material_override = dm
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.top_level = true
	_disc.visible = false
	add_child(_disc)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.7, 0.35)
	light.omni_range = 3.0
	light.light_energy = 1.2
	add_child(light)
	area_entered.connect(_on_area)
	body_entered.connect(func(_b): _end())

func _physics_process(delta: float) -> void:
	if is_instance_valid(target) and target.is_inside_tree():
		var want := (target.global_position + Vector3(0, 0.6, 0) - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(want, clampf(turn_rate * delta, 0.0, 1.0))
	global_position += velocity * delta
	if _disc:
		_disc_t -= delta
		if _disc_t <= 0.0 and is_inside_tree():
			_disc_t = 0.25
			var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0, -6.0, 0), Layers.bit(Layers.WORLD))
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			_floor_y = (hit["position"] as Vector3).y + 0.03 if hit else NAN
		_disc.visible = not is_nan(_floor_y)
		if _disc.visible:
			_disc.global_position = Vector3(global_position.x, _floor_y, global_position.z)
	life -= delta
	if life <= 0.0:
		_end()

func _on_area(a: Area3D) -> void:
	if _done or not (a is Hurtbox):
		return
	if (a as Hurtbox).take_hit(damage, velocity.normalized() * 2.0, self, 1):
		Fx.number(get_parent(), global_position + Vector3(0, 0.6, 0), damage, Color(1, 0.75, 0.4))
		_end()

func _end() -> void:
	if _done:
		return
	_done = true
	Fx.puff(get_parent(), global_position, Color(1, 0.7, 0.3, 0.8), 0.7, 0.2)
	queue_free()
