## The player's magic: a small ember that flies forward and bends toward the lock-on target.
class_name EmberShot
extends Area3D

var velocity := Vector3.ZERO
var target: Node3D
var damage := 8.0
var life := 2.5
var turn_rate := 5.0
var _done := false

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
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = Fx.unshaded(Color(1.0, 0.7, 0.3), 3.0)
	m.mesh = sm
	add_child(m)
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
