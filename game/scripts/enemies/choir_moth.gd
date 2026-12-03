## Choir Moth (SPEC S4, docs/STORY.md "Boss"): a huge moth drawn in white lines that circles the silent bells; its
## wings are covered in drawn eyes that blink shut one at a time. Group "boss" (Music switches to the boss cue).
## Phase 1 (hp > 2/3): circles and dives; every wingbeat fires a fan of glyph-shot, alternating white (cut it) and
##   dark (dodge it). It is out of reach: only an ember (the lantern flare) stuns it, then it drops to the floor and
##   can be cut for STUN_TIME.
## Phase 2 (hp > 1/3): hangs low under the great bell and rings it: shockwave rings roll across the floor (jump
##   them) while it fires dark spirals in bursts.
## Phase 3: the floor gives way (the Belfry script moves everyone to the side-view shaft and sets `center`/`lane_z`);
##   it sweeps along the lane, fires white fans in the lane plane and dives.
class_name ChoirMoth
extends Enemy

signal phase_changed(phase: int)

const STUN_TIME := 3.5
const CIRCLE_R := 7.0
const FLY_H := 3.2
const WAVE_SPEED := 6.5
const WAVE_MAX := 15.0

var phase := 1
## Phase 1–2: bell chamber centre at floor level. Phase 3: lane centre at floor level.
var center := Vector3.ZERO
var lane_z := 0.0
var stunned := 0.0
var hold := false          # Belfry holds it still while the floor collapses
var t := 0.0
var beat := 1.6
var beats := 0
var dive := 0.0
var dive_cd := 5.0
var _dive_target := Vector3.ZERO
var _dive_hit := false
var ring_cd := 2.0
var spiral_a := 0.0
var spiral_tick := 0.0
var wings: Array[Node3D] = []
var eyes: Array[MeshInstance3D] = []
var _blink := 0.0
## Live shockwaves: {"mesh": MeshInstance3D, "r": float, "hit": bool}
var waves: Array = []

func _init() -> void:
	max_hp = 240.0
	display_name = "Choir Moth"
	contact_damage = 12.0
	move_speed = 7.0
	gravity = 0.0

func _ready() -> void:
	super._ready()
	add_to_group("boss")
	health.invulnerable = true
	health.evaded.connect(_on_evaded)
	health.damaged.connect(_on_damaged)

func _build_body() -> Shape3D:
	var line := chalk(Color(0.97, 0.96, 0.92), 0.4)
	var dark := chalk(Color(0.12, 0.11, 0.14), 0.0)
	var b := CapsuleMesh.new()
	b.radius = 0.35
	b.height = 2.2
	add_part(b, Vector3(0, 1.2, 0), Vector3(90, 0, 0), line)
	for s in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.3 * s, 1.3, 0)
		body_root.add_child(pivot)
		wings.append(pivot)
		for k in 3: # each wing = three outline strokes, like a sketch
			var bm := BoxMesh.new()
			bm.size = Vector3(3.2 - k * 0.7, 0.04, 0.07)
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = line
			mi.position = Vector3(s * (1.6 - k * 0.15), 0, -0.6 + k * 0.6)
			mi.rotation_degrees.y = s * (12.0 - k * 12.0)
			pivot.add_child(mi)
		for k in 3: # drawn eyes
			var em := SphereMesh.new()
			em.radius = 0.16
			em.height = 0.32
			em.radial_segments = 8
			em.rings = 4
			var e := MeshInstance3D.new()
			e.mesh = em
			e.material_override = dark
			e.position = Vector3(s * (0.9 + k * 0.7), 0.06, -0.25 + (k % 2) * 0.5)
			pivot.add_child(e)
			eyes.append(e)
	var sh := SphereShape3D.new()
	sh.radius = 1.2
	return sh

func is_stunned() -> bool:
	return stunned > 0.0

# ---------- timers + visuals (run even while staggered) ----------
func _process(delta: float) -> void:
	if health == null or health.is_dead():
		return
	t += delta
	if stunned > 0.0:
		stunned -= delta
		if stunned <= 0.0 and phase == 1:
			health.invulnerable = true
	var flap := 0.12 if stunned > 0.0 else 0.6
	for i in wings.size():
		wings[i].rotation.z = (1 if i == 0 else -1) * sin(t * (9.0 if dive > 0.0 else 5.0)) * flap
	_blink -= delta
	if _blink <= 0.0 and not eyes.is_empty():
		_blink = 0.5
		var e := eyes[randi() % eyes.size()]
		var tw := create_tween()
		tw.tween_property(e, "scale:y", 0.1, 0.08)
		tw.tween_property(e, "scale:y", 1.0, 0.2)
	_update_waves(delta)

func _think(delta: float) -> void:
	if hold or find_player() == null:
		velocity = Vector3.ZERO
		return
	match phase:
		1:
			_phase1(delta)
		2:
			_phase2(delta)
		_:
			_phase3(delta)
	face(flat_dir_to(player.global_position), delta, 4.0)

func _fly_to(target: Vector3, speed: float) -> void:
	var d := target - global_position
	velocity = d.normalized() * minf(speed, d.length() * 4.0) if d.length() > 0.02 else Vector3.ZERO

func _phase1(delta: float) -> void:
	if stunned > 0.0:
		_fly_to(Vector3(global_position.x, center.y + 0.05, global_position.z), 8.0)
		return
	if dive > 0.0:
		_do_dive(delta)
		return
	var a := t * 0.45
	_fly_to(center + Vector3(cos(a) * CIRCLE_R, FLY_H, sin(a) * CIRCLE_R), move_speed)
	dive_cd -= delta
	if dive_cd <= 0.0:
		_start_dive()
		return
	beat -= delta
	if beat <= 0.0:
		beat = 1.8
		beats += 1
		_fan(5, 15.0, GlyphShot.WHITE if beats % 2 == 1 else GlyphShot.DARK, Vector3.UP)

func _start_dive() -> void:
	telegraph(0.6)
	_dive_target = player.global_position + Vector3(0, -0.2, 0)
	dive = 1.5
	_dive_hit = false

func _do_dive(delta: float) -> void:
	dive -= delta
	if dive > 0.9:
		velocity = Vector3.ZERO # wind-up: hangs, pulses pink
		return
	_fly_to(_dive_target, 15.0)
	if not _dive_hit and global_position.distance_to(player.global_position) < 1.8:
		_dive_hit = true
		var hb := player.get("hurtbox") as Hurtbox
		if hb:
			hb.take_hit(contact_damage, flat_dir_to(player.global_position) * 8.0, self, 2)
	if dive <= 0.0:
		dive_cd = 5.0 if phase == 1 else 4.0

func _phase2(delta: float) -> void:
	_fly_to(center + Vector3(0, 0.9, 0), 6.0)
	ring_cd -= delta
	if ring_cd <= 0.0:
		ring_cd = 3.2
		telegraph(0.4)
		ring_bell()
	if fmod(t, 4.0) < 2.0:
		spiral_tick -= delta
		if spiral_tick <= 0.0:
			spiral_tick = 0.14
			spiral_a += 0.55
			_fire(Vector3(cos(spiral_a), 0, sin(spiral_a)), GlyphShot.DARK, 5.0, global_position + Vector3(0, 1.1, 0))

func _phase3(delta: float) -> void:
	if dive > 0.0:
		_do_dive(delta)
		global_position.z = lane_z
		return
	_fly_to(Vector3(center.x + sin(t * 0.5) * 9.0, center.y + 2.6, lane_z), move_speed)
	global_position.z = lane_z
	dive_cd -= delta
	if dive_cd <= 0.0:
		_start_dive()
		_dive_target.z = lane_z
		return
	beat -= delta
	if beat <= 0.0:
		beat = 2.0
		_fan(3, 14.0, GlyphShot.WHITE, Vector3(0, 0, 1))

## A fan of `n` shots aimed at Teo, spread around `spread_axis` (UP = across the floor, Z = in the side-view plane).
func _fan(n: int, step_deg: float, kind: int, spread_axis: Vector3) -> void:
	var from := global_position + Vector3(0, 1.1, 0)
	var aim := (player.global_position + Vector3(0, 0.1, 0) - from).normalized()
	for i in n:
		var d := aim.rotated(spread_axis, deg_to_rad((i - (n - 1) * 0.5) * step_deg))
		_fire(d, kind, 7.0, from + d * 1.0)

func _fire(dir: Vector3, kind: int, speed: float, pos: Vector3) -> void:
	GlyphShot.spawn(get_parent(), pos, dir, kind, speed, 9.0)

## Phase 2: one bell strike = one shockwave ring rolling out across the floor from the centre.
func ring_bell() -> void:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	m.mesh = tm
	m.material_override = Fx.unshaded(Color(0.95, 0.93, 0.85, 0.85), 1.2)
	m.scale = Vector3(1, 0.4, 1)
	get_parent().add_child(m)
	m.global_position = Vector3(center.x, center.y + 0.15, center.z)
	waves.append({"mesh": m, "r": 1.0, "hit": false})
	Fx.text(get_parent(), global_position + Vector3(0, 3.0, 0), "DOOOM", Color(0.95, 0.9, 0.75))

func _update_waves(delta: float) -> void:
	for w in waves.duplicate():
		w["r"] += WAVE_SPEED * delta
		var m: MeshInstance3D = w["mesh"]
		if w["r"] > WAVE_MAX or not is_instance_valid(m):
			if is_instance_valid(m):
				m.queue_free()
			waves.erase(w)
			continue
		m.scale = Vector3(w["r"], 0.4, w["r"])
		if not w["hit"] and find_player() != null:
			var flat := player.global_position - m.global_position
			var h := flat.y
			flat.y = 0.0
			# Teo's origin stands ~0.9 m above the floor; a jump clears the wave.
			if absf(flat.length() - w["r"]) < 0.55 and h < 1.4:
				w["hit"] = true
				var hb := player.get("hurtbox") as Hurtbox
				if hb:
					hb.take_hit(10.0, flat.normalized() * 6.0, self, 2)

# ---------- phases ----------
var _hint_cd := 0.0

func _on_evaded(source: Node) -> void:
	if phase == 1 and source is EmberShot and stunned <= 0.0:
		stun()
		(source as EmberShot)._end()
	elif phase == 1 and source is Player and t > _hint_cd:
		_hint_cd = t + 4.0 # tutorial nudge: the blade can't reach it, the lantern can
		Fx.text(get_parent(), global_position + Vector3(0, 2.4, 0), "out of reach: flare the lantern (ember)", Color(1, 0.85, 0.6))

func stun() -> void:
	stunned = STUN_TIME
	dive = 0.0
	health.invulnerable = false
	Fx.text(get_parent(), global_position + Vector3(0, 2.4, 0), "stunned", Color(1, 0.8, 0.45))

func _on_damaged(_amount: float, _source: Node) -> void:
	var f := health.hp / health.max_hp
	if phase == 1 and f <= 2.0 / 3.0:
		set_phase(2)
	elif phase == 2 and f <= 1.0 / 3.0:
		set_phase(3)

func set_phase(p: int) -> void:
	phase = p
	stunned = 0.0
	dive = 0.0
	dive_cd = 4.0
	beat = 1.5
	ring_cd = 1.5
	health.invulnerable = false
	var label: String = ["", "", "it takes the bell", "the floor gives"][clampi(p, 0, 3)]
	Fx.text(get_parent(), global_position + Vector3(0, 2.6, 0), label, Color(0.95, 0.9, 0.8))
	phase_changed.emit(p)

func _exit_tree() -> void:
	for w in waves:
		if is_instance_valid(w["mesh"]):
			(w["mesh"] as Node).queue_free()
	waves.clear()
