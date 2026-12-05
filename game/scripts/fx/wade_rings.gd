class_name WadeRings
extends Node3D
## art15 P2.3 (spec 15, belfry_notes.png 2): rings on the flood where Teo and the Pale-born wade. A pool of 12
## unshaded alpha rings (fog off, no shadow): under every mover faster than MIN_SPEED inside the water rect while the
## water is up, one ring every EVERY s, radius R0 -> R1 in LIFE s, alpha A0 -> 0. None after the drain.
## A look detail, not a mechanic (no HUD or control change). Written reason against the real-game rule: the flat
## water sheet is the top look issue of the nave's top-down view (LEAD 14), and wading rings are plain physics.

const POOL := 16
const EVERY := 0.35
const R0 := 0.25
const R1 := 1.2
const LIFE := 0.9
const A0 := 0.5
const MIN_SPEED := 0.5
const THICK := 0.06 # ring line width in metres
## art16a A2.1 (spec 16, belfry_water_notes.png 1): rings that still show on the web at 2 fps. Radius 0.45 -> 1.0 m,
## 0.085 m line (2-3 px at the nave TOP camera), alpha 0.8; a mover standing still (Teo, a Pale-born) gets one slow ring
## every STAND_EVERY s; walking leaves a wake as before. Teo also gets a soft cool dark disc on the surface that
## darkens what is under the water (his shins x ~0.72, bluer), drawn after the water and before nothing above it.
const R16_R0 := 0.45
const R16_R1 := 1.0
const R16_A0 := 0.8
const R16_THICK := 0.085
const STAND_EVERY := 1.6
const STAND_LIFE := 1.6
const WET_FILM := 0.14

## The water plane (its global y is the surface; below `dry_y` the flood is drained) and the wet rect on XZ.
var water: Node3D
var rect := Rect2()
var dry_y := 0.0

var _rings: Array[MeshInstance3D] = []
var _age: PackedFloat32Array = []
var _life: PackedFloat32Array = []
var _shin: MeshInstance3D
var _wet: Node3D
static var _shin_shader: Shader
var _next := 0
var _prev := {} # instance id -> [last position, time since last ring]
var spawned := 0 # for tests

static var _shader: Shader

func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float alpha = 0.5;
uniform float thick = 0.1; // line width as a fraction of the radius
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float ring = smoothstep(1.0 - thick * 2.0, 1.0 - thick, d) * (1.0 - smoothstep(1.0 - thick * 0.4, 1.0, d));
	ALBEDO = vec3(0.86, 0.9, 0.9);
	ALPHA = ring * alpha;
}
"""
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2) # radius 1 at scale 1
	for i in POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.render_priority = 2
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.top_level = true
		add_child(mi)
		_rings.append(mi)
		_age.append(-1.0)
		_life.append(LIFE)
	if BelfrySet.r16:
		_make_shin()
		_make_wet()

func water_up() -> bool:
	return water != null and is_instance_valid(water) and water.is_inside_tree() and water.global_position.y > dry_y

func active_count() -> int:
	var n := 0
	for a in _age:
		if a >= 0.0:
			n += 1
	return n

func ring(i: int) -> MeshInstance3D:
	return _rings[i]

func _process(delta: float) -> void:
	for i in POOL:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		var t := _age[i] / _life[i]
		if t >= 1.0 or not water_up():
			_age[i] = -1.0
			_rings[i].visible = false
			continue
		var r16 := BelfrySet.r16
		var r := lerpf(R16_R0 if r16 else R0, R16_R1 if r16 else R1, 1.0 - pow(1.0 - t, 2.0))
		_rings[i].scale = Vector3(r, 1.0, r)
		var m := _rings[i].material_override as ShaderMaterial
		m.set_shader_parameter("alpha", (R16_A0 if r16 else A0) * (1.0 - t * t if r16 else 1.0 - t))
		m.set_shader_parameter("thick", clampf((R16_THICK if r16 else THICK) / r, 0.02, 0.3))
	if _wet:
		_wet.visible = not water_up()
	if not water_up():
		_prev.clear()
		if _shin:
			_shin.visible = false
		return
	var y := water.global_position.y + 0.02
	var movers: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("enemies")
	var seen := {}
	var shin_seen := false
	for n in movers:
		var m3 := n as Node3D
		if m3 == null or not m3.is_inside_tree():
			continue
		var h = m3.get("health")
		if h != null and is_instance_valid(h) and h.is_dead():
			continue
		var p := m3.global_position
		if not rect.has_point(Vector2(p.x, p.z)) or p.y > y + 1.6 or p.y < y - 1.5:
			continue
		var id := m3.get_instance_id()
		seen[id] = true
		var st: Array = _prev.get(id, [p, EVERY])
		var v: float = Vector2(p.x - st[0].x, p.z - st[0].z).length() / maxf(delta, 0.0001)
		st[1] += delta
		if v > MIN_SPEED and st[1] >= EVERY:
			st[1] = 0.0
			_spawn(Vector3(p.x, y, p.z))
		elif BelfrySet.r16 and v <= MIN_SPEED and st[1] >= STAND_EVERY:
			st[1] = 0.0
			_spawn(Vector3(p.x, y, p.z), STAND_LIFE)
		st[0] = p
		_prev[id] = st
		if _shin and m3.is_in_group("player"):
			shin_seen = true
			# centred a little toward the TOP camera (+Z): the shins under the surface are seen through it there
			_shin.global_position = Vector3(p.x, y - 0.005, p.z + 0.16)
			_shin.visible = true
	for id in _prev.keys():
		if not seen.has(id):
			_prev.erase(id)
	if _shin and not shin_seen:
		_shin.visible = false

func _spawn(at: Vector3, life := LIFE) -> void:
	var i := _next
	_next = (_next + 1) % POOL
	_age[i] = 0.0
	_life[i] = life
	_rings[i].global_position = at
	_rings[i].scale = Vector3(R16_R0 if BelfrySet.r16 else R0, 1.0, R16_R0 if BelfrySet.r16 else R0)
	(_rings[i].material_override as ShaderMaterial).set_shader_parameter("alpha", R16_A0 if BelfrySet.r16 else A0)
	_rings[i].visible = true
	spawned += 1

## art16a A2.4: a soft multiply disc on the surface round Teo (r 0.55 m): what is seen through the water there (his shins,
## the floor at his feet) goes x ~0.72 and cooler (blend_mix with a dark blue at 0.3: blend_mul rendered a black square
## in Compatibility, look frame st_after_water 09:59). Depth-tested at the surface, so his body above the water is untouched.
func _make_shin() -> void:
	if _shin_shader == null:
		_shin_shader = Shader.new()
		_shin_shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.07, 0.11, 0.17);
uniform float strength = 0.3;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float k = 1.0 - smoothstep(0.45, 1.0, d);
	ALBEDO = tint;
	ALPHA = k * strength;
}
"""
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.1, 1.1)
	_shin = MeshInstance3D.new()
	_shin.name = "ShinTint"
	_shin.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = _shin_shader
	m.render_priority = 1
	_shin.material_override = m
	_shin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shin.top_level = true
	_shin.visible = false
	add_child(_shin)

## art16a A2 acceptance (flooded vs drained open crop >= 0.06 apart while the flood stays 0.40-0.48): once drained,
## the flagstones stay wet a while: a dark film (x ~0.88) on the nave + vestry floor, shown only while the water is
## down. No glints, no waterline: those go with the water.
func _make_wet() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.03, 0.04, 0.05, WET_FILM)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	_wet = Node3D.new()
	_wet.name = "WetFloor"
	_wet.top_level = true
	_wet.visible = false
	add_child(_wet)
	for q in [[Vector3(0, 0.012, -9), Vector2(16, 22)], [Vector3(11, 0.012, -9), Vector2(6, 6)]]:
		var pm := PlaneMesh.new()
		pm.size = q[1]
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = q[0]
		_wet.add_child(mi)
