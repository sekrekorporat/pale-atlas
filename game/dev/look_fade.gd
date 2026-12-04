extends Node3D
# art12 (spec 12 P2 acceptance): pixel proof that the camera fade is DRAWN (QA11-01: GeometryInstance3D.transparency
# was not). The same camera twice per subject, the subject at CamFade 0 and at 0.8, plus its screen rectangle.
#   tools/assets/look.sh <out_dir> fade   -> fp_<subject>_0.png, fp_<subject>_8.png, fp_rects.json, fp_end.png
#   python3 tools/fade_proof.py <out_dir> <proof.png>   -> mean |luma| difference inside each rectangle
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var bel: Node
var subjects := []   # [name, node, cam_pos, look_at]
var rects := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	var scene: Node = (load("res://scenes/belfry.tscn") as PackedScene).instantiate()
	bel = scene.get_node("Belfry")
	bel.set("spawn_enemies", false)
	bel.set("travel_enabled", false)
	add_child(scene)
	cam = Camera3D.new()
	cam.fov = 70
	add_child(cam)

func _find_subjects() -> void:
	var C: Vector3 = bel.get("CHAMBER")
	var chamber: Node3D = bel.get("chamber")
	var pier := chamber.get_node("Piers/Pier1") as GeometryInstance3D
	var wall: GeometryInstance3D = null
	var post: GeometryInstance3D = null
	for n in get_tree().get_nodes_in_group("cam_fade"):
		var g := n as GeometryInstance3D
		if g.global_position.distance_to(Vector3(1.8, 1.5, -22)) < 0.1:
			wall = g
		if g.global_position.distance_to(C + Vector3(-6, 4.5, 0)) < 0.1:
			post = g
	# Pier1 from QA11-02's lock-on camera (1.3 m outside the west parapet, looking at the Cantor's spot);
	# the east stair wall from belfry_test's camera; the west roof post from 4 m behind it.
	subjects = [
		["pier1", pier, Vector3(-12.49, 3.46, -32.5), C + Vector3(0, 2.0, 0)],
		["stairwall", wall, Vector3(3.4, 1.5, -19.0), Vector3(6.99, 3.2, -32.7)],
		["roofpost", post, C + Vector3(-10.0, 3.5, 0.0), C + Vector3(0, 3.0, 0)],
	]

func _rect(g: GeometryInstance3D) -> Array:
	var box: AABB = g.global_transform * g.get_aabb()
	var vp := get_viewport().get_visible_rect().size
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for i in 8:
		var p := box.get_endpoint(i)
		if cam.is_position_behind(p):
			# behind the lens: clamp to the frame (the subject fills it)
			lo = Vector2.ZERO
			hi = vp
			continue
		var sp := cam.unproject_position(p)
		lo = lo.min(sp)
		hi = hi.max(sp)
	lo = lo.clamp(Vector2.ZERO, vp)
	hi = hi.clamp(Vector2.ZERO, vp)
	return [int(lo.x), int(lo.y), int(hi.x), int(hi.y)]

func _grab(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/fp_%s.png" % [out_dir, name])

func _process(_d: float) -> void:
	f += 1
	if f == 8:
		bel.call("_drain", true)
		_find_subjects()
	if f < 14:
		return
	var i := (f - 14) / 8
	var ph := (f - 14) % 8
	if i >= subjects.size():
		var fh := FileAccess.open("%s/fp_rects.json" % out_dir, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rects))
		fh.close()
		_grab("end")
		get_tree().quit()
		return
	var s: Array = subjects[i]
	var g := s[1] as GeometryInstance3D
	if ph == 0:
		for n in get_tree().get_nodes_in_group("cam_fade"):
			CamFade.set_fade(n as GeometryInstance3D, 0.0)
		cam.global_position = s[2]
		cam.look_at(s[3], Vector3.UP)
		cam.make_current()
	elif ph == 3:
		_grab(s[0] + "_0")
		rects[s[0]] = _rect(g)
		CamFade.set_fade(g, 0.8)
	elif ph == 6:
		_grab(s[0] + "_8")
		print("fade proof %s: CamFade %.2f, on original %s, rect %s" % [s[0], CamFade.current(g), str(CamFade.on_original(g)), str(rects[s[0]])])
