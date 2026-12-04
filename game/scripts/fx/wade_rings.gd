class_name WadeRings
extends Node3D
## art15 P2.3 (spec 15, belfry_notes.png 2): rings on the flood where Teo and the Pale-born wade. A pool of 12
## unshaded alpha rings (fog off, no shadow): under every mover faster than MIN_SPEED inside the water rect while the
## water is up, one ring every EVERY s, radius R0 -> R1 in LIFE s, alpha A0 -> 0. None after the drain.
## A look detail, not a mechanic (no HUD or control change). Written reason against the real-game rule: the flat
## water sheet is the top look issue of the nave's top-down view (LEAD 14), and wading rings are plain physics.

const POOL := 12
const EVERY := 0.35
const R0 := 0.25
const R1 := 1.2
const LIFE := 0.9
const A0 := 0.5
const MIN_SPEED := 0.5
const THICK := 0.06 # ring line width in metres

## The water plane (its global y is the surface; below `dry_y` the flood is drained) and the wet rect on XZ.
var water: Node3D
var rect := Rect2()
var dry_y := 0.0

var _rings: Array[MeshInstance3D] = []
var _age: PackedFloat32Array = []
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
		var t := _age[i] / LIFE
		if t >= 1.0 or not water_up():
			_age[i] = -1.0
			_rings[i].visible = false
			continue
		var r := lerpf(R0, R1, 1.0 - pow(1.0 - t, 2.0))
		_rings[i].scale = Vector3(r, 1.0, r)
		var m := _rings[i].material_override as ShaderMaterial
		m.set_shader_parameter("alpha", A0 * (1.0 - t))
		m.set_shader_parameter("thick", clampf(THICK / r, 0.02, 0.3))
	if not water_up():
		_prev.clear()
		return
	var y := water.global_position.y + 0.02
	var movers: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("enemies")
	var seen := {}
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
		st[0] = p
		_prev[id] = st
	for id in _prev.keys():
		if not seen.has(id):
			_prev.erase(id)

func _spawn(at: Vector3) -> void:
	var i := _next
	_next = (_next + 1) % POOL
	_age[i] = 0.0
	_rings[i].global_position = at
	_rings[i].scale = Vector3(R0, 1.0, R0)
	(_rings[i].material_override as ShaderMaterial).set_shader_parameter("alpha", A0)
	_rings[i].visible = true
	spawned += 1
