## Enemy projectile ("glyph-shot"): a slow glowing chalk mark.
## WHITE shots can be cut by the player's sword. DARK shots can't: dodge them (i-frames) or move.
## art17b B2 (spec 17; real game: glowing orbs = core + rim + a soft halo ~3x the core that lights the floor,
## automata_full/GUIDE.md section 1 @ 0:13:30, replicant_full/GUIDE.md section 8 @ 1:00:00; the colours are ours):
## each shot = ONE camera-facing quad (shaders/shot_orb.gdshader: core, rim, additive halo to 3x the core radius)
## + ONE flat additive disc on the floor under it (shaders/shot_floor.gdshader, radius 2.5x the core) = 2 draw calls.
## CHALK (white, can be cut): core chalk white, a dark hairline (reads on the white horizon), rim + halo cold
## white-blue (hue ~205). INK (dark, dodge it): core ink black, rim + halo VERDIGRIS (old bell bronze, hue ~165); its
## burst the same green. The old magenta-pink rim is gone. Sounds (spec 17 B3.4): `orb_fire` once per volley
## (a shot spawned >= FIRE_GAP s after the last one starts a new volley), `orb_pop` when the sword cuts a shot.
class_name GlyphShot
extends Area3D

const WHITE := 0
const DARK := 1

const CORE_R := 0.24 # m, core radius (the old chalk ball's size); halo radius 3x, floor disc 2.5x
const CHALK_CORE := Color(0.96, 0.97, 1.0)
const CHALK_GLOW := Color(0.62, 0.84, 1.0) # cold white-blue, hue 205
const CHALK_HAIR := Color(0.10, 0.13, 0.17)
const INK_CORE := Color(0.03, 0.035, 0.04)
const INK_GLOW := Color(0.25, 0.85, 0.70) # verdigris, hue 165
const FIRE_GAP := 1.2 # s: shots closer together than this belong to one volley (one orb_fire)
const POP_GAP := 0.08
const DISC_RAY := 0.25 # s between floor probes for the disc
static var _orb_mats := {}
static var _disc_mats := {}
static var _quad: QuadMesh
static var _plane: PlaneMesh
static var _last_fire_ms := -100000
static var _last_pop_ms := -100000
var _disc: MeshInstance3D
var _disc_t := 0.0
var _floor_y := NAN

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
	var now := Time.get_ticks_msec()
	if now - _last_fire_ms > int(FIRE_GAP * 1000.0) and Engine.get_main_loop() != null:
		var sfx = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
		if sfx != null and sfx.has_sound("orb_fire"):
			sfx.play("orb_fire")
	_last_fire_ms = now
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
	m.name = "Orb"
	m.mesh = _orb_quad()
	m.material_override = orb_material(kind)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_disc = MeshInstance3D.new()
	_disc.name = "FloorGlow"
	_disc.mesh = _disc_plane()
	_disc.material_override = disc_material(kind)
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.top_level = true
	_disc.visible = false
	add_child(_disc)
	area_entered.connect(_on_area)
	body_entered.connect(_on_body)

static func _orb_quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * CORE_R * 6.0 # halo radius = 3x the core
	return _quad

static func _disc_plane() -> PlaneMesh:
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE * CORE_R * 5.0 # radius 2.5x the core
	return _plane

## The orb's material for a shot kind (shared by every shot of that kind).
static func orb_material(k: int) -> ShaderMaterial:
	if _orb_mats.has(k):
		return _orb_mats[k]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/shot_orb.gdshader")
	if k == WHITE:
		mat.set_shader_parameter("core_col", CHALK_CORE)
		mat.set_shader_parameter("glow_col", CHALK_GLOW)
		mat.set_shader_parameter("hair_col", CHALK_HAIR)
		mat.set_shader_parameter("hairline", 1.0)
	else:
		mat.set_shader_parameter("core_col", INK_CORE)
		mat.set_shader_parameter("glow_col", INK_GLOW)
		mat.set_shader_parameter("hairline", 0.0)
		mat.set_shader_parameter("wobble", 0.05)
	_orb_mats[k] = mat
	return mat

static func disc_material(k: int) -> ShaderMaterial:
	if _disc_mats.has(k):
		return _disc_mats[k]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/shot_floor.gdshader")
	mat.set_shader_parameter("glow_col", CHALK_GLOW if k == WHITE else INK_GLOW)
	mat.set_shader_parameter("peak", 0.22)
	_disc_mats[k] = mat
	return mat

static func glow_color(k: int) -> Color:
	return CHALK_GLOW if k == WHITE else INK_GLOW

## The floor disc follows the shot on the ground under it (a short ray down every DISC_RAY s; hidden over nothing).
func _update_disc(delta: float) -> void:
	_disc_t -= delta
	if _disc_t <= 0.0 and is_inside_tree():
		_disc_t = DISC_RAY
		var from := global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -6.0, 0), Layers.bit(Layers.WORLD))
		q.collide_with_areas = false
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_floor_y = (hit["position"] as Vector3).y + 0.03 if hit else NAN
	if is_nan(_floor_y):
		_disc.visible = false
		return
	_disc.visible = true
	_disc.global_position = Vector3(global_position.x, _floor_y, global_position.z)

func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	if _disc:
		_update_disc(delta)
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
	Fx.puff(get_parent(), global_position, Color(CHALK_GLOW, 0.8), 0.9, 0.18)
	var now := Time.get_ticks_msec()
	if now - _last_pop_ms > int(POP_GAP * 1000.0):
		_last_pop_ms = now
		var sfx = get_tree().root.get_node_or_null("Sfx") if is_inside_tree() else null
		if sfx != null and sfx.has_sound("orb_pop"):
			sfx.play("orb_pop")
	vanish(false)
	return true

func vanish(hit: bool) -> void:
	if _done:
		return
	_done = true
	if hit:
		Fx.puff(get_parent(), global_position, Color(glow_color(kind), 0.8), 0.8, 0.2) # art17b: the shot's own glow colour
	queue_free()
