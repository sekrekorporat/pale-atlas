## Chalk hare: skittish melee chaser. Circles at a distance, then crouches (telegraph) and lunges.
class_name ChalkHare
extends Enemy

enum { WANDER, CHASE, WINDUP, LUNGE, RECOVER }

var state := WANDER
var t := 0.0
var wander_dir := Vector3.FORWARD
var lunge_dir := Vector3.ZERO
var _hit_done := false
## Lunge lane: a pink strip on the ground showing where the lunge will go, drawn during the wind-up (P1 gap:
## readable telegraphs). It fills in as the wind-up runs out, so the dodge timing can be read from it.
var lane: MeshInstance3D
var _lane_mat: ShaderMaterial
const LANE_LEN := 3.1 # 11 m/s * 0.28 s lunge

func _init() -> void:
	max_hp = 30.0
	display_name = "chalk hare"
	move_speed = 4.2
	contact_damage = 8.0

## The model (art pass iteration 4): a lanky hare drawn in chalk and ink, built from PaleMesh lofts. Each part hangs
## on its joint, so `_process` can pose it: hop cycle, crouch with the ears laid back in the wind-up, a full
## stretch in the lunge, sitting up on the haunches while it recovers. It has two forelegs and ONE hind leg; the
## other is only a loose ink outline: the Pale-born are unfinished drawings.
var torso: MeshInstance3D
var head: MeshInstance3D
var ears: Array[MeshInstance3D] = []
var forelegs: Array[MeshInstance3D] = []
var hindleg: MeshInstance3D
var scribble: MeshInstance3D
var _gait := 0.0
const TORSO_Y := 0.46
## art24 P0.3 (spec 24 MAIN P0.3): a waiting pack's look-out: member 0 sits up on its haunches, ears up, so the
## pack reads above the knee-high saltgrass at 20+ m (Replicant's Shades stand upright in the plains grass). Idle
## sway stays; the fight pose on wake is unchanged. Set by FieldPacks (FieldPacks.SENTINEL).
var sentinel := false

func _build_body() -> Shape3D:
	var mat := chalk()
	var tm := PaleMesh.new()
	tm.loft([
		[Vector3(0, 0.04, -0.44), 0.01, 0.01],
		[Vector3(0, 0.04, -0.37), 0.13, 0.14],
		[Vector3(0, 0.07, -0.2), 0.19, 0.23],
		[Vector3(0, 0.03, 0.0), 0.16, 0.185],
		[Vector3(0, -0.01, 0.2), 0.145, 0.17],
		[Vector3(0, 0.05, 0.33), 0.095, 0.115],
		[Vector3(0, 0.15, 0.4), 0.07, 0.08],
		[Vector3(0, 0.24, 0.44), 0.01, 0.01],
	], 14, 4)
	tm.ellipsoid(Vector3(0, 0.15, -0.42), Vector3(0.065, 0.065, 0.075), 0.0, 8, 5) # scut
	torso = part(body_root, tm.commit(), Vector3(0, TORSO_Y, 0), mat)
	var hm := PaleMesh.new()
	hm.loft([
		[Vector3(0, 0.0, -0.11), 0.01, 0.01],
		[Vector3(0, 0.01, -0.07), 0.08, 0.085],
		[Vector3(0, 0.0, 0.02), 0.078, 0.083],
		[Vector3(0, -0.025, 0.12), 0.052, 0.055],
		[Vector3(0, -0.035, 0.185), 0.036, 0.032, 0.0],
		[Vector3(0, -0.04, 0.215), 0.022, 0.018, 1.0],
		[Vector3(0, -0.04, 0.228), 0.004, 0.004, 1.0],
	], 12, 4)
	for sx in [-1.0, 1.0]:
		hm.ellipsoid(Vector3(0.068 * sx, 0.025, 0.035), Vector3(0.018, 0.03, 0.036), 1.0, 8, 4) # eyes
	head = part(torso, hm.commit(), Vector3(0, 0.2, 0.43), mat)
	var ear := PaleMesh.new().loft([
		[Vector3(0, 0, 0), 0.018, 0.014],
		[Vector3(0, 0.13, -0.01), 0.046, 0.014],
		[Vector3(0, 0.3, -0.03), 0.05, 0.012],
		[Vector3(0, 0.43, -0.05), 0.03, 0.01, 1.0],
		[Vector3(0, 0.5, -0.06), 0.004, 0.004, 1.0],
	], 8, 3).commit()
	var fore := PaleMesh.new().loft([
		[Vector3(0, 0.03, 0), 0.02, 0.02],
		[Vector3(0, 0, 0), 0.05, 0.06],
		[Vector3(0, -0.16, 0.02), 0.03, 0.035],
		[Vector3(0, -0.3, 0.0), 0.022, 0.025],
		[Vector3(0, -0.365, 0.03), 0.028, 0.04, 0.5],
		[Vector3(0, -0.37, 0.09), 0.004, 0.004, 0.8],
	], 8, 3).commit()
	for sx in [-1.0, 1.0]:
		var e := part(head, ear, Vector3(0.042 * sx, 0.065, -0.04), mat)
		e.rotation.z = -0.22 * sx
		ears.append(e)
		forelegs.append(part(torso, fore, Vector3(0.09 * sx, -0.08, 0.2), mat))
	hindleg = part(torso, PaleMesh.new().loft([
		[Vector3(0, 0.1, 0), 0.02, 0.03],
		[Vector3(0, 0.04, 0), 0.06, 0.1],
		[Vector3(0, -0.1, 0.06), 0.05, 0.08],
		[Vector3(0, -0.22, -0.05), 0.03, 0.035],
		[Vector3(0, -0.4, -0.01), 0.025, 0.03],
		[Vector3(0, -0.425, 0.1), 0.03, 0.035, 0.5],
		[Vector3(0, -0.43, 0.2), 0.004, 0.004, 0.8],
	], 8, 3).commit(), Vector3(0.13, -0.02, -0.2), mat)
	# The leg nobody finished drawing: two open ink strokes where the left hind leg should be.
	var sc := PaleMesh.new()
	sc.loft([
		[Vector3(0, 0.1, 0.06), 0.004, 0.004, 1.0], [Vector3(-0.03, 0.0, 0.1), 0.007, 0.007, 1.0],
		[Vector3(-0.02, -0.12, 0.13), 0.007, 0.007, 1.0], [Vector3(0, -0.24, 0.0), 0.006, 0.006, 1.0],
		[Vector3(0.01, -0.33, 0.02), 0.003, 0.003, 1.0],
	], 5, 4)
	sc.loft([
		[Vector3(0, 0.08, -0.08), 0.004, 0.004, 1.0], [Vector3(-0.02, -0.06, -0.1), 0.007, 0.007, 1.0],
		[Vector3(0, -0.2, -0.11), 0.006, 0.006, 1.0], [Vector3(0.01, -0.27, -0.08), 0.003, 0.003, 1.0],
	], 5, 4)
	scribble = part(torso, sc.commit(), Vector3(-0.13, -0.02, -0.2), chalk({"hatch": 0.0, "rim": 0.0}, 0.006))
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = preload("res://shaders/pale_lane.gdshader")
	_lane_mat.set_shader_parameter("len", LANE_LEN)
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.75, LANE_LEN)
	lane = MeshInstance3D.new()
	lane.mesh = pm
	lane.material_override = _lane_mat
	lane.position = Vector3(0, 0.04, LANE_LEN * 0.5 + 0.2)
	lane.visible = false
	add_child(lane)
	var s := CapsuleShape3D.new()
	s.radius = 0.35
	s.height = 0.9
	return s

func _update_lane() -> void:
	if not lane:
		return
	lane.visible = state == WINDUP
	if lane.visible:
		# Lane follows the aim, not the squashed body; alpha ramps up so the last moment is the brightest.
		lane.rotation.y = atan2(lunge_dir.x, lunge_dir.z)
		lane.position = Vector3(lunge_dir.x, 0, lunge_dir.z) * (LANE_LEN * 0.5 + 0.2) + Vector3(0, 0.04, 0)
		_lane_mat.set_shader_parameter("alpha", lerpf(0.4, 1.0, clampf(1.0 - t / 0.45, 0.0, 1.0)))

## art22 P1: a field-pack hare comes straight at Teo when its pack wakes (no wandering first).
func wake() -> bool:
	if not super():
		return false
	state = CHASE
	t = 0.0
	return true

func _think(delta: float) -> void:
	var p := find_player()
	t -= delta
	if ai_hold and state != RECOVER: # art27 M1: dev/test hold, see Enemy.ai_hold (RECOVER still counts down)
		if state != WANDER: # held where it stands: WANDER stays WANDER, anything else waits in CHASE (no wind-up, no lunge)
			state = CHASE
		_move(Vector3.ZERO, delta)
		return
	var dist := 999.0
	if p:
		dist = global_position.distance_to(p.global_position)
	match state:
		WANDER:
			if t <= 0.0:
				var a := randf() * TAU
				wander_dir = Vector3(cos(a), 0, sin(a))
				t = randf_range(1.0, 2.2)
			_move(wander_dir * move_speed * 0.4, delta)
			if dist < 11.0:
				state = CHASE
		CHASE:
			var d := flat_dir_to(p.global_position)
			# Approach at an angle so a group of hares fans out instead of stacking.
			var side := Vector3(-d.z, 0, d.x) * (0.5 if get_instance_id() % 2 == 0 else -0.5)
			_move((d + side * clampf((dist - 2.0) / 4.0, 0.0, 1.0)).normalized() * move_speed, delta)
			if dist < 2.6:
				state = WINDUP
				t = 0.45
				telegraph(0.45)
				lunge_dir = d
			elif dist > 18.0:
				state = WANDER
		WINDUP:
			_move(Vector3.ZERO, delta)
			body_root.scale = body_root.scale.lerp(Vector3(1.06, 0.9, 1.06), clampf(10.0 * delta, 0, 1))
			if p:
				lunge_dir = flat_dir_to(p.global_position)
			face(lunge_dir, delta, 14.0)
			if t <= 0.0:
				state = LUNGE
				t = 0.28
				_hit_done = false
				body_root.scale = Vector3.ONE
		LUNGE:
			velocity.x = lunge_dir.x * 11.0
			velocity.z = lunge_dir.z * 11.0
			if not _hit_done and p and dist < 1.3:
				var hb := p.get_node_or_null("Hurtbox") as Hurtbox
				if hb and hb.take_hit(contact_damage, lunge_dir * 6.0, self, 2):
					_hit_done = true
			if t <= 0.0:
				state = RECOVER
				t = 0.7
		RECOVER:
			_move(Vector3.ZERO, delta)
			if t <= 0.0:
				state = CHASE

## art18b B1 (QA17-02): ANY landed hit stops a small enemy. During a chase, a wind-up or a lunge that has not
## connected yet the hare drops into RECOVER (0.35 s, 0.6 s for |kb| >= 9), its pink tell and lane go out on the
## hit frame, and it flinches in a way both cameras read: squash in y for the chase view, an XZ punch and a lean
## away from the blade for the top-down rooms (Enemy.flinch). "break" only for a strong hit on a wind-up.
## Real game: small enemies are interrupted by every landed hit (Automata LgRIzMbgv38 @ 0:10:00, Replicant
## KHq3bFyyPtw @ 0:08:00; iter_17/qa.md (b)).
const RECOVER_LIGHT := 0.35
const RECOVER_STRONG := 0.6

func _on_hit(amount: float, kb: Vector3, source: Node) -> void:
	var was := state
	var interrupt := was == WINDUP or was == CHASE or (was == LUNGE and not _hit_done)
	if interrupt:
		body_root.scale = Vector3.ONE # before the squash starts, so the wind-up pose does not eat it
	super(amount, kb, source)
	if health.is_dead():
		return
	var strong := kb.length() >= 9.0
	if interrupt:
		state = RECOVER
		t = RECOVER_STRONG if strong else RECOVER_LIGHT
		velocity.x = knock.x
		velocity.z = knock.z
		cancel_tell()
		if lane:
			lane.visible = false
		if was == WINDUP and strong:
			Fx.text(get_parent(), global_position + Vector3(0, 1.1, 0), "break", Color(1.0, 0.8, 0.6))
	elif was == RECOVER:
		# a combo keeps it down: each hit tops the recovery up again
		t = maxf(t, RECOVER_STRONG if strong else RECOVER_LIGHT)
	flinch(kb, clampf(0.1 + kb.length() * 0.015, 0.13, 0.3))

func _physics_process(delta: float) -> void:
	super(delta)
	if health.is_dead() or stagger > 0.0:
		if lane:
			lane.visible = false
		return
	_update_lane()

## Pose the drawing from the AI state (visual only; hitboxes and timings live in _think).
func _process(delta: float) -> void:
	if torso == null or health == null or health.is_dead():
		return
	var sp := Vector2(velocity.x, velocity.z).length()
	var k := clampf(sp / 3.5, 0.0, 1.0)
	_gait += delta * (2.5 + sp * 2.6)
	var hop := sin(_gait)
	# targets: torso height + pitch, head pitch, ear pitch, fore / hind leg angle in world terms
	var ty := TORSO_Y + maxf(hop, 0.0) * 0.1 * k
	var tx := cos(_gait) * 0.17 * k
	var hx := -cos(_gait) * 0.1 * k + sin(_gait * 0.31) * 0.05 * (1.0 - k)
	var ex := -0.25 - 0.5 * k + cos(_gait - 0.9) * 0.22 * k + sin(_gait * 0.47) * 0.08 * (1.0 - k)
	var fx := hop * 0.75 * k
	var bx := -sin(_gait + 0.7) * 0.85 * k
	if dormant and sentinel:
		ty = TORSO_Y + 0.12
		tx = -0.9
		hx = 0.72 + sin(_gait * 0.31) * 0.05
		ex = 0.18 + sin(_gait * 0.47) * 0.08
		fx = 0.0
		bx = 0.35
	match state:
		WINDUP:
			ty = TORSO_Y - 0.1
			tx = 0.2
			hx = -0.2
			ex = -1.3
			fx = -0.55
			bx = 0.5
		LUNGE:
			ty = TORSO_Y + 0.06
			tx = -0.12
			hx = 0.1
			ex = -1.45
			fx = -1.2
			bx = 1.15
		RECOVER:
			ty = TORSO_Y + 0.05
			tx = -0.55
			hx = 0.5
			ex = 0.05 + sin(_gait * 2.3) * 0.12
			fx = 0.35
			bx = -0.15
	var r := clampf(16.0 * delta, 0.0, 1.0)
	torso.position.y = lerpf(torso.position.y, ty, r)
	torso.rotation.x = lerp_angle(torso.rotation.x, tx, r)
	head.rotation.x = lerp_angle(head.rotation.x, hx, r)
	for i in ears.size():
		ears[i].rotation.x = lerp_angle(ears[i].rotation.x, ex + (0.12 if i == 0 else 0.0), r * 0.6)
	for i in forelegs.size():
		var ph := 0.25 if i == 0 else 0.0
		forelegs[i].rotation.x = lerp_angle(forelegs[i].rotation.x, fx + ph * k - torso.rotation.x, r)
	hindleg.rotation.x = lerp_angle(hindleg.rotation.x, bx - torso.rotation.x, r)
	scribble.rotation.x = hindleg.rotation.x * 0.8

func _move(v: Vector3, delta: float) -> void:
	velocity.x = lerpf(velocity.x, v.x, clampf(8.0 * delta, 0, 1))
	velocity.z = lerpf(velocity.z, v.z, clampf(8.0 * delta, 0, 1))
	face(Vector3(velocity.x, 0, velocity.z), delta)
