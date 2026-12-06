## Base for Pale-born enemies: chalk-white drawn bodies (PaleMesh + shaders/pale_*.gdshader), Health + Hurtbox,
## knockback, hit flash, telegraph glow, death dissolve. Subclasses override _build_body() and _think(delta).
class_name Enemy
extends CharacterBody3D

signal defeated(enemy: Enemy)
signal telegraphed(seconds: float) # art21a A1: the tell rises from 0 (Sfx plays the wind-up sound)
## art22 P1: a field-pack Pale waiting in the open (FieldPacks) wakes on its pack's call or when it is hit.
signal woke(enemy: Enemy)

@export var max_hp := 30.0
@export var move_speed := 3.0
@export var contact_damage := 8.0
@export var display_name := "Pale-born"

var health: Health
var hurtbox: Hurtbox
var player: Node3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var knock := Vector3.ZERO
var stagger := 0.0
var body_root: Node3D
## Every Pale-born material (chalk bodies, ink outlines, wings): they share the uniforms tell / flash / dissolve.
var _mats: Array[ShaderMaterial] = []
var _flash := 0.0
var _seed := randf() * 40.0
var dissolve := 0.0
const CHALK_SHADER := preload("res://shaders/pale_chalk.gdshader")
const HULL_SHADER := preload("res://shaders/pale_hull.gdshader")
const DISSOLVE_TIME := 0.55
## Telegraph: while > 0 the body pulses pink before an attack, so players can read it and dodge.
var _tell := 0.0
var _punch: Tween
const TELL_COLOR := Color(1.0, 0.42, 0.55)
## art22 P1 (spec 22 MAIN P1): a Pale of a field pack waits in its idle pose (no AI, no chase) until its pack wakes it
## (Teo within the wake radius) or a hit lands on it. While dormant it is in group "pale_waiting", NOT "enemies", so
## nothing treats it as a fight yet (music combat layer, HUD fight lock, lock-on, rest prompt, minimap dots).
var dormant := false
## art23 P1.3 (spec 23): a waiting Pale's paper is lifted (pale_chalk "lift": brighter than white before the tonemap)
## so it reads against the lit grass at 20-27 m; back to 1.0 when it wakes. Dev only: PA_CHALK_LIFT for a look render.
const DORMANT_LIFT := 1.0

static func dormant_lift() -> float:
	var e := OS.get_environment("PA_CHALK_LIFT")
	return float(e) if e != "" else DORMANT_LIFT

func _set_lift(v: float) -> void:
	for m in _mats:
		if (m as ShaderMaterial).shader == CHALK_SHADER:
			m.set_shader_parameter("lift", v)

func _ready() -> void:
	add_to_group("pale_waiting" if dormant else "enemies")
	collision_layer = Layers.bit(Layers.ENEMY_BODY)
	collision_mask = Layers.mask([Layers.WORLD, Layers.ENEMY_BODY, Layers.PLAYER_BODY])
	health = Health.new()
	health.max_hp = max_hp
	add_child(health)
	health.died.connect(_on_died)
	body_root = Node3D.new()
	add_child(body_root)
	var shape := _build_body()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, _shape_height(shape) * 0.5, 0)
	add_child(cs)
	hurtbox = Hurtbox.new()
	add_child(hurtbox)
	hurtbox.setup(health, 2, shape, cs.position)
	hurtbox.hit_taken.connect(_on_hit)
	if dormant:
		_set_lift(dormant_lift())

func _shape_height(s: Shape3D) -> float:
	if s is CapsuleShape3D:
		return (s as CapsuleShape3D).height
	if s is SphereShape3D:
		return (s as SphereShape3D).radius * 2.0
	if s is BoxShape3D:
		return (s as BoxShape3D).size.y
	return 1.0

## Override: add meshes under body_root, return the collision shape.
func _build_body() -> Shape3D:
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.2
	return s

## Override: AI. Called every physics frame while alive and not staggered.
func _think(_delta: float) -> void:
	pass

## A chalk material (shaders/pale_chalk.gdshader). `params` overrides uniforms (paper, ink, hatch, rim, wobble, dry,
## bands...). `outline` > 0 adds the boiling ink outline as a second pass, that many metres wide.
func chalk(params := {}, outline := 0.011) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CHALK_SHADER
	m.set_shader_parameter("seed", _seed)
	for k in params:
		m.set_shader_parameter(k, params[k])
	_mats.append(m)
	if outline > 0.0:
		var h := ShaderMaterial.new()
		h.shader = HULL_SHADER
		h.set_shader_parameter("seed", _seed)
		h.set_shader_parameter("width", outline)
		if params.has("wobble"):
			h.set_shader_parameter("wobble", params["wobble"])
		m.next_pass = h
		_mats.append(h)
	return m

## Register any other Pale shader material (wings) so it gets tell / flash / dissolve too.
func track(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("seed", _seed)
	_mats.append(m)
	return m

## A mesh on a joint: the MeshInstance3D sits at `pos` under `parent`, so rotating it swings the part.
func part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func add_part(mesh: Mesh, pos: Vector3, rot_deg := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if mat:
		mi.material_override = mat
	body_root.add_child(mi)
	return mi

## 0..1 strength of the telegraph glow right now (pink pulse comes from the shader).
func tell_amount() -> float:
	return 1.0 if _tell > 0.0 else 0.0

func triangle_count() -> int:
	var total := 0
	for mi in body_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh:
			for si in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(si)
				var idx = arr[Mesh.ARRAY_INDEX]
				total += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return total

func find_player() -> Node3D:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	return player

func flat_dir_to(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3.ZERO

func face(dir: Vector3, delta: float, rate := 8.0) -> void:
	if dir.length() > 0.01:
		body_root.rotation.y = lerp_angle(body_root.rotation.y, atan2(dir.x, dir.z), clampf(rate * delta, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	if health.is_dead():
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	_flash = maxf(_flash - delta, 0.0)
	_tell = maxf(_tell - delta, 0.0)
	var tl := tell_amount()
	var fl := clampf(_flash * 4.0, 0.0, 1.0)
	for m in _mats:
		m.set_shader_parameter("tell", tl)
		m.set_shader_parameter("flash", fl)
	if dormant:
		velocity.x = 0.0
		velocity.z = 0.0
		_idle(delta)
		move_and_slide()
		_update_far_lod()
		return
	if _lod != null and _lod.visible:
		set_far_lod(false)
	if stagger > 0.0:
		stagger -= delta
		velocity.x = knock.x
		velocity.z = knock.z
		knock = knock.lerp(Vector3.ZERO, clampf(8.0 * delta, 0.0, 1.0))
	else:
		_think(delta)
	move_and_slide()

## art22 P1: the waiting pose's own motion (hares: the idle head / ear sway of their pose code; smudges override).
func _idle(_delta: float) -> void:
	pass

## art22 P1: leave the waiting pose and fight as in the arena. Returns true if it was asleep.
func wake() -> bool:
	if not dormant or health == null or health.is_dead():
		return false
	dormant = false
	set_far_lod(false) # art24 P0.4: every part back the moment it wakes
	_set_lift(1.0)
	if is_in_group("pale_waiting"):
		remove_from_group("pale_waiting")
	add_to_group("enemies")
	woke.emit(self)
	return true

func telegraph(seconds: float) -> void:
	if _tell <= 0.0 and seconds > 0.0: telegraphed.emit(seconds)
	_tell = maxf(_tell, seconds)

func _on_hit(amount: float, kb: Vector3, _source: Node) -> void:
	wake() # art22 P1: a hit wakes a waiting field-pack Pale (and FieldPacks wakes its pack)
	_flash = 0.25
	knock = Vector3(kb.x, 0, kb.z)
	stagger = maxf(stagger, 0.18 + kb.length() * 0.02)
	Fx.number(get_parent(), global_position + Vector3(0, 1.4, 0), amount)
	# Hit reaction: a quick squash-and-recoil punch on the body (skipped if this hit killed it).
	if not health.is_dead():
		if _punch and _punch.is_valid():
			_punch.kill()
		_punch = create_tween()
		var squash := clampf(0.1 + kb.length() * 0.015, 0.1, 0.3)
		_punch.tween_property(body_root, "scale", Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash), 0.04)
		_punch.tween_property(body_root, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## art18b B1: switch the pink tell off at once (an attack was cancelled), on every material this frame.
func cancel_tell() -> void:
	_tell = 0.0
	for m in _mats:
		m.set_shader_parameter("tell", 0.0)

## art18b B1: a flinch that reads from the chase camera AND from straight above (a squash in y is invisible from
## the top-down camera): y squash, an XZ punch of at least FLINCH_XZ and a lean of FLINCH_LEAN rad away from the
## blade, all back to rest in FLINCH_TIME. Replaces the plain squash tween of _on_hit for enemies that call it.
const FLINCH_XZ := 1.15
## art27 M2.1: lean (rad) and time (s) of the flinch are static vars, set per take by Fx.apply_feel (defaults = shipped).
static var flinch_lean := 0.50 # art27 M2 pick T4 (round 26: 0.25 rad, 0.12 s)
static var flinch_time := 0.30
## art27 M1: dev / test only. True = no attack of its own starts (a hare stays in WANDER, a smudge's pattern countdown
## does not run); the hit reaction (knock, flinch, RECOVER and its countdown) stays live. Never set by the game.
var ai_hold := false

func flinch(kb: Vector3, squash: float) -> void:
	if health.is_dead():
		return
	if _punch and _punch.is_valid():
		_punch.kill()
	var xz := maxf(1.0 + squash, FLINCH_XZ)
	var d := Vector3(kb.x, 0.0, kb.z)
	d = d.normalized().rotated(Vector3.UP, -body_root.rotation.y) if d.length() > 0.001 else Vector3.ZERO
	# Euler YXZ: x and z act in the yawed frame; top of the body moves along d (the push), i.e. away from the hit
	var rx := flinch_lean * d.z
	var rz := -flinch_lean * d.x
	# in 0.03 s, held 0.025 s (so the full pose is on at least one rendered frame at 60 fps), out 0.065 s
	var t_in := flinch_time * 0.25
	var t_hold := flinch_time * 0.2
	var t_out := flinch_time - t_in - t_hold
	_punch = create_tween()
	_punch.tween_property(body_root, "scale", Vector3(xz, 1.0 - squash, xz), t_in)
	_punch.parallel().tween_property(body_root, "rotation:x", rx, t_in)
	_punch.parallel().tween_property(body_root, "rotation:z", rz, t_in)
	_punch.tween_interval(t_hold)
	_punch.tween_property(body_root, "scale", Vector3.ONE, t_out).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_punch.parallel().tween_property(body_root, "rotation:x", 0.0, t_out)
	_punch.parallel().tween_property(body_root, "rotation:z", 0.0, t_out)

func _on_died() -> void:
	if _punch and _punch.is_valid():
		_punch.kill()
	defeated.emit(self)
	collision_layer = 0
	hurtbox.set_deferred("monitorable", false)
	Fx.puff(get_parent(), global_position + Vector3(0, 0.6, 0), Color(1, 0.8, 0.55, 0.7), 1.6, 0.35)
	Fx.shards(get_parent(), global_position + Vector3(0, 0.7, 0), Color(0.97, 0.96, 0.92))
	# Death: the drawing burns away like paper from the cut (shader `dissolve`), then the node goes.
	for m in _mats:
		m.set_shader_parameter("tell", 0.0)
		m.set_shader_parameter("flash", 0.0)
	var t := create_tween()
	t.tween_method(set_dissolve, 0.0, 1.0, DISSOLVE_TIME)
	t.parallel().tween_property(body_root, "scale", body_root.scale * 1.06, DISSOLVE_TIME)
	t.tween_callback(queue_free)

func set_dissolve(v: float) -> void:
	dissolve = v
	for m in _mats:
		m.set_shader_parameter("dissolve", v)
	# art24 P0.4: a fully dissolved WAITING Pale (a pack drawn in) is not drawn at all (it cost its draw calls while
	# invisible); the death dissolve of a fighting Pale keeps its own path (it is freed at the end).
	if dormant and body_root:
		body_root.visible = v < 0.999

## art24 P0.4 (spec 24 MAIN P0.4): the WAITING Pale cost about 100-127 draw calls on the waystone view (each is 8-13
## mesh parts, every part drawn with its chalk pass + ink outline pass + shadow passes). One farther than far_lod_m
## from the camera draws as ONE merged body (a snapshot of its idle pose, chalk + outline from the first part's
## material, so tell / flash / dissolve / lift still act on it); the parts come back when it is nearer or wakes.
## The idle sway it loses is about 2 px at 18 m (an ear tip moves 4 cm). < 0 = off (a look render's "before").
## 18 m, not 30 (art24 P0.4, look_packs render 09:44): from the waystone the packs sit 21-24 m away, so 30 m merged
## only S2 (3 of 12); waystone view draw calls: LOD off 330, LOD 18 m 287 (12 of 12 merged), packs hidden 282.
static var far_lod_m := 18.0
var _lod: MeshInstance3D
var _lod_parts: Array = []
var _lod_tick := 0

func _update_far_lod() -> void:
	_lod_tick += 1
	if _lod_tick % 6 != 1:
		return
	var want := false
	if far_lod_m >= 0.0 and not health.is_dead() and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam:
			want = cam.global_position.distance_to(global_position) > far_lod_m
	set_far_lod(want)

func far_lod_on() -> bool:
	return _lod != null and _lod.visible

func set_far_lod(on: bool) -> void:
	if on == far_lod_on():
		return
	if on:
		_lod = _build_lod()
		if _lod == null:
			return
		for mi in _lod_parts:
			(mi as MeshInstance3D).visible = false
	else:
		for mi in _lod_parts:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).visible = true
		_lod_parts.clear()
		if _lod:
			_lod.queue_free()
			_lod = null

## Every visible part's mesh in body_root space, as one surface (vertex, normal, uv, colour: PaleMesh's arrays).
func _build_lod() -> MeshInstance3D:
	var inv := body_root.global_transform.affine_inverse()
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var UV := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	var mat: Material = null
	_lod_parts.clear()
	for node in body_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.name == "FarLOD":
			continue
		if mat == null:
			mat = mi.material_override
		var xf := inv * mi.global_transform
		for si in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(si)
			var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var base := V.size()
			var nn = a[Mesh.ARRAY_NORMAL]
			var uu = a[Mesh.ARRAY_TEX_UV]
			var cc = a[Mesh.ARRAY_COLOR]
			for k in vv.size():
				V.append(xf * vv[k])
				N.append((xf.basis * (nn[k] as Vector3)).normalized() if nn != null else Vector3.UP)
				UV.append(uu[k] if uu != null else Vector2.ZERO)
				C.append(cc[k] if cc != null else Color.WHITE)
			var ii = a[Mesh.ARRAY_INDEX]
			if ii != null:
				for k in (ii as PackedInt32Array).size():
					I.append(base + ii[k])
			else:
				for k in vv.size():
					I.append(base + k)
		_lod_parts.append(mi)
	if V.is_empty() or mat == null:
		_lod_parts.clear()
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = UV
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var lod := MeshInstance3D.new()
	lod.name = "FarLOD"
	lod.mesh = m
	lod.material_override = mat
	body_root.add_child(lod)
	return lod
