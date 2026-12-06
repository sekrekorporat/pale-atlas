## check-frames: 6000
## art20 P2/P3 (spec 20 "Thistlecombe by day"): the hub has its townsfolk. >= 9 people (Npc), each with its idle and
## talk clips in the library and its idle playing, recoloured townsfolk (tint), shadows on, nobody standing inside a
## collider (own body and the bench a sitter sits on excepted) or within 0.8 m of another person, each townsperson
## barks one line on F. The gate watcher's own line fires once on arrival from the Belfry and never on a normal start.
## art24a: own idle per adult (none shared in a hub view), Garrow's hat, the coat value split from START.
## art25a: Mirela's one baton line after the chapter (flag cantor_baton from the Belfry pick-up), three cases.
## The new props block no walk: a 0.35 m wide Teo still gets from the spawn to Mirela and on to the west gate.
extends Node

const TH := preload("res://scripts/story/thistlecombe.gd")

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _load_hub() -> Node:
	var hs: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hs)
	(hs.get_node("Hub")).travel_enabled = false
	await _wait(4)
	return hs

func _unload(hs: Node) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box:
		box.queue_free()
	hs.queue_free()
	await _wait(3)

## Bodies overlapping an upright cylinder at `pos` (from 0.4 m to 1.6 m above the ground: kerbs and steps ignored).
func _hits(space: PhysicsDirectSpaceState3D, pos: Vector3, radius: float) -> Array:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis(), Vector3(pos.x, 1.0, pos.z))
	q.collision_mask = Layers.bit(Layers.WORLD)
	q.collide_with_areas = false
	var out := []
	for r in space.intersect_shape(q, 32):
		out.append(r["collider"])
	return out

## art24a A1: the hub views of dev/look_world.gd (camera, aim; fov 65 vertical, 16:9): a person counts as seen when
## the point 1 m above their feet is inside the frustum and within 35 m (occluders not counted).
const HUB_VIEWS := [
	["hub_start", Vector3(0, 3.2, 9.0), Vector3(0, 1.2, 0)],
	["hub_north", Vector3(-3, 2.2, 3), Vector3(4, 2.4, -14)],
	["hub_mirela", Vector3(2.5, 2.0, -3.5), Vector3(8, 1.6, -10)],
	["hub_east", Vector3(-4, 2.4, 1), Vector3(16, 2.0, 2)],
	["hub_south", Vector3(0, 2.4, -6), Vector3(0, 2.0, 16)],
	["hub_west", Vector3(-6, 2.2, 0.5), Vector3(-30, 1.5, 0)],
	["hub_road", Vector3(-22, 2.0, 0.4), Vector3(-40, 1.6, 0)],
	["hub_inn", Vector3(-5, 2.4, 6), Vector3(-17.5, 3.0, 16)],
]
const COATS := ["mirela_coat", "oona_dress", "pip_tunic", "wren_dress"]

func _in_view(v: Array, feet: Vector3) -> bool:
	var xf := Transform3D(Basis(), v[1]).looking_at(v[2], Vector3.UP)
	var p: Vector3 = xf.affine_inverse() * (feet + Vector3(0, 1.0, 0))
	if p.z >= -0.5 or p.length() > 35.0:
		return false
	var ty := tan(deg_to_rad(65.0) * 0.5)
	return absf(p.y / -p.z) <= ty and absf(p.x / -p.z) <= ty * 16.0 / 9.0

func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

## The albedo of a person's coat (the torso material: tinted copy or the model's own).
func _coat(h: Npc) -> Color:
	for mi: MeshInstance3D in h.human.model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(si)
			if m == null:
				m = mi.mesh.surface_get_material(si)
			if m is BaseMaterial3D and COATS.has(m.resource_name):
				return (m as BaseMaterial3D).albedo_color
	return Color(-1, -1, -1)

func _ready() -> void:
	Save.path = "user://hub_people_test_save.json"
	Save.delete()
	Save.data = Save._fresh()

	# --- normal start ---
	var hs := await _load_hub()
	var hub := hs.get_node("Hub")
	var all: Array[Npc] = []
	for n in hub.find_children("*", "Npc", true, false):
		all.append(n as Npc)
	print("     people: ", all.map(func(h): return h.who))
	check(">= 9 people in the hub", all.size() >= 9)
	check("5 townsfolk", hub.FOLK.size() == 5 and get_tree().get_nodes_in_group("townsfolk").size() == 5)
	check("quest cast unchanged (3 npc spots)", get_tree().get_nodes_in_group("npcs").size() == 3)
	for h in all:
		var c: Dictionary = Npc.CAST[h.who]
		check("%s: idle clip %s exists" % [h.who, c["idle"]], h.human.has_clip(c["idle"]))
		check("%s: talk clip %s exists" % [h.who, c["talk"]], h.human.has_clip(c["talk"]))
		check("%s: in its idle (no T-pose)" % h.who, h.human.current == c["idle"])
		if hub.FOLK.has(h.who):
			check("%s: recoloured (tint)" % h.who, h.tinted >= 2)
			var shadow := true
			for mi: MeshInstance3D in h.human.find_children("*", "MeshInstance3D", true, false):
				shadow = shadow and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			check("%s: casts a shadow" % h.who, shadow)
			check("%s: has a name tag" % h.who, hub.tags.has(h.who))
	await _wait(2)
	var space := (hub as Node3D).get_world_3d().direct_space_state
	for h in all:
		var own := h.get_node("Body")
		var bad := []
		for b in _hits(space, h.global_position, 0.18):
			if b == own or (b as Node).name == "SitBenchBody":
				continue
			bad.append((b as Node).name)
		check("%s is not inside a collider %s" % [h.who, bad], bad.is_empty())
	for i in all.size():
		for j in range(i + 1, all.size()):
			var d := Vector2(all[i].global_position.x - all[j].global_position.x, all[i].global_position.z - all[j].global_position.z).length()
			check("%s and %s >= 0.8 m apart (%.2f)" % [all[i].who, all[j].who, d], d >= 0.8)
	check("no gate line on a normal start", hub.gate_lines == 0)
	# --- art24a A1 (spec 24 A1): townsfolk you can tell apart at 15 m: idle, silhouette prop, coat value ---
	for i in 3: # poses and bone attachments update on process frames (without --fixed-fps the physics waits can all fall in one)
		await get_tree().process_frame
	var by_clip := {}
	for h in all:
		var ck: String = Npc.CAST[h.who]["idle"]
		by_clip[ck] = by_clip.get(ck, []) + [h.who]
	var most := 0
	for ck in by_clip:
		most = maxi(most, (by_clip[ck] as Array).size())
	print("     idle clips: ", by_clip)
	check("idle clips: at most 2 people share one (most %d)" % most, most <= 2)
	var adults := all.filter(func(h): return not Npc.CAST[h.who].has("proportions") or not (Npc.CAST[h.who]["proportions"] as Dictionary).has("thigh_l"))
	print("     adults: ", adults.map(func(h): return h.who))
	var clash := []
	for v in HUB_VIEWS:
		var seen := adults.filter(func(h): return _in_view(v, h.global_position))
		for i in seen.size():
			for j in range(i + 1, seen.size()):
				if Npc.CAST[seen[i].who]["idle"] == Npc.CAST[seen[j].who]["idle"]:
					clash.append("%s: %s+%s" % [v[0], seen[i].who, seen[j].who])
	check("no two adults with one idle clip in one hub view %s" % [clash], clash.is_empty())
	var gar: Npc = hub.people["Garrow"][0]
	var hobb: Npc = hub.people["Hobb"][0]
	var hat := gar.find_child("GarrowHat", true, false)
	var hat_cols := hat.find_children("*", "CollisionObject3D", true, false).size() + hat.find_children("*", "CollisionShape3D", true, false).size() if hat else -1
	var hat_top := 0.0
	if hat:
		for mi: MeshInstance3D in hat.find_children("*", "MeshInstance3D", true, false):
			for k in 8:
				hat_top = maxf(hat_top, (mi.global_transform * mi.get_aabb().get_endpoint(k)).y - gar.global_position.y)
	var gsk := gar.human.skeleton
	var head_top: float = (gsk.global_transform * gsk.get_bone_global_pose(gsk.find_bone("Head")).origin).y + 0.21 * float(Npc.CAST["Garrow"]["scale"]) - gar.global_position.y
	check("Garrow has a silhouette prop (GarrowHat, %d meshes, top %.2f m >= his posed head top %.2f m + 0.04) with no collider (%d)" % [hat.find_children("*", "MeshInstance3D", true, false).size() if hat else 0, hat_top, head_top, hat_cols], hat != null and hat_cols == 0 and hat_top >= head_top + 0.04)
	check("Garrow's idle (%s) is not Hobb's (%s); Garrow plays it" % [Npc.CAST["Garrow"]["idle"], Npc.CAST["Hobb"]["idle"]], Npc.CAST["Garrow"]["idle"] != Npc.CAST["Hobb"]["idle"] and gar.human.current == Npc.CAST["Garrow"]["idle"])
	# the posed idles put the hands where they were solved (within 6 cm, any phase of the breathing)
	for h in all:
		var ck2: String = Npc.CAST[h.who]["idle"]
		if not Npc.POSES.has(ck2):
			continue
		var sk := h.human.skeleton
		var worst := 0.0
		for side in ["l", "r"]:
			var want: Vector3 = Npc.pose_wrists[ck2][side]
			var got := sk.get_bone_global_pose(sk.find_bone("hand_" + side)).origin
			worst = maxf(worst, got.distance_to(want))
		check("%s: %s holds its hands where solved (worst %.3f m <= 0.06)" % [h.who, ck2, worst], worst <= 0.06)
	# coat value: among the adults seen from START the darkest and lightest coat differ by >= 0.25 (albedo luma);
	# no coat above saturation 0.45 (the hub's washed grade)
	var start_seen := adults.filter(func(h): return _in_view(HUB_VIEWS[0], h.global_position))
	var lum := []
	var sat_ok := true
	var sat_line := []
	for h in adults:
		var c := _coat(h)
		var sat := (maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))) / maxf(maxf(c.r, maxf(c.g, c.b)), 0.001)
		if hub.FOLK.has(h.who): # the recoloured coats; Mirela's and Oona's are their models' own (not A1's to repaint)
			sat_ok = sat_ok and sat <= 0.45
		sat_line.append("%s %.2f/%.2f%s" % [h.who, _luma(c), sat, "" if hub.FOLK.has(h.who) else " (own)"])
	for h in start_seen:
		lum.append(_luma(_coat(h)))
	print("     coat albedo luma/sat: ", sat_line)
	var spread: float = (lum.max() - lum.min()) if lum.size() >= 2 else 0.0
	check("coat value split from START %s: spread %.2f >= 0.25" % [start_seen.map(func(h): return h.who), spread], lum.size() >= 2 and spread >= 0.25)
	check("every recoloured coat saturation <= 0.45", sat_ok)
	for v in HUB_VIEWS:
		var vs := adults.filter(func(h): return _in_view(v, h.global_position))
		var vl := vs.map(func(h): return _luma(_coat(h)))
		print("     view %s adults %s coat spread %.2f" % [v[0], vs.map(func(h): return h.who), (vl.max() - vl.min()) if vl.size() >= 2 else 0.0])
	# each townsperson barks one line on F
	var box: DialogueBox = null
	for f in hub.FOLK:
		hub.talk(f)
		await _wait(2)
		box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		check("%s barks a line" % f, box != null and box.panel.visible and box.current_speaker == f)
		var guard := 0
		while box and box.panel.visible and guard < 20:
			box._next()
			guard += 1
			await _wait(2)

	# --- the walk: spawn -> Mirela -> west gate, on a 0.5 m grid, for a 0.35 m Teo ---
	var step := 0.5
	var x0 := -30.0
	var z0 := -14.0
	var nx := 94
	var nz := 62
	var free := PackedByteArray()
	free.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var p := Vector3(x0 + ix * step, 0, z0 + iz * step)
			var hits := _hits(space, p, 0.35)
			free[iz * nx + ix] = 1 if hits.is_empty() else 0
	var start := Vector2i(roundi((0.0 - x0) / step), roundi((4.0 - z0) / step))
	var mir: Vector3 = (hub.npcs["Mirela"] as Node3D).global_position
	var reach := func(from: Vector2i, goal: Callable) -> bool:
		var seen := {from: true}
		var q: Array[Vector2i] = [from]
		while not q.is_empty():
			var c: Vector2i = q.pop_front()
			if goal.call(Vector3(x0 + c.x * step, 0, z0 + c.y * step)):
				return true
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n2: Vector2i = c + dd
				if n2.x < 0 or n2.y < 0 or n2.x >= nx or n2.y >= nz or seen.has(n2) or free[n2.y * nx + n2.x] == 0:
					continue
				seen[n2] = true
				q.append(n2)
		return false
	check("the spawn is free", free[start.y * nx + start.x] == 1)
	check("spawn -> within talk range of Mirela", reach.call(start, func(p: Vector3): return Vector2(p.x - mir.x, p.z - mir.z).length() < 2.2))
	var at_mir := Vector2i(roundi((mir.x - x0) / step), roundi((mir.z + 1.8 - z0) / step))
	check("Mirela -> the west gate", reach.call(at_mir, func(p: Vector3): return p.x <= -27.0 and absf(p.z) < 3.0) or reach.call(start, func(p: Vector3): return p.x <= -27.0 and absf(p.z) < 3.0))
	await _unload(hs)

	# --- back from the Belfry: the gate watcher says his line, once ---
	Save.set_flag("arrive_from", "belfry")
	hs = await _load_hub()
	hub = hs.get_node("Hub")
	await _wait(4)
	box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	check("gate line on arrival from the Belfry", hub.gate_lines == 1 and box != null and box.current_speaker == "Garrow")
	check("Teo still free (a strip line, no talk camera)", hub.player.talk_focus == null)
	await _unload(hs)
	Save.set_flag("arrive_from", "belfry")
	hs = await _load_hub()
	hub = hs.get_node("Hub")
	await _wait(4)
	check("only once: not on the second arrival", hub.gate_lines == 0)
	await _unload(hs)

	# --- art25a A1.3: Mirela notices the Cantor's baton once (flag cantor_baton = MAIN's P0 pick-up) ---
	Save.data = Save._fresh()
	for f in ["has_lantern", "talked_mirela", "saltgrass_lit", "chapter1_done"]:
		Save.set_flag(f)
	var done_first: String = str(TH.TALK["Mirela_again_done"][0][1])
	var cases := [["flag unset -> her usual closing line", false, false, done_first, false],
		["flag set -> the baton line first, once", true, false, str(TH.BATON_LINE[1]), true],
		["flag set + already told -> her usual closing line", true, true, done_first, true]]
	for c in cases:
		Save.set_flag("cantor_baton", c[1])
		Save.set_flag("baton_seen", c[2])
		hs = await _load_hub()
		hub = hs.get_node("Hub")
		hub.talk("Mirela")
		await _wait(2)
		box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		var first: String = box.text_label.text if box else ""
		var n_lines: int = (box.queue.size() + 1) if box else 0
		var want_n: int = TH.TALK["Mirela_again_done"].size() + 1 + (1 if c[3] == str(TH.BATON_LINE[1]) else 0) # + the ask list
		print("     baton case '%s': first line '%s', %d queued, baton_seen %s" % [c[0], first, n_lines, Save.flag("baton_seen")])
		check("art25a A1.3 %s" % c[0], box != null and box.current_speaker == "Mirela" and first == c[3] and n_lines == want_n)
		check("art25a A1.3 %s: baton_seen %s after the talk" % [c[0], c[4]], bool(Save.flag("baton_seen")) == c[4])
		await _unload(hs)
	Save.set_flag("cantor_baton", true)
	Save.set_flag("baton_seen", false)
	check("art25a A1.3: due with the flag after the chapter", TH.baton_line_due("Mirela"))
	Save.set_flag("chapter1_done", false)
	check("art25a A1.3: no baton line while the chapter is open", not TH.baton_line_due("Mirela"))
	check("art25a A1.3: nobody else says it", not TH.baton_line_due("Oona") and not TH.baton_line_due("Children"))
	Save.delete()
	if fails.is_empty():
		print("PASS hub_people_test")
	else:
		print("FAILED hub_people_test: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
