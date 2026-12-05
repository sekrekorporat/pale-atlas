## The Cantor (SPEC S4, docs/STORY.md "Boss"; replaced the Choir Moth in art09 on Parvez's ask, msg 36992): the
## drowned choirmaster of the Belfry, redrawn by the Pale in white lines, hanging on three bell ropes. He conducts:
## every baton stroke fires a fan of glyph-shot; his stole and hymn book carry eight drawn eyes that shut as he weakens.
## (Class/file name kept as ChoirMoth / choir_moth.gd: save flags and QA URLs refer to it. Group "boss" for the music.)
## Phase 1 (hp > 2/3): circles the chamber on his ropes and swings down at Teo (the dive); every beat fires a fan,
##   alternating white (cut it) and dark (dodge it). He is out of reach: only an ember (the lantern flare) stuns him,
##   then he drops to the floor and can be cut for STUN_TIME.
## Phase 2 (hp > 1/3): takes the middle rope and tolls the great bell: shockwave rings roll across the floor (jump
##   them) while he fires dark spirals in bursts.
## Phase 3: the floor gives way and the ropes snap (the Belfry script moves everyone to the side-view shaft and sets
##   `center`/`lane_z`); he sweeps along the lane, fires white fans in the lane plane and dives.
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

## art13 (spec 13 P1 = QA12-02 / QA11-05: he died 10–16 s into the fight, phase 1 ended inside the first stun).
## Pacing: 600 hp = three pools of 200 (thresholds stay at 2/3 and 1/3). He can only be cut inside short HIT WINDOWS:
## phase 1 = while stunned, phase 2 = RING_WINDOW s after each bell ring, phase 3 = DIVE_WINDOW s after a dive lands
## (he crashes into the lane and stays down for that long). Each window takes at most CAP[phase] damage and can't push
## him past the next phase threshold; the rest is refused ("guarded", half-strength flash). After a stun the lantern
## glare bounces off him for STUN_IMMUNE s ("it is wary of the light"), so phase 1 takes four stuns.
## While a window is open the hull glows WINDOW_TELL pink (the existing `tell` uniform), so the player SEES when to hit.
## `pacing = false` restores the old always-open rules (tests that push phases by hand).
const MAX_HP := 600.0
const CAP := [0.0, 50.0, 35.0, 45.0]
const STUN_IMMUNE := 4.0
const RING_WINDOW := 2.0
const DIVE_WINDOW := 1.5
const WINDOW_TELL := 0.35
## art13: the fight is ~6x longer than before, so each hit he lands costs Teo less (was glyph 9, ring 10; dive 12 kept)
const GLYPH_DMG := 7.0
const RING_DMG := 8.0
const DIVE_CD_P3 := 3.0    # phase 3: seconds between getting up and the next dive (was 4.0)
var pacing := true
var _win := 0.0            # seconds left in a phase 2/3 hit window
var _window_dmg := 0.0     # damage taken in the current window
var _window_floor := 0.0   # hp may not fall below this inside the current window (no phase skip)
var _guard_said := false   # "guarded" shown once per window (and once per closed gap)
var _stun_immune := 0.0
var _wary_cd := 0.0
var _recover := 0.0        # phase 3: seconds he stays down where the dive landed
var _applied := -1.0       # damage the last hit really did (for the floating number)
## Fight log for tests / QA: counts of stuns, bell rings, phase-3 dive landings, refused hits; phase start times (t).
var stuns := 0
var rings := 0
var dives_landed := 0
var guarded := 0
var phase_t := [0.0, 0.0, 0.0, 0.0]

## art19b B1 (spec 19 PARALLEL B1, NieR gap 2.6): every volley is shown BEFORE it flies. The fire times do not move:
## a wind-up starts when the attack's own timer falls under its tell length and the shot leaves when it hits 0 as
## before. Fan: the baton rises FAN_RAISE_DEG over FAN_RAISE_T and holds, the body leans back, the aim is LOCKED and
## one line per shot is drawn along it (floor in phase 1, the lane plane in phase 3); the stroke comes down at 0.
## Bell: both hands reach up the rope (and he hoists himself a hand's width), a ring line brightens under the bell;
## the pull + wave at 0. Spiral: the book opens flat and the head bows over it for the burst.
## A wind-up cut short (a dive starts, a stun, a phase change, a hold) is dropped and its timer is set back to the
## tell length, so the next volley still gets a full tell (fire time moves only in that case).
## Real game: the opera boss draws thin lines along every future beam ~2.5 s and switches them live in one frame
## (Automata LgRIzMbgv38 @ 1:21:24.9, GUIDE §1); 2B holds a raised blade >= 2 frames before it falls (@ 0:10:00.7).
const FAN_TELL := 0.40
const RING_TELL := 0.50
const SPIRAL_TELL := 0.30
const FAN_RAISE_T := 0.28
const FAN_RAISE_DEG := 50.0
const FAN_LEAN_DEG := 8.0
const FAN_SNAP_DEG := 6.0
const FAN_SNAP_T := 0.15
const RING_REACH_T := 0.35
const RING_REACH_M := 0.35   # the hands' target point goes this far up the rope
const RING_HOIST_M := 0.33   # he hoists himself this much with them (rigid 0.84 m arms add only ~0.02 m on their own)
const SPIRAL_POSE_T := 0.20  # pages + head reach their hold 0.10 s before the first shot
const PAGE_FLAT_DEG := 5.0
const SPIRAL_BOW_DEG := 18.0
const LINE_W := 0.06
const LINE_LEN := 9.0
const LINE_A0 := 0.35
const LINE_A1 := 0.9
const CREAM := Color(0.97, 0.95, 0.88)
const INK := Color(0.07, 0.07, 0.09)
const TELL_LINE := preload("res://shaders/pale_tell_line.gdshader")
var _fan_wind := -1.0        # seconds into the fan wind-up (-1 = none)
var _fan_debt := 0.0         # seconds a cut wind-up added to `beat`; taken off the next beat so the cadence returns
var _fan_aims: Array[Vector3] = []
var _fan_kind := 0
var _fan_plane := 1          # 1 = floor lines (phase 1), 3 = lane-plane lines (phase 3)
var _fan_lines: Array[MeshInstance3D] = []
var _lean0 := 0.0
var _snap := 9.0             # seconds since the last stroke (the body snaps forward FAN_SNAP_T)
var _stroke_raised := false  # the current stroke came down from the raised baton
var _ring_wind := -1.0
var _ring_line: MeshInstance3D
var _pull_reached := false
var _sp_burst := -9          # index (floor(t / 4)) of the spiral burst whose tell has been shown
var _sp_wind := -1.0         # seconds into the spiral tell (-1 = none / the first shot has left)
var _sp_hold := false        # book open flat + head bowed (tell + burst)
## Test log: the last fan's locked aims and its lines' world directions on the frame before release.
var last_fan_aims: Array[Vector3] = []
var last_line_dirs: Array[Vector3] = []

func _init() -> void:
	max_hp = MAX_HP
	display_name = "Cantor"
	contact_damage = 12.0
	move_speed = 7.0
	gravity = 0.0

func _ready() -> void:
	super._ready()
	add_to_group("boss")
	health.invulnerable = true
	health.evaded.connect(_on_evaded)
	health.damaged.connect(_on_damaged)

## The model (art pass iteration 9, Parvez msg 36992 "not a moth"): THE CANTOR, a tall hooded choirmaster drawn in
## white lines, hanging on three bell ropes (design: pale-atlas-ops/loop/iter_09/visual/cantor_design.png). A stole with
## six drawn eyes hangs down his front and an open hymn book with two more sits at his chest (shaders/pale_wing.gdshader,
## the same eight eyes as before: they blink, glow pink before an attack and shut for good as he loses health).
## Body-local, y up; pose_root sits where the old body centre was (0, 1.2, 0): hood top +1.6, hem -1.6.
const WING_SHADER := preload("res://shaders/pale_wing.gdshader")
const HULL_LINE := preload("res://shaders/pale_hull.gdshader")
const EYES := 8 # 0-2 left stole band, 3-5 right stole band, 6 left book page, 7 right book page
var body_mesh: MeshInstance3D
var wing_mats: Array[ShaderMaterial] = [] # [left stole band, right stole band, left page, right page]
var eye_open := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])
## Eyes that have shut for good, in the order they close.
var eye_order: Array[int] = [2, 5, 6, 1, 4, 7, 0, 3]
var eyes_shut := 0
## Pose joints (all under pose_root): hood, stole bands, book pages, hem; ropes hang from the world (rope_root).
var pose_root: Node3D
var head: Node3D
var stoles: Array[Node3D] = []
var pages: Array[Node3D] = []
var hem: Node3D
var hem_disc: MeshInstance3D # art10: closes the robe from below; hidden once the body starts to burn away
var rope_root: Node3D
var ropes: Array[Node3D] = []
var _frays: Array[Node3D] = []
const ROPE_LEN := 12.0
const ROPE_STUB := 0.8
## Rope anchors on the body (pose space): nape (the middle rope, the one he tolls the bell with) and shoulder blades.
const ROPE_AT := [Vector3(0, 1.45, -0.2), Vector3(-0.3, 1.0, -0.15), Vector3(0.3, 1.0, -0.15)]
const SHOULDER := [Vector3(-0.29, 1.0, 0.0), Vector3(0.29, 1.0, 0.0)]
## Rest hand positions relative to each shoulder (left holds the book, right raises the baton).
const HAND_REST := [Vector3(0.19, -0.65, 0.5), Vector3(0.46, 0.55, 0.35)]
var _arm_q: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _prev_beat := 0.0
var _beat_len := 1.8
var _stroke := 9.0      # seconds since the last baton stroke
var _prev_ring := 0.0
var _pull := 9.0        # seconds since the last bell pull
## art16 P2a (belfry.gd's reveal): bowed = arms folded, head down, book shut while he comes down the ropes;
## eyes_held = no idle blinking (the reveal opens the eyes one by one); show_bar = the boss bar may slide in while
## he is still held (3.4 s into the reveal).
var bowed := false
var eyes_held := false
var show_bar := false
const FOLD_HANDS := [Vector3(0.25, -0.55, 0.36), Vector3(-0.25, -0.5, 0.4)]

static func _ease(x: float) -> float:
	var u := clampf(x, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

static func _hz(y: float) -> Vector2:
	# robe half-widths (x, z) at height y (pose space), linear between the design rings
	var ys := [1.0, 0.3, -0.8, -1.6]
	var w := [Vector2(0.29, 0.18), Vector2(0.22, 0.16), Vector2(0.36, 0.28), Vector2(0.5, 0.4)]
	if y >= ys[0]:
		return w[0]
	for i in 3:
		if y >= ys[i + 1]:
			return (w[i] as Vector2).lerp(w[i + 1], (ys[i] - y) / (ys[i] - ys[i + 1]))
	return w[3]

static func _front_z(x: float, y: float) -> float:
	var h := _hz(y)
	return h.y * sqrt(maxf(0.0, 1.0 - (x / h.x) * (x / h.x)))

func _build_body() -> Shape3D:
	var robe := chalk({"hatch": 1.0, "hatch_scale": 70.0, "bands": 0.0, "hem_shade": 0.18, "hem_top": -0.4, "hem_bottom": -1.6}, 0.02) # art10: hem 18 % darker
	pose_root = Node3D.new()
	pose_root.position = Vector3(0, 1.2, 0)
	body_root.add_child(pose_root)
	# robe: one loft from the neck down to the hem (closed at both ends)
	var rm := PaleMesh.new()
	rm.loft([
		[Vector3(0, 1.17, 0), 0.04, 0.03],
		[Vector3(0, 1.1, 0), 0.2, 0.13],
		[Vector3(0, 1.0, 0), 0.29, 0.18],
		[Vector3(0, 0.3, 0), 0.22, 0.16],
		[Vector3(0, -0.8, 0), 0.36, 0.28],
		[Vector3(0, -1.5, 0), 0.48, 0.385],
		[Vector3(0, -1.6, 0), 0.5, 0.4],
		[Vector3(0, -1.61, 0), 0.01, 0.01],
	], 24, 6)
	body_mesh = part(pose_root, rm.commit(), Vector3.ZERO, robe)
	# hood + flat ink face oval (no features), on a neck joint so it can bow
	head = Node3D.new()
	head.position = Vector3(0, 1.12, 0)
	pose_root.add_child(head)
	var hm := PaleMesh.new()
	hm.ellipsoid(Vector3(0, 0.18, 0), Vector3(0.25, 0.31, 0.27), 0.0, 16, 10)
	hm.ellipsoid(Vector3(0, 0.15, 0.235), Vector3(0.14, 0.19, 0.045), 1.0, 14, 6)
	part(head, hm.commit(), Vector3.ZERO, robe)
	# arms: pivots at the shoulders (wings[0] = left, wings[1] = right: other code still finds two joints)
	for i in 2:
		var pivot := Node3D.new()
		pivot.position = SHOULDER[i]
		pose_root.add_child(pivot)
		wings.append(pivot)
	var hand: Vector3 = HAND_REST[0]
	var el := Vector3(-0.1, -0.45, 0.2)
	var am := PaleMesh.new().loft([[Vector3.ZERO, 0.07, 0.07], [el, 0.06, 0.06], [hand, 0.05, 0.05], [hand + Vector3(0.03, 0.02, 0.05), 0.01, 0.01]], 10, 4)
	part(wings[0], am.commit(), Vector3.ZERO, robe)
	_sleeve(wings[0], el, el.lerp(hand, 0.55))
	hand = HAND_REST[1]
	el = Vector3(0.3, 0.15, 0.2)
	var bdir := Vector3(0.45, 0.85, 0.15).normalized()
	var arm := PaleMesh.new().loft([[Vector3.ZERO, 0.07, 0.07], [el, 0.06, 0.06], [hand, 0.05, 0.05], [hand + bdir * 0.04, 0.01, 0.01]], 10, 4)
	arm.loft([[hand, 0.018, 0.018, 1.0], [hand + bdir * 0.3, 0.012, 0.012, 1.0], [hand + bdir * 0.55, 0.003, 0.003, 1.0]], 6, 3) # baton
	part(wings[1], arm.commit(), Vector3.ZERO, robe)
	_sleeve(wings[1], el, el.lerp(hand, 0.55))
	# stole: two bands 0.26 m wide (art10, was 0.15), 2.3 m long, down the front from the shoulders; three upright eyes each
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var top := Vector3(0.135 * sx, 1.02, _front_z(0.135, 1.02) + 0.025)
		var pv := Node3D.new()
		pv.position = top
		pose_root.add_child(pv)
		stoles.append(pv)
		var lead := []
		var trail := []
		for k in 7:
			var y := 1.02 - 2.3 * k / 6.0
			# 0.15 m at the collar widening to 0.26 m by a third of the way down (a 0.26 m band stood out flat at the shoulders)
			var hw := lerpf(0.075, 0.13, clampf(k / 2.0, 0.0, 1.0))
			lead.append(Vector3(0.135 - hw - 0.135, y - top.y, _front_z(0.135 - hw, y) + 0.025 - top.z))
			trail.append(Vector3(0.135 + hw - 0.135, y - top.y, _front_z(0.135 + hw, y) + 0.025 - top.z))
		var m := track(_wing_material(Vector2(2.3, 0.26), 3.0, [Vector3(0.45, 0.5, 0.109), Vector3(0.63, 0.5, 0.109), Vector3(0.81, 0.5, 0.109)])) # art10: eyes x1.6 (0.22 m tall)
		m.set_shader_parameter("eye_aspect", 1.7)
		wing_mats.append(m)
		part(pv, PaleMesh.new().membrane(lead, trail, 24, 4, sx).commit(), Vector3.ZERO, m)
	# hymn book at the chest, opened 130 deg (each page 25 deg off flat, edges toward the viewer); one eye per page
	var book := Node3D.new()
	book.position = Vector3(0, 0.35, 0.55)
	pose_root.add_child(book)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var hinge := Node3D.new()
		book.add_child(hinge)
		pages.append(hinge)
		var m := track(_wing_material(Vector2(0.38, 0.38), 2.0, [Vector3(0.5, 0.5, 0.15)])) # art10: x1.5
		wing_mats.append(m)
		var lead := [Vector3(0.0, 0.19, 0), Vector3(0.19, 0.19, 0), Vector3(0.38, 0.19, 0)]
		var trail := [Vector3(0.0, -0.19, 0), Vector3(0.19, -0.19, 0), Vector3(0.38, -0.19, 0)]
		part(hinge, PaleMesh.new().membrane(lead, trail, 8, 8, sx).commit(), Vector3.ZERO, m)
		hinge.rotation.y = deg_to_rad(25.0) * -sx
	# hem: no feet; ink strokes hang below it like water running off (they lag behind when he moves)
	hem = Node3D.new()
	hem.position = Vector3(0, -1.58, 0)
	pose_root.add_child(hem)
	var hk := PaleMesh.new()
	var hem_mesh: ArrayMesh
	var angs := [15.0, 55.0, 88.0, 120.0, 152.0, 230.0, 300.0]
	var lens := [0.42, 0.55, 0.33, 0.6, 0.38, 0.5, 0.3]
	for k in angs.size():
		var a := deg_to_rad(angs[k])
		var p := Vector3(cos(a) * 0.49, 0.0, sin(a) * 0.39)
		var L: float = lens[k]
		hk.loft([[p, 0.006, 0.006, 1.0], [p + Vector3(0.012, -L * 0.45, -0.03), 0.005, 0.005, 1.0], [p + Vector3(-0.01, -L, -0.06), 0.002, 0.002, 1.0]], 5, 3)
	hem_mesh = hk.commit()
	# bell ropes: ink lines from the nape and shoulder blades straight up out of sight. They hang from the world, not
	# from the body, so they stay vertical when he swings. Fog off (lesson art04: the haze eats thin ink).
	rope_root = Node3D.new()
	add_child(rope_root)
	var rmat := ShaderMaterial.new()
	rmat.shader = HULL_LINE
	rmat.set_shader_parameter("width", 0.004)
	rmat.set_shader_parameter("min_px", 0.0016)
	track(rmat)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012 # + the ink line around it = ~0.025 m drawn radius
	cyl.bottom_radius = 0.012
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	var fray := PaleMesh.new()
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		fray.loft([[Vector3.ZERO, 0.012, 0.012, 1.0], [Vector3(cos(a) * 0.06, 0.12, sin(a) * 0.06), 0.008, 0.008, 1.0], [Vector3(cos(a) * 0.1, 0.2, sin(a) * 0.1), 0.002, 0.002, 1.0]], 5, 2)
	var fray_mesh := fray.commit()
	part(hem, hem_mesh, Vector3.ZERO, rmat)
	# art10 (brief boss_notes 5): 9 ink fold lines down the robe, waist to hem, one every 40 deg +- 6, on the loft
	var folds := PaleMesh.new()
	var frng := RandomNumberGenerator.new()
	frng.seed = 1010
	for k in 9:
		var a := deg_to_rad(k * 40.0 + frng.randf_range(-6.0, 6.0))
		var pts := []
		for j in 6:
			var y := lerpf(-0.2, -1.5, j / 5.0)
			var hw := _hz(y) * 1.012
			pts.append([Vector3(cos(a) * hw.x, y, sin(a) * hw.y), 0.004, 0.004, 1.0])
		folds.loft(pts, 4, 2)
	part(pose_root, folds.commit(), Vector3.ZERO, rmat)
	# art10 (brief boss_notes 6): close the robe from below (no hollow lampshade): a dark disc 0.05 m above the hem
	var hz := _hz(-1.53) * 0.98
	var dst := SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 24:
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		for v in [Vector3.ZERO, Vector3(cos(a0) * hz.x, 0, sin(a0) * hz.y), Vector3(cos(a1) * hz.x, 0, sin(a1) * hz.y)]:
			dst.set_normal(Vector3.DOWN)
			dst.add_vertex(v)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color("#15181b")
	dmat.disable_fog = true
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hem_disc = part(pose_root, dst.commit(), Vector3(0, -1.53, 0), dmat)
	for i in ROPE_AT.size():
		var rp := Node3D.new()
		rope_root.add_child(rp)
		var line := MeshInstance3D.new()
		line.mesh = cyl
		line.position = Vector3(0, 0.5, 0)
		line.material_override = rmat
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var holder := Node3D.new()
		holder.name = "Line"
		holder.scale = Vector3(1, ROPE_LEN, 1)
		holder.add_child(line)
		rp.add_child(holder)
		var fr := MeshInstance3D.new()
		fr.mesh = fray_mesh
		fr.material_override = rmat
		fr.position = Vector3(0, ROPE_STUB, 0)
		fr.visible = false
		rp.add_child(fr)
		_frays.append(fr)
		ropes.append(rp)
	_push_eyes()
	var sh := SphereShape3D.new()
	sh.radius = 1.2
	return sh

## A narrow sleeve drape hanging 0.9 m from a forearm segment (paper, no eyes).
func _sleeve(arm: Node3D, a: Vector3, b: Vector3) -> void:
	var m := track(_wing_material(Vector2(0.9, 0.22), 3.0, []))
	var down := Vector3(0, -0.9, -0.05)
	# UV.x runs down the drape, so the ragged edge of the paper is the sleeve's side, the inked end its hem
	part(arm, PaleMesh.new().membrane([a, a + down * 0.5, a + down], [b, b + down * 0.5, b + down], 10, 3).commit(), Vector3.ZERO, m)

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

## art16 P2a: every eye shut / open at once (the reveal; the death beat).
func set_all_eyes(v: float) -> void:
	for i in EYES:
		_set_eye(v, i)

## art16 P2a: open the eye that is `n`-th in the reveal's order (0..7), over 0.08 s.
func open_eye(n: int) -> void:
	var idx := n % EYES
	var tw := create_tween()
	tw.tween_method(_set_eye.bind(idx), 0.0, 1.0, 0.08)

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
			if pacing:
				_stun_immune = STUN_IMMUNE
				_guard_said = false
	_stun_immune = maxf(_stun_immune - delta, 0.0)
	if _win > 0.0:
		_win -= delta
		if _win <= 0.0 and pacing and phase >= 2:
			health.invulnerable = true
			_guard_said = false
	_pose(delta)
	_update_tell_lines()
	# QA16-02: the blink timer ran down during the reveal's eyes_held, so the first frame after it fired a blink at
	# once (a random eye at 0.8 on the release frame: stage_test "eyes open after the reveal" failed 3 of 4 runs).
	_blink = maxf(_blink, 0.5) if eyes_held else _blink - delta
	if _blink <= 0.0 and eyes_shut < EYES and not eyes_held:
		_blink = 0.5
		var idx := randi() % EYES
		var tw := create_tween()
		tw.tween_method(_set_eye.bind(idx), 1.0, 0.0, 0.08)
		tw.tween_method(_set_eye.bind(idx), 0.0, 1.0, 0.2)
	_update_waves(delta)

## Poses (design sheet "Motion"), blended over ~0.12 s. Reads the fight state only; changes no fight numbers.
func _pose(delta: float) -> void:
	if pose_root == null:
		return
	var k := clampf(delta / 0.12, 0.0, 1.0)
	# a baton stroke starts whenever the beat timer is wound up again (each glyph fan)
	if beat > _prev_beat + 0.2:
		_stroke = 0.0
		_beat_len = maxf(beat, 0.5)
	_prev_beat = beat
	_stroke += delta
	if ring_cd > _prev_ring + 0.5:
		_pull = 0.0
	_prev_ring = ring_cd
	_pull += delta
	var is_stun := stunned > 0.0
	var diving := dive > 0.0 and dive <= 0.9
	var winding := dive > 0.9
	_snap += delta
	# art19b B1: fan wind-up progress (0..1 over FAN_RAISE_T, then held), ring reach progress
	var fan_e := 0.0
	if _fan_wind >= 0.0 and not is_stun and phase != 2:
		fan_e = _ease(_fan_wind / FAN_RAISE_T)
	var reach := 0.0
	if _ring_wind >= 0.0 and phase == 2 and not is_stun:
		reach = _ease(_ring_wind / RING_REACH_T)
	elif _pull_reached and phase == 2 and _pull < 0.25:
		reach = 1.0 - clampf(_pull / 0.25, 0.0, 1.0)
	if _pull >= 0.25:
		_pull_reached = false
	# body: pendulum sway on the ropes; pitched 60 deg toward the target on a dive, leaning back in the wind-up
	var pitch := sin(t * 1.3) * deg_to_rad(4.0)
	if diving:
		pitch = deg_to_rad(60.0)
	elif winding:
		pitch = deg_to_rad(-12.0)
	elif is_stun:
		pitch = 0.0
	if _fan_wind >= 0.0 and fan_e > 0.0:
		pose_root.rotation.x = lerpf(_lean0, -deg_to_rad(FAN_LEAN_DEG), fan_e)
	elif _snap < FAN_SNAP_T and _stroke_raised and not is_stun and phase != 2 and not diving and not winding:
		pose_root.rotation.x = lerp_angle(pose_root.rotation.x, deg_to_rad(FAN_SNAP_DEG), clampf(delta / 0.03, 0.0, 1.0))
	else:
		pose_root.rotation.x = lerp_angle(pose_root.rotation.x, pitch, k)
	pose_root.rotation.z = lerp_angle(pose_root.rotation.z, 0.0 if is_stun else sin(t * 0.9) * deg_to_rad(3.0), k)
	# stunned on the deck: the hem rests on the floor instead of sinking into it (visual only; hitbox unchanged)
	var lift := 0.45 if is_stun and phase == 1 else 0.0
	if _ring_wind >= 0.0 and reach > 0.0:
		pose_root.position.y = 1.2 + RING_HOIST_M * reach
	else:
		pose_root.position.y = lerpf(pose_root.position.y, 1.2 + lift + RING_HOIST_M * reach, k if reach <= 0.0 else clampf(delta / 0.04, 0.0, 1.0))
	var sp_on := _sp_hold and phase == 2 and not is_stun and not bowed
	var kf := clampf(delta / 0.05, 0.0, 1.0) # spiral hold: pages + head reach it within SPIRAL_POSE_T
	var head_x := deg_to_rad(30.0) if is_stun else (deg_to_rad(38.0) if bowed else (deg_to_rad(SPIRAL_BOW_DEG) if sp_on else 0.0))
	head.rotation.x = lerp_angle(head.rotation.x, head_x, kf if sp_on else k)
	# arms: aim each rigid arm so its hand reaches the pose's target (shoulder space)
	for i in 2:
		var rest: Vector3 = HAND_REST[i]
		var target := rest
		if bowed:
			target = FOLD_HANDS[i]
		elif is_stun:
			target = Vector3(0.06 if i == 1 else -0.06, -1.0, 0.12)
		elif phase == 2:
			# both hands on the middle rope above the hood; each bell strike pulls it down 0.6 m in 0.25 s
			# art19b B1: before the pull they reach RING_REACH_M up the rope (RING_TELL), the pull starts from there
			var drop := 0.6 * (clampf(_pull / 0.25, 0.0, 1.0) if _pull < 0.25 else clampf(1.0 - (_pull - 0.25) / 0.6, 0.0, 1.0))
			if _ring_wind >= 0.0:
				drop = 0.0
			target = Vector3(0.0, 1.9 - drop + RING_REACH_M * reach, -0.12) - (SHOULDER[i] as Vector3)
		elif i == 1:
			# right arm: the baton strokes down 60 deg in 0.12 s on each beat, then rises back to rest before the next
			# wind-up; art19b B1: in the wind-up it rises FAN_RAISE_DEG above rest and holds, the stroke falls from there
			var ang := 0.0
			if _fan_wind >= 0.0:
				ang = FAN_RAISE_DEG * fan_e
			elif _stroke < 0.12:
				var u := _stroke / 0.12
				ang = lerpf(FAN_RAISE_DEG if _stroke_raised else 0.0, -60.0, u)
			else:
				ang = -60.0 * clampf(1.0 - (_stroke - 0.12) / maxf(_beat_len - 0.12 - FAN_TELL, 0.1), 0.0, 1.0)
			target = rest.rotated(Vector3(0.3, 0, 1).normalized(), deg_to_rad(ang))
		var q := Quaternion(rest.normalized(), target.normalized())
		var direct := (i == 1 and (_stroke < 0.12 or _fan_wind >= 0.0) and not is_stun and phase != 2) or (phase == 2 and not is_stun and not bowed and (_ring_wind >= 0.0 or (_pull_reached and _pull < 0.25)))
		var kk := 1.0 if direct else k * 1.5
		_arm_q[i] = _arm_q[i].slerp(q, clampf(kk, 0.0, 1.0))
		wings[i].quaternion = _arm_q[i]
	# book shuts while stunned (pages together), open 130 deg otherwise
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var pg := 90.0 if (is_stun or bowed) else (PAGE_FLAT_DEG if sp_on else 25.0)
		pages[i].rotation.y = lerp_angle(pages[i].rotation.y, deg_to_rad(pg) * -sx, kf if sp_on else k)
	# stole streams behind on a dive; the hem lags behind the motion
	for st in stoles:
		st.rotation.x = lerp_angle(st.rotation.x, deg_to_rad(45.0) if diving else sin(t * 1.7) * deg_to_rad(3.0), k)
	var fwd := body_root.global_transform.basis.z
	var v_fwd := velocity.dot(fwd)
	hem.rotation.x = lerp_angle(hem.rotation.x, clampf(v_fwd * 0.05, -0.5, 0.5) + sin(t * 2.1) * 0.05, k)
	# ropes: from the anchors straight up; in phase 3 (the floor gave way) they have snapped: 0.8 m frayed stubs
	var snapped := phase >= 3
	for i in ropes.size():
		var rp := ropes[i]
		rp.global_position = pose_root.global_transform * (ROPE_AT[i] as Vector3)
		rp.global_rotation = Vector3.ZERO
		(rp.get_node("Line") as Node3D).scale.y = ROPE_STUB if snapped else ROPE_LEN
		_frays[i].visible = snapped

func _think(delta: float) -> void:
	if hold or find_player() == null:
		velocity = Vector3.ZERO
		_drop_windups()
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
		_drop_fan()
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
	if beat <= FAN_TELL and _fan_wind < 0.0:
		_arm_fan(5, 15.0, GlyphShot.WHITE if (beats + 1) % 2 == 1 else GlyphShot.DARK, Vector3.UP, 1)
	elif _fan_wind >= 0.0:
		_fan_wind += delta
	if beat <= 0.0:
		beat = 1.8 - _fan_debt
		beats += 1
		_release_fan()

func _start_dive() -> void:
	_drop_fan()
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
	# art13: once the swoop has arrived it is a landing, not a second hit: end the dive there (phase 3 opens its window)
	if phase >= 3 and pacing and global_position.distance_to(_dive_target) < 0.35:
		dive = 0.0
	if dive > 0.0 and not _dive_hit and global_position.distance_to(player.global_position) < 1.8:
		_dive_hit = true
		var hb := player.get("hurtbox") as Hurtbox
		if hb:
			hb.take_hit(contact_damage, flat_dir_to(player.global_position) * 8.0, self, 2)
	if dive <= 0.0:
		dive_cd = 5.0 if phase == 1 else (DIVE_CD_P3 if phase >= 3 and pacing else 4.0)
		if phase >= 3:
			dives_landed += 1
			if pacing:
				_recover = DIVE_WINDOW
				_open_window(DIVE_WINDOW)

func _phase2(delta: float) -> void:
	_fly_to(center + Vector3(0, 0.9, 0), 6.0)
	ring_cd -= delta
	if ring_cd <= RING_TELL and _ring_wind < 0.0:
		# art19b B1: the tell runs BEFORE the ring (it was telegraph(0.4) on the ring's own frame)
		_ring_wind = 0.0
		telegraph(RING_TELL)
		_show_ring_line(true)
	elif _ring_wind >= 0.0:
		_ring_wind += delta
	if ring_cd <= 0.0:
		ring_cd = 3.2
		_ring_wind = -1.0
		_pull_reached = true
		_show_ring_line(false)
		ring_bell()
	# art19b B1: the spiral bursts (2 s of every 4) get a SPIRAL_TELL wind-up before their first shot. Regular cadence:
	# armed SPIRAL_TELL (+1 frame) before the burst window opens, so the first shot leaves on the same frame as before.
	# A burst entered without its tell (phase start, a hold released mid-burst) holds fire until the tell has run.
	var ph := fmod(t, 4.0)
	var b := int(floor(t / 4.0))
	if _sp_wind >= 0.0:
		_sp_wind += delta
	if ph >= 2.0:
		if _sp_burst != b + 1:
			_sp_hold = false # the burst is over (book back, head up) until the next one is armed
			if 4.0 - ph <= SPIRAL_TELL + 1.0 / 60.0:
				_arm_spiral(b + 1)
	else:
		if _sp_burst != b:
			_arm_spiral(b)
		if _sp_wind < 0.0 or _sp_wind >= SPIRAL_TELL - 0.001:
			spiral_tick -= delta
			if spiral_tick <= 0.0:
				spiral_tick = 0.14
				spiral_a += 0.55
				_sp_wind = -1.0
				_fire(Vector3(cos(spiral_a), 0, sin(spiral_a)), GlyphShot.DARK, 5.0, global_position + Vector3(0, 1.1, 0))

func _phase3(delta: float) -> void:
	if _recover > 0.0: # art13: down in the lane where the dive landed = the phase-3 hit window
		_drop_fan()
		_recover -= delta
		velocity = Vector3.ZERO
		global_position.z = lane_z
		return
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
	if beat <= FAN_TELL and _fan_wind < 0.0:
		_arm_fan(3, 14.0, GlyphShot.WHITE, Vector3(0, 0, 1), 3)
	elif _fan_wind >= 0.0:
		_fan_wind += delta
	if beat <= 0.0:
		beat = 2.0 - _fan_debt
		_release_fan()

## A fan of `n` shots aimed at Teo, spread around `spread_axis` (UP = across the floor, Z = in the side-view plane).
## (Fires at once, no tell; the fight itself goes through _arm_fan / _release_fan since art19b.)
func _fan(n: int, step_deg: float, kind: int, spread_axis: Vector3) -> void:
	var from := global_position + Vector3(0, 1.1, 0)
	for d in _fan_dirs(n, step_deg, spread_axis, from):
		_fire(d, kind, 7.0, from + d * 1.0)

func _fan_dirs(n: int, step_deg: float, spread_axis: Vector3, from: Vector3) -> Array[Vector3]:
	var aim := (player.global_position + Vector3(0, 0.1, 0) - from).normalized()
	var out: Array[Vector3] = []
	for i in n:
		out.append(aim.rotated(spread_axis, deg_to_rad((i - (n - 1) * 0.5) * step_deg)))
	return out

## art19b B1: the fan's wind-up. The aim is locked now; the lines follow the muzzle (he keeps circling) but keep
## their world direction, so the shots leave exactly along them.
func _arm_fan(n: int, step_deg: float, kind: int, spread_axis: Vector3, plane: int) -> void:
	_fan_aims = _fan_dirs(n, step_deg, spread_axis, global_position + Vector3(0, 1.1, 0))
	_fan_kind = kind
	_fan_plane = plane
	_fan_wind = 0.0
	_lean0 = pose_root.rotation.x if pose_root else 0.0
	telegraph(FAN_TELL)
	_make_lines(n)
	for i in _fan_lines.size():
		var m := _fan_lines[i].material_override as ShaderMaterial
		var dark := kind == GlyphShot.DARK
		m.set_shader_parameter("core", INK if dark else CREAM)
		m.set_shader_parameter("edge", CREAM)
		m.set_shader_parameter("edge_w", 0.22 if dark else 0.0)
		_fan_lines[i].visible = i < n
	_update_tell_lines()

func _release_fan() -> void:
	var from := global_position + Vector3(0, 1.1, 0)
	if _fan_aims.is_empty():
		# no wind-up ran (should not happen in the fight): fire at Teo as before
		_fan_aims = _fan_dirs(5 if phase == 1 else 3, 15.0 if phase == 1 else 14.0, Vector3.UP if phase == 1 else Vector3(0, 0, 1), from)
		_fan_kind = (GlyphShot.WHITE if beats % 2 == 1 else GlyphShot.DARK) if phase == 1 else GlyphShot.WHITE
	last_fan_aims = _fan_aims.duplicate()
	last_line_dirs.clear()
	for i in _fan_aims.size():
		if i < _fan_lines.size() and _fan_lines[i].visible:
			last_line_dirs.append(_fan_lines[i].global_transform.basis.z.normalized())
	for d in _fan_aims:
		_fire(d, _fan_kind, 7.0, from + d * 1.0)
	_stroke_raised = _fan_wind >= 0.0
	_fan_debt = 0.0
	_snap = 0.0
	_fan_wind = -1.0
	_fan_aims.clear()
	for l in _fan_lines:
		l.visible = false

## A wind-up cut short: lines gone, pose back, and the timer set back so the next volley gets its full tell.
func _drop_fan() -> void:
	if _fan_wind < 0.0:
		return
	_fan_wind = -1.0
	_fan_aims.clear()
	_fan_debt += maxf(FAN_TELL - beat, 0.0)
	beat = maxf(beat, FAN_TELL)
	_prev_beat = beat # not a new stroke
	for l in _fan_lines:
		l.visible = false

func _drop_windups() -> void:
	_drop_fan()
	if _ring_wind >= 0.0:
		_ring_wind = -1.0
		ring_cd = maxf(ring_cd, RING_TELL)
		_show_ring_line(false)
	_sp_wind = -1.0
	_sp_hold = false
	_sp_burst = -9

func _arm_spiral(burst: int) -> void:
	_sp_burst = burst
	_sp_wind = 0.0
	_sp_hold = true
	telegraph(SPIRAL_TELL)

func _line_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TELL_LINE
	m.set_shader_parameter("alpha", LINE_A0)
	return m

func _make_lines(n: int) -> void:
	while _fan_lines.size() < n:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(LINE_W, LINE_LEN)
		mi.mesh = pm
		mi.material_override = _line_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		mi.name = "TellLine%d" % _fan_lines.size()
		add_child(mi)
		_fan_lines.append(mi)

func _show_ring_line(on: bool) -> void:
	if _ring_line == null and on:
		_ring_line = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.96
		tm.outer_radius = 1.04
		tm.rings = 48
		tm.ring_segments = 4
		_ring_line.mesh = tm
		_ring_line.material_override = _line_material()
		_ring_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_line.top_level = true
		_ring_line.name = "TellRing"
		(_ring_line.material_override as ShaderMaterial).render_priority = 1 # QA19-05: the cream core over its ink rim
		var ink := MeshInstance3D.new() # QA19-05: an ink band 0.20 m wide under the cream ring, as the DARK fan lines have
		var itm := TorusMesh.new()
		itm.inner_radius = 0.90
		itm.outer_radius = 1.10
		itm.rings = 48
		itm.ring_segments = 4
		ink.mesh = itm
		var im := _line_material()
		im.set_shader_parameter("core", Color(0.10, 0.10, 0.12))
		im.set_shader_parameter("edge", Color(0.10, 0.10, 0.12))
		ink.material_override = im
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ink.name = "TellRingInk"
		_ring_line.add_child(ink)
		add_child(_ring_line)
	if _ring_line:
		_ring_line.visible = on
		_update_tell_lines()

## Lines: alpha LINE_A0 -> LINE_A1 over the tell. Fan lines start at the muzzle (phase 1: its point on the floor,
## along the aim's floor track, 0.05 m up; phase 3: along the aim in the lane plane) and run LINE_LEN.
func _update_tell_lines() -> void:
	if _fan_wind >= 0.0 and not _fan_aims.is_empty():
		var a := lerpf(LINE_A0, LINE_A1, clampf(_fan_wind / FAN_TELL, 0.0, 1.0))
		var from := global_position + Vector3(0, 1.1, 0)
		for i in mini(_fan_aims.size(), _fan_lines.size()):
			var d: Vector3 = _fan_aims[i]
			var start := from
			var nrm := Vector3(0, 0, 1)
			if _fan_plane == 1:
				d = Vector3(d.x, 0.0, d.z)
				if d.length() < 0.01:
					d = Vector3(0, 0, 1)
				start = Vector3(from.x, center.y + 0.05, from.z)
				nrm = Vector3.UP
			else:
				d = Vector3(d.x, d.y, 0.0)
			d = d.normalized()
			var x := nrm.cross(d).normalized()
			var l := _fan_lines[i]
			l.global_transform = Transform3D(Basis(x, nrm, d), start + d * (LINE_LEN * 0.5))
			(l.material_override as ShaderMaterial).set_shader_parameter("alpha", a)
	if _ring_line and _ring_line.visible:
		var ra := lerpf(LINE_A0, LINE_A1, clampf(maxf(_ring_wind, 0.0) / RING_TELL, 0.0, 1.0))
		_ring_line.global_transform = Transform3D(Basis.from_scale(Vector3(1, 0.15, 1)), Vector3(center.x, center.y + 0.05, center.z))
		(_ring_line.material_override as ShaderMaterial).set_shader_parameter("alpha", ra)
		var ink_mi := _ring_line.get_node_or_null("TellRingInk") as MeshInstance3D
		if ink_mi:
			(ink_mi.material_override as ShaderMaterial).set_shader_parameter("alpha", ra)

## Test / QA read of the wind-up pose: right hand's raise above rest (deg, about the stroke axis), body pitch (deg,
## + = forward), hands' height above the boss origin (m), page opening (deg from flat), head bow (deg).
func wind_pose() -> Dictionary:
	var ax := Vector3(0.3, 0, 1).normalized()
	var rest: Vector3 = HAND_REST[1]
	var hand := _arm_q[1] * rest
	var a0 := rest - ax * rest.dot(ax)
	var a1 := hand - ax * hand.dot(ax)
	var raise := rad_to_deg(atan2(ax.dot(a0.cross(a1)), a0.dot(a1)))
	var hy := 0.0
	for i in 2:
		hy += (pose_root.global_transform * ((SHOULDER[i] as Vector3) + _arm_q[i] * (HAND_REST[i] as Vector3))).y - global_position.y
	return {"fan": _fan_wind, "ring": _ring_wind, "spiral": _sp_wind, "arm_raise_deg": raise,
		"lean_deg": rad_to_deg(pose_root.rotation.x), "hands_y": hy * 0.5,
		"pages_deg": absf(rad_to_deg(pages[1].rotation.y)), "head_deg": rad_to_deg(head.rotation.x)}

func _fire(dir: Vector3, kind: int, speed: float, pos: Vector3) -> void:
	GlyphShot.spawn(get_parent(), pos, dir, kind, speed, GLYPH_DMG)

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
	rings += 1
	if pacing and phase == 2:
		_open_window(RING_WINDOW)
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
					hb.take_hit(RING_DMG, flat.normalized() * 6.0, self, 2)

# ---------- phases ----------
var _hint_cd := 0.0

func _on_evaded(source: Node) -> void:
	if phase == 1 and source is EmberShot and stunned <= 0.0:
		if _stun_immune > 0.0:
			# art13: the glare just after a stun bounces off him
			if t > _wary_cd:
				_wary_cd = t + 1.5
				Fx.text(get_parent(), global_position + Vector3(0, 2.4, 0), "it is wary of the light", Color(1, 0.85, 0.6))
			(source as EmberShot)._end()
			return
		stun()
		(source as EmberShot)._end()
	elif phase == 1 and source is Player and stunned <= 0.0:
		if t > _hint_cd:
			_hint_cd = t + 4.0 # tutorial nudge: the blade can't reach it, the lantern can (art13: names the key)
			Fx.text(get_parent(), global_position + Vector3(0, 2.4, 0), "out of reach: flare the lantern (E)", Color(1, 0.85, 0.6))
	elif pacing:
		# art13: a refused hit (window spent, or between windows in phase 2/3): half-strength flash + "guarded" once
		guarded += 1
		_flash = maxf(_flash, 0.125)
		if not _guard_said:
			_guard_said = true
			Fx.text(get_parent(), global_position + Vector3(0, 2.4, 0), "guarded", Color(0.9, 0.88, 0.8))
		if source is EmberShot:
			(source as EmberShot)._end()

func stun() -> void:
	stunned = STUN_TIME
	dive = 0.0
	stuns += 1
	health.invulnerable = false
	if pacing:
		_open_window(0.0)
	Fx.text(get_parent(), global_position + Vector3(0, 2.4, 0), "stunned", Color(1, 0.8, 0.45))

## art13: a hit window opens (phase 1: the stun; 2: a bell ring; 3: a dive landing). `secs` > 0 = timed (phase 2/3).
func _open_window(secs: float) -> void:
	_window_dmg = 0.0
	_guard_said = false
	_window_floor = health.max_hp * (2.0 / 3.0 if phase == 1 else (1.0 / 3.0 if phase == 2 else 0.0))
	_win = secs
	health.invulnerable = false

func is_window_open() -> bool:
	return pacing and not health.invulnerable and ((phase == 1 and stunned > 0.0) or _win > 0.0)

## Telegraph (1.0) beats the hit-window glow (WINDOW_TELL); otherwise no pink.
func tell_amount() -> float:
	if _tell > 0.0 or _fan_wind >= 0.0 or _ring_wind >= 0.0 or _sp_wind >= 0.0:
		return 1.0
	return WINDOW_TELL if is_window_open() else 0.0

func _on_hit(amount: float, kb: Vector3, source: Node) -> void:
	var shown := _applied if _applied >= 0.0 else amount
	_applied = -1.0
	super(shown, kb, source)

func _on_damaged(amount: float, _source: Node) -> void:
	if pacing:
		# art13: clamp to the window cap and the phase floor; refund the rest (Health already took `amount`)
		var before := health.hp + amount
		var take := minf(amount, maxf(CAP[clampi(phase, 1, 3)] - _window_dmg, 0.0))
		var new_hp := maxf(before - take, _window_floor)
		take = before - new_hp
		health.hp = new_hp
		_window_dmg += take
		_applied = take
		if take < amount - 0.01:
			guarded += 1
			_flash = maxf(_flash, 0.125)
			if not _guard_said:
				_guard_said = true
				Fx.text(get_parent(), global_position + Vector3(0, 2.8, 0), "guarded", Color(0.9, 0.88, 0.8))
		if new_hp > 0.0 and (_window_dmg >= CAP[clampi(phase, 1, 3)] - 0.01 or new_hp <= _window_floor + 0.01):
			health.invulnerable = true # window spent: the rest of it is "guarded"
	var f := health.hp / health.max_hp
	# its eyes shut for good as it weakens: an in-world health read (the last one closes when it dies)
	var shut := clampi(int((1.0 - f) * EYES), 0, EYES - 1 if f > 0.0 else EYES)
	while eyes_shut < shut:
		eye_open[eye_order[eyes_shut]] = 0.0
		eyes_shut += 1
	_push_eyes()
	if phase == 1 and health.hp <= health.max_hp * 2.0 / 3.0 + 0.01:
		set_phase(2)
	elif phase == 2 and health.hp <= health.max_hp / 3.0 + 0.01:
		set_phase(3)

func set_phase(p: int) -> void:
	_drop_windups()
	_fan_debt = 0.0
	phase = p
	stunned = 0.0
	dive = 0.0
	dive_cd = 4.0
	beat = 1.5
	ring_cd = 1.5
	# art13: phases 2/3 open only in their hit windows (pacing); old rule = always open
	_win = 0.0
	_recover = 0.0
	_stun_immune = 0.0
	_window_dmg = 0.0
	_guard_said = false
	health.invulnerable = pacing
	if p >= 0 and p < phase_t.size():
		phase_t[p] = t
	var label: String = ["", "", "it takes the bell", "the floor gives"][clampi(p, 0, 3)]
	Fx.text(get_parent(), global_position + Vector3(0, 2.6, 0), label, Color(0.95, 0.9, 0.8))
	phase_changed.emit(p)

func _exit_tree() -> void:
	for w in waves:
		if is_instance_valid(w["mesh"]):
			(w["mesh"] as Node).queue_free()
	waves.clear()

## art16 P2d: in the Belfry his end is staged (belfry.gd `_death_beat` drives the dissolve over 2.5 s and frees him);
## anywhere else (tests, demos) he burns away like every Pale-born.
var staged_death := false

func _on_died() -> void:
	_drop_windups()
	if not staged_death:
		super()
		return
	if _punch and _punch.is_valid():
		_punch.kill()
	collision_layer = 0
	hurtbox.set_deferred("monitorable", false)
	for m in _mats:
		m.set_shader_parameter("tell", 0.0)
		m.set_shader_parameter("flash", 0.0)
	Fx.puff(get_parent(), global_position + Vector3(0, 0.6, 0), Color(1, 0.8, 0.55, 0.7), 1.6, 0.35)
	defeated.emit(self)

## art10: the hem disc is a plain material (no dissolve uniform), so it goes as soon as the body starts to burn away.
func set_dissolve(v: float) -> void:
	super(v)
	if is_instance_valid(hem_disc):
		hem_disc.visible = v < 0.05
