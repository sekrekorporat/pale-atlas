## art26 P0: things that lie on the ground to be taken. Holds the 4-point star glint that marks a pickup (lifted from
## belfry.gd, where the Cantor's baton still builds its own rod and uses this glint), and the stone-salt drop a cleared
## Downs pack leaves where its last member fell (Replicant: a small white glint on the ground where the fight ended,
## walked over, named on the "Obtained" line; the healing item is eaten from the HUD on one key, no menu).
class_name Pickup
extends Node3D

const CREAM := Color(0.97, 0.95, 0.88)
const INK := Color(0.07, 0.07, 0.09)

const GLINT_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled, blend_mix;
uniform vec3 col : source_color = vec3(0.97, 0.95, 0.88);
uniform float gain = 3.0;
uniform float alpha = 1.0;
uniform float pulse_s = 1.6;
void vertex() {
	float k = 0.85 + 0.15 * cos(TIME * 6.2831853 / pulse_s); // 0.7 <-> 1.0 of the full size
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * k, INV_VIEW_MATRIX[1] * k, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 d = abs((UV - vec2(0.5)) * 2.0);
	// two crossed arms, thin and tapering to their tips, plus a small disc
	float arm_h = (1.0 - smoothstep(0.0, 0.9, d.x)) * (1.0 - smoothstep(0.06, 0.11, d.y * (1.0 + 1.5 * d.x)));
	float arm_v = (1.0 - smoothstep(0.0, 0.9, d.y)) * (1.0 - smoothstep(0.06, 0.11, d.x * (1.0 + 1.5 * d.y)));
	float disc = 1.0 - smoothstep(0.16, 0.24, length(d));
	float a = clamp(max(max(arm_h, arm_v), disc), 0.0, 1.0);
	ALBEDO = col * gain;
	ALPHA = a * alpha;
}
"""

## Ink hull that never thins under min_px on screen (the baton's): a second pass of the same mesh, front faces culled.
const INK_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform vec3 ink : source_color = vec3(0.07, 0.07, 0.09);
uniform float width = 0.006;
uniform float min_px = 1.3;
uniform float alpha = 1.0;
void vertex() {
	float dist = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float px_m = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX += NORMAL * max(width, min_px * px_m);
}
void fragment() {
	ALBEDO = ink;
	if (alpha < 0.999) { ALPHA = alpha; }
}
"""

const SHADOW_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled;
uniform vec3 ink : source_color = vec3(0.07, 0.07, 0.09);
uniform float alpha = 0.88;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	ALBEDO = ink;
	ALPHA = alpha * (1.0 - smoothstep(0.35, 1.0, r));
}
"""

static func shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

## The star glint (quad named "Glint", always facing the camera, pulsing 0.7-1.0 of `size`) and a small light under it
## ("GlintLight"), `up` m above `parent`'s origin. Returns {"mesh": MeshInstance3D, "mat": ShaderMaterial, "light": OmniLight3D}.
static func add_glint(parent: Node3D, col: Color, up: float, size := 0.6, gain := 3.0, pulse_s := 1.6, light_energy := 1.5) -> Dictionary:
	var g := MeshInstance3D.new()
	g.name = "Glint"
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	g.mesh = qm
	g.position = Vector3(0, up, 0)
	var gm := shader_mat(GLINT_SHADER)
	gm.set_shader_parameter("col", col)
	gm.set_shader_parameter("gain", gain)
	gm.set_shader_parameter("pulse_s", pulse_s)
	g.material_override = gm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)
	var l := OmniLight3D.new()
	l.name = "GlintLight"
	l.light_color = col
	l.light_energy = light_energy
	l.omni_range = 3.0
	l.shadow_enabled = false
	l.position = Vector3(0, up, 0)
	parent.add_child(l)
	return {"mesh": g, "mat": gm, "light": l}

# ---------------------------------------------------------------- stone salt

const SALT_APPEAR := 0.5      # s after the last kill
const SALT_RANGE := 1.1       # m, walk-over (no press)
const SALT_GLINT_UP := 0.9    # m above the ground
const SALT_RISE := 0.3        # m the cluster rises when taken
const SALT_FADE := 0.25       # s
const SALT_LIGHT := 1.2
## The three crystals: [offset x, offset z, size x, size y, size z, yaw deg, roll deg] (every edge <= 0.24 m).
## art27a A2.3 (spec 27 ADDENDUM 2): x2.0 in offsets and sizes (was <= 0.12 m, ~0.19 m wide: 8 px from the play camera
## at 7 m); the cluster is ~0.38 m wide now, the ink hull (same mesh) and the contact shadow scale with it.
const SALT_CRYSTALS := [
	[0.0, 0.0, 0.14, 0.24, 0.14, 20.0, 6.0],
	[0.15, 0.07, 0.11, 0.17, 0.11, 55.0, -14.0],
	[-0.10, 0.12, 0.10, 0.13, 0.10, -30.0, 18.0],
]
const SALT_GLINT_SIZE := 1.0  # m, the salt's star quad (art27a A2.3: was 0.6; the baton's glint keeps add_glint's 0.6)

var kind := ""
var age := 0.0
var taken := false
var _taken_t := -1.0
var _mats: Array = []
var _glint_mat: ShaderMaterial
var _glint_light: OmniLight3D
var _cluster: Node3D
## Callable returning true while the pickup must not be taken (FieldPacks: the arena fight is sealed).
var blocked: Callable

## A stone-salt drop on the ground at `pos` (y = ground). Added to `parent`; group "salt_drop".
static func salt_drop(parent: Node, pos: Vector3) -> Pickup:
	var p := Pickup.new()
	p.name = "SaltDrop"
	p.kind = "salt"
	parent.add_child(p)
	p.global_position = pos
	p.add_to_group("salt_drop")
	p._build_salt()
	p.visible = false
	return p

func _build_salt() -> void:
	_cluster = Node3D.new()
	_cluster.name = "Cluster"
	add_child(_cluster)
	var chalk := StandardMaterial3D.new()
	chalk.albedo_color = CREAM
	chalk.roughness = 0.5
	var ink := shader_mat(INK_SHADER)
	ink.set_shader_parameter("ink", INK)
	_mats = [chalk, ink]
	for c in SALT_CRYSTALS:
		var bm := BoxMesh.new()
		bm.size = Vector3(c[2], c[3], c[4])
		for pass_ink in [false, true]:
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.position = Vector3(c[0], float(c[3]) * 0.5 - 0.01, c[1])
			mi.rotation = Vector3(0, deg_to_rad(c[5]), deg_to_rad(c[6]))
			mi.material_override = ink if pass_ink else chalk
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_cluster.add_child(mi)
	var sh := MeshInstance3D.new()
	sh.name = "ContactShadow"
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.68, 0.6) # art27a A2.3: x2 with the crystals (was 0.34 x 0.3 at (0.01, 0.006, 0.03))
	sh.mesh = pm
	sh.position = Vector3(0.02, 0.006, 0.06)
	var sm := shader_mat(SHADOW_SHADER)
	sm.set_shader_parameter("ink", INK)
	sm.set_shader_parameter("alpha", 0.7)
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh)
	_mats.append(sm)
	var g := add_glint(self, CREAM, SALT_GLINT_UP, SALT_GLINT_SIZE, 3.0, 1.6, SALT_LIGHT)
	_glint_mat = g["mat"]
	_glint_light = g["light"]

func ready_to_take() -> bool:
	return kind == "salt" and not taken and age >= SALT_APPEAR

func _physics_process(delta: float) -> void:
	age += delta
	if _taken_t >= 0.0:
		_taken_t += delta
		var a := clampf(1.0 - _taken_t / SALT_FADE, 0.0, 1.0)
		_cluster.position.y = SALT_RISE * minf(_taken_t / SALT_FADE, 1.0)
		_fade(a)
		if _taken_t >= SALT_FADE:
			queue_free()
		return
	if not visible and age >= SALT_APPEAR:
		visible = true
	if not ready_to_take():
		return
	if blocked.is_valid() and bool(blocked.call()):
		return
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or pl.health == null or pl.health.is_dead():
		return
	var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	if d > SALT_RANGE or absf(pl.global_position.y - global_position.y) > 2.0:
		return
	if Save.salt() >= Save.SALT_MAX:
		return # carry is full: it stays, glint on, no line
	take()

## Walked over: salt +1, the "Obtained" line, the chime a fifth up, the cluster rises 0.3 m and fades in 0.25 s.
func take() -> void:
	if taken:
		return
	taken = true
	_taken_t = 0.0
	Save.set_salt(Save.salt() + 1)
	var first: bool = not Save.flag("salt_seen")
	if first:
		Save.set_flag("salt_seen")
	get_tree().call_group("hud", "obtained", "stone salt")
	if first:
		var pad := Input.get_connected_joypads().size() > 0
		get_tree().call_group("hud", "toast", "Stone salt. D-pad up to eat it." if pad else "Stone salt. R to eat it.")
	if has_node("/root/Sfx"):
		get_node("/root/Sfx").play("area", 1.5, -6.0)
	print("Pickup: stone salt taken (%d)" % Save.salt())
	for m in _mats:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _fade(a: float) -> void:
	for m in _mats:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color.a = a
		elif m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("alpha", a * (0.7 if m == _mats[_mats.size() - 1] else 1.0))
	if _glint_mat:
		_glint_mat.set_shader_parameter("alpha", a)
	if is_instance_valid(_glint_light):
		_glint_light.light_energy = SALT_LIGHT * a
