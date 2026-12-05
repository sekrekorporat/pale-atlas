extends Node3D
# World kit look check without the web export (art pass iteration 5):
#   tools/assets/look.sh <out_dir> world   -> wd_kit_*.png (every kit piece, front + back), wd_hub_*.png (the hub)
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var shots: Array = []
var hub: Node
var crown_boxes := {}
var crown_shots: Array = []
var crown_rects := {}

## art20 (P1 tuning): LOOK_VARIANTS="name:pitch,yaw,energy,ambient,sky;name2:..." renders the hub views once per sun
## setting (PA_HUB_LIGHT, thistlecombe_set.gd) into <out>/<name>/, hub views only, in one Godot run (one heavyq slot).
## art23 (P2): "name:light[:sail[:air]]" also sets PA_HUB_SAIL / PA_HUB_AIR for that variant ("-" or missing = the
## shipped values); LOOK_ONLY="hub_start,hub_north,hub_east" renders only those views.
var variants: Array = []
var cur_dir := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	cur_dir = out_dir
	var vs := OS.get_environment("LOOK_VARIANTS")
	if vs != "":
		for part in vs.split(";", false):
			var kv := part.split(":")
			variants.append([kv[0], kv[1], kv[2] if kv.size() > 2 else "-", kv[3] if kv.size() > 3 else "-"])
		_next_variant()
	hub = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub)
	cam = Camera3D.new()
	cam.fov = 65
	add_child(cam)
	# Kit parade far to the east of the village, under the same sky.
	var row := Node3D.new()
	add_child(row)
	row.position = Vector3(200, 0, 0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 80)
	ground.mesh = pm
	ground.material_override = WorldKit.surface("cobble", 0.27, Color.WHITE, {"grime": 0.0})
	row.add_child(ground)
	var red := WorldKit.metal(Color(0.8, 0.3, 0.1))
	var houses := ["house_1", "house_2", "house_3", "house_4", "bell_tower"]
	for i in houses.size():
		WorldKit.spawn(row, houses[i], Vector3(-36 + i * 14, 0, 0), 0.0, 2.6, {"roof": "thatch" if i % 2 == 1 else "slate", "lit": i % 2 == 0, "collide": false})
		# a 1.7 m person-size post for scale, on the +Z side
		WorldKit.box(row, Vector3(0.45, 1.7, 0.3), red, Vector3(-36 + i * 14 + 4.5, 0.85, 5.5))
	var props := ["well", "marketstand_1", "cart", "barrel", "crate", "fence", "bench_1", "hay", "rock_1", "rock_4", "rock_moss_2"]
	for i in props.size():
		WorldKit.spawn(row, props[i], Vector3(-36 + i * 5, 0, 20), 0.0, 3.6, {"collide": false})
		WorldKit.box(row, Vector3(0.45, 1.7, 0.3), red, Vector3(-36 + i * 5 + 1.9, 0.85, 21.5))
	var trees := ["commontree_1", "commontree_3"]
	var made: Array[Node3D] = []
	for i in trees.size():
		made.append(WorldKit.tree(row, trees[i], Vector3(-36 + i * 10, 0, -22), 0.0, 3.0))
	# art15a A1: one near crown against the sky per kind, camera 8 m south of the crown centre, a little below it
	# (crown_* shots; the crown's projected box goes to wd_crowns.json for the top-third / bottom-third ruler).
	for i in made.size():
		var cb := _crown_box(made[i])
		if cb.size != Vector3.ZERO:
			var c := cb.get_center()
			crown_boxes["crown_" + trees[i]] = cb
			crown_shots.append(["crown_" + trees[i], c + Vector3(0, -0.8, 8.0), c])
	WorldKit.bush(row, "bush_1", Vector3(8, 0, -22))
	WorldKit.bush(row, "bush_2", Vector3(12, 0, -22))
	WorldKit.lantern_post(row, Vector3(16, 0, -22))
	WorldKit.box(row, Vector3(0.45, 1.7, 0.3), red, Vector3(18, 0.85, -22))
	shots = [
		["hub_start", Vector3(0, 3.2, 9.0), Vector3(0, 1.2, 0)],
		["hub_north", Vector3(-3, 2.2, 3), Vector3(4, 2.4, -14)],
		["hub_mirela", Vector3(2.5, 2.0, -3.5), Vector3(8, 1.6, -10)],
		["hub_east", Vector3(-4, 2.4, 1), Vector3(16, 2.0, 2)],
		["hub_south", Vector3(0, 2.4, -6), Vector3(0, 2.0, 16)],
		["hub_west", Vector3(-6, 2.2, 0.5), Vector3(-30, 1.5, 0)],
		["hub_road", Vector3(-22, 2.0, 0.4), Vector3(-40, 1.6, 0)],
		["hub_over", Vector3(18, 26, 30), Vector3(0, 0, -2)],
		["hub_ground", Vector3(3.5, 1.1, 5.5), Vector3(0, 0.6, 0)],
		["hub_inn", Vector3(-5, 2.4, 6), Vector3(-17.5, 3.0, 16)],
		["hub_smith", Vector3(5, 2.4, 6), Vector3(16.5, 2.5, 17)],
		["hub_stable", Vector3(19, 2.4, 4), Vector3(31, 2.0, 13)],
		["hub_house4", Vector3(-15, 2.2, -1), Vector3(-27, 2.2, -9.5)],
		["hub_mill", Vector3(3, 2.2, -7), Vector3(14, 9, -64)],
		["hub_mill_near", Vector3(10, 3, -42), Vector3(14, 8, -64)],
		["hub_fire", Vector3(-1, 1.8, 7.5), Vector3(-4.2, 0.6, 11.6)],
		["kit_houses_front", Vector3(192, 9, 32), Vector3(192, 4, 0)],
		["kit_houses_back", Vector3(192, 9, -32), Vector3(192, 4, 0)],
		["kit_houses_a", Vector3(158, 5, 15), Vector3(171, 4, 0)],
		["kit_houses_b", Vector3(200, 5, 15), Vector3(213, 5, 0)],
		["kit_props_a", Vector3(172, 4, 30), Vector3(172, 1, 20)],
		["kit_props_b", Vector3(197, 4, 30), Vector3(197, 1, 20)],
		["kit_trees", Vector3(182, 4, -4), Vector3(182, 4, -22)],
	]
	shots.append_array(crown_shots)
	shots += [
		["end", Vector3(0, 3.2, 9.0), Vector3(0, 1.2, 0)],
	]
	if cur_dir != out_dir: # LOOK_VARIANTS: hub views only
		shots = shots.filter(func(s): return String(s[0]).begins_with("hub_"))
	var only := OS.get_environment("LOOK_ONLY")
	if only != "":
		var keep := only.split(",", false)
		shots = shots.filter(func(s): return keep.has(String(s[0])) or s[0] == "end")

func _next_variant() -> void:
	var v: Array = variants.pop_front()
	OS.set_environment("PA_HUB_LIGHT", "" if v[1] == "-" else v[1])
	OS.set_environment("PA_HUB_SAIL", "" if v[2] == "-" else v[2])
	OS.set_environment("PA_HUB_AIR", "" if v[3] == "-" else v[3])
	cur_dir = out_dir + "/" + v[0]
	DirAccess.make_dir_recursive_absolute(cur_dir)
	shots = shots.filter(func(s): return String(s[0]).begins_with("hub_") and (OS.get_environment("LOOK_ONLY") == "" or OS.get_environment("LOOK_ONLY").split(",", false).has(String(s[0]))))

func _process(_d: float) -> void:
	f += 1
	if f < 12:
		return
	var i := (f - 12) / 3
	var ph := (f - 12) % 3
	if i >= shots.size():
		if variants.is_empty():
			if cur_dir != out_dir: # look.sh waits for wd_end.png (and retries without it)
				var img := get_viewport().get_texture().get_image()
				if img:
					img.save_png("%s/wd_end.png" % out_dir)
			get_tree().quit()
			return
		hub.queue_free()
		_next_variant()
		hub = load("res://scenes/thistlecombe.tscn").instantiate()
		add_child(hub)
		f = 0
		return
	if ph == 0:
		cam.global_position = shots[i][1]
		cam.look_at(shots[i][2])
		cam.make_current()
	elif ph == 2:
		get_viewport().get_texture().get_image().save_png("%s/wd_%s.png" % [cur_dir, shots[i][0]])
		if crown_boxes.has(shots[i][0]):
			var cb: AABB = crown_boxes[shots[i][0]]
			var lo := Vector2(1e9, 1e9)
			var hi := Vector2(-1e9, -1e9)
			for k in 8:
				var q := cam.unproject_position(cb.get_endpoint(k))
				lo = lo.min(q)
				hi = hi.max(q)
			crown_rects[shots[i][0]] = [int(lo.x), int(lo.y), int(hi.x - lo.x), int(hi.y - lo.y), cam.global_position.distance_to(cb.get_center())]
			var fh := FileAccess.open("%s/wd_crowns.json" % out_dir, FileAccess.WRITE)
			fh.store_string(JSON.stringify(crown_rects))
			fh.close()

## art15a: world AABB of a kit tree's leaf cards (its "Crown" meshes).
func _crown_box(t: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in t.find_children("Crown", "MeshInstance3D", true, false):
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
