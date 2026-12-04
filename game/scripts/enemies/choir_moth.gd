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

## The model (art pass iteration 4): a furred body with a banded abdomen, feathered antennae, six ink legs and
## four paper wings (fore + hind, shaders/pale_wing.gdshader) with inked veins and eight drawn eyes. The eyes blink
## one at a time, glow pink before a dive or a bell strike, and shut for good as it loses health.
const WING_SHADER := preload("res://shaders/pale_wing.gdshader")
const EYES := 8 # 0-2 left forewing, 3-5 right forewing, 6 left hindwing, 7 right hindwing
var body_mesh: MeshInstance3D
var wing_mats: Array[ShaderMaterial] = [] # [left fore, right fore, left hind, right hind]
var eye_open := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])
## Eyes that have shut for good, in the order they close.
var eye_order: Array[int] = [2, 5, 6, 1, 4, 7, 0, 3]
var eyes_shut := 0

func _build_body() -> Shape3D:
	var fur := chalk({"hatch": 1.0, "hatch_scale": 70.0, "bands": 6.0, "band_range": Vector2(0.06, 0.42)}, 0.02)
	var bm := PaleMesh.new()
	bm.loft([
		[Vector3(0, -0.06, -1.18), 0.01, 0.01],
		[Vector3(0, -0.05, -1.02), 0.11, 0.11],
		[Vector3(0, -0.03, -0.75), 0.19, 0.19],
		[Vector3(0, 0.0, -0.45), 0.23, 0.23],
		[Vector3(0, 0.0, -0.2), 0.2, 0.2],
		[Vector3(0, 0.05, 0.08), 0.33, 0.35],
		[Vector3(0, 0.07, 0.38), 0.3, 0.32],
		[Vector3(0, 0.03, 0.6), 0.16, 0.17],
		[Vector3(0, 0.0, 0.76), 0.2, 0.19],
		[Vector3(0, -0.03, 0.92), 0.12, 0.12],
		[Vector3(0, -0.04, 1.0), 0.01, 0.01],
	], 18, 4)
	for sx in [-1.0, 1.0]:
		bm.ellipsoid(Vector3(0.15 * sx, 0.05, 0.8), Vector3(0.075, 0.09, 0.1), 1.0, 10, 5) # eyes
		# antenna stem + six legs: ink strokes
		bm.loft(PaleMesh.flip([
			[Vector3(0.07, 0.12, 0.84), 0.016, 0.016, 1.0], [Vector3(0.2, 0.4, 1.02), 0.014, 0.014, 1.0],
			[Vector3(0.42, 0.55, 1.3), 0.011, 0.011, 1.0], [Vector3(0.62, 0.5, 1.58), 0.004, 0.004, 1.0],
		], sx), 5, 4)
		for k in 3:
			var z := 0.42 - k * 0.22
			bm.loft(PaleMesh.flip([
				[Vector3(0.14, -0.22, z), 0.022, 0.022, 1.0], [Vector3(0.42, -0.5, z + 0.05 - k * 0.07), 0.016, 0.016, 1.0],
				[Vector3(0.36, -0.82, z + 0.12 - k * 0.16), 0.012, 0.012, 1.0],
				[Vector3(0.4, -0.98, z + 0.2 - k * 0.22), 0.004, 0.004, 1.0],
			], sx), 5, 3)
	body_mesh = part(body_root, bm.commit(), Vector3(0, 1.2, 0), fur)
	# feathered antennae: a narrow leaf around each stem, drawn by the wing shader (many veins = barbs)
	for sx in [-1.0, 1.0]:
		var am := track(_wing_material(Vector2(1.0, 0.3), 5.0, []))
		var lead := [Vector3(0.07, 0.12, 0.84), Vector3(0.14, 0.46, 1.06), Vector3(0.36, 0.66, 1.34), Vector3(0.62, 0.5, 1.58)]
		var trail := [Vector3(0.07, 0.12, 0.84), Vector3(0.26, 0.34, 0.99), Vector3(0.48, 0.44, 1.26), Vector3(0.62, 0.5, 1.58)]
		part(body_mesh, PaleMesh.new().membrane(lead, trail, 12, 4, sx).commit(), Vector3.ZERO, am)
	for sx in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.24 * sx, 1.36, 0.12)
		body_root.add_child(pivot)
		wings.append(pivot)
	# forewings: long, swept; three eyes each
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var m := track(_wing_material(Vector2(3.3, 1.3), 9.0, [Vector3(0.3, 0.52, 0.3), Vector3(0.55, 0.5, 0.26), Vector3(0.78, 0.5, 0.2)]))
		wing_mats.append(m)
		var lead := [Vector3(0, 0, 0.3), Vector3(1.0, 0.06, 0.85), Vector3(2.3, 0.04, 0.95), Vector3(3.3, -0.02, 0.5)]
		var trail := [Vector3(0, 0, -0.2), Vector3(1.0, 0, -0.5), Vector3(2.2, 0, -0.42), Vector3(3.28, -0.02, 0.42)]
		part(wings[i], PaleMesh.new().membrane(lead, trail, 20, 8, sx).commit(), Vector3.ZERO, m)
	# hindwings: round lobes behind and a little under the forewings; one big eye each
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var m := track(_wing_material(Vector2(2.2, 1.3), 7.0, [Vector3(0.56, 0.5, 0.36)]))
		wing_mats.append(m)
		var lead := [Vector3(0, -0.03, -0.1), Vector3(0.9, -0.03, -0.42), Vector3(1.7, -0.03, -0.6), Vector3(2.15, -0.04, -1.1)]
		var trail := [Vector3(0, -0.03, -0.55), Vector3(0.45, -0.03, -1.35), Vector3(1.15, -0.03, -1.85), Vector3(2.05, -0.04, -1.3)]
		part(wings[i], PaleMesh.new().membrane(lead, trail, 16, 8, sx).commit(), Vector3.ZERO, m)
	_push_eyes()
	var sh := SphereShape3D.new()
	sh.radius = 1.2
	return sh

func _wing_material(size: Vector2, veins: float, eye_list: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WING_SHADER
	m.set_shader_parameter("wing_size", size)
	m.set_shader_parameter("veins", veins)
	var names := ["eye_a", "eye_b", "eye_c"]
	for i in 3:
		m.set_shader_parameter(names[i], eye_list[i] if i < eye_list.size() else Vector3.ZERO)
	return m

func _push_eyes() -> void:
	if wing_mats.size() < 4:
		return
	wing_mats[0].set_shader_parameter("eye_open", Vector3(eye_open[0], eye_open[1], eye_open[2]))
	wing_mats[1].set_shader_parameter("eye_open", Vector3(eye_open[3], eye_open[4], eye_open[5]))
	wing_mats[2].set_shader_parameter("eye_open", Vector3(eye_open[6], 1, 1))
	wing_mats[3].set_shader_parameter("eye_open", Vector3(eye_open[7], 1, 1))

func _set_eye(v: float, idx: int) -> void:
	eye_open[idx] = 0.0 if eye_order.find(idx) < eyes_shut else v
	_push_eyes()

func open_eye_count() -> int:
	return EYES - eyes_shut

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
	var rate := 9.0 if dive > 0.0 else 5.0
	for i in wings.size():
		wings[i].rotation.z = (1 if i == 0 else -1) * sin(t * rate) * flap
	# the wing tips lag behind the stroke (shader bend); hindwings a beat later
	for i in wing_mats.size():
		var lag := 0.9 if i < 2 else 1.5
		wing_mats[i].set_shader_parameter("bend", -sin(t * rate - lag) * flap * (1.1 if i < 2 else 0.7))
	_blink -= delta
	if _blink <= 0.0 and eyes_shut < EYES:
		_blink = 0.5
		var idx := randi() % EYES
		var tw := create_tween()
		tw.tween_method(_set_eye.bind(idx), 1.0, 0.0, 0.08)
		tw.tween_method(_set_eye.bind(idx), 0.0, 1.0, 0.2)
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
	# its eyes shut for good as it weakens: an in-world health read (the last one closes when it dies)
	var shut := clampi(int((1.0 - f) * EYES), 0, EYES - 1 if f > 0.0 else EYES)
	while eyes_shut < shut:
		eye_open[eye_order[eyes_shut]] = 0.0
		eyes_shut += 1
	_push_eyes()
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
