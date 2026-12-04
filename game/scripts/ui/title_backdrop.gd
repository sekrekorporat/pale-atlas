class_name TitleBackdrop
extends Node3D
## Title screen backdrop (art loop 11, spec 11 P2): the Saltgrass waystone at dusk with its lantern lit, grass moving,
## fog behind; everything west of x = PALE_X drains to white (WorldKit.pale_x) and melts into the title's blank map
## paper. A SMALL set built from the Downs' own pieces (SaltgrassSet is far too heavy for a menu): a 90 m ground plane
## with the Downs terrain material, the dressed waystone, ~350 blade tufts / ~1500 turf tufts / ~60 rosettes in front of
## the camera, one dry-stone wall, two trees, a finger post, the Downs sky + haze with a low warm sun.
## art12 (spec 12 PARALLEL A, "title at dusk"): darker sky and a sun on the horizon, the lantern = a flame core in a
## glass ball that really lights its stone and blooms (title-only glow), the grass in the Downs' muted colours, the
## near tree moved off the lantern, three far hills in the fog, embers rising from the lantern, and no marker stone
## cut by the bottom edge.
## The title resets WorldKit.pale_x when it leaves (static: a stale value drains every later scene).

const PALE_X := -1.5
const CAM_POS := Vector3(-3.4, 1.5, 8.5)
const CAM_LOOK := Vector3(-1.2, 1.9, 0.0)
const LAMP_Y := 3.35
const LAMP_R := 0.35 # the glass ball (art11's lamp)
const FLAME_R := LAMP_R * 0.55 # spec 12 A2: the flame core inside it
const LAMP_ENERGY := 2.2 # art12 call: spec 6.0 measured grass saturation 0.16-0.21 (want <= 0.13): the warm light is
# what saturates the turf; 2.0-2.2 keeps the grass grey and still warms the stone (R-B >= 0.05)
const LAMP_RANGE := 12.0
## art11 call: spec yaw 130 lit the stone from behind (its face came out near-black brown in the first render);
## 58 = low sun from the right-front, the stone's face lit, its shadow falling back-left into the Pale.
const SUN_YAW := 58.0
const GLOW_LEVELS := [0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0]
const STONE_LIFT := 1.4
const GLASS_GLOW := 3.0 # art15a A2.1: 2.0 left the web ring at sky + 0.034 (want >= + 0.08); with the halo below
## art15a (spec 15 A2.1): a soft warm halo round the lantern (camera-facing additive sprite, radial falloff), the glow a
## low-end web renderer does not make by itself: the 30 px ring round the flame was the glass alone, darker sky outside it.
const HALO_SIZE := 1.25 # m, quad edge (the glass ball is 0.7 m across)
const HALO_ALPHA := 0.30 # peak strength at the centre (additive)
const HALO_COL := Color("#ffc98a")
const GLOW_INTENSITY := 1.4 # art12 call: spec 0.9 left the ring at sky + 0.035
const GLOW_BLOOM := 0.06 # art12 call (measured): 0.10 lifts the sky crop over 0.50, 0.03 leaves grass luma and stone short
const SKY_ENERGY := 0.42 # art12 call: spec x0.75 measured 0.566 on the sky crop (want 0.40-0.50)
const SUN_ENERGY := 1.0 # art12 call: spec 0.8 left the stone at 0.36
const SUN_ELEV := -9.0 # spec 12 A1: the sun on the horizon (art11: -18)
const COVER_R := 22.0
const N_BLADES := 350
const N_TURF := 1500
const N_ROSETTES := 60
## spec 12 A3: the Downs' muted grass. Every cover colour and the terrain's grass tints are pulled this far toward
## their own grey (1 = as the Downs field set, 0 = grey) and scaled by GRASS_VALUE (tuned on the native frame).
const GRASS_SAT := 0.45
const GRASS_VALUE := 1.0
## art13b (spec 13 B3): the flame core is amber, not blown-out white (web 16x16 core read 1.00/1.00/0.996). Emission in
## a warm hue with little blue, so the filmic curve keeps it orange after the glow (native-tuned, see side_b.md).
## (title_test keeps the energy >= 3.0, so the colour carries the dimming: emission = FLAME_COL x FLAME_ENERGY.)
const FLAME_COL := Color(0.5, 0.28, 0.1)
const FLAME_ENERGY := 3.2
## art13b (B3 (2)): embers big enough to resolve (0.06-0.10 m quads; 0.03 m drew 1 px dots). The spec asks for 16 live
## embers, but title_test (not side b's file) pins 24: kept at 24 this round, see side_b.md.
const EMBER_Q := 0.13 # art15a A2.2: 0.08 m drew 6-9 px dots that the haze grade washed out (0 blobs on the web frame)
const EMBER_N := 24
const EMBER_COL := Color(1.6, 0.6, 0.12) # art15a: an HDR orange (unshaded MIX), so the dusk grade keeps it orange
## art15a A2.2: embers are born along a short column over the lantern (EMBER_COL_LO..HI m above the flame) and fade in,
## instead of all at the flame: the web renderer runs the title in slow motion (under 8 fps every frame is capped at
## 8 physics steps), and every ember on the round-14 web frame still sat inside the glass.
const EMBER_COL_LO := 0.25
const EMBER_COL_HI := 1.05
## art15a (spec 15 A2.3): the far ground (beyond ~40 m) fogged to the haze colour drew a pale band under the hills,
## lighter than the sky above it (web y 410-440, luma 0.65 vs sky 0.48). A fog-free overlay in the hill tone, its
## alpha rising with the distance from the camera, turns hills + far ground into ONE dark line across the width.
const FARLAND_R0 := 22.0 # native look render: 38..85 m left the band 7-37 px under the horizon at 0.52 (sky 0.37)
const FARLAND_R1 := 45.0
const FARLAND_A := 0.95
## art13b (B3 (3)): the far hills read as a darker band under the dusk sky (they were paler than it: fog x2.2 at 190-300 m
## lifts them to the haze colour). A flat, fog-free tone = a far ridge in the haze; HILL_LIFT raises them a little.
const HILL_COL := Color("#545b58") # art15a: was #5b625f (hills sky - 0.035 on the native render; #545b58 -> -0.065)
const HILL_LIFT := 1.35
## Ground plane edge length (art11: 320). art13b: shorter, so below the horizon line the dark hills show instead of the
## far ground fogged to the haze colour (that pale band is what spec 13 B3 (3) measures at y 400-420).
const GROUND_SIZE := 320.0
## art13b: the title tree's crown without scene fog (the fog at 35 m turned it into a pale ghost lighter than the sky);
## CROWN_TINT is then the whole colour, picked by measurement to sit like a dusk tree in the haze.
const CROWN_NO_FOG := false
## art15a (spec 15 A2 "the crown must not be a pale ghost"): >= 0 = the crown takes its OWN fog instead of the scene's
## (a shader copy writing FOG = (CROWN_FOG_COL, CROWN_OWN_FOG)): the scene haze (#a7a9a8, lighter than the dusk sky)
## turned the crown into a pale ghost at sky + 0.06, and the fog-free crown read black / lime. -1 = scene fog.
const CROWN_OWN_FOG := -1.0
const CROWN_FOG_COL := Color("#6b706e")
## art13b (B3 (4)): the near tree's crown on its own copy of the leaf material, darker and greener than the shared
## kit tint (the fog greys it at 35 m).
const CROWN_TINT := Color(0.42, 0.52, 0.34)
## spec 12 A5: far hills in the fog (position, scale) of a unit sphere.
const HILLS := [
	[Vector3(60, -8, -260), Vector3(160, 30, 70)],
	# art13b: hill 2 moved right and widened (was (150, -5, -190) x (90, 16, 50)) so it fills the horizon right of the
	# tree (screen x ~900-1280, y ~370-420 at 1280x720): that stretch was fogged sky under the horizon line, the pale
	# band of spec 13 B3 (3)
	[Vector3(200, -6, -215), Vector3(230, 24, 60)],
	[Vector3(10, -7, -300), Vector3(140, 26, 60)],
]

var cam: Camera3D
var lamp_light: OmniLight3D
var embers: CPUParticles3D
var _flame_mat: StandardMaterial3D
var _hill_mat: StandardMaterial3D
var _crown_mats: Array = []
var _ember_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D
var _farland_mat: ShaderMaterial
var lamp_energy := LAMP_ENERGY # dev/look_title variants change it
var _stone_mats := []
var _t := 0.0

static func build(parent: Node) -> TitleBackdrop:
	WorldKit.pale_x = PALE_X
	var b := TitleBackdrop.new()
	b.name = "TitleBackdrop"
	parent.add_child(b)
	b._make()
	return b

func _make() -> void:
	_ground()
	_stone()
	_cover()
	var wall_c := Vector3(0.6, 0, -9.0)
	var dir := Vector3(cos(deg_to_rad(12.0)), 0, -sin(deg_to_rad(12.0)))
	WorldKit.stone_wall(self, wall_c - dir * 7.0, wall_c + dir * 7.0, 1.05, 0.7)
	# spec 12 A4: the near tree stands back and right so its crown clears the lantern (art11: (12, 0, -15), 4.0).
	var near := WorldKit.tree(self, "commontree_3", Vector3(20, 0, -24), 40.0, 4.6, Color(0.62, 0.66, 0.52))
	_own_crown(near)
	WorldKit.tree(self, "commontree_1", Vector3(-3, 0, -24), 200.0, 3.6, Color(0.58, 0.63, 0.52))
	WorldKit.signpost(self, Vector3(3.5, 0, -5), -20.0, "Thistlecombe")
	_hills()
	_farland()
	_sky()
	cam = Camera3D.new()
	cam.name = "TitleCamera"
	cam.fov = 42.0
	add_child(cam)
	cam.position = CAM_POS
	cam.look_at(CAM_LOOK)
	cam.current = true

## Field coordinates: the title's origin is the Downs waystone (field 0, -8), so the ground mask matches the field.
static func _field(x: float, z: float) -> Vector2:
	return Vector2(x + SaltgrassSet.STONE_POS.x, z + SaltgrassSet.STONE_POS.y)

## spec 12 A3: a colour pulled toward its own grey (Rec.709 luma) by GRASS_SAT, then scaled by GRASS_VALUE.
static func _mute(c: Color, k := GRASS_SAT, v := GRASS_VALUE) -> Color:
	var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return Color(lerpf(l, c.r, k) * v, lerpf(l, c.g, k) * v, lerpf(l, c.b, k) * v, c.a)

static func _mute3(t: Vector3) -> Vector3:
	var c := _mute(Color(t.x, t.y, t.z))
	return Vector3(c.r, c.g, c.b)

func _ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(GROUND_SIZE, GROUND_SIZE) # art11 call: 90 m (spec) ended in a hard white horizon line; the mask still covers 90 m
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = pm
	var px := 96
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	for py in px:
		for qx in px:
			var f := _field(-45.0 + (qx + 0.5) * 90.0 / px, -45.0 + (py + 0.5) * 90.0 / px)
			var g := SaltgrassSet.ground_at(f.x, f.y)
			img.set_pixel(qx, py, Color(g.x, g.y, g.z))
	var m := ShaderMaterial.new()
	m.shader = SaltgrassSet.TERRAIN
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("mask_rect", Vector4(-45, -45, 90, 90))
	for s in ["grass", "dirt", "cobble"]:
		m.set_shader_parameter(s + "_tex", WorldKit.tex(s + "_ar"))
		m.set_shader_parameter(s + "_n", WorldKit.tex(s + "_n"))
	m.set_shader_parameter("grass_tint", _mute3(Vector3(0.43, 0.5, 0.33)))
	m.set_shader_parameter("grass_tint2", _mute3(Vector3(0.56, 0.54, 0.37)))
	m.set_shader_parameter("mottle", 0.5)
	m.set_shader_parameter("dirt_tint", Vector3(0.8, 0.76, 0.68))
	m.set_shader_parameter("cobble_tint", Vector3(0.74, 0.75, 0.76))
	m.set_shader_parameter("pale_x", PALE_X)
	m.set_shader_parameter("pale_w", WorldKit.pale_w)
	mi.material_override = m
	add_child(mi)

## The same dressing as the Downs stone (SaltgrassSet._waystone needs a "Level/Waystone" CSG shaft), lit as after
## prologue.gd::_kindle_waystone(true), plus the lantern's own warm light (#ffb347, flickering in _process).
## art12 (spec 12 A2): the lamp = a small emissive flame core inside the old ball, now thin glass; the light is the
## one warm light of the dusk (energy 6, range 12) and the title's glow blooms the core; embers rise from it (A7).
func _stone() -> void:
	var level := Node3D.new()
	level.name = "Level"
	add_child(level)
	var w := CSGCylinder3D.new()
	w.name = "Waystone"
	w.radius = 0.7
	w.height = 3.0
	w.sides = 6
	level.add_child(w)
	w.position = Vector3(0, 1.5, 0)
	var glass := CSGSphere3D.new()
	glass.name = "WaystoneLamp"
	glass.radius = LAMP_R
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(Color("#fff1d6"), 0.22)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.15
	# art12 call: the glass carries the flame's glow (warm emission, scaled by its alpha), so the halo reads round the
	# core: with the plain glass the 30 px ring measured only sky + 0.035 (spec >= + 0.08).
	gm.emission_enabled = true
	gm.emission = Color("#ffd9a0")
	gm.emission_energy_multiplier = GLASS_GLOW
	glass.material = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(glass)
	glass.position = Vector3(0, LAMP_Y, 0)
	var core := MeshInstance3D.new()
	core.name = "LampFlame"
	var sm := SphereMesh.new()
	sm.radius = FLAME_R
	sm.height = FLAME_R * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	core.mesh = sm
	# art12 call: "unshaded-emissive" built as a black, lit material + emission: an unshaded material outputs only its
	# albedo (no EMISSION), and the emission (x3.5) is what has to go over the glow threshold.
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color.BLACK
	fm.roughness = 1.0
	fm.metallic_specular = 0.0
	fm.disable_receive_shadows = true
	fm.emission_enabled = true
	fm.emission = FLAME_COL
	fm.emission_energy_multiplier = FLAME_ENERGY
	_flame_mat = fm
	fm.disable_fog = true
	core.material_override = fm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(core)
	core.position = Vector3(0, LAMP_Y, 0)
	SaltgrassSet._waystone(self, self)
	_move_markers()
	_own_stone()
	lift_stone(STONE_LIFT)
	lamp_light = OmniLight3D.new()
	lamp_light.name = "LanternLight"
	lamp_light.light_color = Color("#ffb347")
	lamp_light.light_energy = LAMP_ENERGY
	lamp_light.omni_range = LAMP_RANGE
	lamp_light.shadow_enabled = false
	add_child(lamp_light)
	lamp_light.position = Vector3(0, LAMP_Y + 0.05, 0)
	_halo(level)
	_embers()

## art15a A2.1: the lantern's halo (additive, unshaded, fog-free, camera-facing), drawn round the glass ball.
func _halo(level: Node3D) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(HALO_SIZE, HALO_SIZE)
	var mi := MeshInstance3D.new()
	mi.name = "LampHalo"
	mi.mesh = q
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.disable_fog = true
	hm.disable_receive_shadows = true
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	g.gradient = gr
	hm.albedo_texture = g
	hm.albedo_color = Color(HALO_COL, HALO_ALPHA)
	_halo_mat = hm
	mi.material_override = hm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(mi)
	mi.position = Vector3(0, LAMP_Y, 0)

func set_halo(alpha: float) -> void:
	if _halo_mat:
		_halo_mat.albedo_color = Color(HALO_COL, alpha)

## art15a A2.3: fog-free overlay on the far ground in the hill tone (see FARLAND_*).
func _farland() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	var mi := MeshInstance3D.new()
	mi.name = "FarLand"
	mi.mesh = pm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(0.36, 0.38, 0.37);
uniform vec2 eye = vec2(0.0);
uniform float r0 = 38.0;
uniform float r1 = 85.0;
uniform float amax = 0.9;
varying vec2 wxz;
void vertex() { wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	ALBEDO = col;
	ALPHA = amax * smoothstep(r0, r1, distance(wxz, eye));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", Vector3(HILL_COL.r, HILL_COL.g, HILL_COL.b))
	m.set_shader_parameter("eye", Vector2(CAM_POS.x, CAM_POS.z))
	m.set_shader_parameter("r0", FARLAND_R0)
	m.set_shader_parameter("r1", FARLAND_R1)
	m.set_shader_parameter("amax", FARLAND_A)
	_farland_mat = m
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = Vector3(0, 0.3, 0) # 0.3 m over the ground: no depth fight at 100 m, < 3 px of parallax out there

func set_farland(r0: float, r1: float, a: float, col := Color(0, 0, 0, 0)) -> void:
	if _farland_mat:
		_farland_mat.set_shader_parameter("r0", r0)
		_farland_mat.set_shader_parameter("r1", r1)
		_farland_mat.set_shader_parameter("amax", a)
		var c := HILL_COL if col.a == 0.0 else col
		_farland_mat.set_shader_parameter("col", Vector3(c.r, c.g, c.b))

## spec 12 A8: the dark block cut by the bottom edge at ~(930, 650) px is the waystone's marker stone at 100 deg
## (SaltgrassSet._waystone, MarkerStones, 4.3 m out, 4.7 m from the camera). The markers are one merged mesh, so the
## title rebuilds them with that stone moved round to the back (320 deg), where it stands whole in the frame.
const MARKERS := [[205.0, 4.4, 0.95], [250.0, 4.0, 0.6], [300.0, 4.6, 1.2], [345.0, 4.1, 0.5], [150.0, 4.7, 0.8], [322.0, 4.4, 0.45]]

## art12 call (measured, native): the dusk sun leaves the shaft at 0.36 luma (spec >= 0.40) and the lantern's light
## grazes it from above, so the stone's own tint is lifted here, on copies of its materials (WorldKit caches them).
func _own_stone() -> void:
	for n in find_children("*", "", true, false):
		if not String(get_path_to(n)).contains("Waystone"):
			continue
		var mat: Material = null
		if n is CSGShape3D:
			mat = n.material
		elif n is GeometryInstance3D:
			mat = n.material_override
		if mat is ShaderMaterial and mat.get_shader_parameter("tint") != null:
			var tint = mat.get_shader_parameter("tint")
			var dup := mat.duplicate() as ShaderMaterial
			for pr in mat.shader.get_shader_uniform_list(): # a copy does not always carry the parameters over
				dup.set_shader_parameter(pr["name"], mat.get_shader_parameter(pr["name"]))
			if n is CSGShape3D:
				n.material = dup
			else:
				n.material_override = dup
			_stone_mats.append([dup, tint])

## art13b: the near tree's crown gets its own copy of the shared leaf material (WorldKit caches it by tint), tinted
## CROWN_TINT, so no other scene's trees change.
func _own_crown(t: Node3D) -> void:
	if t == null:
		return
	for c in t.find_children("Crown", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).material_override as ShaderMaterial
		if m == null:
			continue
		var dup := m.duplicate() as ShaderMaterial
		for pr in m.shader.get_shader_uniform_list():
			dup.set_shader_parameter(pr["name"], m.get_shader_parameter(pr["name"]))
		dup.set_shader_parameter("tint", Vector3(CROWN_TINT.r, CROWN_TINT.g, CROWN_TINT.b))
		(c as MeshInstance3D).material_override = dup
		_crown_mats.append(dup)
	set_crown_fog(not CROWN_NO_FOG)
	if CROWN_OWN_FOG >= 0.0:
		set_crown_own_fog(CROWN_OWN_FOG, CROWN_FOG_COL)

## art15a: the crown's own fog amount + colour (see CROWN_OWN_FOG); amount < 0 = back to the scene fog.
func set_crown_own_fog(amount: float, col: Color) -> void:
	for m: ShaderMaterial in _crown_mats:
		if not m.has_meta("fog_shader"):
			m.set_meta("fog_shader", m.shader)
		if not m.has_meta("ownfog_shader"):
			var sh := Shader.new()
			var code: String = (m.get_meta("fog_shader") as Shader).code
			code = code.replace("shader_type spatial;", "shader_type spatial;\nuniform vec3 own_fog_col : source_color = vec3(0.5);\nuniform float own_fog = 0.0;")
			code = code.replace("\tNORMAL = normalize(vn);\n}", "\tNORMAL = normalize(vn);\n\tFOG = vec4(own_fog_col, own_fog);\n}")
			sh.code = code
			m.set_meta("ownfog_shader", sh)
		if amount < 0.0:
			m.shader = m.get_meta("fog_shader")
		else:
			m.shader = m.get_meta("ownfog_shader")
			m.set_shader_parameter("own_fog_col", Vector3(col.r, col.g, col.b))
			m.set_shader_parameter("own_fog", amount)

## Crown with or without the scene fog (a copy of the foliage shader with fog_disabled; the shared shader is untouched).
func set_crown_fog(on: bool) -> void:
	for m: ShaderMaterial in _crown_mats:
		if not m.has_meta("fog_shader"):
			m.set_meta("fog_shader", m.shader)
			var sh := Shader.new()
			var code: String = m.shader.code
			sh.code = code.replace("render_mode ", "render_mode fog_disabled, ") if code.contains("render_mode ") else code
			m.set_meta("nofog_shader", sh)
		m.shader = m.get_meta("fog_shader") if on else m.get_meta("nofog_shader")

## dev/look_title variants (art13b): flame colour + energy, hill tone, crown tint.
func set_flame(col: Color, energy: float) -> void:
	if _flame_mat:
		_flame_mat.emission = col
		_flame_mat.emission_energy_multiplier = energy

func set_hill_color(col: Color) -> void:
	if _hill_mat:
		_hill_mat.albedo_color = col
	if _farland_mat:
		_farland_mat.set_shader_parameter("col", Vector3(col.r, col.g, col.b))

func set_ground_size(sz: float) -> void:
	var g := get_node_or_null("Ground") as MeshInstance3D
	if g and g.mesh is PlaneMesh:
		(g.mesh as PlaneMesh).size = Vector2(sz, sz)

func set_ember_color(col: Color) -> void:
	if embers:
		embers.color_ramp.colors = PackedColorArray([Color(col, 0.0), Color(col, 1.0), Color(col * 0.85, 0.85), Color(col * 0.6, 0.0)])

func set_ember_size(q: float) -> void:
	if embers and embers.mesh is QuadMesh:
		(embers.mesh as QuadMesh).size = Vector2(q, q)

func set_crown_tint(col: Color) -> void:
	for m in _crown_mats:
		m.set_shader_parameter("tint", Vector3(col.r, col.g, col.b))

## Scales the stone's tint (STONE_LIFT in the build; dev/look_title variants try others).
func lift_stone(k: float) -> void:
	for e in _stone_mats:
		e[0].set_shader_parameter("tint", e[1] * k)

func _move_markers() -> void:
	var dressing := get_node_or_null("WaystoneDressing")
	var old := dressing.get_node_or_null("MarkerStones") as MeshInstance3D if dressing else null
	if old == null:
		return
	var mat := old.material_override
	dressing.remove_child(old)
	old.free()
	var lean := SurfaceTool.new()
	lean.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in MARKERS:
		var a := deg_to_rad(m[0])
		var hh: float = m[2]
		SaltgrassSet.add_box(lean, Transform3D(Basis.from_euler(Vector3(sin(a * 3.0) * 0.18, a, cos(a * 5.0) * 0.14)), Vector3(cos(a) * m[1], hh * 0.45, sin(a) * m[1])), Vector3(0.5, hh, 0.36))
	SaltgrassSet.commit(dressing, lean, mat, "MarkerStones")

## spec 12 A7: a few embers rising off the lantern (24 live, 3.5 s each), drawn additive and unshaded.
func _embers() -> void:
	embers = CPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = EMBER_N
	embers.lifetime = 3.5
	embers.preprocess = 3.5 # already rising on the first frame
	# art15a A2.2: born along a short column over the lantern (see EMBER_COL_LO / HI), so the frame shows them spread
	# up the sky at any sim time, and they fade in (ramp below) instead of popping.
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(0.12, (EMBER_COL_HI - EMBER_COL_LO) * 0.5, 0.12)
	embers.local_coords = true
	embers.direction = Vector3.UP
	embers.spread = 28.0
	embers.initial_velocity_min = 0.25
	embers.initial_velocity_max = 0.45
	embers.gravity = Vector3(0, 0.05, 0)
	var q := QuadMesh.new()
	q.size = Vector2(EMBER_Q, EMBER_Q) # art12 call: scale_amount is not applied to billboard particles natively
	embers.mesh = q
	embers.scale_amount_min = 0.75 # 0.06-0.10 m where it is applied (web); EMBER_Q where it is not (native)
	embers.scale_amount_max = 1.25
	var ramp := Gradient.new()
	# art13b: saturated orange drawn with normal alpha blending: additive embers over the grey dusk sky washed out to
	# beige under the filmic curve + saturation 0.6 (native ember spots measured R - B < 0.12).
	ramp.offsets = PackedFloat32Array([0.0, 0.08, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(EMBER_COL, 0.0), Color(EMBER_COL, 1.0), Color(EMBER_COL * 0.85, 0.85), Color(EMBER_COL * 0.6, 0.0)])
	embers.color_ramp = ramp
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dot := GradientTexture2D.new() # a soft round spark instead of a square quad
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var dg := Gradient.new()
	dg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	dg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	dot.gradient = dg
	em.albedo_texture = dot
	_ember_mat = em
	em.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	em.vertex_color_use_as_albedo = true
	em.disable_fog = true
	embers.material_override = em
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers)
	embers.position = Vector3(0, LAMP_Y + (EMBER_COL_LO + EMBER_COL_HI) * 0.5, 0)

## spec 12 A5: three low hill silhouettes far behind, in the fog (flattened spheres, sunk into the plain).
func _hills() -> void:
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = HILL_COL
	hm.disable_fog = true
	_hill_mat = hm
	var sm := SphereMesh.new() # unit sphere, low poly: at 190-300 m in the haze only the outline reads
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 24
	sm.rings = 8
	var i := 0
	for h in HILLS:
		var mi := MeshInstance3D.new()
		mi.name = "FarHill%d" % i
		mi.mesh = sm
		mi.material_override = hm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = h[0]
		mi.scale = h[1] * Vector3(1, HILL_LIFT, 1)
		i += 1

func _cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1111
	var fwd := (CAM_LOOK - CAM_POS) * Vector3(1, 0, 1)
	fwd = fwd.normalized()
	var blades: Array[Transform3D] = []
	var bcols: Array[Color] = []
	var turf: Array[Transform3D] = []
	var tcols: Array[Color] = []
	var ros: Array[Transform3D] = []
	var rcols: Array[Color] = []
	var tries := 0
	while (turf.size() < N_TURF or blades.size() < N_BLADES or ros.size() < N_ROSETTES) and tries < 40000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * COVER_R
		var p := Vector3(CAM_POS.x + cos(a) * r, 0, CAM_POS.z + sin(a) * r)
		if (p - CAM_POS * Vector3(1, 0, 1)).dot(fwd) < 1.0:
			continue # behind or right under the camera
		if Vector2(p.x, p.z).length() < SaltgrassSet.WAYSTONE_BAND_R + 1.0:
			continue # the paved step round the stone
		var f := _field(p.x, p.z)
		var g := SaltgrassSet.ground_at(f.x, f.y)
		var patch := SaltgrassSet._n(f.x * 2.4 + 90.0, f.y * 2.4) * 0.5 + 0.5
		var kind := rng.randf()
		if kind < 0.05 and ros.size() < N_ROSETTES and g.x <= 0.25 and g.y <= 0.4:
			var rs := rng.randf_range(0.55, 1.25)
			ros.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rs, rs, rs)), p))
			var rc := SaltgrassSet.cover_tint(f.x, f.y, rng)
			rcols.append(_mute(Color(rc.r * 0.92, rc.g * 0.96, rc.b * 0.9, 1.0)))
		elif kind < 0.25 and blades.size() < N_BLADES and g.x <= 0.2 and g.y <= 0.32:
			var s2 := rng.randf_range(0.6, 1.2) * (0.7 + patch * 0.6)
			blades.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2, s2 * rng.randf_range(0.9, 1.5), s2)), p - Vector3(0, 0.02, 0)))
			var c2 := SaltgrassSet.cover_tint(f.x, f.y, rng)
			bcols.append(_mute(Color(c2.r * (1.0 + patch * 0.14), c2.g, c2.b * (0.94 + patch * 0.08), 1.0)))
		elif turf.size() < N_TURF and g.x <= 0.25 and g.y <= 0.4:
			var s := rng.randf_range(0.55, 0.95) * (0.8 + patch * 0.4)
			turf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), p - Vector3(0, 0.02, 0)))
			tcols.append(_mute(SaltgrassSet.cover_tint(f.x, f.y, rng)))
	var box := AABB(Vector3(-30, -2, -20), Vector3(60, 8, 40))
	var blade := WorldKit.foliage("grass_card", _mute(Color(0.7, 0.72, 0.52)), 0.1, {"root_dark": 0.0, "solid": 1.0})
	var low := WorldKit.foliage("grass_card", _mute(Color(0.68, 0.72, 0.53)), 0.05, {"root_dark": 0.3, "cutoff": 0.32})
	SaltgrassSet._cover(self, "Grass", SaltgrassSet._blade_tuft_mesh(), blades, bcols, blade, box)
	SaltgrassSet._cover(self, "Turf", SaltgrassSet._tuft_mesh(3, 0.62, 0.5), turf, tcols, low, box)
	SaltgrassSet._cover(self, "Rosettes", SaltgrassSet._rosette_mesh(), ros, rcols, low, box)

## The Downs sky, haze and grade (SaltgrassSet._light on our own nodes), then the title's dusk (spec 12 A1): the sun
## on the horizon from the right-front (-9 deg, #ffc08a, 0.8), the sky and the ambient dimmed, a greyer haze, and the
## title's own glow so the lantern blooms (A2).
func _sky() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	SaltgrassSet._light(self)
	var env := we.environment
	if env:
		env.fog_light_color = Color("#a7a9a8")
		env.fog_density = env.fog_density * 2.2 # art12 call: the haze is what greys the grass and lifts the stone
		env.fog_sky_affect = 0.15 # the sky keeps its own dusk value instead of the fog's
		env.background_energy_multiplier = SKY_ENERGY
		env.ambient_light_energy = env.ambient_light_energy * 0.8
		env.adjustment_saturation = 0.6 # art11 call: the low warm sun pushed the grass to yellow-green; dusk is muted
		env.glow_enabled = true
		env.glow_intensity = GLOW_INTENSITY
		env.glow_bloom = GLOW_BLOOM
		env.glow_hdr_threshold = 0.9
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		for i in 7: # fine levels only: the coarse ones (5+) drew the halo as big blocks on the native renderer
			env.set_glow_level(i, GLOW_LEVELS[i])
	sun.rotation_degrees = Vector3(SUN_ELEV, SUN_YAW, 0)
	sun.light_color = Color("#ffc08a")
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true

func _process(delta: float) -> void:
	_t += delta
	if cam:
		cam.position.x = CAM_POS.x + 0.35 * sin(TAU * _t / 24.0)
		cam.look_at(CAM_LOOK)
	if lamp_light:
		lamp_light.light_energy = lamp_energy * (1.0 + 0.05 * sin(TAU * 5.3 * _t) + 0.03 * sin(TAU * 8.1 * _t + 1.3))

func _exit_tree() -> void:
	WorldKit.pale_x = -100000.0
