## The Drowned Belfry (SPEC S3/S4, docs/STORY.md "Dungeon" + "Boss"). Greybox built in code, like Thistlecombe.
## - Flooded nave + vestry under one TOP CameraZone (second camera-mode switch). Water to the knees (art17: no pews, a clean floor).
## - Brazier puzzle: three braziers with I / II / III cut into their plinths. Light them (F, the lantern) in that
##   order and the water drains and the stair gate drops; a wrong one hisses and puts them all out.
## - Lore find: the courier's satchel (N.H.) in the vestry, reachable once the water is down.
## - Bell chamber (orbit camera, broken roof): entering wakes the Cantor (scripts/enemies/choir_moth.gd; the Choir Moth until art09).
##   Phase 3 drops the floor: everyone falls into the shaft below, a SIDE CameraZone lane over the flooded nave.
## - Death: the Cantor's lines drift up through the roof; Mirela's line; chapter-end card (F → Thistlecombe).
## Flags: belfry_water_low, belfry_satchel, belfry_moth_down, chapter1_done, mirela_joined.
extends Node3D

signal puzzle_solved
signal chapter_ended

const ENTRANCE := Vector3(0, 1, 1.5)
const CHAMBER := Vector3(0, 0, -33)
const CHAMBER_Z := -24.0
const LANE := Vector3(0, -14, -33)
const EXIT_Z := 3.6
const USE_RANGE := 2.4
## Plinth marks, in the order the braziers must be lit (index = order).
const BRAZIERS := [Vector3(5.5, 0, -15), Vector3(-5.5, 0, -4), Vector3(-5.5, 0, -15)]
const MARKS := ["I", "II", "III"]
const SATCHEL_POS := Vector3(11, 0, -9)

const LINES := {
	"enter": [
		["Teo", "Water to the knees. Cold, and very still."],
		["Teo", "Three braziers. Someone cut marks into the stone. One, two, three."],
	],
	"wrong": [["Teo", "The water hissed and took all of them. In order, then."]],
	"drained": [["Teo", "The water's going down. Like something pulled a plug in the floor."]],
	"satchel_wet": [["Teo", "Something under the water in there. Leather. I'll need the water lower."]],
	"satchel": [
		["Teo", "A courier's satchel. Older than me. Older than Mirela's floor, maybe."],
		["Teo", "Initials on the flap. N. H."],
		["Teo", "A letter inside, addressed to \"A.\""],
		["Letter", "\"...the stones are warm when they shouldn't be. I've stopped counting villages. If the light is the thing that's hungry, then—\""],
		["Teo", "Then what?"],
	],
	"boss": [["Teo", "...It's drawing itself. Every eye on that stole is looking at the lantern."]],
	"phase2": [["The Cantor", "Again. From the top. The water keeps time."]],
	"baton": [["Teo", "His baton. Real wood. Not one line of it drawn."]],
	"down": [
		["Teo", "Its lines aren't fading. They're drifting. Out through the roof. Toward the white."],
		["Mirela", "...Write that down."],
		["Mirela", "No. Don't."],
	],
}

## Tests turn these off (no smudges, no scene changes).
var spawn_enemies := true
var travel_enabled := true

var player: Player
var braziers: Array[Dictionary] = []
var next_brazier := 0
var water: MeshInstance3D
var gate: CSGBox3D
var satchel: Node3D
var chamber: Node3D
var moth: ChoirMoth
var boss_started := false
var _auto_lock := false # art05: the boss intro puts the lock-on on the Moth once the orbit camera is back
var collapsed := false
var prompt: Label
var end_card: CanvasLayer
var card_texts: Array = [] # art25 P0.4: the card's lines as shown (tests)
var _said := {}
var _flash: ColorRect
var _teo_key: OmniLight3D
const STAIR_NEAR := 2.0     # art12 P3a: stair-head walls thin to 0.6 while the camera is this close to their box
const NEAR_FADE_R := 3.0    # art13 P3: during the fight EVERY cam_fade node thins to 0.6 within this of the camera (the
                            # west stair tower filled the left third of the round-12 fight.png)
const TEO_KEY_POS := Vector3(0, 1.5, 0.5)
const TEO_KEY_ENERGY := 2.0 # art14 P3a = QA13-05 (was 1.3: body 0.16–0.19 on a 0.33 deck; more light lifts the deck too)
## art14 P3a (QA13-05): the lever that lifts only Teo is his near-black jacket (`teo_jacket` linear 0.025/0.036/0.059):
## x2.5 in the boss fight only (a copy of the material, the original comes back after). QA's native frames: jacket x2 +
## key 2.0 = body 0.207–0.234 on a 0.33–0.35 deck ring; x2.5 aims at 0.22–0.25 (separation >= 0.10).
## art16 P3: Teo's rim in the boss fight = an omni on his sky side (BelfrySet.boss_sky_dir(): the tear of light) that
## lights ONLY render layer TEO_RIM_LAYER, which his meshes join for the fight (the deck never sees it). Energy 3.0 /
## range 2.8 left the jacket 0.238 on a 0.244-0.273 deck (native stage16 frame at 9.2 s); 6.0 / 3.2 = jacket 0.281,
## B-R +0.036, deck moved <= 0.010 (iter_16 dev.md P3).
const TEO_RIM_LAYER := 20
const TEO_RIM_ENERGY := 6.0
const TEO_RIM_DIST := 1.5
const TEO_RIM_RANGE := 3.2
const TEO_RIM_COLOR := Color(0.80, 0.88, 1.0)
var _teo_rim: OmniLight3D
## art17 P4 (spec 17 MAIN P4): web boss/fight.png read jacket 0.244 on a 0.279 deck (brief: body >= deck + 0.05). A low
## fill on the camera side of Teo, on TEO_RIM_LAYER only (the deck never sees it), kept 1.2 m from him toward the view
## camera and 0.5 m up every frame, so the side the camera sees is the side it lifts.
## Native A/B (dev/look_beat, Teo at (1.5, 1, -27), 12:06): fill 0 -> jacket 0.174 / deck 0.314, fill 1.4 -> jacket
## 0.264 / deck 0.317 (+0.030 linear per 1.4). Jacket >= deck + 0.05 on the web (web/native ~0.88) needs ~+0.09 linear
## more: 4.2, extrapolated; check on the web boss/fight.png.
const TEO_FILL_ENERGY := 4.2
const TEO_FILL_RANGE := 2.6
const TEO_FILL_DIST := 1.2
var _teo_fill: OmniLight3D
var _rim_meshes: Array = [] # [MeshInstance3D, old layers]
## No extra rim light: QA 13 v3.2 (QA13-05, rendered native frames) measured the spec's camera-yaw rim at
## (-0.6, 2.2, -1.4) as reaching nothing (CamYaw is already 1.6 m up, so it hung 3.3 m from Teo with range 3.5;
## frames identical to the third decimal) and the boss sun already rims his shoulders. Key 2.0 + jacket x2.5 = QA's
## variant l, the one rig that passed P3a: body 0.255 / 0.240 / 0.219.
var _jacket_mats: Array = [] # [MeshInstance3D, surface, original material]

func _ready() -> void:
	_build_world()
	_build_ui()
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player") as Player
	if is_inside_tree() and get_tree().current_scene == get_parent():
		Save.enter_area(Save.BELFRY)
	if player:
		player.global_position = ENTRANCE
		player.spawn_point = ENTRANCE
	Save.set_flag("belfry_reached") # art24 P2.1 (QA23-03): the Downs' arena is behind him (FieldPacks.arena_done)
	if Save.flag("belfry_water_low"):
		_drain(true)
	if Save.flag("belfry_moth_down"):
		# art19 P1i (replaces the art17 QA16-05 card on load): a save made between the Cantor's death and the card
		# loads into the drained nave with the stair plugged and the south door lit (goal: the south door), no card;
		# after the card (chapter1_done) the chamber stays fallen and Teo starts at the entrance as before.
		_apply_way_out()
		if not Save.flag("cantor_baton"): # art26 P1b.2: not taken = it lies in the nave on the way out (the shaft is plugged)
			_spawn_baton(0.0, true)
		if not Save.flag("chapter1_done"):
			Save.set_flag("belfry_way_out")
			if player:
				_place_in_nave(false)
	if Arena._qa_flag("wayout") and player:
		_qa_wayout_start()
	if (Arena._qa_flag("moth") or Arena._qa_flag("boss")) and player: # ?qa=boss (art09) = old ?qa=moth
		_drain(true)
		player.global_position = Vector3(0, 1, -22)
	_qa_drain_poll = OS.has_feature("web") and Arena._qa_flag("belfry")
	if spawn_enemies and not Save.flag("belfry_water_low"):
		for p in [Vector3(1.5, 0.2, -9), Vector3(-2.5, 0.2, -16)]:
			var s := Smudge.new()
			# art17 P1g: fewer shots per volley in the top-down room (spiral 16, ring 8, <= 16 in the air per Smudge)
			s.spiral_tick_s = SMUDGE_SPIRAL_TICK
			s.ring_count = SMUDGE_RING
			s.max_live_shots = SMUDGE_MAX_SHOTS
			add_child(s)
			s.global_position = p
	_area_card("The Drowned Belfry")
	if not Save.flag("belfry_water_low"):
		say("enter")

# ---------- world ----------
func _mat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = 1.0
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _box(parent: Node, pos: Vector3, size: Vector3, c: Color, collide := true) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = size
	b.position = pos
	b.use_collision = collide
	# World B set: every box keeps its collider and gets a real surface (stone, flagstones, timber).
	var kind := "wood"
	if c == STONE or c == DARK_STONE:
		kind = "wall"
		if size.y <= 1.01 and minf(size.x, size.z) >= 3.0:
			kind = "floor" if c == DARK_STONE else "deck"
	b.material = BelfrySet.surface(kind, pos.y < -5.0)
	parent.add_child(b)
	return b

const STONE := Color(0.42, 0.41, 0.4)
const DARK_STONE := Color(0.3, 0.3, 0.31)

func _build_world() -> void:
	# Nave (x -8..8, z 2..-20) + vestry (x 8..14, z -6..-12).
	_box(self, Vector3(0, -0.5, -9), Vector3(16, 1, 22), DARK_STONE)
	_box(self, Vector3(11, -0.5, -9), Vector3(6, 1, 6), DARK_STONE)
	_box(self, Vector3(-8.3, 2, -9), Vector3(0.6, 4, 22), STONE)
	_box(self, Vector3(8.3, 2, -2.5), Vector3(0.6, 4, 9), STONE)     # east wall, south of the vestry door
	_box(self, Vector3(8.3, 2, -16), Vector3(0.6, 4, 8), STONE)      # east wall, north of it
	_box(self, Vector3(11, 2, -5.7), Vector3(6, 4, 0.6), STONE)      # vestry walls
	_box(self, Vector3(11, 2, -12.3), Vector3(6, 4, 0.6), STONE)
	_box(self, Vector3(14.3, 2, -9), Vector3(0.6, 4, 7.2), STONE)
	# art15 P2.1: with the TOP camera at 8.5 m (was 15) the 4 m south wall stands between it and Teo within ~2.9 m
	# of the wall (top_wall_s.png: 0 % of him showed). Both halves join the nave's TOP fade (group nave_pier:
	# update_nave_fade screen-doors them to 0.8 only while they cross camera -> Teo; colliders stay).
	for sx in [-5.0, 5.0]:
		var sw := _box(self, Vector3(sx, 2, 2.3), Vector3(6, 4, 0.6), STONE)  # south wall, entrance gap x -2..2
		sw.name = "SouthWall%s" % ("W" if sx < 0.0 else "E")
		sw.add_to_group("nave_pier")
		sw.add_to_group("cam_fade")
	# art27a A2.1 (QA26-02): the paving outside the south door had no collider, so after the Cantor Teo fell through the
	# world while the chapter card faded in (y 0.37 -> -27.8 in 2.4 s, the camera after him). A floor flush with the
	# nave's (top y 0; x -6..6, z 2..13 = the whole apron the door light lies on): "one step outside" stands on stone.
	var apron := StaticBody3D.new()
	apron.name = "OutsideFloor"
	var apron_cs := CollisionShape3D.new()
	var apron_box := BoxShape3D.new()
	apron_box.size = Vector3(12, 1, 11)
	apron_cs.shape = apron_box
	apron.add_child(apron_cs)
	apron.position = Vector3(0, -0.5, 7.5)
	add_child(apron)
	# art11 (spec 11 P4b): the walls round the stair head join the boss-fight camera fade (group cam_fade).
	# art12 (spec 12 P3a): they also thin to 0.6 while the camera is within 2.0 m of them (meta near_fade).
	_stair_wall(_box(self, Vector3(-4.75, 2, -20.3), Vector3(6.5, 4, 0.6), STONE)) # north wall, stair gap x -1.5..1.5
	_stair_wall(_box(self, Vector3(4.75, 2, -20.3), Vector3(6.5, 4, 0.6), STONE))
	gate = _box(self, Vector3(0, 1.5, -20.3), Vector3(3, 3, 0.4), Color(0.25, 0.22, 0.2))
	# Stair passage up to the bell chamber.
	_box(self, Vector3(0, -0.5, -22), Vector3(3, 1, 4), DARK_STONE)
	for sx in [-1.8, 1.8]: # art14 P2 (QA13-02): kept, so the fight can take them off the camera arm
		var sw := _box(self, Vector3(sx, 1.5, -22), Vector3(0.6, 3, 4), STONE)
		_stair_wall(sw)
		_stair_side.append(sw)
	# Water (knee height).
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(22, 22)
	water.mesh = pm
	water.material_override = BelfrySet.water()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(3, 0.55, -9)
	add_child(water)
	# art17 P1e (spec 17 point 5, msg 37243): the six floating pews are gone; a top-down room keeps its floor clean.
	# TOP camera over the nave and vestry.
	var zone := CameraZone.new()
	zone.mode = CameraZone.Mode.TOP
	zone.size = Vector3(23, 6, 22)
	# art15 P2.1 (belfry_notes.png 1): the camera half as far away (15 -> 8.5 m up, 6 m back: pitch ~55°, 10.4 m),
	# so Teo is a small figure (>= 44 px at 720p) and not a dot. Real game: 5.5–7 % of the frame (automata GUIDE §1).
	zone.top_height = TOP_HEIGHT
	zone.top_back = TOP_BACK
	# art17 P1a/P1b (spec 17 MAIN P1, msg 37243 point 1): pitch 80 deg (8.5 up, 1.5 back) and the frame does not chase
	# Teo: focus x fixed on the nave's centre line (equal dark margins), the vestry's at x 8 (smoothstep over x 6.5..9),
	# focus z clamped so the top edge stops at the north wall and Teo at the south door stays well inside the frame.
	zone.top_fix_x = true
	zone.top_x_a = TOP_FOCUS_X_NAVE
	zone.top_x_b = TOP_FOCUS_X_VESTRY
	zone.top_x_edge = TOP_FOCUS_X_EDGE
	zone.top_clamp_z = true
	zone.top_z_range = TOP_FOCUS_Z
	zone.show_floor = false
	zone.qa_name = "belfry_top"
	zone.position = Vector3(3, 0, -9)
	add_child(zone)
	_top_zone = zone
	_build_wet_look()
	for i in BRAZIERS.size():
		_make_brazier(i)
	_make_satchel()
	_build_chamber()
	_build_shaft()
	BelfrySet.dress(self)
	# art12 (spec 12 P2): every solid that may stand between the boss-fight camera and the Cantor / Teo gets its
	# CamFade copy now (piers, tower corners, stair-head walls, roof posts and beam: group cam_fade).
	for n in get_tree().get_nodes_in_group("cam_fade"):
		if n is GeometryInstance3D and is_ancestor_of(n):
			CamFade.register(n as GeometryInstance3D)

const TOP_HEIGHT := 8.5
const TOP_BACK := 1.5 # art17 P1a: 6.0 -> 1.5 = pitch 80 deg (QA 16 v1 table: Teo ~39 px, floor ~74 % of the width)
const TOP_FOCUS_X_NAVE := 0.0
const TOP_FOCUS_X_VESTRY := 8.0
const TOP_FOCUS_X_EDGE := Vector2(6.5, 9.0)
const TOP_FOCUS_Z := Vector2(-16.5, -1.35)
const SMUDGE_SPIRAL_TICK := 0.20 # 2 arms x 1.6 s / 0.2 s = 16 shots per spiral (was 0.09 = 36)
const SMUDGE_RING := 8
const SMUDGE_MAX_SHOTS := 16
## The nave's wet floor rect on XZ (the water plane: x -8..14, z -20..2).
const WET_RECT := Rect2(-8, -20, 22, 22)
## art17 P1d (spec 17): the TOP fill that lit the wall faces (round 15 P2.5) is gone: in the top-down room the walls are
## the dark frame (side A, TopRoom) and the light is one pool down the nave's centre line.
var wade_rings: WadeRings
var top_vignette: TopVignette

## art15 P2.3–P2.5: wade rings on the flood, a darker band along the inner walls, the TOP-only vignette (art17: no fill light).
func _build_wet_look() -> void:
	wade_rings = WadeRings.new()
	wade_rings.name = "WadeRings"
	wade_rings.water = water
	wade_rings.rect = WET_RECT
	wade_rings.dry_y = 0.0
	add_child(wade_rings)
	# P2.4: a 0.4 m strip at x0.80 on the water along the four inner walls (children of the water: they drain with it).
	var band := StandardMaterial3D.new()
	band.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	band.albedo_color = Color(0, 0, 0, 0.2)
	band.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	band.disable_fog = true
	band.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	band.render_priority = 1
	# water at (3, 0.55, -9), 22 x 22: nave inner faces x -8 / +8, z +2 / -20 -> local x -11 / +5, z +11 / -11
	for q in [[Vector3(-10.8, 0.01, 0), Vector2(0.4, 22)], [Vector3(4.8, 0.01, 0), Vector2(0.4, 22)],
			[Vector3(-3, 0.01, 10.8), Vector2(16, 0.4)], [Vector3(-3, 0.01, -10.8), Vector2(16, 0.4)]]:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = q[1]
		mi.mesh = pm
		mi.material_override = band
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = q[0]
		mi.name = "WallBand"
		water.add_child(mi)
	top_vignette = TopVignette.new()
	top_vignette.name = "TopVignette"
	add_child(top_vignette)

func _stair_wall(b: CSGBox3D) -> void:
	b.add_to_group("cam_fade")
	b.set_meta("near_fade", STAIR_NEAR)

func _make_brazier(order: int) -> void:
	var root := Node3D.new()
	root.position = BRAZIERS[order]
	add_child(root)
	_box(root, Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8), STONE)
	var bowl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.3
	cm.height = 0.3
	bowl.mesh = cm
	bowl.material_override = WorldKit.metal(Color(0.2, 0.19, 0.18))
	bowl.position = Vector3(0, 1.15, 0)
	root.add_child(bowl)
	var mark := Label3D.new()
	mark.text = MARKS[order]
	mark.font_size = 120
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED # readable from the top-down camera
	mark.outline_size = 18
	mark.modulate = Color(0.93, 0.9, 0.82)
	mark.position = Vector3(0, 2.2, 0)
	root.add_child(mark)
	var flame := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.7
	flame.mesh = sm
	flame.material_override = Fx.unshaded(Color(1.0, 0.72, 0.35), 3.0)
	flame.position = Vector3(0, 1.55, 0)
	flame.visible = false
	root.add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.7, 0.35)
	light.omni_range = 6.0
	light.light_energy = 1.4
	light.position = Vector3(0, 1.8, 0)
	light.visible = false
	root.add_child(light)
	braziers.append({"node": root, "flame": flame, "light": light, "lit": false})

func _make_satchel() -> void:
	satchel = Node3D.new()
	satchel.position = SATCHEL_POS
	add_child(satchel)
	var bag := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.35, 0.5)
	bag.mesh = bm
	bag.material_override = _mat(Color(0.42, 0.27, 0.15))
	bag.position = Vector3(0, 0.18, 0)
	satchel.add_child(bag)
	var strap := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.38
	tm.outer_radius = 0.44
	strap.mesh = tm
	strap.material_override = _mat(Color(0.3, 0.2, 0.12))
	strap.rotation_degrees = Vector3(90, 0, 0)
	strap.position = Vector3(0, 0.3, 0)
	satchel.add_child(strap)
	if Save.flag("belfry_satchel"):
		satchel.visible = false

func _build_chamber() -> void:
	chamber = Node3D.new()
	add_child(chamber)
	_box(chamber, CHAMBER + Vector3(0, -0.5, 0), Vector3(22, 1, 20), STONE)
	for s in [-1, 1]:
		_box(chamber, CHAMBER + Vector3(s * 11.2, 0.5, 0), Vector3(0.5, 1, 20), DARK_STONE)
	# art12 (QA11-07): the north parapet is ONE piece; it used to copy the south side's stair gap and Teo could walk
	# off the deck there and fall out of the world.
	_box(chamber, CHAMBER + Vector3(0, 0.5, -10.2), Vector3(22.4, 1, 0.5), DARK_STONE)
	_box(chamber, CHAMBER + Vector3(-6.4, 0.5, 10.2), Vector3(9.6, 1, 0.5), DARK_STONE)
	_box(chamber, CHAMBER + Vector3(6.4, 0.5, 10.2), Vector3(9.6, 1, 0.5), DARK_STONE)
	# art15 QA14-13 (QA patch, NEW after spec 15): a 1.4 m jump clears the 1 m parapets. Teo-only walls 4 m tall on
	# their line, on Layers.STAIR_SIDE_LAYER like the seal: Teo meets them only during the fight, the camera arm passes.
	# Real game: a locked arena cannot be left (automata GUIDE §3); falling off is not a heal.
	var pw := StaticBody3D.new()
	pw.name = "ParapetWalls"
	pw.collision_layer = Layers.bit(Layers.STAIR_SIDE_LAYER)
	pw.collision_mask = 0
	for w in [[Vector3(-11.2, 2.0, 0), Vector3(0.5, 4, 20)], [Vector3(11.2, 2.0, 0), Vector3(0.5, 4, 20)],
			[Vector3(0, 2.0, -10.2), Vector3(22.4, 4, 0.5)],
			[Vector3(-6.4, 2.0, 10.2), Vector3(9.6, 4, 0.5)], [Vector3(6.4, 2.0, 10.2), Vector3(9.6, 4, 0.5)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = w[1]
		cs.shape = bs
		cs.position = CHAMBER + w[0]
		pw.add_child(cs)
	chamber.add_child(pw)
	# Broken roof beams + the great bell and two silent small ones.
	# art12 (spec 12 P2, QA11-02): the posts and the beam join the camera fade (they crossed camera -> Cantor/Teo).
	for x in [-6.0, 6.0]:
		_box(chamber, CHAMBER + Vector3(x, 4.5, 0), Vector3(0.5, 9, 0.5), Color(0.32, 0.26, 0.2), false).add_to_group("cam_fade")
	_box(chamber, CHAMBER + Vector3(0, 8.8, 0), Vector3(12.5, 0.5, 0.5), Color(0.32, 0.26, 0.2), false).add_to_group("cam_fade")
	_build_camera_walls()
	for b in [[Vector3(0, 6.6, 0), 1.6], [Vector3(-3.6, 7.4, 0), 0.6], [Vector3(3.6, 7.4, 0), 0.6]]:
		var bell := MeshInstance3D.new()
		bell.mesh = BelfrySet.bell_mesh(b[1])
		bell.material_override = BelfrySet.bronze()
		bell.position = CHAMBER + b[0]
		chamber.add_child(bell)

## art12 (spec 12 P2c): collision-only slabs on the parapet line, on Layers.CAMERA_WALL only (no body masks that
## layer). During the fight the spring arm's mask takes the layer, so the lock-on camera is pulled in at the deck's
## edge instead of swinging out past the parapet (QA11-02: it sat 1.3 m outside the west parapet).
func _build_camera_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "CameraWalls"
	body.collision_layer = Layers.bit(Layers.CAMERA_WALL)
	body.collision_mask = 0
	# art13 (QA12-05 MAJOR, QA's tested numbers): on the parapet line the slabs sat 0.3-0.65 m behind Teo's back, so
	# with his back to a wall the arm collapsed to 0.1-0.4 m and the near-hide culled him. Now 2 m further out (arm
	# 2.1-2.2 m at the parapets, 2.9-3.1 m in the corners); the south slab is split round the stair mouth (|x| < 1.6)
	# so the stair-head camera keeps its 5 m. A lens out over the drop is handled by the fade rule (box holds camera).
	for w in [[Vector3(-13.2, 5.5, 0), Vector3(0.5, 12, 24.9)], [Vector3(13.2, 5.5, 0), Vector3(0.5, 12, 24.9)],
			[Vector3(0, 5.5, -12.2), Vector3(26.9, 12, 0.5)],
			[Vector3(-7.525, 5.5, 12.2), Vector3(11.85, 12, 0.5)], [Vector3(7.525, 5.5, 12.2), Vector3(11.85, 12, 0.5)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = w[1]
		cs.shape = bs
		cs.position = CHAMBER + w[0]
		body.add_child(cs)
	add_child(body)

## The fight's camera rules on/off: the arm sees CameraWalls, and Teo carries a warm key light (spec 12 P3b).
## art14 P2 (QA13-02, QA 13's tested fix3): during the fight the two stair-head side walls move to
## Layers.STAIR_SIDE_LAYER (Teo collides, the camera arm passes) and are hidden (they stand outside the sealed arena and
## filled a third of the dodge frames); an ArenaSeal only Teo's body meets closes the stair mouth while the Cantor lives
## (a backstep carried him down the corridor), shown as an ember line on the floor that flares when he comes close.
var _stair_side: Array[CSGBox3D] = []
var _seal: StaticBody3D = null
var _seal_line: MeshInstance3D = null
var _seal_flare := 0.0
const SEAL_Z := CHAMBER_Z + 0.6   # QA fix3: clear of a 0.35 m capsule that has just crossed CHAMBER_Z
const SEAL_LINE_Z := SEAL_Z - 0.2 # the arena-side face of the 0.4 m slab
const SEAL_ENERGY := 2.5        # art15 P4
const SEAL_FLARE_ENERGY := 4.0
const SEAL_NEAR := 0.5            # Teo's body (capsule edge) this close to the line -> flare
const SEAL_FLARE_TIME := 0.4   # art15 P4

## art17 P2 (spec 17 MAIN P2, QA 16 v3 "second fault"): while Teo stands in the stair passage (|x| < 1.5,
## -24.6 < z < -20.3) and the Cantor circles to x +-6..7, the lock-on yaw put the camera at x +-2.2..2.6 beside the
## 3 m passage, inside the tower masonry, looking through the hidden side wall. The guard keeps the yaw within
## PASSAGE_YAW_MAX of the passage axis (looking north, yaw 0) while Teo is in the passage, and at the stair head
## (PASSAGE_GUARD_RECT: the passage plus 2.5 m of deck north of it, |x| < 3) narrows the yaw toward 0 until the
## camera's ground point is not beside the side walls (they span z -24..-20 at x +-1.5..2.1): inside the passage
## (|x| <= PASSAGE_CAM_X), over the nave (z >= -19.9) or north of the walls (z <= PASSAGE_WALL_N).
const PASSAGE_RECT := Rect2(-1.5, -24.6, 3.0, 4.3)
const PASSAGE_GUARD_RECT := Rect2(-3.0, -27.1, 6.0, 6.8)
const PASSAGE_YAW_MAX := deg_to_rad(25.0)
const PASSAGE_CAM_X := 0.9 # 0.6 m inside the 1.5 m half-width: the camera yaw eases behind the guard (a back dodge: 1.58 at 1.2)
const PASSAGE_WALL_N := -24.3

func passage_yaw_guard(teo: Vector3, want: float) -> float:
	var t2 := Vector2(teo.x, teo.z)
	if not PASSAGE_GUARD_RECT.has_point(t2):
		return want
	var y := wrapf(want, -PI, PI)
	if PASSAGE_RECT.has_point(t2):
		y = clampf(y, -PASSAGE_YAW_MAX, PASSAGE_YAW_MAX)
	var arm_len := 5.0
	var pitch := -0.38
	if player and player.arm:
		arm_len = player.arm.spring_length
		pitch = player.cam_pitch.rotation.x
	var h := arm_len * cos(pitch)
	for i in 181:
		var cx := teo.x + h * sin(y)
		var cz := teo.z + h * cos(y)
		if absf(cx) <= PASSAGE_CAM_X or cz >= -19.9 or cz <= PASSAGE_WALL_N:
			break
		y = move_toward(y, 0.0, deg_to_rad(1.0))
	return y

func _fight_camera(on: bool) -> void:
	if player and is_instance_valid(player):
		player.lock_yaw_guard = Callable(self, "passage_yaw_guard") if on else Callable()
	for sw in _stair_side:
		if is_instance_valid(sw):
			sw.collision_layer = Layers.bit(Layers.STAIR_SIDE_LAYER) if on else Layers.bit(Layers.WORLD)
			sw.visible = not on
	if player and is_instance_valid(player):
		if on:
			player.collision_mask |= Layers.bit(Layers.STAIR_SIDE_LAYER)
		else:
			player.collision_mask &= ~Layers.bit(Layers.STAIR_SIDE_LAYER)
	if on and not is_instance_valid(_seal):
		_seal = StaticBody3D.new()
		_seal.name = "ArenaSeal"
		_seal.collision_layer = Layers.bit(Layers.STAIR_SIDE_LAYER)
		_seal.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.0, 4.0, 0.4)
		cs.shape = bs
		_seal.add_child(cs)
		add_child(_seal)
		_seal.global_position = Vector3(0, 2.0, SEAL_Z)
		# art15 P4 (boss_notes.png 1): a line of light (shaders/seal_line.gdshader): 0.06 m core x2.5, 0.5 m halo
		# 0.35 -> 0, ends fade over 0.5 m, slow pulse, flare x4 for 0.4 s on touch. Real game: a locked arena shows
		# its edge (automata GUIDE §1 @ 1:03:30).
		_seal_line = MeshInstance3D.new()
		_seal_line.name = "SealLine"
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.0, 1.0)
		_seal_line.mesh = pm
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/seal_line.gdshader")
		mat.set_shader_parameter("energy", SEAL_ENERGY)
		mat.set_shader_parameter("len", 3.0)
		mat.render_priority = 2
		_seal_line.material_override = mat
		_seal_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_seal_line)
		_seal_line.global_position = Vector3(0, 0.02, SEAL_LINE_Z)
	elif not on and is_instance_valid(_seal):
		_seal.queue_free()
		_seal = null
		if is_instance_valid(_seal_line):
			_seal_line.queue_free()
		_seal_line = null
	if player and is_instance_valid(player) and player.arm:
		if on:
			player.arm.collision_mask |= Layers.bit(Layers.CAMERA_WALL)
		else:
			player.arm.collision_mask &= ~Layers.bit(Layers.CAMERA_WALL)
	if on and player and not is_instance_valid(_teo_key):
		_teo_key = OmniLight3D.new()
		_teo_key.name = "TeoKey"
		_teo_key.position = TEO_KEY_POS
		_teo_key.light_color = Color("#ffd2a0")
		_teo_key.light_energy = TEO_KEY_ENERGY
		_teo_key.omni_range = 4.5
		_teo_key.omni_attenuation = 1.3
		_teo_key.shadow_enabled = false
		player.add_child(_teo_key)
	elif not on and is_instance_valid(_teo_key):
		_teo_key.queue_free()
		_teo_key = null
	_teo_fight_look(on)

func _place_teo_fill() -> void:
	if not is_instance_valid(_teo_fill) or player == null or player.view_cam == null:
		return
	var to := player.view_cam.global_position - player.global_position
	to.y = 0.0
	if to.length() < 0.01:
		to = Vector3(0, 0, 1)
	_teo_fill.global_position = player.global_position + to.normalized() * TEO_FILL_DIST + Vector3(0, 0.5, 0)

## art16 P3: in the fight Teo gets a sky-side rim that lights only him (TEO_RIM_*); undone after. The key light stays.
func _teo_fight_look(on: bool) -> void:
	if on and player and is_instance_valid(player):
		if not is_instance_valid(_teo_rim):
			var bit := 1 << (TEO_RIM_LAYER - 1)
			_rim_meshes.clear()
			for n in player.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				_rim_meshes.append([mi, mi.layers])
				mi.layers = mi.layers | bit
			_teo_rim = OmniLight3D.new()
			_teo_rim.name = "TeoRim"
			_teo_rim.position = BelfrySet.boss_sky_dir() * TEO_RIM_DIST + Vector3(0, 1.0, 0)
			_teo_rim.light_color = TEO_RIM_COLOR
			_teo_rim.light_energy = TEO_RIM_ENERGY
			_teo_rim.omni_range = TEO_RIM_RANGE
			_teo_rim.omni_attenuation = 0.8
			_teo_rim.light_cull_mask = bit
			_teo_rim.shadow_enabled = false
			_teo_rim.light_specular = 0.6
			player.add_child(_teo_rim)
			_teo_fill = OmniLight3D.new()
			_teo_fill.name = "TeoFill"
			_teo_fill.light_color = Color(1.0, 0.95, 0.88)
			_teo_fill.light_energy = TEO_FILL_ENERGY
			_teo_fill.omni_range = TEO_FILL_RANGE
			_teo_fill.omni_attenuation = 1.0
			_teo_fill.light_cull_mask = bit
			_teo_fill.shadow_enabled = false
			_teo_fill.light_specular = 0.15
			player.add_child(_teo_fill)
			_place_teo_fill()
	elif not on:
		for j in _jacket_mats:
			if is_instance_valid(j[0]):
				(j[0] as MeshInstance3D).set_surface_override_material(j[1], j[2])
		_jacket_mats.clear()
		for r in _rim_meshes:
			if is_instance_valid(r[0]):
				(r[0] as MeshInstance3D).layers = r[1]
		_rim_meshes.clear()
		if is_instance_valid(_teo_rim):
			_teo_rim.queue_free()
		_teo_rim = null
		if is_instance_valid(_teo_fill):
			_teo_fill.queue_free()
		_teo_fill = null

func teo_look_info() -> Dictionary:
	return {"jackets": _jacket_mats.size(),
		"key": _teo_key.light_energy if is_instance_valid(_teo_key) else 0.0,
		"rim": _teo_rim.light_energy if is_instance_valid(_teo_rim) else 0.0, "rim_meshes": _rim_meshes.size(),
		"rim_mask": _teo_rim.light_cull_mask if is_instance_valid(_teo_rim) else 0,
		"fill": _teo_fill.light_energy if is_instance_valid(_teo_fill) else 0.0,
		"fill_mask": _teo_fill.light_cull_mask if is_instance_valid(_teo_fill) else 0}

## Ember line of the arena seal: steady at SEAL_ENERGY, flares to SEAL_FLARE_ENERGY for SEAL_FLARE_TIME s whenever
## Teo's body comes within SEAL_NEAR m of it (so the invisible slab is never an unexplained wall).
func _update_seal(delta: float) -> void:
	if not is_instance_valid(_seal_line) or player == null or not is_instance_valid(player):
		return
	var gap := absf(player.global_position.z - SEAL_LINE_Z) - 0.35
	if gap <= SEAL_NEAR and absf(player.global_position.x) < 2.0:
		_seal_flare = SEAL_FLARE_TIME
	else:
		_seal_flare = maxf(0.0, _seal_flare - delta)
	var m := _seal_line.material_override as ShaderMaterial
	if m:
		m.set_shader_parameter("energy", SEAL_FLARE_ENERGY if _seal_flare > 0.0 else SEAL_ENERGY)

## Inspection for tests and the dodgecam demo.
func seal_info() -> Dictionary:
	return {"seal": is_instance_valid(_seal), "line": is_instance_valid(_seal_line),
		"energy": float((_seal_line.material_override as ShaderMaterial).get_shader_parameter("energy")) if is_instance_valid(_seal_line) else 0.0,
		"side_hidden": _stair_side.size() == 2 and not _stair_side[0].visible and not _stair_side[1].visible}

func _exit_tree() -> void:
	if _beat_on or collapsed:
		Engine.time_scale = 1.0
	_fight_camera(false)

const SHAFT_STILL := Color(0.10, 0.115, 0.13)
func _build_shaft() -> void:
	# Phase 3: the lane in the tower shaft below the chamber, over the flooded nave.
	_box(self, LANE + Vector3(0, -0.5, 0), Vector3(30, 1, 4), DARK_STONE)
	_build_back_wall() # art19 P1b: was one 30 x 8 x 0.8 box; now in pieces round the doorway above the east step
	for s in [-1, 1]:
		_box(self, LANE + Vector3(s * 15.4, 3, 0), Vector3(0.8, 8, 4), STONE)
		_box(self, LANE + Vector3(s * 6.0, 0.6, 0), Vector3(2.5, 1.2, 4), STONE) # rubble steps to jump
	var deep := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 30)
	deep.mesh = pm
	# art26 P3.1 (NieR gap 7.5, no sky under a floor): the open water mirrored the grey sky and the sun under the lane;
	# now dark still water that mirrors nothing (matte, near no specular), so the floor ends on a readable edge.
	var still := StandardMaterial3D.new()
	still.albedo_color = SHAFT_STILL
	still.roughness = 0.9
	still.metallic_specular = 0.05
	deep.material_override = still
	deep.name = "ShaftStill"
	deep.position = LANE + Vector3(0, -1.6, 6)
	add_child(deep)
	var zone := CameraZone.new()
	zone.mode = CameraZone.Mode.SIDE
	zone.size = Vector3(30, 8, 4)
	zone.show_floor = false
	zone.qa_name = "belfry_shaft"
	zone.position = LANE
	add_child(zone)
	_shaft_zone = zone

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	prompt = Label.new()
	prompt.position = Vector2(0, 600)
	prompt.size = Vector2(1280, 40)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 22)
	prompt.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	prompt.add_theme_constant_override("outline_size", 6)
	prompt.visible = false
	ui.add_child(prompt)
	_flash = ColorRect.new()
	_flash.color = Color(0.96, 0.95, 0.92, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_flash)

var _card_ui: CanvasLayer

## art15 P3: the area's name as the small lower-right corner card (AreaCard, shared with the hub and the Downs).
## The boss's name card is gone: the boss bar names him (art14 P3), and a scene without the HUD shows no name.
func _area_card(text: String) -> void:
	if _card_ui != null and is_instance_valid(_card_ui):
		_card_ui.queue_free()
	_card_ui = AreaCard.show(self, text)

func say(id: String, once := true) -> void:
	if once and _said.has(id):
		return
	_said[id] = true
	DialogueBox.say(get_tree(), LINES[id])

# ---------- puzzle ----------
func light(i: int) -> void:
	if i < 0 or i >= braziers.size() or braziers[i]["lit"] or Save.flag("belfry_water_low"):
		return
	_set_lit(i, true)
	if i == next_brazier:
		next_brazier += 1
		if next_brazier >= braziers.size():
			_drain(false)
		return
	# Wrong order: the water takes every flame.
	for j in braziers.size():
		if braziers[j]["lit"]:
			Fx.puff(self, braziers[j]["node"].global_position + Vector3(0, 1.6, 0), Color(0.8, 0.82, 0.85, 0.8), 1.2, 0.4)
			_set_lit(j, false)
	next_brazier = 0
	Fx.text(self, braziers[i]["node"].global_position + Vector3(0, 2.2, 0), "hsss", Color(0.8, 0.85, 0.9))
	say("wrong")

func _set_lit(i: int, on: bool) -> void:
	braziers[i]["lit"] = on
	braziers[i]["flame"].visible = on
	braziers[i]["light"].visible = on

func is_drained() -> bool:
	return Save.flag("belfry_water_low")

func _drain(instant: bool) -> void:
	for i in braziers.size():
		_set_lit(i, true)
	next_brazier = braziers.size()
	var first: bool = not Save.flag("belfry_water_low")
	Save.set_flag("belfry_water_low")
	gate.use_collision = false
	if instant:
		water.position.y = -0.35
		gate.visible = false
	else:
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(water, "position:y", -0.35, 2.5)
		t.tween_property(gate, "position:y", -1.8, 2.0)
		if first:
			say("drained")
			if has_node("/root/Music"): # Music B: the "Belfry Lament" sounds once as the water goes down
				get_node("/root/Music").play_song("lament")
	puzzle_solved.emit()

func pick_up_satchel() -> void:
	if Save.flag("belfry_satchel"):
		return
	if not is_drained():
		say("satchel_wet")
		return
	Save.set_flag("belfry_satchel")
	satchel.visible = false
	say("satchel")

func nearest_use() -> String:
	if player == null:
		return ""
	var p := player.global_position
	p.y = 0.0
	if not is_drained():
		for i in braziers.size():
			var b: Vector3 = braziers[i]["node"].global_position
			b.y = 0.0
			if not braziers[i]["lit"] and p.distance_to(b) < USE_RANGE:
				return "brazier%d" % i
	if satchel.visible and p.distance_to(Vector3(SATCHEL_POS.x, 0, SATCHEL_POS.z)) < USE_RANGE:
		return "satchel"
	if baton_ready() and absf(player.global_position.y - baton.global_position.y) < 2.5 \
			and p.distance_to(Vector3(baton.global_position.x, 0, baton.global_position.z)) < USE_RANGE:
		return "baton"
	return ""

func use(what: String) -> void:
	if what.begins_with("brazier"):
		light(int(what.substr(7)))
	elif what == "satchel":
		pick_up_satchel()
	elif what == "baton":
		take_baton()

var _dlg_frame := -10 # last frame a dialogue line was on screen (QA12-09)
## art13 (QA12-13): F on the card only travels once it is opaque + 1.5 s (_card_ready). art19 P1d: the card no
## longer follows the closing lines by itself (the art13 _end_wait path is gone): it comes one step outside the door.
var _card_ready := false

func _dialogue_busy() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.panel.visible

## art26 P1b.1 (QA25-02, spec 26 ADDENDUM 1): what blocks a use press and hides the [F] prompt is a BOX line or an open
## choice, never a strip line (Replicant shows the context prompt while a companion line is on screen). Round 25 hid
## the prompt for 11.75 s of 'down' strip lines while F already worked.
func _box_blocks_use() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.panel.visible and (not box.strip or box.choosing)

## art25 P0.2 / art26 P1b.1: one press uses the nearest thing even while a strip line plays (strip lines never hold
## Teo; the box would otherwise take that F to skip a line). A BOX line or a choice still comes first. With no line on
## screen the baton is taken here and everything else goes through _unhandled_input as before.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or player == null or end_card != null or reveal_running():
		return
	var u := nearest_use()
	if u == "" or _box_blocks_use():
		return
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var strip_on := box != null and box.panel.visible
	if u != "baton" and not strip_on:
		return
	use(u)
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if reveal_running() and skip_reveal():
		get_viewport().set_input_as_handled()
		return
	if end_card != null:
		if _dialogue_busy():
			return # art19 P1g: closing lines still playing over the card: F reads them first (the box takes it)
		get_viewport().set_input_as_handled()
		if travel_enabled and _card_ready:
			if has_node("/root/Music"):
				get_node("/root/Music").auto = true # the hub's music follows the game again (the song stops by itself)
			_set_flag("arrive_from", "belfry") # art19 P1g/h: Thistlecombe puts Teo at the west gate, facing in
			Save.travel(Save.HUB)
		return
	# art13 (QA12-09): the F that closes the last line must not also re-use the nearest thing (the box sees the key
	# first and is already shut when it gets here): ignore F for a frame after a line was on screen.
	if _dialogue_busy() or Engine.get_process_frames() - _dlg_frame <= 1:
		return
	var u := nearest_use()
	if u != "":
		use(u)
		get_viewport().set_input_as_handled()

# ---------- boss ----------
func start_boss() -> void:
	if boss_started or Save.flag("belfry_moth_down"):
		return
	boss_started = true
	_auto_lock = true
	moth = ChoirMoth.new()
	moth.center = CHAMBER
	add_child(moth)
	moth.global_position = CHAMBER + Vector3(ChoirMoth.CIRCLE_R, ChoirMoth.FLY_H, 0)
	moth.staged_death = true
	moth.phase_changed.connect(_on_moth_phase)
	moth.defeated.connect(_on_moth_down)
	if player:
		player.spawn_point = Vector3(0, 1, CHAMBER_Z - 1.0)
	# art14 P3 / art15 P3: the boss bar (SIDE a, group "boss_bar") carries his name, like the real games; no name card.
	BelfrySet.boss_light(self)
	_fight_camera(true)
	moth.hold = true
	_begin_reveal()

# ---------- art16 P2a: the reveal (boss_staging_board.png A) ----------
## Replaces the 7 s stand under the intro line. 0.0 s: Teo held, the StageCam on the deck south of the Cantor's spot
## (blend 0.25 s); 0.0–2.4 s he comes down the ropes from y 9 to FLY_H (ease-out), arms folded, head bowed, one bell
## toll at 0.3 s; 2.4–3.4 s he lifts his head, opens the book, the eight eyes open 0.1 s apart, a centred name band;
## 3.4–4.2 s back to the fight camera (0.8 s), the boss bar slides in, Teo's line (does not hold input); 4.2 s he
## goes. F from 1.0 s on ends it within 0.5 s. Once per visit (a respawn only holds him RESPAWN_HOLD s).
## Real game: a boss opens with a short low-angle reveal and a name across the screen (replicant GUIDE §9 @ 9:59:30;
## automata GUIDE §2 @ 8:53:30); ours is a quiet centred band in our card style, no warning text.
const REVEAL_TIME := 4.2
const REVEAL_DESCENT := 2.4
const REVEAL_LOOK := 3.4
const REVEAL_TOP_Y := 9.0
const REVEAL_BELL_AT := 0.3
const REVEAL_SKIP_FROM := 1.0
const REVEAL_SKIP_IN := 0.5
const REVEAL_BLEND_IN := 0.25
const REVEAL_BLEND_OUT := 0.8
## StageCam (start values from the spec: 7 m south of his spot, 0.7 m up, 24 deg up; turned toward the bell and
## raised until his whole descent and the great bell sit in a rendered 1280x720 frame: dev.md "Calls I made").
const STAGE_OFFSET := Vector3(1.2, 0.7, 8.6)
const STAGE_YAW := 24.0
const STAGE_PITCH := 27.0
const RESPAWN_HOLD := 1.0
var reveal_t := -1.0
var reveal_end := REVEAL_TIME
var reveals := 0
var _rv := {}
var _band: CanvasLayer
var _teo_was_dead := false

func stage_transform() -> Transform3D:
	var pos := CHAMBER + Vector3(ChoirMoth.CIRCLE_R, 0, 0) + STAGE_OFFSET
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(STAGE_PITCH), deg_to_rad(STAGE_YAW), 0.0)), pos)

func reveal_running() -> bool:
	return reveal_t >= 0.0

func _begin_reveal() -> void:
	reveals += 1
	reveal_t = 0.0
	reveal_end = REVEAL_TIME
	_rv.clear()
	moth.global_position = CHAMBER + Vector3(ChoirMoth.CIRCLE_R, REVEAL_TOP_Y, 0)
	moth.bowed = true
	moth.eyes_held = true
	moth.show_bar = false
	moth.set_all_eyes(0.0)
	if moth.body_root:
		var to := stage_transform().origin - moth.global_position
		moth.body_root.rotation.y = atan2(to.x, to.z)
	if player:
		player.input_locked = true
		player.velocity = Vector3(0, player.velocity.y, 0)
		player.set_stage_cam(stage_transform(), REVEAL_BLEND_IN)

func _reveal_step(delta: float) -> void:
	if not is_instance_valid(moth) or moth.health.is_dead():
		reveal_t = -1.0
		return
	reveal_t += delta
	var t := reveal_t
	if not _rv.has("snap"):
		var k := clampf(t / REVEAL_DESCENT, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		moth.global_position.y = lerpf(CHAMBER.y + REVEAL_TOP_Y, CHAMBER.y + ChoirMoth.FLY_H, e)
	if t >= REVEAL_BELL_AT and not _rv.has("bell"):
		_rv["bell"] = true
		if has_node("/root/Ambience"):
			get_node("/root/Ambience").play_stinger("bell")
	if t >= REVEAL_DESCENT and not _rv.has("look"):
		_reveal_look()
	if t >= REVEAL_LOOK and not _rv.has("back"):
		_reveal_back(REVEAL_BLEND_OUT)
	if t >= reveal_end:
		reveal_t = -1.0
		_release_intro()

func _reveal_look() -> void:
	_rv["look"] = true
	moth.bowed = false
	for n in ChoirMoth.EYES:
		get_tree().create_timer(0.1 * n, false).timeout.connect(_open_eye.bind(n))
	_name_band("The Cantor")

func _open_eye(n: int) -> void:
	if is_instance_valid(moth) and not moth.health.is_dead():
		moth.open_eye(n)

func _reveal_back(blend: float) -> void:
	_rv["back"] = true
	if player:
		player.clear_stage_cam(blend)
	moth.show_bar = true
	say("boss")

## F (or pad A) from REVEAL_SKIP_FROM s on: he snaps to his height, eyes open, the bar comes in; done in 0.5 s.
func skip_reveal() -> bool:
	if not reveal_running() or reveal_t < REVEAL_SKIP_FROM or _rv.has("snap"):
		return false
	_rv["snap"] = true
	moth.global_position.y = CHAMBER.y + ChoirMoth.FLY_H
	moth.bowed = false
	moth.set_all_eyes(1.0)
	_rv["look"] = true
	_rv["bell"] = true
	if is_instance_valid(_band):
		_band.queue_free()
	if not _rv.has("back"):
		_reveal_back(REVEAL_SKIP_IN * 0.8)
	reveal_end = minf(reveal_end, reveal_t + REVEAL_SKIP_IN)
	return true

## The boss's name once, centred (MASTER lesson 4): AreaCard's look (UPPERCASE, 24 px, 5 px spacing, ember rule)
## on a soft band fading out to both sides, baseline y 520 at 720; in 0.3 s, hold 1.4 s, out 0.4 s.
func _name_band(text: String) -> void:
	if is_instance_valid(_band):
		_band.queue_free()
	_band = CanvasLayer.new()
	_band.name = "NameBand"
	_band.layer = 6
	add_child(_band)
	var vs := get_viewport().get_visible_rect().size
	var f := AreaCard.font()
	var up := text.to_upper()
	var tw := f.get_string_size(up, HORIZONTAL_ALIGNMENT_LEFT, -1, AreaCard.SIZE).x
	var base := vs.y * (520.0 / 720.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.modulate.a = 0.0
	_band.add_child(root)
	var g := Gradient.new()
	g.set_color(0, Color(AreaCard.BAND.r, AreaCard.BAND.g, AreaCard.BAND.b, 0.0))
	g.set_color(1, Color(AreaCard.BAND.r, AreaCard.BAND.g, AreaCard.BAND.b, 0.0))
	g.add_point(0.3, AreaCard.BAND)
	g.add_point(0.7, AreaCard.BAND)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var band := TextureRect.new()
	band.texture = gt
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bw := tw + 80.0 + 2.0 * AreaCard.BAND_FADE
	band.position = Vector2((vs.x - bw) * 0.5, base - AreaCard.BAND_H * 0.5 - 4.0)
	band.size = Vector2(bw, AreaCard.BAND_H)
	root.add_child(band)
	var l := Label.new()
	l.name = "Name"
	l.text = up
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", AreaCard.SIZE)
	l.add_theme_color_override("font_color", AreaCard.COLOR)
	l.position = Vector2((vs.x - tw) * 0.5, base - f.get_ascent(AreaCard.SIZE))
	l.size = Vector2(tw + 4.0, f.get_height(AreaCard.SIZE))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	var rule := ColorRect.new()
	rule.color = AreaCard.RULE
	rule.position = Vector2((vs.x - tw) * 0.5, base + AreaCard.RULE_GAP)
	rule.size = Vector2(tw, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)
	var tween := _band.create_tween()
	tween.tween_property(root, "modulate:a", 1.0, 0.3)
	tween.tween_interval(1.4)
	tween.tween_property(root, "modulate:a", 0.0, 0.4)
	tween.tween_callback(_band.queue_free)

var _qa_free_said := false

func _release_intro() -> void:
	reveal_t = -1.0
	if player and player.stage_cam_on() and not _beat_on:
		player.clear_stage_cam(REVEAL_BLEND_OUT)
	if player:
		player.input_locked = false
	if is_instance_valid(moth) and not collapsed:
		moth.hold = false
		moth.eyes_held = false
		moth.bowed = false
		moth.show_bar = false
		# art15 P1e (QA14-05): shot_web.py waits for this console line before fight.png (qa runs only, once)
		if not _qa_free_said and (Arena._qa_flag("boss") or Arena._qa_flag("moth")):
			_qa_free_said = true
			print("QA boss: free")

## art16 P2a: after a death and respawn the reveal does not replay: he holds RESPAWN_HOLD s, no camera move.
func _watch_respawn() -> void:
	if not boss_started or not is_instance_valid(moth) or moth.health.is_dead() or player == null:
		return
	var dead := player.health.is_dead()
	if _teo_was_dead and not dead and not reveal_running() and not collapsed and not _phase_hold:
		moth.hold = true
		get_tree().create_timer(RESPAWN_HOLD, false).timeout.connect(_end_respawn_hold)
	_teo_was_dead = dead

func _end_respawn_hold() -> void:
	if is_instance_valid(moth) and not collapsed and not reveal_running() and phase_beats_on() == false:
		moth.hold = false

func phase_beats_on() -> bool:
	return _phase_hold

func _on_moth_phase(p: int) -> void:
	if p == 2:
		_phase_beat()
	if p == 3:
		collapse()

## art14 P3b: phase 2 opens with a beat, like the real games mark every phase break: the Cantor holds still for
## PHASE_BEAT s (no damage either way: phase 2 starts guarded and no window opens while he holds), a soft white flash,
## his one line in the box; the bell rings by itself (Ambience hooks phase_changed). Then he goes on.
## art16 P2b (board B): during the hold the lock-on camera rises to arm P2_ARM m, pitch P2_PITCH (blend 0.8 s) and
## keeps that framing for all of phase 2 so the ring waves read on the deck; back to the normal arm when it ends.
## Real game: a phase break is a camera change (automata GUIDE §8 @ 1:24 top-down phase 2; replicant GUIDE §9 @ 9:33).
const PHASE_BEAT := 1.2
const PHASE_FLASH := 0.18
const P2_ARM := 7.5
const P2_PITCH := -38.0
const P2_BLEND := 0.8
var phase_beats := 0
var _phase_hold := false

func _phase_beat() -> void:
	if not is_instance_valid(moth) or collapsed:
		return
	phase_beats += 1
	moth.hold = true
	_phase_hold = true
	if is_instance_valid(_flash):
		_flash.color.a = PHASE_FLASH
		create_tween().tween_property(_flash, "color:a", 0.0, 0.4)
	say("phase2")
	if player and player.has_method("set_fight_frame"):
		player.set_fight_frame(P2_ARM, P2_PITCH, P2_BLEND)
	get_tree().create_timer(PHASE_BEAT, false, true).timeout.connect(_end_phase_beat)

func _end_phase_beat() -> void:
	_phase_hold = false
	if is_instance_valid(moth) and not collapsed and moth.phase == 2:
		moth.hold = false

## Phase 3: the chamber floor gives way; Teo and the moth drop into the side-view shaft.
func collapse() -> void:
	if collapsed:
		return
	collapsed = true
	if moth:
		moth.hold = true
	if player and player.has_method("clear_fight_frame"):
		player.clear_fight_frame(0.3) # phase 2's high framing ends with the floor
	# art16 P2c (board C): 0.35 s at time scale 0.5 into the white flash, and the deck's rumble (SIDE b's sound)
	Fx._stop_token += 1
	Engine.time_scale = 0.5
	get_tree().create_timer(0.35, true, false, true).timeout.connect(_end_collapse_slow)
	_sfx("rumble")
	var t := create_tween()
	t.tween_property(_flash, "color:a", 1.0, 0.25)
	t.tween_callback(_drop_into_shaft)
	t.tween_property(_flash, "color:a", 0.0, 0.6)

func _end_collapse_slow() -> void:
	if not _beat_on:
		Engine.time_scale = 1.0

## A sound from SIDE b's Sfx autoload, silent if that id was cut (hooks between builders are guarded).
func _sfx(id: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("has_sound") and sfx.has_sound(id):
		sfx.play(id)

func _drop_into_shaft() -> void:
	chamber.visible = false
	var glow := get_node_or_null("HorizonGlow")
	if glow:
		glow.queue_free()
	for c in chamber.get_children():
		if c is CSGBox3D:
			(c as CSGBox3D).use_collision = false
	var px := 0.0
	if player:
		px = clampf(player.global_position.x, -11.0, 11.0)
		_drop_px = px
		player.global_position = Vector3(px, LANE.y + 1.0, LANE.z)
		player.velocity = Vector3.ZERO
		player.spawn_point = Vector3(-10, LANE.y + 1.0, LANE.z)
	if moth and is_instance_valid(moth):
		for w in moth.waves:
			if is_instance_valid(w["mesh"]):
				(w["mesh"] as Node).queue_free()
		moth.waves.clear()
		moth.center = LANE
		moth.lane_z = LANE.z
		moth.global_position = Vector3(-px * 0.5 + (6.0 if px < 0 else -6.0), LANE.y + 2.6, LANE.z)
		moth.hold = false

func _on_moth_down(_e: Enemy) -> void:
	Save.set_flag("belfry_moth_down")
	Save.set_flag("mirela_joined")
	_death_beat()

# ---------- art16 P2d: the death beat (board D) ----------
## 0.0 s hit stop 0.12 s, then time scale 0.35 for 1.6 s of real time, easing back to 1.0 by 2.8 s; the camera
## pushes in on him (he fills ~52 % of the frame height); the boss cue stops in 0.4 s, the last toll at 0.5 s,
## Sfx "unravel"; 0.3–2.8 s he unravels (dissolve 0 -> 1 over 2.5 s) and BEAT_LINES (72) fine drawn lines leave him over the same time,
## drifting up and north; 2.8 s time scale 1.0, the "end" cue, Teo's "down" lines, then the chapter card as before.
## All beat times are REAL seconds (the clock below divides by the time scale). Real game: a fight ends on a staged
## beat, then a quiet stretch (replicant GUIDE §9 @ 1:32:30; automata GUIDE §11).
const BEAT_STOP := 0.12
const BEAT_SLOW := 0.35
const BEAT_SLOW_END := 1.72   # 0.12 + 1.6
const BEAT_END := 2.8
const BEAT_UNRAVEL_AT := 0.3
const BEAT_UNRAVEL := 2.5
const BEAT_TOLL_AT := 0.5
const BEAT_LINES := 72      # art21 P1.3: x1.5 (was 48) now that each line is fine, so he still reads as unravelling
const BEAT_FILL := 0.52       # his figure's share of the frame height in the push-in
const CANTOR_H := 3.0         # hem to hood (m) for the framing
## art17 P2b (spec 17 ADDENDUM 2, QA16-04 + QA16-03): the push-in holds BEAT_TILT_AT s, then until BEAT_END the StageCam
## tilts after the rising lines toward the shaft's roof opening (look target _beat_at + (0, 1.3, 0) -> _beat_at +
## BEAT_SKY_LOOK), so the beat's last frame is the lines crossing into the white sky; _end_beat hands the camera back
## (1.0 s blend) as Teo's input comes back. Real game: a chapter ends on the subject or the sky, never on a wall
## (replicant_full GUIDE §12; automata_full GUIDE §13 @ 3:09:30).
const BEAT_TILT_AT := 1.5
const BEAT_SKY_LOOK := Vector3(0, 14, -6)
const BEAT_CAM_BACK := 1.0
## The beat's clock runs ahead of real time under the 0.05 stop (physics ticks thin out), so _end_beat comes at ~2.5 s
## real: the sky frame holds BEAT_SKY_HOLD s more (Teo is already free) and then blends back, so beat + 3.0 s real is
## still the sky frame (spec acceptance) and the follow camera is fully back by ~4.3 s.
const BEAT_SKY_HOLD := 0.8
## art17 P2b: the sky the lines rise into goes white with the tilt ("Out through the roof. Toward the white."): native
## frame at beat + 3.0 s (dev/look_beat, 12:08) had the framing (~65 % sky, 48 lines) but the overcast at the boss's
## energy 0.55 read luma ~0.45, 2 % of pixels >= 0.7 (acceptance: >= 30 %). Panorama energy and fog over the sky ease
## with the tilt and stay (the chapter ends there).
const BEAT_SKY_ENERGY := 2.4
var _beat_cam_hold := -1.0
var beat_t := -1.0
var _beat_on := false
var _beat := {}
var _beat_lines := 0
var _beat_at := Vector3.ZERO

func _death_beat() -> void:
	_beat_on = true
	beat_t = 0.0
	_beat.clear()
	_beat_lines = 0
	_beat_at = moth.global_position if is_instance_valid(moth) else Vector3.ZERO
	Fx._stop_token += 1 # a pending swing hit-stop must not reset our time scale
	for s in get_tree().get_nodes_in_group("glyph_shots"):
		(s as GlyphShot).vanish(false) # QA18-02: his last volley dies with him (shots live 7 s; Teo is locked in the beat)
	Engine.time_scale = 0.05
	get_tree().call_group("hud", "set_beat_quiet", true) # art22 P2 (QA21-04): no tutorial prompt, toast or boss bar over the beat
	if is_instance_valid(_band):
		_band.queue_free()
	if has_node("/root/Music"):
		var m := get_node("/root/Music")
		m.auto = false
		m.stop(0.4)
	_sfx("unravel")
	if player:
		player.input_locked = true
		player.velocity = Vector3(0, player.velocity.y, 0)
		player.iframes = maxf(player.iframes, BEAT_END + 0.3) # QA18-02: nothing can touch him while he cannot move
		_beat["push_xf"] = _push_in_transform()
		player.set_stage_cam(_beat["push_xf"], 0.25)

## The view camera pushed toward the Cantor until his figure fills BEAT_FILL of the frame height, looking at him.
func _push_in_transform() -> Transform3D:
	var c := _beat_at + Vector3(0, 1.3, 0)
	var cam: Camera3D = player.view_cam if player and player.view_cam else get_viewport().get_camera_3d()
	var from := cam.global_position if cam else c + Vector3(0, 1, 6)
	var fov := cam.fov if cam else 65.0
	var want := CANTOR_H / (2.0 * tan(deg_to_rad(fov) * 0.5) * BEAT_FILL)
	var d := clampf(minf(from.distance_to(c) * 0.6, want), 2.5, 12.0)
	var dir := (from - c).normalized()
	if dir.length() < 0.5:
		dir = Vector3(0, 0.2, 1).normalized()
	var pos := c + dir * d
	return Transform3D(Basis.looking_at(c - pos, Vector3.UP), pos)

func _beat_step(delta: float) -> void:
	var ts := maxf(Engine.time_scale, 0.001)
	beat_t += minf(delta / ts, 1.0 / 30.0) # real seconds; QA18-01: the first frame's delta was taken at time scale 1.0 (÷0.05 = 0.33 s skipped the stop)
	var t := beat_t
	if t < BEAT_STOP:
		Engine.time_scale = 0.05
	elif t < BEAT_SLOW_END:
		Engine.time_scale = BEAT_SLOW
	elif t < BEAT_END:
		Engine.time_scale = lerpf(BEAT_SLOW, 1.0, smoothstep(BEAT_SLOW_END, BEAT_END, t))
	if t >= BEAT_TILT_AT and player and _beat.has("push_xf") and not _beat.has("end"):
		var xf: Transform3D = _beat["push_xf"]
		var kt := smoothstep(BEAT_TILT_AT, BEAT_END, t)
		var look := (_beat_at + Vector3(0, 1.3, 0)).lerp(_beat_at + BEAT_SKY_LOOK, kt)
		player.set_stage_cam(Transform3D(Basis.looking_at(look - xf.origin, Vector3.UP), xf.origin), 0.25)
		_beat_sky(kt)
	if t >= BEAT_TILT_AT and not _beat.has("open"):
		_beat["open"] = true
		_open_shaft() # art19 P1a/b: built while the stage camera looks at the sky, unseen
	if t >= BEAT_TOLL_AT and not _beat.has("toll"):
		_beat["toll"] = true
		if has_node("/root/Ambience"):
			get_node("/root/Ambience").play_stinger("bell")
	if t >= BEAT_UNRAVEL_AT:
		var k := clampf((t - BEAT_UNRAVEL_AT) / BEAT_UNRAVEL, 0.0, 1.0)
		if is_instance_valid(moth):
			moth.set_dissolve(k)
		var due := int(ceil(k * BEAT_LINES))
		while _beat_lines < mini(due, BEAT_LINES):
			_beat_line(float(_beat_lines) / float(BEAT_LINES))
			_beat_lines += 1
	if t >= BEAT_END and not _beat.has("end"):
		_beat["end"] = true
		_end_beat()

func _beat_sky(k: float) -> void:
	var we := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment if get_parent() else null
	if we == null or we.environment == null:
		return
	var env := we.environment
	var mat := env.sky.sky_material as PanoramaSkyMaterial if env.sky else null
	if not _beat.has("sky0"):
		_beat["sky0"] = mat.energy_multiplier if mat else 0.0
		_beat["fogsky0"] = env.fog_sky_affect
	if mat:
		mat.energy_multiplier = lerpf(_beat["sky0"], BEAT_SKY_ENERGY, k)
	env.fog_sky_affect = lerpf(_beat["fogsky0"], 0.0, k)


func _end_beat() -> void:
	beat_t = -1.0
	_beat_on = false
	Engine.time_scale = 1.0
	get_tree().call_group("hud", "set_beat_quiet", false)
	if is_instance_valid(moth):
		moth.set_dissolve(1.0)
		moth.queue_free()
	while _beat_lines < BEAT_LINES:
		_beat_line(1.0)
		_beat_lines += 1
	if player:
		player.input_locked = false
		_beat_cam_hold = BEAT_SKY_HOLD # art17 P2b: then clear_stage_cam(BEAT_CAM_BACK): the follow camera is back while Teo is free
	_fight_camera(false)
	if has_node("/root/Music"):
		var m := get_node("/root/Music")
		m.auto = false
		m.play("end")
	say("down")
	if not Save.flag("cantor_baton") and not is_instance_valid(baton):
		_baton_t = 0.0 # art25 P0.1: the baton lies there BATON_AFTER s later, with the door's fade
	_open_way() # art19 P1b-d: the doorway's light fades in, the goal + quest line appear; no card by itself any more

## One drawn line leaving him: `k` 0..1 = how far the unravelling is (hem first: low lines early, high ones late).
## art21 P1.3 (owner msg 37892: the round-19 beat threw 0.4-1.4 m white sticks 30 m up and 14 m sideways): a FINE line
## (BEAT_LINE_LEN x BEAT_LINE_W m), drifting up BEAT_RISE m and at most BEAT_SIDE m sideways, fast start and slow end,
## fading 0.9 -> 0 over the last BEAT_FADE of its flight, a small spin; freed only when it is invisible.
const BEAT_LINE_LEN := Vector2(0.25, 0.7)
const BEAT_LINE_W := 0.012
const BEAT_RISE := Vector2(8.0, 14.0)
const BEAT_SIDE := 2.0
const BEAT_FLIGHT := 6.0
const BEAT_FADE := 0.45
const BEAT_SPIN := 1.5
## art22 P3 ADDENDUM (owner: the lines read as "sticks"): each line is a tapered stroke, full width over its first two
## thirds and narrowing to a point over its last BEAT_TAPER, like a pen stroke lifting off: one shared unit-length
## mesh, stretched to the line's length along x (the width is not scaled).
const BEAT_TAPER := 1.0 / 3.0
static var _beat_stroke: ArrayMesh
static func beat_stroke_mesh() -> ArrayMesh:
	if _beat_stroke != null:
		return _beat_stroke
	var h := BEAT_LINE_W * 0.5
	var xs := [-0.5, 0.5 - BEAT_TAPER, 0.5]
	var ws := [h, h, 0.0]
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var v := PackedVector3Array()
	for i in 2:
		for c in 4:
			var a: Vector2 = corners[c]
			var b: Vector2 = corners[(c + 1) % 4]
			var p0 := Vector3(xs[i], a.x * ws[i], a.y * ws[i])
			var p1 := Vector3(xs[i], b.x * ws[i], b.y * ws[i])
			var q0 := Vector3(xs[i + 1], a.x * ws[i + 1], a.y * ws[i + 1])
			var q1 := Vector3(xs[i + 1], b.x * ws[i + 1], b.y * ws[i + 1])
			v.append_array([p0, q0, q1, p0, q1, p1])
	v.append_array([Vector3(-0.5, h, h), Vector3(-0.5, -h, -h), Vector3(-0.5, -h, h)])
	v.append_array([Vector3(-0.5, h, h), Vector3(-0.5, h, -h), Vector3(-0.5, -h, -h)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	_beat_stroke = ArrayMesh.new()
	_beat_stroke.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _beat_stroke

func _beat_line(k: float) -> void:
	var m := MeshInstance3D.new()
	m.name = "BeatLine"
	m.mesh = beat_stroke_mesh()
	m.scale = Vector3(randf_range(BEAT_LINE_LEN.x, BEAT_LINE_LEN.y), 1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.97, 0.96, 0.92, 0.9)
	mat.disable_receive_shadows = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED # the stroke's winding is not checked; draw both faces
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_to_group("beat_lines")
	add_child(m)
	m.global_position = _beat_at + Vector3(randf_range(-0.7, 0.7), lerpf(0.2, 2.8, k) + randf_range(-0.3, 0.3), randf_range(-0.6, 0.6))
	m.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	var to := m.global_position + Vector3(randf_range(-BEAT_SIDE, BEAT_SIDE), randf_range(BEAT_RISE.x, BEAT_RISE.y), randf_range(-BEAT_SIDE, BEAT_SIDE))
	var tw := m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "global_position", to, BEAT_FLIGHT).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "rotation:y", m.rotation.y + randf_range(-BEAT_SPIN, BEAT_SPIN), BEAT_FLIGHT)
	tw.tween_property(mat, "albedo_color", Color(BEAT_INK.r, BEAT_INK.g, BEAT_INK.b, 0.9), BEAT_INK_TIME).set_delay(BEAT_INK_AT) # up past the roof line: ink on the sky
	tw.tween_property(mat, "albedo_color:a", 0.0, BEAT_FLIGHT * BEAT_FADE).set_delay(BEAT_FLIGHT * (1.0 - BEAT_FADE))
	m.set_meta("y0", m.global_position.y)
	tw.chain().tween_callback(m.queue_free)

## The drawn lines don't vanish: they drift up and away, like seeds. (Kept for callers; the death beat uses _beat_line.)
func _drift_lines(at: Vector3) -> void:
	_beat_at = at
	for i in 16:
		_beat_line(randf())

func chapter_end() -> void:
	if end_card != null:
		return
	if player and player.stage_cam_on():
		player.clear_stage_cam(0.6)
	_set_flag("belfry_moth_down")
	_set_flag("chapter1_done")
	if not _wayout_qa:
		# QA19-02: a tab closed / reload on the card must Continue at the hub's west gate (what F does), not at the Belfry entrance with no goal
		Save.data["flags"]["arrive_from"] = "belfry"
		Save.data["scene"] = Save.HUB
		Save.write()
	end_card = CanvasLayer.new()
	end_card.layer = 9
	add_child(end_card)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box != null and box.panel.visible:
		box.layer = 10 # art19 P1g: the card can come while the 'down' lines still play: they finish over it, readable
	var bg := ColorRect.new()
	bg.color = Color(0.95, 0.94, 0.91, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate.a = 0.0
	end_card.add_child(bg)
	# art23 P3.1 (eval 22, gap 7.4): the text had come in WITH the veil (children of bg), so Teo and the Belfry showed
	# through it as grey shapes. Now the veil closes first (opaque at 1.6 s), then the text comes in over paper.
	var text := Control.new()
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.modulate.a = 0.0
	end_card.add_child(text)
	var lines := [
		["CHAPTER ONE  ·  KINDLING", 34, 230],
		["Back outside, the Saltgrass waystone glows.", 22, 330],
		["Where the grey figure stood on the horizon, it is white now, all the way to the ground.", 22, 366],
		["[F]  return to Thistlecombe", 18, 520],
	]
	if Save.flag("cantor_baton"): # art25 P0.4: what he carried out
		lines.insert(3, ["Carried out: the Cantor's baton.", 18, 410])
	card_texts.clear()
	for l in lines:
		card_texts.append(l[0])
	var hint: Label
	for l in lines:
		var lab := Label.new()
		hint = lab
		lab.text = l[0]
		lab.position = Vector2(0, l[2])
		lab.size = Vector2(1280, 50)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", l[1])
		lab.add_theme_color_override("font_color", Color(0.14, 0.14, 0.16))
		text.add_child(lab)
	_card_ready = false
	hint.modulate.a = 0.0 # "[F] return" shows only once F works
	var tw := create_tween()
	tw.tween_property(bg, "modulate:a", 1.0, 1.6)
	tw.tween_property(text, "modulate:a", 1.0, 0.6)
	tw.tween_callback(func(): _qa_say("card"))
	tw.tween_interval(1.5)
	tw.tween_callback(func(): _card_ready = true)
	tw.tween_property(hint, "modulate:a", 1.0, 0.6)
	if has_node("/root/Music"):
		get_node("/root/Music").play_song("kindled", true) # the credits song; the end cue comes back after it
	chapter_ended.emit()

## art16 P4c: on the web ?qa=belfry run, tools/shot_web.py sets window.paleDrain = true after its flooded frames;
## the belfry then drains at once (the braziers' end state) for drained.png. Polled twice a second, QA runs only.
var _qa_drain_poll := false
var _qa_drain_t := 0.0

func _poll_qa_drain(delta: float) -> void:
	_qa_drain_t += delta
	if _qa_drain_t < 0.5:
		return
	_qa_drain_t = 0.0
	# art17 P5: window.paleGo = "vestry" | "nave" moves Teo there (vestry.png, and drained.png from the top camera:
	# round 16's route had walked Teo out of the south door before the drain, so drained.png showed the outside).
	var go = JavaScriptBridge.eval("(function(){ var g = window.paleGo || ''; window.paleGo = ''; return g; })()", true)
	if go is String and go != "" and player:
		player.global_position = Vector3(11, 1, -9) if go == "vestry" else Vector3(0, 1, -6)
		player.velocity = Vector3.ZERO
		print("QA belfry: at %s" % go)
	# art18 P0: rounds 16 and 17 never printed "drained" although the native _drain(true) works: the old check compared
	# the JS boolean with `== true`, and a type error there ends this function silently in a release web build. Read a
	# String instead (as paleGo above, which works) and say both steps.
	var dr = JavaScriptBridge.eval("(function(){ var d = window.paleDrain === true; window.paleDrain = false; return d ? 'yes' : ''; })()", true)
	if str(dr) == "yes":
		print("QA belfry: drain asked (drained already: %s)" % str(is_drained()))
		if not is_drained():
			_drain(true)
		print("QA belfry: drained")

## art17 P1f: console lines for tools/shot_web.py (and the LEAD's ruler): once per entry into the TOP view, when the 0.6 s
## blend has finished, "QA belfry: top pitch 80.0 focus (x, z)"; then, once, the first moment >= 3 enemy shots are in the
## air while Teo is in the nave or vestry: "QA belfry: shots N teo (x, z)" (fight.png is taken right after it).
var _qa_top_said := false
var _qa_shots_said := false

func _qa_top_lines() -> void:
	var top := player.cam_mode == CameraZone.Mode.TOP and player.cam_blend >= 1.0 and is_instance_valid(player.cam_zone)
	if not top:
		if player.cam_mode != CameraZone.Mode.TOP:
			_qa_top_said = false
			_qa_shots_said = false
		return
	if not _qa_top_said:
		_qa_top_said = true
		var f: Vector3 = player.cam_zone.top_focus(player.global_position)
		var tb := teo_screen_px()
		print("QA belfry: top pitch %.1f focus (%.2f, %.2f) teo_px %.0f teo_box %.0fx%.0f" % [top_pitch_deg(), f.x, f.z, tb.y, tb.x, tb.y])
	if not _qa_shots_said:
		var n := get_tree().get_nodes_in_group("glyph_shots").size()
		if n >= 3:
			_qa_shots_said = true
			print("QA belfry: shots %d teo (%.2f, %.2f)" % [n, player.global_position.x, player.global_position.z])

## art17 P1 acceptance: Teo's on-screen box (width, height) in px scaled to a 720-px-high frame, from his skeleton's
## bone positions in the current pose, each padded 0.06 m (skin over the bone) in x and z and 0.1 m up, plus the feet on the ground (the
## QA line's teo_px = the height; target 36-44 at 80 deg). Mesh AABBs are the T-pose (1.86 m wide): not used.
func teo_screen_px() -> Vector2:
	var cam := player.view_cam if player != null and player.view_cam != null else get_viewport().get_camera_3d()
	if cam == null or player.model == null or player.model.skeleton == null:
		return Vector2.ZERO
	var sk: Skeleton3D = player.model.skeleton
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var pts: Array[Vector3] = [player.global_position - Vector3(0, 0.9, 0)]
	for b in sk.get_bone_count():
		pts.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
	for q0 in pts:
		for d in [Vector3.ZERO, Vector3(0.06, 0, 0), Vector3(-0.06, 0, 0), Vector3(0, 0, 0.06), Vector3(0, 0, -0.06), Vector3(0, 0.1, 0)]:
			var q: Vector3 = q0 + d
			if cam.is_position_behind(q):
				continue
			var sp := cam.unproject_position(q)
			lo = lo.min(sp)
			hi = hi.max(sp)
	if lo.x > hi.x:
		return Vector2.ZERO
	return (hi - lo) * (720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0))

## Pitch of the view camera below the horizon, degrees (80 in the nave's TOP view since art17).
func top_pitch_deg() -> float:
	var cam := player.view_cam if player != null and player.view_cam != null else get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	return rad_to_deg(asin(clampf(cam.global_basis.z.y, -1.0, 1.0)))

func _process(_delta: float) -> void:
	_update_seal(_delta)
	if _qa_drain_poll:
		_poll_qa_drain(_delta)
	if reveal_t >= 0.0:
		_reveal_step(_delta)
	if beat_t >= 0.0:
		_beat_step(_delta)
	_place_teo_fill()
	if _beat_cam_hold >= 0.0:
		_beat_cam_hold -= _delta
		if _beat_cam_hold < 0.0 and player and end_card == null:
			player.clear_stage_cam(BEAT_CAM_BACK)
	_watch_respawn()
	_baton_step(_delta)
	if _dialogue_busy():
		_dlg_frame = Engine.get_process_frames()
	if player == null:
		return
	_wayout_step(_delta)
	_update_outside_day()
	update_pier_fade(_delta)
	update_nave_fade(_delta)
	_qa_top_lines()
	var u := nearest_use() if end_card == null else ""
	prompt.visible = u != "" and not _box_blocks_use() # art26 P1b.1 (QA25-02): a strip line no longer hides it
	if u == "baton":
		prompt.text = "[F]  take the baton"
	else:
		prompt.text = "[F]  pick up the satchel" if u == "satchel" else "[F]  light the brazier (%s)" % (MARKS[int(u.substr(7))] if u.begins_with("brazier") else "")
	if _auto_lock and is_instance_valid(moth) and player.cam_mode == CameraZone.Mode.ORBIT:
		# eval 04 MUST 2: without this a player who never presses Tab fights with the Moth above the frame
		_auto_lock = false
		if not is_instance_valid(player.lock_target):
			player.lock_target = moth
			player.lock_changed.emit(moth)
	if not boss_started and player.global_position.z < CHAMBER_Z and player.global_position.y > -5.0:
		start_boss()
	if player.global_position.z > EXIT_Z and end_card == null:
		if Save.flag("belfry_moth_down") and not Save.flag("chapter1_done"):
			# art19 P1g: one step outside after the Cantor = the chapter card (its text is true now)
			player.input_locked = true
			player.velocity = Vector3.ZERO
			chapter_end()
		elif travel_enabled:
			travel_enabled = false
			_set_flag("arrive_from", "belfry") # art19 P1h: the Downs put Teo on the north road, facing south
			Save.travel(Save.FIELD)

## art12 (spec 12 P2b, replaces the round-10 pier fade and the round-11 wall fade, which set
## GeometryInstance3D.transparency: never drawn by the Compatibility renderer, QA11-01). While the fight is on, every
## node in group cam_fade (9 piers, 4 tower corners, 4 stair-head walls, 2 roof posts + beam) whose world AABB grown
## by 0.3 m crosses camera -> Cantor (3 heights) or camera -> Teo's chest, or holds the camera, goes to CamFade 0.8 in
## 0.15 s; stair-head walls also go to 0.6 while the camera is within STAIR_NEAR of their box (P3a); else back to 0
## (= original material). Colliders stay. `cam_pos` lets tests drive it.
func update_pier_fade(delta: float, cam_pos = null) -> void:
	var cp = null
	if boss_started and chamber != null and is_instance_valid(moth):
		if cam_pos is Vector3:
			cp = cam_pos
		else:
			var cam := get_viewport().get_camera_3d()
			if cam != null:
				cp = cam.global_position
	if cp == null and not _any_faded:
		return
	_update_fades(delta, cp)

var _any_faded := false

## art13 (spec 13 P4 = QA11-11): in the nave's top-down view a wall pier (NavePier0..8, belfry_set.gd) whose world AABB
## grown by 0.3 m crosses camera -> Teo (+1.2 m chest, +0.4 m knees) goes to CamFade 0.8 in 0.15 s; back to 0 (= the
## original material) when clear or when the view is not TOP. Colliders stay. `cam_pos` lets tests drive it.
var _nave_faded := false

func update_nave_fade(delta: float, cam_pos = null) -> void:
	var top := player != null and player.cam_mode == CameraZone.Mode.TOP
	if not top and not _nave_faded:
		return
	var cp = cam_pos
	if top and not (cp is Vector3):
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			cp = cam.global_position
	var any := false
	for n in get_tree().get_nodes_in_group("nave_pier"):
		var gi := n as GeometryInstance3D
		if gi == null or not gi.is_inside_tree() or not is_ancestor_of(gi):
			continue
		var goal := 0.0
		if top and str(gi.name).begins_with("SouthWall"):
			goal = 1.0 # art16 P4f (QA15-06): fixed top-down rooms never draw the near wall (colliders stay)
		elif top and cp is Vector3:
			var grown: AABB = (gi.global_transform * gi.get_aabb()).grow(0.3)
			for h in [1.2, 0.4]:
				if grown.intersects_segment(cp, player.global_position + Vector3(0, h, 0)) != null:
					goal = 0.8
					break
		if goal > 0.0 or CamFade.current(gi) > 0.0:
			CamFade.ease_to(gi, goal, delta)
		if CamFade.current(gi) > 0.0:
			any = true
	_nave_faded = any

func _update_fades(delta: float, cp) -> void:
	var targets: Array[Vector3] = []
	if cp is Vector3:
		for h in [0.2, 1.4, 2.6]:
			targets.append(moth.global_position + Vector3(0, h, 0))
		if player:
			targets.append(player.global_position + Vector3(0, 1.2, 0))
	var any := false
	for n in get_tree().get_nodes_in_group("cam_fade"):
		var gi := n as GeometryInstance3D
		if gi == null or not gi.is_inside_tree() or not is_ancestor_of(gi) or gi.is_in_group("nave_pier"):
			continue
		var goal := 0.0
		if cp is Vector3:
			var box: AABB = gi.global_transform * gi.get_aabb()
			var grown := box.grow(0.3)
			if grown.has_point(cp):
				goal = 0.8
			else:
				for t in targets:
					if grown.intersects_segment(cp, t) != null:
						goal = 0.8
						break
			var near_r := maxf(NEAR_FADE_R, float(gi.get_meta("near_fade", 0.0)))
			if goal < 0.6 and box.grow(near_r).has_point(cp):
				goal = 0.6
		CamFade.ease_to(gi, goal, delta)
		if CamFade.current(gi) > 0.0:
			any = true
	_any_faded = any

# ---------- art19 P1: the way out (spec 19 MAIN P1; real game: control comes back inside the boss room, the way out
# is a lit doorway = the brightest patch in frame, then a white loader instead of a walk back; Automata opera boss
# @ 1:26:59-1:27:23, Replicant Lost Shrine @ 1:04:44-1:05:41; APPENDIX Q of iter_19/spec.md) ----------
const DOOR_X := Vector2(5.0, 7.0)    # the opening in the back wall, above the east rubble step (x 4.75..7.25)
const DOOR_SILL := -12.8             # = the east step's top
const DOOR_H := 3.0
const DOOR_Z := -35.0                # the back wall's front face (LANE.z - 2.0)
const DOOR_RECESS := 0.5
const DOOR_FADE := 0.6               # the light fades in over this from _end_beat
const DOOR_AMBER := Color(1.0, 0.74, 0.42)
const DOOR_CORE := Color(1.0, 0.93, 0.78)
const DOOR_GAIN := 1.6               # unshaded albedo gain (filmic tonemap, white 5.0): tuned on the look_wayout frame
const DOOR_LIGHT_COLOR := Color(1.0, 0.72, 0.36)
const DOOR_LIGHT_ENERGY := 3.0
const DOOR_LIGHT_RANGE := 7.0
const DOOR_LIGHT_POS := Vector3(6.0, -11.6, -34.0)
## art20 P6 (eval 19: light on the step 1.25x the lane floor, want >= 1.4x): a spot straight down on the east step in
## front of the doorway, faded in with the door; it reaches neither the lane floor at x 0 nor the wall 3 m west.
const STEP_LIGHT_POS := Vector3(6.0, -10.3, -33.4)
const STEP_LIGHT_ENERGY := 7.0   # art21 P1.4: 4.0 read 1.27x the lane floor (MAIN 20, 20:55; want >= 1.4x); 1.6 before that
## art20 P6 (eval 19: the floor in the south door's corners read 0.219, want 0.25-0.50): daylight from the door itself.
const DOOR_DAY_LIGHT_POS := Vector3(0.0, 1.3, 1.8)
const DOOR_DAY_LIGHT_ENERGY := 0.9
const RAMP_RUN := 2.4                # 4 prisms, 2.4 m long, 1.2 m rise (26.6 deg), 4 m deep
const RAMP_RISE := 1.2
const RAMP_T := 0.7                  # slab thickness under the slope (hidden in the floor and the step)
const HINT_AFTER := 12.0
const HINT_TEXT := "The east wall is open: up the rubble."
const CUT_X := Vector2(5.2, 6.8)
const CUT_FEET_Y := -12.9
const CUT_IN := 0.25
const CUT_OUT := 0.6
const CUT_FREE_ALPHA := 0.15         # input comes back once the white is this thin (0.25 + 0.51 = 0.76 s locked)
const NAVE_SPOT := Vector3(0, 1.0, -19.5)
const PLUG_POS := Vector3(0, 1.1, -21.2)
const PLUG_SIZE := Vector3(3.6, 2.2, 1.6)
const DAY_CREAM := Color(0.97, 0.95, 0.88)
const DAY_GAIN := 1.5
const WEDGE_ALPHA := 0.65            # at the door; ADDENDUM 1 §3 (0.55 read 0.74 on the dark drained floor)
const WEDGE_W := Vector2(3.2, 1.6)   # width at the door (z 2.3) and at z -2.5
const WEDGE_Z := Vector2(2.3, -2.5)
var way_open := false
var door_k := 0.0
var cut_t := -1.0
var cut_locked_s := 0.0              # how long the cut held Teo (tests: <= 0.9 s)
var hint_shown := 0
var _door_t := -1.0
var _cut_swapped := false
var _cut_freed := false
var _way_applied := false
var _shaft_open := false
var _door_plug: CSGBox3D
var _door_root: Node3D
var _door_mat: ShaderMaterial
var _door_light: OmniLight3D
var _step_light: SpotLight3D
var _ramps: Array[CSGBox3D] = []
var _shaft_zone: CameraZone
var _top_zone: CameraZone
var _daylight: Node3D
var _wayout_qa := false
var _qa_wo_said := {}
const QA_WAYOUT_WAIT := 4.6

const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;
uniform vec3 col : source_color = vec3(1.0, 0.74, 0.42);
uniform vec3 core : source_color = vec3(1.0, 0.93, 0.78);
uniform float k = 1.0;
uniform float gain = 1.6;
uniform vec2 core_at = vec2(0.5, 0.62);
uniform vec3 base : source_color = vec3(0.0);
void fragment() {
	float c = 1.0 - smoothstep(0.0, 0.8, distance(UV, core_at));
	// art24 P2.3 (QA22-02): with the light still off (k 0, the death beat) the opening reads as the nave's dark stone
	// receding (base, a touch lighter at the core), never as a pure-black hole beside the dying Cantor
	ALBEDO = max(mix(col, core, c) * gain * k, base * (0.8 + 0.4 * c));
}
"""
## art24 P2.3: the unlit doorway (sRGB; luma ~0.13, the shadowed nave stone beside it in end_2.2 reads 0.12-0.2)
const DOOR_DARK := Color(0.135, 0.125, 0.115)
## art24 P2.4 (QA22-03): the drifting lines turn to ink once they are up in the white sky (they were 1 px grey on
## near-white, noise); ink as everywhere else (spec 24 P2.4)
const BEAT_INK := Color(0.07, 0.07, 0.09)
const BEAT_INK_AT := 0.45
const BEAT_INK_TIME := 0.35
## art21 P1.1 (owner msg 37892: on the chapter card Teo stood on a glowing white slab, luma 0.92-0.96 over 36 % of the
## lower frame): OutsideDay draws with this. `a` 1 = the old white ground (gain DAY_GAIN, hard edges), seen from inside
## over the low south wall; `a` OUT_POOL_ALPHA = a soft cream pool on the paving (gain 1.0, edges and the far end fade),
## the paving's texture showing through. _update_outside_day() drives it from Teo's z (and the camera's): no pop.
const OUT_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back, blend_mix, depth_draw_never;
uniform vec3 col : source_color = vec3(0.97, 0.95, 0.88);
uniform vec3 core : source_color = vec3(1.0, 1.0, 0.97);
uniform float gain = 1.5;
uniform vec2 core_at = vec2(0.5, 0.8);
uniform float a = 1.0;
uniform float soft = 0.0;
void fragment() {
	float c = 1.0 - smoothstep(0.0, 0.8, distance(UV, core_at));
	ALBEDO = mix(col, core, c) * gain;
	// PlaneMesh UV.y runs -z -> +z: 0 = the door end, 1 = the far (south) end; the pool is strongest at the door
	float edge = smoothstep(0.0, 0.3, min(UV.x, 1.0 - UV.x)) * (1.0 - smoothstep(0.05, 1.0, UV.y));
	ALPHA = a * mix(1.0, edge, soft);
}
"""
const OUT_POOL_ALPHA := 0.24
const OUT_FADE_Z := Vector2(1.0, 3.0)   # Teo's z: white up to the threshold, a soft pool from one step outside
var _out_mat: ShaderMaterial
var _out_k := -1.0

func _update_outside_day() -> void:
	if _out_mat == null or player == null:
		return
	var z := player.global_position.z
	var cam := get_viewport().get_camera_3d()
	if cam:
		z = maxf(z, cam.global_position.z - 1.0) # a camera that has gone out of the door sees the pool too
	var k := smoothstep(OUT_FADE_Z.x, OUT_FADE_Z.y, z)
	if end_card != null:
		k = 1.0
	if absf(k - _out_k) < 0.005:
		return
	_out_k = k
	_out_mat.set_shader_parameter("a", lerpf(1.0, OUT_POOL_ALPHA, k))
	_out_mat.set_shader_parameter("soft", k)
	_out_mat.set_shader_parameter("gain", lerpf(DAY_GAIN, 1.0, k))

func outside_day_info() -> Dictionary:
	return {"k": _out_k, "a": float(_out_mat.get_shader_parameter("a")) if _out_mat else -1.0}

## The daylight wedge on the nave floor: a trapezoid (WEDGE_W at the door -> narrower to the north), additive, its
## alpha WEDGE_ALPHA at the door falling to 0 at the far end. PlaneMesh UV.y runs -z -> +z (north -> door).
const WEDGE_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
uniform vec3 col : source_color = vec3(0.97, 0.95, 0.88);
uniform float alpha_door = 0.65;
uniform float w_door = 3.2;
uniform float w_far = 1.6;
void fragment() {
	float v = UV.y;
	float half_w = mix(w_far, w_door, v) * 0.5;
	float x = abs(UV.x - 0.5) * w_door;
	float edge = 1.0 - smoothstep(half_w - 0.18, half_w, x);
	float a = alpha_door * smoothstep(0.0, 1.0, v) * edge;
	ALBEDO = col * a;
}
"""

static func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

func _set_flag(name: String, value = true) -> void:
	if _wayout_qa:
		Save.data["flags"][name] = value # qa runs keep their flags in memory (as the other qa modes)
	else:
		Save.set_flag(name, value)

func _qa_say(what: String) -> void:
	if _wayout_qa and not _qa_wo_said.has(what):
		_qa_wo_said[what] = true
		print("QA wayout: " + what)

## The back wall in pieces round the doorway (x 5..7, sill -12.8, 3 m high, 0.5 m recess). Until the door opens a
## plug fills the recess, so the wall reads whole in the fight (the world surface is world-space: no seams).
func _build_back_wall() -> void:
	var zc := DOOR_Z - 0.4
	var bot := LANE.y - 1.0
	var top := LANE.y + 7.0
	var x0 := DOOR_X.x
	var x1 := DOOR_X.y
	var head := DOOR_SILL + DOOR_H
	_box(self, Vector3((-15.0 + x0) * 0.5, LANE.y + 3.0, zc), Vector3(x0 + 15.0, 8, 0.8), STONE)
	_box(self, Vector3((x1 + 15.0) * 0.5, LANE.y + 3.0, zc), Vector3(15.0 - x1, 8, 0.8), STONE)
	_box(self, Vector3((x0 + x1) * 0.5, (bot + DOOR_SILL) * 0.5, zc), Vector3(x1 - x0, DOOR_SILL - bot, 0.8), STONE)
	_box(self, Vector3((x0 + x1) * 0.5, (head + top) * 0.5, zc), Vector3(x1 - x0, top - head, 0.8), STONE)
	var back := 0.8 - DOOR_RECESS
	_box(self, Vector3((x0 + x1) * 0.5, DOOR_SILL + DOOR_H * 0.5, DOOR_Z - 0.8 + back * 0.5), Vector3(x1 - x0, DOOR_H, back), STONE)
	_door_plug = _box(self, Vector3((x0 + x1) * 0.5, DOOR_SILL + DOOR_H * 0.5, DOOR_Z - DOOR_RECESS * 0.5), Vector3(x1 - x0, DOOR_H, DOOR_RECESS), STONE)
	_door_plug.name = "DoorPlug"
	# The doorway itself (hidden until the beat opens it): lamp-amber inner plane, ink jambs + lintel, one amber light.
	_door_root = Node3D.new()
	_door_root.name = "WayOutDoor"
	_door_root.visible = false
	add_child(_door_root)
	var q := MeshInstance3D.new()
	q.name = "DoorGlow"
	var qm := QuadMesh.new()
	qm.size = Vector2(x1 - x0, DOOR_H)
	q.mesh = qm
	q.position = Vector3((x0 + x1) * 0.5, DOOR_SILL + DOOR_H * 0.5, DOOR_Z - DOOR_RECESS + 0.01)
	_door_mat = _shader_mat(GLOW_SHADER)
	_door_mat.set_shader_parameter("col", DOOR_AMBER)
	_door_mat.set_shader_parameter("core", DOOR_CORE)
	_door_mat.set_shader_parameter("gain", DOOR_GAIN)
	_door_mat.set_shader_parameter("k", 0.0)
	_door_mat.set_shader_parameter("base", DOOR_DARK)
	q.material_override = _door_mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door_root.add_child(q)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = BEAT_INK # art24 P2.3: was (0.05, 0.05, 0.06), the doorway box's p01 must stay >= 0.06
	ink.disable_fog = true
	for j in [[Vector3(x0 + 0.03, DOOR_SILL + DOOR_H * 0.5, DOOR_Z - DOOR_RECESS * 0.5), Vector3(0.1, DOOR_H, DOOR_RECESS + 0.02)],
			[Vector3(x1 - 0.03, DOOR_SILL + DOOR_H * 0.5, DOOR_Z - DOOR_RECESS * 0.5), Vector3(0.1, DOOR_H, DOOR_RECESS + 0.02)],
			[Vector3((x0 + x1) * 0.5, head - 0.04, DOOR_Z - DOOR_RECESS * 0.5), Vector3(x1 - x0 + 0.06, 0.12, DOOR_RECESS + 0.02)]]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = j[1]
		m.mesh = bm
		m.material_override = ink
		m.position = j[0]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_door_root.add_child(m)
	_door_light = OmniLight3D.new()
	_door_light.name = "DoorLight"
	_door_light.light_color = DOOR_LIGHT_COLOR
	_door_light.omni_range = DOOR_LIGHT_RANGE
	_door_light.light_energy = 0.0
	_door_light.shadow_enabled = false
	_door_light.position = DOOR_LIGHT_POS
	_door_root.add_child(_door_light)
	_step_light = SpotLight3D.new()
	_step_light.name = "StepLight"
	_step_light.light_color = DOOR_LIGHT_COLOR
	_step_light.spot_range = 5.0   # 2.5 m above the step top (-12.8): less falloff at the step than with 4.0
	_step_light.spot_angle = 45.0   # the pool covers the whole step top in front of the doorway (x 5.2...6.8)
	_step_light.light_energy = 0.0
	_step_light.shadow_enabled = false
	_step_light.position = STEP_LIGHT_POS
	_step_light.rotation_degrees = Vector3(-90, 0, 0)
	_door_root.add_child(_step_light)

## Beat 1.5 s (the stage camera on the sky): the plug goes, the doorway (dark until _end_beat) and the 4 ramps appear.
func _open_shaft() -> void:
	if _shaft_open:
		return
	_shaft_open = true
	if is_instance_valid(_door_plug): # hidden, not freed: TopRoom keeps a list of the Belfry's walls
		_door_plug.visible = false
		_door_plug.use_collision = false
	if _door_root:
		_door_root.visible = true
	_build_ramps()

## 4 rubble ramps: both faces of both steps, top line from the floor (y -14) to the step top (-12.8) over 2.4 m.
## A tilted slab: the top face is the slope, the rest hides in the floor and the step. Teo inside one is lifted out.
func _build_ramps() -> void:
	var ang := atan2(RAMP_RISE, RAMP_RUN)
	var l := sqrt(RAMP_RUN * RAMP_RUN + RAMP_RISE * RAMP_RISE)
	var floor_y := LANE.y
	for cx in [-6.0, 6.0]:
		for side in [-1, 1]: # -1 = the west face (rises toward +x), +1 = the east face (falls toward +x)
			var face: float = cx + side * 1.25
			var lo := Vector3(face + side * RAMP_RUN, floor_y, LANE.z)
			var hi := Vector3(face, floor_y + RAMP_RISE, LANE.z)
			var rz := ang if side < 0 else -ang
			var n := Vector3(-sin(rz), cos(rz), 0.0)
			var c := (lo + hi) * 0.5 - n * RAMP_T * 0.5
			var b := _box(self, c, Vector3(l, RAMP_T, 4.0), STONE)
			b.rotation.z = rz
			b.name = "Ramp%s%s" % ["W" if cx < 0 else "E", "w" if side < 0 else "e"]
			_ramps.append(b)
			if player and is_instance_valid(player):
				var p := player.global_position
				var x0 := minf(lo.x, hi.x)
				var x1 := maxf(lo.x, hi.x)
				if p.x > x0 and p.x < x1 and absf(p.z - LANE.z) < 2.0:
					var surf := floor_y + RAMP_RISE * (1.0 - absf(p.x - face) / RAMP_RUN)
					var feet := p.y - 0.9
					if feet < surf and feet > floor_y - 0.5:
						player.global_position.y = surf + 0.9 + 0.05

## Ramp top height at x in the shaft (-1 = no ramp there); tests and the bot use it.
func ramp_height(x: float) -> float:
	for cx in [-6.0, 6.0]:
		for side in [-1, 1]:
			var face: float = cx + side * 1.25
			var d: float = (x - face) * side
			if d >= 0.0 and d <= RAMP_RUN:
				return LANE.y + RAMP_RISE * (1.0 - d / RAMP_RUN)
	return -1.0

## _end_beat: the way is open. The doorway's light fades in over DOOR_FADE, the goal goes on the door, the quest line
## "Leave the Belfry (south door)" comes (the HUD toasts it once: wayfinder reads `way_open`).
func _open_way() -> void:
	_open_shaft()
	way_open = true
	_door_t = 0.0

func _set_door_k(k: float) -> void:
	door_k = k
	if _door_mat:
		_door_mat.set_shader_parameter("k", k)
	if _door_light:
		_door_light.light_energy = DOOR_LIGHT_ENERGY * k
	if _step_light:
		_step_light.light_energy = STEP_LIGHT_ENERGY * k

func _wayout_step(delta: float) -> void:
	if not way_open:
		return
	if _door_t >= 0.0:
		_door_t += delta
		_set_door_k(clampf(_door_t / DOOR_FADE, 0.0, 1.0))
		if door_k >= 1.0:
			_qa_say("shaft")
		if hint_shown == 0 and not _cut_swapped and cut_t < 0.0 and _door_t >= HINT_AFTER and end_card == null:
			hint_shown += 1
			if not (Save.flag("cantor_baton") and on_east_step()): # art25 P0.4: he found the way already
				get_tree().call_group("hud", "toast", HINT_TEXT)
	if cut_t >= 0.0:
		_cut_step(delta)
	elif not _cut_swapped and end_card == null and _in_cut_box():
		_start_cut()

func _in_cut_box() -> bool:
	var p := player.global_position
	return p.y < -5.0 and p.y - 0.9 >= CUT_FEET_Y and p.x >= CUT_X.x and p.x <= CUT_X.y and player.state != Player.State.DEAD

## The white cut: white in CUT_IN, the swap on the white frame, CUT_OUT back; Teo is free again once the white is
## under CUT_FREE_ALPHA (0.76 s locked in all). The 'down' strip lines keep playing across it; no new cue.
func _start_cut() -> void:
	cut_t = 0.0
	cut_locked_s = 0.0
	_cut_freed = false
	player.input_locked = true
	player.velocity = Vector3.ZERO

func _cut_step(delta: float) -> void:
	cut_t += delta
	if not _cut_freed:
		cut_locked_s = cut_t
	if not _cut_swapped:
		_flash.color.a = clampf(cut_t / CUT_IN, 0.0, 1.0)
		if cut_t >= CUT_IN:
			_flash.color.a = 1.0
			_cut_swapped = true
			_set_flag("belfry_way_out")
			_apply_way_out()
			_place_in_nave(true)
			_baton_to_nave() # art26 P1b.2: not taken in the shaft -> it waits in the nave on the way out
		return
	var a := clampf(1.0 - (cut_t - CUT_IN) / CUT_OUT, 0.0, 1.0)
	_flash.color.a = a
	if not _cut_freed and a <= CUT_FREE_ALPHA:
		_cut_freed = true
		player.input_locked = false
	if a <= 0.0:
		cut_t = -1.0
		_qa_say("nave")

## Teo in the drained nave just south of the plugged stair, facing south (+z), the TOP camera snapped (no blend
## through the void). `from_shaft`: also leave the shaft's SIDE zone and drop any stage camera / lock.
func _place_in_nave(from_shaft: bool) -> void:
	player.global_position = NAVE_SPOT
	player.velocity = Vector3.ZERO
	player.spawn_point = NAVE_SPOT
	if player.body:
		player.body.rotation.y = 0.0
	if from_shaft:
		player.clear_stage_cam(0.0)
		_beat_cam_hold = -1.0
		player.lock_target = null
		if _shaft_zone:
			player.exit_cam_zone(_shaft_zone)
	if _top_zone:
		player.enter_cam_zone(_top_zone)
	player.cam_blend = 1.0

## The Belfry after the Cantor: the chamber has fallen (hidden, its colliders off, the horizon glow gone), the stair
## mouth is plugged by rubble, nothing hostile is left, and (with belfry_moth_down) daylight stands in the south door.
func _apply_way_out() -> void:
	if _way_applied:
		return
	_way_applied = true
	way_open = true
	if chamber:
		chamber.visible = false
		for c in chamber.get_children():
			if c is CSGBox3D:
				(c as CSGBox3D).use_collision = false
	var glow := get_node_or_null("HorizonGlow")
	if glow:
		glow.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and is_ancestor_of(e):
			e.queue_free()
	for s in get_tree().get_nodes_in_group("glyph_shots"):
		if is_instance_valid(s):
			s.queue_free()
	var plug := Node3D.new()
	plug.name = "StairPlug"
	add_child(plug)
	_box(plug, PLUG_POS, PLUG_SIZE, STONE).name = "Plug"
	for blk in [[Vector3(-1.25, 0.35, -19.95), Vector3(1.0, 0.7, 0.8), Vector3(0.25, 0.6, 0.18)],
			[Vector3(1.3, 0.3, -19.75), Vector3(0.9, 0.6, 0.9), Vector3(-0.2, -0.4, 0.3)],
			[Vector3(0.35, 2.45, -21.0), Vector3(1.4, 0.7, 1.0), Vector3(0.1, 0.9, -0.35)]]:
		var b := _box(plug, blk[0], blk[1], STONE)
		b.rotation = blk[2]
		# art21 P1.2: the fallen blocks are the rubble's stone (dirtier, not greener), not the mossy wall
		b.material = WorldKit.surface("stone", 0.8, Color(0.6, 0.62, 0.64), {"grime": 0.45, "grime_height": 1.5, "moss": BelfrySet.RUBBLE_MOSS})
	if Save.flag("belfry_moth_down"):
		_build_daylight()

## The south door after the Cantor: the gap (x -2..2 at z 2.3) is white with daylight (the outside is white now), and a
## wedge of it lies on the floor inside, WEDGE_W wide, alpha WEDGE_ALPHA at the door -> 0 at z -2.5.
func _build_daylight() -> void:
	if _daylight:
		return
	_daylight = Node3D.new()
	_daylight.name = "Daylight"
	add_child(_daylight)
	var gap := MeshInstance3D.new()
	gap.name = "DoorDay"
	var gm := QuadMesh.new()
	gm.size = Vector2(4.0, 4.0)
	gap.mesh = gm
	gap.position = Vector3(0, 2.0, 2.62)
	gap.rotation.y = PI # faces north, into the nave
	var dm := _shader_mat(GLOW_SHADER)
	dm.set_shader_parameter("col", DAY_CREAM)
	dm.set_shader_parameter("core", Color(1, 1, 0.97))
	dm.set_shader_parameter("gain", DAY_GAIN)
	dm.set_shader_parameter("core_at", Vector2(0.5, 0.8))
	gap.material_override = dm
	gap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_daylight.add_child(gap)
	var out := MeshInstance3D.new()
	out.name = "OutsideDay"
	var om := PlaneMesh.new()
	om.size = Vector2(4.6, 5.0)
	out.mesh = om
	out.position = Vector3(0, 0.035, 5.1)
	# art21 P1.1: its own material (OUT_SHADER): full white while Teo is inside (the TOP camera sees it over the low
	# south wall), a soft cream pool on the paving once he walks out (_update_outside_day)
	_out_mat = _shader_mat(OUT_SHADER)
	_out_mat.set_shader_parameter("col", DAY_CREAM)
	_out_mat.set_shader_parameter("core", Color(1, 1, 0.97))
	_out_mat.set_shader_parameter("core_at", Vector2(0.5, 0.8))
	_out_k = -1.0
	out.material_override = _out_mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_daylight.add_child(out)
	var w := MeshInstance3D.new()
	w.name = "DayWedge"
	var pm := PlaneMesh.new()
	pm.size = Vector2(WEDGE_W.x, WEDGE_Z.x - WEDGE_Z.y)
	w.mesh = pm
	w.position = Vector3(0, 0.02, (WEDGE_Z.x + WEDGE_Z.y) * 0.5)
	var wm := _shader_mat(WEDGE_SHADER)
	wm.set_shader_parameter("col", DAY_CREAM)
	wm.set_shader_parameter("alpha_door", WEDGE_ALPHA)
	wm.set_shader_parameter("w_door", WEDGE_W.x)
	wm.set_shader_parameter("w_far", WEDGE_W.y)
	w.material_override = wm
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_daylight.add_child(w)
	var dl := OmniLight3D.new()
	dl.name = "DoorDayLight"
	dl.light_color = DAY_CREAM
	dl.omni_range = 3.6
	dl.light_energy = DOOR_DAY_LIGHT_ENERGY
	dl.shadow_enabled = false
	dl.position = DOOR_DAY_LIGHT_POS
	_daylight.add_child(dl)

## ?qa=wayout (web) / -- qa=wayout (native): the drained Belfry right after _end_beat without the fight (flags in
## memory only), Teo at x 0 in the shaft. Prints "QA wayout: shaft | nave | card"; the hub prints "hub".
func _qa_wayout_start(wait_snapshot := true) -> void:
	_wayout_qa = true
	spawn_enemies = false
	_drain(true)
	Save.data["flags"]["belfry_moth_down"] = true
	Save.data["flags"]["mirela_joined"] = true
	boss_started = true
	_drop_into_shaft()
	player.global_position = Vector3(0, LANE.y + 1.0, LANE.z)
	player.body.rotation.y = PI * 0.5
	if _shaft_zone:
		player.enter_cam_zone(_shaft_zone)
	player.cam_blend = 1.0
	_beat_lines = BEAT_LINES # no drawn lines at the origin
	_beat_at = LANE
	_beat.clear()
	_beat_sky(1.0) # the sky as the beat leaves it
	_open_shaft()
	if wait_snapshot:
		# the HUD takes its quest snapshot 1 s into the scene and the minimap waits 4 s for the area card: open the way
		# after both, so the toast and the goal come as in play
		player.input_locked = true
		await get_tree().create_timer(QA_WAYOUT_WAIT).timeout
	_end_beat()


# ---------- art25 P0: the Cantor's baton (spec 25 MAIN P0, brief iter_25/visual/BRIEF.md) ----------
## The one thing of him that was never drawn: when his lines leave through the roof, the baton he conducted every fan
## with falls and stays on the shaft's lane floor. One object, one flag (`cantor_baton`, read by the hub), one
## "Obtained" line. Real game: Replicant leaves ONE small white star glint on the altar step after a boss and names the
## item in a band (KHq3bFyyPtw @ 8:31:30-8:32:30); Automata prints "obtained" lines above the minimap while play goes on
## (LgRIzMbgv38 @ 1:27:00). No result banner, no loot screen, no pause, no camera move for the pick-up.
## Code-built, no new file: a turned rod 0.55 m (radius 0.018 -> 0.012 -> 0.003, his own proportions from
## choir_moth.gd), pale wood with an ink hull that never thins under ~1.3 px, a chalk-cream bone knob, a soft contact
## shadow, and a 4-point cream star 0.45 m above it with one small cream light. Not on the Pale shader: it is real.
const BATON_LEN := 0.55
const BATON_WOOD := Color(0.77, 0.67, 0.50)
const BATON_BONE := Color(0.97, 0.95, 0.88)
const BATON_INK := Color(0.07, 0.07, 0.09)
const BATON_AFTER := 0.6          # s after _end_beat (with the door's fade)
const BATON_DEFAULT_X := 2.0
const BATON_CLEAR := 2.0          # from Teo and from his drop point
const BATON_YAW := 8.0            # deg off the lane axis: not ruler-straight
const BATON_LIFT := 0.6           # m in front of Teo, chest height
const BATON_RISE := 0.35
const BATON_TURN := 1.2
const BATON_FADE := 0.25
const BATON_LOCK := 0.25          # s Teo stands for the take (spec: <= 0.4)
const GLINT_UP := 0.45
const GLINT_SIZE := 0.6           # m: the star's quad; the arms reach ~0.9 of it (23-33 px at 62 px/m with the pulse)
const GLINT_GAIN := 3.0           # filmic, white 5: cream x 1.6 maps to luma ~0.89; x 3.0 to ~0.96 (ruler W1 >= 0.92)
const GLINT_PULSE := 1.6
const GLINT_LIGHT := 1.5
## Flat stretches of the lane (x ranges of the rod's centre): clear of both rubble steps and their ramps by a rod-half.
const BATON_FLATS := [Vector2(-14.3, -9.95), Vector2(-2.05, 2.05), Vector2(9.95, 14.3)]
var baton: Node3D
var baton_x := 0.0
var _baton_t := -1.0
var _baton_taken_t := -1.0
var _baton_lock_t := -1.0
var baton_lock_s := 0.0           # tests: how long the take held Teo
var _drop_px := 0.0
var _baton_mats: Array = []       # StandardMaterial3D / ShaderMaterial of the rod (for the fade)
var _glint_mat: ShaderMaterial
var _glint: MeshInstance3D
var _glint_light: OmniLight3D

## art26 P0: the hull, contact shadow and star glint are shared with the stone-salt drop (scripts/world/pickup.gd).
const BATON_INK_SHADER := Pickup.INK_SHADER
const BATON_SHADOW_SHADER := Pickup.SHADOW_SHADER
const GLINT_SHADER := Pickup.GLINT_SHADER

## Where the baton falls: under where he unravelled (x of _beat_at on the lane), moved to the nearest flat spot when
## that lands on a rubble step or ramp or within BATON_CLEAR of Teo or of his drop point; ties go toward the doorway.
## art26 P1b.3 (QA25-04): the rod could land 10 m from Teo at the frame's edge (death at x -6, Teo at 0 -> -9.95). Now
## the first pass keeps flats within BATON_NEAR of Teo on his door side (toward the doorway at CUT_X), the second
## any side within BATON_NEAR, the third the round-25 rule; inside a pass: nearest to the death point, ties to the door.
const BATON_NEAR := 5.0
func baton_spot() -> float:
	var want := clampf(_beat_at.x, -14.3, 14.3)
	var teo_x := player.global_position.x if player else 0.0
	var door_x := (CUT_X.x + CUT_X.y) * 0.5
	var door_side := 1.0 if door_x >= teo_x else -1.0
	for pass_i in 3:
		var best := INF
		var best_d := INF
		for f in BATON_FLATS:
			var r: Vector2 = f
			var steps := 60
			for i in steps + 1:
				var x := lerpf(r.x, r.y, float(i) / float(steps))
				if absf(x - teo_x) < BATON_CLEAR or absf(x - _drop_px) < BATON_CLEAR:
					continue
				if pass_i < 2 and absf(x - teo_x) > BATON_NEAR:
					continue
				if pass_i == 0 and (x - teo_x) * door_side <= 0.0:
					continue
				var d := absf(x - want) - (0.001 if x > want else 0.0) # toward the door (+x) on a tie
				if d < best_d:
					best_d = d
					best = x
		if best < INF:
			return best
	return BATON_DEFAULT_X

func baton_ready() -> bool:
	return is_instance_valid(baton) and _baton_taken_t < 0.0 and not _beat_on and _beat_cam_hold < 0.0 \
		and cut_t < 0.0 and end_card == null and not Save.flag("cantor_baton")

func _baton_step(delta: float) -> void:
	if _baton_t >= 0.0:
		_baton_t += delta
		if _baton_t >= BATON_AFTER:
			_baton_t = -1.0
			if not Save.flag("cantor_baton") and not is_instance_valid(baton):
				if _cut_swapped:
					_spawn_baton(0.0, true) # art26 P1b.2: he was quicker than the fall: it waits in the nave
				else:
					var x := baton_spot()
					Save.data["baton_x"] = x # art25 P0.5 (art26: only while Teo is in the shaft)
					_spawn_baton(x)
	if _baton_lock_t >= 0.0:
		_baton_lock_t += delta
		baton_lock_s = _baton_lock_t
		if _baton_lock_t >= BATON_LOCK:
			_baton_lock_t = -1.0
			if player and cut_t < 0.0 and end_card == null:
				player.input_locked = false

func _baton_rod_parts(root: Node3D, ink_mat: ShaderMaterial, wood: StandardMaterial3D, bone: StandardMaterial3D) -> void:
	# the rod lies along +x from its handle (x 0) to its tip (x BATON_LEN); CylinderMesh is along y: turn it onto x
	var segs := [[0.05, 0.30, 0.018, 0.012], [0.30, BATON_LEN, 0.012, 0.003]]
	for sg in segs:
		var cm := CylinderMesh.new()
		cm.bottom_radius = sg[2]
		cm.top_radius = sg[3]
		cm.height = float(sg[1]) - float(sg[0])
		cm.radial_segments = 8
		cm.rings = 1
		for pass_ink in [false, true]:
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.rotation.z = -PI * 0.5 # +y -> +x
			mi.position = Vector3((float(sg[0]) + float(sg[1])) * 0.5, 0, 0)
			mi.material_override = ink_mat if pass_ink else wood
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	var knob := SphereMesh.new()
	knob.radius = 0.022
	knob.height = 0.05
	knob.radial_segments = 10
	knob.rings = 5
	for pass_ink in [false, true]:
		var k := MeshInstance3D.new()
		k.mesh = knob
		k.position = Vector3(0.03, 0, 0)
		k.scale = Vector3(1.3, 1.0, 1.0)
		k.material_override = ink_mat if pass_ink else bone
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(k)

## art26 P1b.2 (QA25-03, LEAD 25's option b): walking on into the cut no longer loses the baton. If it was not taken
## when the cut to the nave starts it lies in the nave on the way out: BATON_NAVE_BACK m from NAVE_SPOT toward the lit
## south door (x -2..2 at z 2.3), same rod, glint, prompt and take. A load with belfry_moth_down and no flag always
## puts it there too (the shaft is plugged; round 25's reload spawned a rod nobody could reach). `baton_x` keeps its
## meaning only while Teo is in the shaft.
const BATON_NAVE_BACK := 2.0
const NAVE_FLOOR_Y := 0.0
const SOUTH_DOOR := Vector3(0, 0, 2.3)
var baton_in_nave := false

func baton_nave_pos() -> Vector3:
	var d := SOUTH_DOOR - NAVE_SPOT
	d.y = 0.0
	var p := NAVE_SPOT + d.normalized() * BATON_NAVE_BACK
	p.y = NAVE_FLOOR_Y
	return p

func _baton_to_nave() -> void:
	_baton_t = -1.0
	if Save.flag("cantor_baton"):
		return
	_spawn_baton(0.0, true)

func _spawn_baton(x: float, in_nave := false) -> void:
	if is_instance_valid(baton):
		baton.queue_free()
	baton_x = x
	baton_in_nave = in_nave
	_baton_mats.clear()
	baton = Node3D.new()
	baton.name = "CantorBaton"
	add_child(baton)
	baton.global_position = baton_nave_pos() if in_nave else Vector3(x, LANE.y, LANE.z)
	baton.add_to_group("cantor_baton")
	var rod := Node3D.new()
	rod.name = "Rod"
	baton.add_child(rod)
	rod.position = Vector3(-BATON_LEN * 0.5, 0.019, 0)
	rod.rotation = Vector3(deg_to_rad(8.0), deg_to_rad(BATON_YAW), 0) # rolled 8 deg, 8 deg off the lane's line
	var wood := StandardMaterial3D.new()
	wood.albedo_color = BATON_WOOD
	wood.roughness = 0.55
	var bone := StandardMaterial3D.new()
	bone.albedo_color = BATON_BONE
	bone.roughness = 0.4
	var ink := _shader_mat(BATON_INK_SHADER)
	ink.set_shader_parameter("ink", BATON_INK)
	_baton_mats = [wood, bone, ink]
	_baton_rod_parts(rod, ink, wood, bone)
	var sh := MeshInstance3D.new()
	sh.name = "ContactShadow"
	var pm := PlaneMesh.new()
	pm.size = Vector2(BATON_LEN + 0.2, 0.16)
	sh.mesh = pm
	sh.position = Vector3(0, 0.004, 0)
	sh.rotation.y = deg_to_rad(BATON_YAW)
	var sm := _shader_mat(BATON_SHADOW_SHADER)
	sm.set_shader_parameter("ink", BATON_INK)
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	baton.add_child(sh)
	_baton_mats.append(sm)
	var g := Pickup.add_glint(baton, BATON_BONE, GLINT_UP, GLINT_SIZE, GLINT_GAIN, GLINT_PULSE, GLINT_LIGHT)
	_glint = g["mesh"]
	_glint_mat = g["mat"]
	_glint_light = g["light"]

## One press within USE_RANGE: flag + the "Obtained" line + Teo's line; the rod rises to his chest 0.6 m in front of
## him, turns once in 1.2 s on its own (he can walk away) and fades over 0.25 s; Teo stands BATON_LOCK s.
func take_baton() -> void:
	if not baton_ready():
		return
	_baton_taken_t = 0.0
	_set_flag("cantor_baton")
	if has_node("/root/Sfx"): # art26 P0.2: the area chime a major third up (no new audio file)
		get_node("/root/Sfx").play("area", 1.26, -4.0)
	get_tree().call_group("hud", "obtained", "the Cantor's baton")
	say("baton")
	if player:
		player.input_locked = true
		player.velocity = Vector3(0, player.velocity.y, 0)
		_baton_lock_t = 0.0
		baton_lock_s = 0.0
	var rod := baton.get_node("Rod") as Node3D
	var sh := baton.get_node_or_null("ContactShadow") as Node3D
	if sh:
		sh.visible = false
	var fwd := player._facing() if player else Vector3.RIGHT
	var to := (player.global_position if player else baton.global_position) + fwd * BATON_LIFT + Vector3(0, 0.35, 0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(baton, "global_position", to, BATON_RISE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	# stand the rod up (handle down, tip up, a little tilted) and turn it once about the vertical
	tw.tween_property(rod, "position", Vector3(0, -BATON_LEN * 0.5, 0), BATON_RISE)
	tw.tween_property(rod, "rotation", Vector3(0, 0, deg_to_rad(75.0)), BATON_RISE)
	tw.tween_property(baton, "rotation:y", TAU, BATON_TURN)
	tw.tween_property(_glint, "scale", Vector3(0.6, 0.6, 0.6), BATON_RISE)
	tw.tween_property(_glint, "position", Vector3(0, BATON_LEN * 0.55, 0), BATON_RISE)
	tw.chain().tween_callback(_baton_fade_start)
	tw.tween_method(_baton_fade, 1.0, 0.0, BATON_FADE)
	tw.chain().tween_callback(_baton_gone)

func _baton_fade_start() -> void:
	for m in _baton_mats:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _baton_fade(a: float) -> void:
	for m in _baton_mats:
		if m is StandardMaterial3D:
			var sm := m as StandardMaterial3D
			sm.albedo_color.a = a
		elif m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("alpha", a)
	if _glint_mat:
		_glint_mat.set_shader_parameter("alpha", a)
	if is_instance_valid(_glint_light):
		_glint_light.light_energy = GLINT_LIGHT * a

func _baton_gone() -> void:
	if is_instance_valid(baton):
		baton.queue_free()
	baton = null
	_baton_taken_t = -1.0

## Teo on the east rubble step (its top or the upper half of its west ramp): the way up is found.
func on_east_step() -> bool:
	if player == null:
		return false
	var p := player.global_position
	return p.x >= 4.0 and p.x <= 7.6 and p.y - 0.9 > LANE.y + 0.55
