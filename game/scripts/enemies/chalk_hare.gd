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
var _lane_mat: StandardMaterial3D
const LANE_LEN := 3.1 # 11 m/s * 0.28 s lunge

func _init() -> void:
	max_hp = 30.0
	display_name = "chalk hare"
	move_speed = 4.2
	contact_damage = 8.0

func _build_body() -> Shape3D:
	var mat := chalk()
	var body := SphereMesh.new()
	body.radius = 0.38
	body.height = 0.6
	body.radial_segments = 12
	body.rings = 6
	add_part(body, Vector3(0, 0.35, 0), Vector3.ZERO, mat)
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.36
	head.radial_segments = 10
	head.rings = 5
	add_part(head, Vector3(0, 0.6, 0.32), Vector3.ZERO, mat)
	var ear := CylinderMesh.new()
	ear.top_radius = 0.02
	ear.bottom_radius = 0.06
	ear.height = 0.5
	ear.radial_segments = 6
	add_part(ear, Vector3(0.08, 0.92, 0.26), Vector3(-15, 0, 12), mat)
	add_part(ear, Vector3(-0.08, 0.92, 0.26), Vector3(-15, 0, -12), mat)
	# Only three legs: the Pale-born are unfinished drawings.
	var leg := CylinderMesh.new()
	leg.top_radius = 0.04
	leg.bottom_radius = 0.03
	leg.height = 0.3
	leg.radial_segments = 6
	for p in [Vector3(0.16, 0.12, 0.18), Vector3(-0.16, 0.12, 0.18), Vector3(0.0, 0.12, -0.22)]:
		add_part(leg, p, Vector3.ZERO, mat)
	var eye := SphereMesh.new()
	eye.radius = 0.05
	eye.height = 0.1
	add_part(eye, Vector3(0.1, 0.66, 0.47), Vector3.ZERO, Fx.unshaded(Color(0.15, 0.1, 0.2)))
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lane_mat.albedo_color = Color(TELL_COLOR, 0.0)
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
		_lane_mat.albedo_color.a = lerpf(0.25, 0.75, clampf(1.0 - t / 0.45, 0.0, 1.0))

func _think(delta: float) -> void:
	var p := find_player()
	t -= delta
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
			body_root.scale = body_root.scale.lerp(Vector3(1.15, 0.7, 1.15), clampf(10.0 * delta, 0, 1))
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

## A strong hit (light finisher or heavy, knockback >= 9) breaks a wind-up: the lunge is cancelled.
func _on_hit(amount: float, kb: Vector3, source: Node) -> void:
	super(amount, kb, source)
	if state == WINDUP and kb.length() >= 9.0:
		state = RECOVER
		t = 0.6
		body_root.scale = Vector3.ONE
		Fx.text(get_parent(), global_position + Vector3(0, 1.1, 0), "break", Color(1.0, 0.8, 0.6))

func _physics_process(delta: float) -> void:
	super(delta)
	if health.is_dead() or stagger > 0.0:
		if lane:
			lane.visible = false
		return
	_update_lane()

func _move(v: Vector3, delta: float) -> void:
	velocity.x = lerpf(velocity.x, v.x, clampf(8.0 * delta, 0, 1))
	velocity.z = lerpf(velocity.z, v.z, clampf(8.0 * delta, 0, 1))
	face(Vector3(velocity.x, 0, velocity.z), delta)
