## Enemy projectile ("glyph-shot"): a slow glowing chalk mark.
## WHITE shots can be cut by the player's sword. DARK shots can't: dodge them (i-frames) or move.
class_name GlyphShot
extends Area3D

const WHITE := 0
const DARK := 1

static var _mesh_cache := {}

var kind := WHITE
var velocity := Vector3.ZERO
var damage := 8.0
var life := 7.0
var team := 2
var _done := false

static func spawn(parent: Node, pos: Vector3, dir: Vector3, p_kind := WHITE, speed := 6.0, p_damage := 8.0) -> GlyphShot:
	var s := GlyphShot.new()
	s.kind = p_kind
	s.velocity = dir.normalized() * speed
	s.damage = p_damage
	parent.add_child(s)
	s.global_position = pos
	return s

func _ready() -> void:
	add_to_group("glyph_shots")
	collision_layer = Layers.bit(Layers.SHOTS)
	collision_mask = Layers.mask([Layers.PLAYER_HURT, Layers.WORLD])
	monitoring = true
	monitorable = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.26
	cs.shape = sh
	add_child(cs)
	var m := MeshInstance3D.new()
	m.mesh = _mesh_for(kind)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	area_entered.connect(_on_area)
	body_entered.connect(_on_body)

static func _mesh_for(k: int) -> Mesh:
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	# Drawn like the Pale-born that throw them (art04): WHITE = a chalk ball with an ink line (cut it),
	# DARK = a wobbling ink blot inside a boiling pink line (dodge it). Same sizes as before.
	var s := PaleMesh.new().ellipsoid(Vector3.ZERO, Vector3(0.24, 0.24, 0.24), 0.0, 12, 7).commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/pale_chalk.gdshader")
	var hull := ShaderMaterial.new()
	hull.shader = preload("res://shaders/pale_hull.gdshader")
	if k == WHITE:
		mat.set_shader_parameter("paper", Color(1.0, 0.97, 0.88))
		mat.set_shader_parameter("hatch", 0.55)
		mat.set_shader_parameter("hatch_scale", 60.0)
		mat.set_shader_parameter("rim", 0.5)
		mat.set_shader_parameter("wobble", 0.015)
		hull.set_shader_parameter("width", 0.016)
		hull.set_shader_parameter("wobble", 0.015)
	else:
		mat.set_shader_parameter("paper", Color(0.2, 0.05, 0.25))
		mat.set_shader_parameter("ink", Color(0.05, 0.02, 0.08))
		mat.set_shader_parameter("hatch", 0.0)
		mat.set_shader_parameter("rim", 0.6)
		mat.set_shader_parameter("wobble", 0.07)
		# Dark shots keep a bright rim so they stay visible against the pale world.
		hull.set_shader_parameter("ink", Color(0.95, 0.35, 0.55))
		hull.set_shader_parameter("width", 0.05)
		hull.set_shader_parameter("wobble", 0.07)
	mat.next_pass = hull
	s.surface_set_material(0, mat)
	_mesh_cache[k] = s
	return s

func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	life -= delta
	if life <= 0.0:
		vanish(false)

func _on_area(a: Area3D) -> void:
	if _done or not (a is Hurtbox):
		return
	var hb := a as Hurtbox
	if hb.team == team:
		return
	if hb.health and hb.health.invulnerable:
		hb.health.evaded.emit(self)
		return # dodged through it (i-frames): the shot keeps flying
	if hb.take_hit(damage, velocity.normalized() * 3.0, self, team):
		vanish(true)

func _on_body(_b: Node3D) -> void:
	vanish(false)

## Called by the player's sword. Returns true if the shot was destroyed.
func cut() -> bool:
	if kind != WHITE or _done:
		return false
	Fx.puff(get_parent(), global_position, Color(1, 0.95, 0.8, 0.8), 0.9, 0.18)
	vanish(false)
	return true

func vanish(hit: bool) -> void:
	if _done:
		return
	_done = true
	if hit:
		Fx.puff(get_parent(), global_position, Color(0.9, 0.3, 0.5, 0.8), 0.8, 0.2)
	queue_free()
