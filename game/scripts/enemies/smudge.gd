## Smudge: a floating knot of brush strokes that fires glyph-shot patterns (fan, ring, spiral).
## Fan = WHITE (cut them), ring = alternating WHITE/DARK, spiral = DARK (dodge).
class_name Smudge
extends Enemy

var pattern := 0
var cooldown := 2.0
var spiral_time := 0.0
var spiral_angle := 0.0
var spiral_tick := 0.0
var bob := 0.0
var strokes: Array[MeshInstance3D] = []
## Ground warning ring: shrinks onto the smudge in the last 0.45 s before a pattern. Its colour says what comes:
## white = fan of white shots (cut them), grey = mixed ring, violet = dark spiral (dodge). P1 gap: readable tells.
var warn_ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
const RING_COLORS := [Color(1, 1, 1, 0.8), Color(0.62, 0.6, 0.66, 0.8), Color(0.45, 0.2, 0.6, 0.85)]

func _init() -> void:
	max_hp = 50.0
	display_name = "smudge"
	move_speed = 1.2

func _build_body() -> Shape3D:
	var mat := chalk(Color(0.92, 0.9, 0.86))
	var core := SphereMesh.new()
	core.radius = 0.45
	core.height = 0.9
	core.radial_segments = 12
	core.rings = 6
	add_part(core, Vector3(0, 1.3, 0), Vector3.ZERO, chalk(Color(0.25, 0.22, 0.28), 0.0))
	var stroke := BoxMesh.new()
	stroke.size = Vector3(1.3, 0.07, 0.16)
	for i in 6:
		var mi := add_part(stroke, Vector3(0, 1.3, 0), Vector3(randf_range(-40, 40), i * 30.0, randf_range(-30, 30)), mat)
		strokes.append(mi)
	var s := SphereShape3D.new()
	s.radius = 0.7
	return s

func _ready() -> void:
	super._ready()
	# Float: the collision shape sits at body height; the shape helper centres it at radius.
	for c in get_children():
		if c is CollisionShape3D:
			c.position = Vector3(0, 1.3, 0)
	for c in hurtbox.get_children():
		if c is CollisionShape3D:
			c.position = Vector3(0, 1.3, 0)
	cooldown = randf_range(1.5, 2.5)

func _think(delta: float) -> void:
	var p := find_player()
	bob += delta
	for i in strokes.size():
		strokes[i].rotation.y += delta * (0.8 + i * 0.15)
	velocity.x = 0.0
	velocity.z = 0.0
	if p == null:
		return
	var dist := global_position.distance_to(p.global_position)
	if dist > 22.0:
		return
	var aim := flat_dir_to(p.global_position)
	face(aim, delta, 4.0)
	if spiral_time > 0.0:
		spiral_time -= delta
		spiral_tick -= delta
		if spiral_tick <= 0.0:
			spiral_tick = 0.09
			spiral_angle += 0.42
			for k in 2:
				var a := spiral_angle + k * PI
				_fire(Vector3(cos(a), 0, sin(a)), GlyphShot.DARK, 4.5)
		return
	cooldown -= delta
	_update_ring()
	if cooldown > 0.0:
		if cooldown < 0.45:
			telegraph(cooldown + 0.02)
		return
	match pattern % 3:
		0: # fan of 5 white shots aimed at the player
			for i in 5:
				_fire(aim.rotated(Vector3.UP, deg_to_rad((i - 2) * 14.0)), GlyphShot.WHITE, 6.5)
		1: # ring of 14, alternating white / dark
			var off := randf() * TAU
			for i in 14:
				var a := off + TAU * i / 14.0
				_fire(Vector3(cos(a), 0, sin(a)), GlyphShot.WHITE if i % 2 == 0 else GlyphShot.DARK, 5.0)
		2: # spiral of dark shots for 1.6 s
			spiral_time = 1.6
			spiral_angle = randf() * TAU
	pattern += 1
	cooldown = 2.4

func _make_ring() -> void:
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 4
	warn_ring = MeshInstance3D.new()
	warn_ring.mesh = tm
	warn_ring.material_override = _ring_mat
	warn_ring.position = Vector3(0, 0.05, 0)
	warn_ring.scale = Vector3(1, 0.05, 1)
	warn_ring.visible = false
	add_child(warn_ring)

func _update_ring() -> void:
	if not warn_ring:
		_make_ring()
	var on := cooldown > 0.0 and cooldown < 0.45 and spiral_time <= 0.0
	warn_ring.visible = on
	if on:
		var k := cooldown / 0.45 # 1 → 0
		var r := lerpf(0.7, 2.6, k)
		warn_ring.scale = Vector3(r, 0.05, r)
		_ring_mat.albedo_color = RING_COLORS[pattern % 3]

func _fire(dir: Vector3, kind: int, speed: float) -> void:
	GlyphShot.spawn(get_parent(), global_position + Vector3(0, 1.1, 0) + dir * 0.7, dir, kind, speed, 8.0)
