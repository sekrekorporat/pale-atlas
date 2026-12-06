extends Node3D
# Saltgrass Downs look check without the web export (art05): the roads and finger posts.
#   godot ... res://dev/look_field.tscn -- <out_dir>   -> fd_*.png
# art22a A1.0: LOOK_NO_TURF=1 in the environment hides every cover MultiMesh of the SaltgrassSet (Turf, Grass, Rosettes,
# Flowers and the near-blade chunks "Near*"; art23a: and "GrazeBlades") before the frames are taken: the no-faking guard (the ground alone).
# art24a A0: LOOK_VARIANTS="name:density,sky_affect[:ring];name2:..." renders the views once per Downs air
# (PA_DOWNS_AIR, saltgrass_set.gd downs_air(); "-" = the shipped air; ring "22" = PA_DOWNS_RING=22, round 22's ring
# count) into <out>/<name>/, in ONE Godot run (one heavyq slot): the world is built anew per variant, with the
# waystone unlit again, so every variant keeps the washed-then-lit story (waystone, waystone_wide washed; the rest lit).
# art26a A1: a 4th field "shoulder,ring_extra,graze_mul" sets PA_DOWNS_COVER (saltgrass_set.gd cover_knob), e.g.
# LOOK_VARIANTS="s28:-:-:2.8,5000,1.3". The variant field separator inside it is "," (the variants' own is ";").
# LOOK_ONLY="waystone,road_north" keeps only those views (+ "end"). fd_end.png lands in <out> (look.sh waits for it).
var out_dir := "/tmp"
var cur_dir := ""
var f := 0
var cam: Camera3D
var world: Node
var variants: Array = []
var kindled := false
var shots: Array = [
	["waystone", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8)],
	["waystone_wide", Vector3(-7, 4.0, 2), Vector3(2, 1.2, -10)],
	["ruin", Vector3(2, 3.0, 12), Vector3(12, 1.5, 6)],
	["chapel", Vector3(24, 5.0, 16), Vector3(42, 0.5, 6)],
	["downs_west", Vector3(0, 6.0, -10), Vector3(-40, 2.0, -14)],
	["high", Vector3(-10, 30.0, 40), Vector3(10, 0, -12)],
	["lane_south", Vector3(0.5, 2.0, 34), Vector3(0, 1.4, 60)],
	["road_north", Vector3(0.5, 3.0, -18), Vector3(0, 1.0, -40)],
	["sign_north", Vector3(-1.0, 1.8, -26), Vector3(2.8, 1.9, -32)],
	["road_south", Vector3(0.5, 3.0, 26), Vector3(0, 1.0, 46)],
	["arena_view", Vector3(0, 4.5, 9), Vector3(0, 1.0, -20)],
	["end", Vector3(0, 4.5, 9), Vector3(0, 1.0, -20)],
]
const WASHED := ["waystone", "waystone_wide"] # shot before the stone is lit (were shots 0 and 1)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	cur_dir = out_dir
	var only := OS.get_environment("LOOK_ONLY")
	if only != "":
		var keep := only.split(",", false)
		shots = shots.filter(func(s): return keep.has(String(s[0])) or s[0] == "end")
	var vs := OS.get_environment("LOOK_VARIANTS")
	if vs != "":
		for part in vs.split(";", false):
			var kv := part.split(":")
			variants.append([kv[0], kv[1] if kv.size() > 1 else "-", kv[2] if kv.size() > 2 else "-", kv[3] if kv.size() > 3 else "-"])
		_next_variant()
	_load_world()
	cam = Camera3D.new()
	cam.fov = 65
	add_child(cam)

func _load_world() -> void:
	if has_node("/root/Save"):
		var sv := get_node("/root/Save")
		if sv.data.has("flags"):
			sv.data["flags"].erase("saltgrass_lit") # every variant starts washed (the kindle is in the frames)
	world = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	kindled = false
	f = 0

func _next_variant() -> void:
	var v: Array = variants.pop_front()
	OS.set_environment("PA_DOWNS_AIR", "" if v[1] == "-" else v[1])
	OS.set_environment("PA_DOWNS_RING", "" if v[2] == "-" else v[2])
	OS.set_environment("PA_DOWNS_COVER", "" if v[3] == "-" else v[3]) # art26a A1: "shoulder,ring_extra,graze_mul"
	cur_dir = out_dir + "/" + v[0]
	DirAccess.make_dir_recursive_absolute(cur_dir)
	print("LOOKFIELD variant %s air %s ring %s cover %s" % [v[0], v[1], v[2], v[3]])

func _process(_d: float) -> void:
	f += 1
	if f == 6:
		var we := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
		var sg := world.find_child("SaltgrassSet", true, false)
		var tn := sg.get_node_or_null("Turf") as MultiMeshInstance3D if sg else null
		var gz := sg.get_node_or_null("GrazeBlades") as MultiMeshInstance3D if sg else null
		print("LOOKFIELD air fog %.4f sky_affect %.2f turf %d graze %d" % [we.environment.fog_density if we and we.environment else -1.0, we.environment.fog_sky_affect if we and we.environment else -1.0, tn.multimesh.instance_count if tn else -1, gz.multimesh.instance_count if gz else -1])
	if f == 8 and OS.get_environment("LOOK_NO_TURF") == "1":
		_hide_cover()
	if f < 12:
		return
	var i := (f - 12) / 3
	var ph := (f - 12) % 3
	if i >= shots.size():
		if not variants.is_empty():
			remove_child(world)
			world.queue_free()
			_next_variant()
			_load_world()
			return
		if cur_dir != out_dir: # look.sh waits for <out>/fd_end.png
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_png("%s/fd_end.png" % out_dir)
		get_tree().quit()
		return
	var nm := String(shots[i][0])
	if ph == 0 and not kindled and not WASHED.has(nm):
		kindled = true
		var pro := world.get_node_or_null("Prologue")
		if pro:
			pro.call("_kindle_waystone", true) # the rest of the shots in colour (the stone lit)
	if ph == 0:
		cam.global_position = shots[i][1]
		cam.look_at(shots[i][2])
		cam.make_current()
	elif ph == 2:
		get_viewport().get_texture().get_image().save_png("%s/fd_%s.png" % [cur_dir, nm])
		# art21 P2.4: the draw-call / triangle budget per view (the frame just drawn with this camera)
		print("LOOKFIELD perf %s draw_calls %d primitives %d" % [nm, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func _hide_cover() -> void:
	var sg := world.find_child("SaltgrassSet", true, false)
	if sg == null:
		print("LOOKFIELD no_turf: no SaltgrassSet")
		return
	var hidden: Array[String] = []
	for c in sg.get_children():
		if c is MultiMeshInstance3D and (c.name in ["Turf", "Grass", "Rosettes", "Flowers", "GrazeBlades"] or String(c.name).begins_with("Near")):
			c.visible = false
			hidden.append(String(c.name))
	print("LOOKFIELD no_turf hidden %s" % [hidden])
