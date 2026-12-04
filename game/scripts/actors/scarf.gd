## Teo's ember scarf (docs/ART.md: the one saturated thing on him): two wraps around the neck that follow the neck
## bone, and a tail down his back that is a small verlet chain, so it lags, swings and streams out when he runs,
## rolls or is knocked back. No cloth solver: 7 points, gravity, drag, length constraints and a capsule along the
## spine that the points may not enter.
class_name Scarf
extends Node3D

const SEGMENTS := 6
const LENGTH := 0.42
const WIDTH := 0.13
const GRAVITY := 14.0
const DRAG := 0.92
## The tail may not come closer than this to the spine (the line pelvis -> neck, which leans and rolls with him);
## wide enough that it drapes over the scabbard on his back.
const BODY_RADIUS := 0.17
## Pull towards hanging straight down, per step: stands in for the cloth's own stiffness, so it never stays flipped up.
const SETTLE := 0.006

## 0..1: how strongly the tail is held along the back (the line neck -> pelvis) instead of hanging by gravity.
## The player raises it during the dodge roll, where "down" turns over and a free tail would flip across his head.
var tuck := 0.0

var _owner_body: Node3D
var _h: Humanoid
var _pelvis := -1
var _neck := -1
var _anchor: Node3D
var _scale := 1.0
var _pts: PackedVector3Array = PackedVector3Array()
var _prev: PackedVector3Array = PackedVector3Array()
var _fresh := true
var _im := ImmediateMesh.new()
var _strip: MeshInstance3D
var material: StandardMaterial3D

static func cloth_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.76, 0.25, 0.07)
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var alb := "res://assets/characters/shared/detail_weave_albedo.png"
	var nrm := "res://assets/characters/shared/detail_weave_normal.png"
	if ResourceLoader.exists(alb):
		m.albedo_texture = load(alb)
		m.normal_enabled = true
		m.normal_texture = load(nrm)
		m.normal_scale = 1.2
		m.uv1_scale = Vector3(5, 2, 1)
	return m

## `h` = the character, `body` = the node whose Y axis is the character's upright axis (for the collision cylinder).
static func create(h: Humanoid, body: Node3D, model_scale := 1.0) -> Scarf:
	var s := Scarf.new()
	s.name = "Scarf"
	s._owner_body = body
	s._h = h
	s._pelvis = h.skeleton.find_bone("pelvis")
	s._neck = h.skeleton.find_bone("neck_01")
	s._scale = model_scale
	s.material = cloth_material()
	# the wraps: two squashed rings on the neck bone, tilted against each other
	var neck := h.attach("neck_01")
	var base := h.bone_rest_pos("neck_01")
	for i in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.05 + 0.008 * i
		tm.outer_radius = 0.118 + 0.012 * i
		tm.rings = 20
		tm.ring_segments = 10
		tm.material = s.material
		ring.mesh = tm
		var b := Basis.from_euler(Vector3(deg_to_rad(14.0 - 24.0 * i), 0.0, deg_to_rad(5.0 - 11.0 * i))).scaled(Vector3(1.0, 1.25, 0.95))
		ring.transform = h.rest_local("neck_01", Transform3D(b, base + Vector3(0.0, 0.035 - 0.03 * i, 0.012 + 0.008 * i)))
		neck.add_child(ring)
	# the knot at the nape, where the tail starts
	var back := h.attach("spine_03")
	var knot := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.04
	km.height = 0.07
	km.radial_segments = 10
	km.rings = 5
	km.material = s.material
	knot.mesh = km
	knot.transform = h.rest_local("spine_03", Transform3D(Basis.IDENTITY, base + Vector3(0.03, 0.0, -0.105)))
	back.add_child(knot)
	s._anchor = knot
	s._strip = MeshInstance3D.new()
	s._strip.top_level = true
	s._strip.mesh = s._im
	s._strip.material_override = s.material
	s.add_child(s._strip)
	return s

func _ready() -> void:
	reset()

## Hang the tail straight down from the knot (after a teleport or respawn).
func reset() -> void:
	_pts.resize(SEGMENTS + 1)
	_prev.resize(SEGMENTS + 1)
	var a := _anchor.global_position if _anchor.is_inside_tree() else Vector3.ZERO
	for i in SEGMENTS + 1:
		_pts[i] = a + Vector3(0, -LENGTH * _scale * i / SEGMENTS, 0)
		_prev[i] = _pts[i]

func tail_end() -> Vector3:
	return _pts[SEGMENTS]

## Something long and stiff the tail must hang over, not through: a node whose local +Z runs along it from
## `blocker_from` to `blocker_to` (Teo's scabbard; Player sets it).
var blocker: Node3D
var blocker_from := 0.1
var blocker_to := 0.96
const BLOCKER_RADIUS := 0.05

## `p` moved out of the capsule a-b with radius r (unchanged when it is outside already).
static func push_out(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab := b - a
	var c := a + ab * clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	var off := p - c
	var l := off.length()
	if l >= r:
		return p
	if l < 0.0001: # dead centre: any way out will do
		off = ab.cross(Vector3.UP) if absf(ab.normalized().dot(Vector3.UP)) < 0.95 else ab.cross(Vector3.RIGHT)
		l = off.length()
	return c + off / l * r

func _physics_process(delta: float) -> void:
	if not _anchor.is_inside_tree():
		return
	var a := _anchor.global_position
	if _fresh or a.distance_to(_pts[0]) > 1.5:
		_fresh = false
		_pts[0] = a
		reset()
	var seg := LENGTH * _scale / SEGMENTS
	_pts[0] = a
	for i in range(1, SEGMENTS + 1):
		var v := (_pts[i] - _prev[i]) * DRAG
		_prev[i] = _pts[i]
		_pts[i] += v + Vector3(0, -GRAVITY * delta * delta, 0)
		_pts[i] = _pts[i].lerp(a + Vector3(0, -seg * i, 0), SETTLE)
	var sk := _h.skeleton
	var s0: Vector3 = sk.global_transform * sk.get_bone_global_pose(_pelvis).origin
	var s1: Vector3 = sk.global_transform * sk.get_bone_global_pose(_neck).origin
	var spine := s1 - s0
	if tuck > 0.01 and spine.length() > 0.01:
		var along := -spine.normalized()
		for i in range(1, SEGMENTS + 1):
			var held := a + along * seg * i
			_pts[i] = _pts[i].lerp(held, tuck * 0.55)
			_prev[i] = _prev[i].lerp(_pts[i], tuck * 0.5) # bleed off the swing it had, so it doesn't whip out after
	var knot_r := (a - s1).length()
	for it in 3:
		for i in range(1, SEGMENTS + 1):
			var d := _pts[i] - _pts[i - 1]
			var l := d.length()
			if l > 0.0001:
				_pts[i] = _pts[i - 1] + d * (seg / l)
			# keep the cloth outside the torso: a capsule along the spine whose radius grows from the knot's own
			# distance (the knot sits on the collar) to BODY_RADIUS
			var r := lerpf(knot_r, maxf(BODY_RADIUS * _scale, knot_r), minf(i / 3.0, 1.0))
			var c := s0 + spine * clampf((_pts[i] - s0).dot(spine) / maxf(spine.length_squared(), 0.0001), 0.0, 1.0)
			var off := _pts[i] - c
			if off.length() < r and off.length() > 0.0001:
				_pts[i] = c + off.normalized() * r
			# and off the scabbard on his back (evals 04-05: the tail hung through it)
			if is_instance_valid(blocker) and blocker.is_inside_tree():
				var bx := blocker.global_transform
				_pts[i] = push_out(_pts[i], bx * Vector3(0, 0, blocker_from), bx * Vector3(0, 0, blocker_to), BLOCKER_RADIUS * _scale)
	_rebuild()

func _rebuild() -> void:
	_im.clear_surfaces()
	_strip.global_transform = Transform3D.IDENTITY
	var right := _owner_body.global_basis.x.normalized()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SEGMENTS + 1:
		var dir := (_pts[mini(i + 1, SEGMENTS)] - _pts[maxi(i - 1, 0)]).normalized()
		var side := right - dir * right.dot(dir)
		side = side.normalized() if side.length() > 0.01 else right
		var w := WIDTH * _scale * lerpf(0.75, 1.0, float(i) / SEGMENTS) * 0.5
		var n := side.cross(dir).normalized()
		var v := float(i) / SEGMENTS
		_im.surface_set_normal(n)
		_im.surface_set_uv(Vector2(0, v))
		_im.surface_add_vertex(_pts[i] - side * w)
		_im.surface_set_normal(n)
		_im.surface_set_uv(Vector2(1, v))
		_im.surface_add_vertex(_pts[i] + side * w)
	_im.surface_end()
