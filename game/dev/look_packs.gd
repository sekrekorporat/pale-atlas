extends Node3D
# art22 P1: look frames of the field packs (FieldPacks) on the lit Downs, native render.
#   godot ... res://dev/look_packs.tscn -- <out_dir>   -> pk_w1_wait.png, pk_e1_wait.png (from the stone), pk_s1_wake.png
#   (S1 just woken, the puff), pk_perf_waystone.png (look_field's "waystone" view, for the draw-call budget) and
#   pk_end.png; prints one "LOOKPACKS box <shot> <id> <kind> x0 y0 x1 y1" per member in frame (the projected AABB of its
#   meshes, px at 1280x720) and "LOOKPACKS perf <shot> draw_calls N primitives N".
#   Ruler: iter_22/main_work/packs_measure.py <out_dir> (>= 12 px tall, chalk luma >= 1.6 x the ground ring).
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var fp: Node
const STONE_EYE := Vector3(0.6, 2.2, -4.2) # Teo's camera standing at the waystone (0, -8), looking out
## art23: W1 (-25, 2) -> (-20, 0), S1 (-16, 20) -> (-9, 18) (field_packs.gd PACKS); Teo stands just behind the stone eye
## for the wait shots, so the HUD minimap (bottom right, x 1128-1260, y 568-700) shows the waiting packs' rings
## ("LOOKPACKS rings <shot> N" per shot).
var shots: Array = [
	["pk_w1_wait", STONE_EYE, Vector3(-20, 0.7, 0)],
	["pk_e1_wait", STONE_EYE, Vector3(20, 0.7, -16)],
	["pk_perf_waystone", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8)],
	["pk_s1_wake", Vector3(1.0, 2.6, 11.5), Vector3(-9, 0.8, 18)],
	["pk_end", Vector3(0.0, 2.6, 11.5), Vector3(-10, 0.8, 18.5)],
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	Save.path = "user://look_packs_save.json"
	Save.data = Save._fresh()
	Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true, "downs_cleared": true} # art23 P1.6: packs after the arena
	add_child(load("res://scenes/main.tscn").instantiate())
	cam = Camera3D.new()
	cam.fov = 65
	add_child(cam)

func _process(_d: float) -> void:
	f += 1
	if f < 40:
		return
	if fp == null:
		fp = get_child(0).get_node_or_null("FieldPacks")
		var arena := get_tree().get_first_node_in_group("arena")
		if arena:
			arena.set("wake_distance", -1.0)
			arena.set("autostart", false)
		var pl0 := get_tree().get_first_node_in_group("player") as Node3D
		if pl0:
			pl0.global_position = Vector3(2.5, 1.0, -4.2) # behind the stone eye, out of the wait frames
			pl0.process_mode = Node.PROCESS_MODE_DISABLED
	# 6 frames per shot; pk_s1_wake waits WAKE_FRAMES (0.6 s at 30 fps: the puff + the first pink tell, spec 22 P1)
	var i := 0
	var ph := f - 40
	while i < shots.size() and ph >= _len(i):
		ph -= _len(i)
		i += 1
	if i >= shots.size():
		get_tree().quit()
		return
	var shot: String = shots[i][0]
	if ph == 0:
		if shot == "pk_s1_wake" and fp:
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			if pl:
				pl.global_position = Vector3(-4.5, 1.0, 18.0) # Teo 4.5 m from S1 (road side), so a hare winds up in the 0.6 s
				pl.process_mode = Node.PROCESS_MODE_INHERIT
			fp.set("_age", FieldPacks.ARRIVAL_CALM) # QA22-06: the call was inside the arrival calm and returned
			fp.wake_pack("s1")
		cam.global_position = shots[i][1]
		cam.look_at(shots[i][2])
		cam.make_current()
	elif ph == _len(i) - 1:
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, shot])
		print("LOOKPACKS perf %s draw_calls %d primitives %d" % [shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		_boxes(shot)
		var hud := get_child(0).get_node_or_null("HUD")
		if hud and hud.get("wayfinder"):
			var mm = hud.wayfinder.minimap
			print("LOOKPACKS rings %s %d visible %s pts %s" % [shot, mm.pack_marks().size(), mm.visible, str(mm.pack_marks())])

const WAKE_FRAMES := 18
func _len(i: int) -> int:
	return WAKE_FRAMES + 1 if shots[i][0] == "pk_s1_wake" else 6

func _boxes(shot: String) -> void:
	var sz := get_viewport().get_visible_rect().size
	var sc := 720.0 / maxf(sz.y, 1.0)
	for e in get_tree().get_nodes_in_group("field_pack"):
		var en := e as Node3D
		if en == null or not is_instance_valid(en):
			continue
		var bb := AABB()
		var first := true
		for m in en.find_children("*", "VisualInstance3D", true, false):
			var vi := m as VisualInstance3D
			if not vi.visible:
				continue
			var b := vi.global_transform * vi.get_aabb()
			if b.size.length() > 6.0:
				continue # a puff / fx node, not the body
			bb = b if first else bb.merge(b)
			first = false
		if first:
			continue
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		var behind := false
		for k in 8:
			var p := bb.get_endpoint(k)
			if cam.is_position_behind(p):
				behind = true
				break
			var s := cam.unproject_position(p)
			lo = lo.min(s)
			hi = hi.max(s)
		if behind or hi.x < 0 or hi.y < 0 or lo.x > sz.x or lo.y > sz.y:
			continue
		var kind := "smudge" if en is Smudge else "hare"
		print("LOOKPACKS box %s %s %s %d %d %d %d dist %.1f dormant %s" % [shot, en.get_meta("pack", "?"), kind, int(lo.x * sc), int(lo.y * sc), int(hi.x * sc), int(hi.y * sc), en.global_position.distance_to(cam.global_position), (en as Enemy).dormant])
