## Smudge: a floating knot of brush strokes that fires glyph-shot patterns (fan, ring, spiral).
## Fan = WHITE (cut them), ring = alternating WHITE/DARK, spiral = DARK (dodge).
class_name Smudge
extends Enemy

var pattern := 0
var cooldown := 2.0
var spiral_time := 0.0
var spiral_angle := 0.0
var spiral_tick := 0.0
## art17 P1g (spec 17, QA 16 v3): in the Belfry's top-down room (12.5 m of floor in the frame) a 36-shot spiral was a
## carpet; belfry.gd sets these for its Smudges (real game: 6-12 orbs per volley in Automata's top-down rooms,
## automata_full/GUIDE.md §1 @ 0:13:30). Field and arena Smudges keep the defaults.
@export var spiral_tick_s := 0.09
@export var ring_count := 14
## Most shots of this Smudge in the air at once (0 = no cap).
@export var max_live_shots := 0
var _live: Array = []
var bob := 0.0
var strokes: Array[MeshInstance3D] = []
## Ground warning ring: shrinks onto the smudge in the last 0.45 s before a pattern. Its colour says what comes:
## white = fan of white shots (cut them), grey = mixed ring, violet = dark spiral (dodge). P1 gap: readable tells.
var warn_ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
# art17 P1g (spec 17 ADDENDUM 4): the ring that announces the dark spiral shows the ink shot's verdigris (was violet)
const RING_COLORS := [Color(1, 1, 1, 0.8), Color(0.62, 0.6, 0.66, 0.8), Color(0.25, 0.85, 0.70, 0.85)]

func _init() -> void:
	max_hp = 50.0
	display_name = "smudge"
	move_speed = 1.2

## The model (art pass iteration 4): a wet ink blot that never holds its shape (vertex wobble), wrapped in seven
## dry-brush strokes that orbit on tilted rings, with ink dripping off it. All PaleMesh + pale_chalk.gdshader.
var core: MeshInstance3D
var drips: Array[MeshInstance3D] = []
const BODY_Y := 1.3

func _build_body() -> Shape3D:
	var dark := {"paper": Color(0.11, 0.1, 0.15), "ink": Color(0.93, 0.91, 0.86), "hatch": 0.0, "rim": 0.45, "wobble": 0.16}
	core = part(body_root, PaleMesh.new().ellipsoid(Vector3.ZERO, Vector3(0.36, 0.4, 0.36), 0.0, 22, 14).commit(),
		Vector3(0, BODY_Y, 0), chalk(dark, 0.0))
	# strokes: flat ribbons along tilted arcs; charcoal ones close in, chalk ones (with an ink edge) further out
	for i in 9:
		var is_chalk := i % 3 == 0
		var radius := (0.66 if is_chalk else 0.5) + 0.04 * (i % 4)
		var arc := deg_to_rad(randf_range(150.0, 300.0))
		var width := randf_range(0.05, 0.085) * (0.8 if is_chalk else 1.3)
		var rings := []
		var steps := 10
		for k in steps + 1:
			var u := float(k) / steps
			var a := arc * u
			var w := width * pow(sin(PI * clampf(u * 0.94 + 0.03, 0.0, 1.0)), 0.6)
			rings.append([Vector3(cos(a) * radius, sin(u * 5.0 + i) * 0.05, sin(a) * radius), 0.005, maxf(w, 0.003)])
		var look := {"paper": Color(0.94, 0.92, 0.88), "hatch": 0.0, "rim": 0.0, "dry": 0.7, "seed": _seed + i * 3.1}
		if not is_chalk:
			look["paper"] = Color(0.13, 0.12, 0.17)
			look["dry"] = 0.95
		var mat := chalk(look, 0.006 if is_chalk else 0.0)
		var mi := part(body_root, PaleMesh.new().loft(rings, 8, 3).commit(), Vector3(0, BODY_Y, 0), mat)
		mi.rotation_degrees = Vector3(randf_range(-42, 42), i * 40.0, randf_range(-34, 34))
		strokes.append(mi)
	var drop := PaleMesh.new().loft([
		[Vector3(0, 0.09, 0), 0.003, 0.003], [Vector3(0, 0.02, 0), 0.022, 0.022], [Vector3(0, -0.03, 0), 0.034, 0.034],
		[Vector3(0, -0.065, 0), 0.004, 0.004],
	], 8, 3).commit()
	var dm := chalk({"paper": Color(0.13, 0.11, 0.17), "hatch": 0.0, "rim": 0.0}, 0.0)
	for i in 3:
		var d := part(body_root, drop, Vector3(randf_range(-0.2, 0.2), BODY_Y - 0.4, randf_range(-0.2, 0.2)), dm)
		d.set_meta("t", i * 0.37)
		drips.append(d)
	var s := SphereShape3D.new()
	s.radius = 0.7
	return s

func _process(delta: float) -> void:
	if health == null or health.is_dead():
		return
	# breathing blot + drips that fall, shrink and start again
	var pump := 1.0 + sin(bob * 2.1) * 0.04 + (0.18 * clampf(1.0 - cooldown / 0.45, 0.0, 1.0) if cooldown < 0.45 and spiral_time <= 0.0 else 0.0)
	core.scale = core.scale.lerp(Vector3.ONE * pump, clampf(10.0 * delta, 0.0, 1.0))
	for d in drips:
		var t: float = fmod(float(d.get_meta("t")) + delta * 0.55, 1.0)
		d.set_meta("t", t)
		d.position.y = BODY_Y - 0.38 - t * t * 0.95
		d.scale = Vector3.ONE * (1.0 - t * 0.6)

func _ready() -> void:
	super._ready()
	# art14 P4 (QA12-10): the body sphere (r 0.7) sits ON the floor (centre y 0.7), so the origin stays at floor level
	# and the warning ring, drips and shots hang off the right height. It was at 1.3, which settled the origin 0.6 m
	# under the floor and buried the ring. The hurtbox stays at the ink core's height (1.3).
	for c in get_children():
		if c is CollisionShape3D:
			c.position = Vector3(0, 0.7, 0)
	for c in hurtbox.get_children():
		if c is CollisionShape3D:
			c.position = Vector3(0, 1.3, 0)
	cooldown = randf_range(1.5, 2.5)

## art22 P1: waiting in a field pack, the knot breathes and its strokes turn slowly (no pattern, no aim).
func _idle(delta: float) -> void:
	bob += delta
	for i in strokes.size():
		strokes[i].rotation.y += delta * (0.5 + i * 0.1)

func _think(delta: float) -> void:
	var p := find_player()
	bob += delta
	for i in strokes.size():
		# strokes whip round faster while a pattern is being drawn
		strokes[i].rotation.y += delta * (0.8 + i * 0.15) * (2.4 if spiral_time > 0.0 or cooldown < 0.45 else 1.0)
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
			spiral_tick = spiral_tick_s
			spiral_angle += 0.42
			for k in 2:
				var a := spiral_angle + k * PI
				_fire(Vector3(cos(a), 0, sin(a)), GlyphShot.DARK, 4.5)
		return
	if ai_hold: # art27 M1: dev/test hold, see Enemy.ai_hold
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
		1: # ring of 14 (ring_count), alternating white / dark
			var off := randf() * TAU
			for i in ring_count:
				var a := off + TAU * i / float(ring_count)
				_fire(Vector3(cos(a), 0, sin(a)), GlyphShot.WHITE if i % 2 == 0 else GlyphShot.DARK, 5.0)
		2: # spiral of dark shots for 1.6 s
			spiral_time = 1.6
			spiral_angle = randf() * TAU
	pattern += 1
	cooldown = 2.4
	_cancelled_once = false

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
	if max_live_shots > 0:
		_live = _live.filter(func(x): return is_instance_valid(x) and x.is_inside_tree())
		if _live.size() >= max_live_shots:
			return
	var s := GlyphShot.spawn(get_parent(), global_position + Vector3(0, 1.1, 0) + dir * 0.7, dir, kind, speed, 8.0)
	if max_live_shots > 0:
		_live.append(s)

## Shots of this Smudge in the air right now (only tracked while max_live_shots > 0).
func live_shots() -> int:
	_live = _live.filter(func(x): return is_instance_valid(x) and x.is_inside_tree())
	return _live.size()

## art18b, shipped art19b B3: the same rule as the hare. A landed hit during the 0.45 s ring tell cancels the
## pattern (the tell and ring go out, the countdown restarts at 0.8 s, the same pattern comes again); a strong hit
## (|kb| >= 9) also cuts a spiral short. Plus the two-camera flinch.
## QA18-05 guard: only Teo's own blows cancel (an ember or a returned glyph shot never does), and at most once per
## pattern (`_cancelled_once`, cleared when the pattern fires), so neither embers nor a melee chain can mute it.
const TELL_RESTART := 0.8
var _cancelled_once := false

func _on_hit(amount: float, kb: Vector3, source: Node) -> void:
	var telling := cooldown > 0.0 and cooldown < 0.45 and spiral_time <= 0.0
	var melee := is_instance_valid(source) and source.is_in_group("player") # Teo himself, not his embers
	super(amount, kb, source)
	if health.is_dead():
		return
	if telling and melee and not _cancelled_once:
		_cancelled_once = true
		cooldown = TELL_RESTART
		cancel_tell()
		if warn_ring:
			warn_ring.visible = false
	elif melee and spiral_time > 0.0 and kb.length() >= 9.0:
		spiral_time = 0.0
		cooldown = 1.2
	flinch(kb, clampf(0.1 + kb.length() * 0.015, 0.13, 0.3))
