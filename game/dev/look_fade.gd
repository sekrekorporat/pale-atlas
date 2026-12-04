extends Node3D
# art12 (spec 12 P2 acceptance): pixel proof that the camera fade is DRAWN (QA11-01: GeometryInstance3D.transparency
# was not). The same camera twice per subject, the subject at CamFade 0 and at 0.8, plus a third frame with the subject
# hidden: fade_proof.py takes the screen rectangle from the pixels the subject covers (0 vs hidden).
#   tools/assets/look.sh <out_dir> fade   -> fp_<subject>_{0,8,hidden}.png, fp_rects.json, fp_end.png
#   python3 tools/fade_proof.py <out_dir> <proof.png>   -> mean |luma| difference inside each rectangle
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var bel: Node
var subjects := []   # [name, node, cam_pos, look_at]
var rects := {}
var _cs := GeometryInstance3D.SHADOW_CASTING_SETTING_ON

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
		if g.global_position.distance_to(Vector3(4.75, 2, -20.3)) < 0.1:
			wall = g
		if g.global_position.distance_to(C + Vector3(-6, 4.5, 0)) < 0.1:
			post = g
	# Pier1 from QA11-02's lock-on camera (1.3 m outside the west parapet, looking at the Cantor's spot);
	# the east stair-head wall (x 1.5..8, z -20.3) from the nave; the west roof post from 4 m behind it.
	subjects = [
		["pier1", pier, Vector3(-12.49, 3.46, -32.5), C + Vector3(0, 2.0, 0)],
		["stairwall", wall, Vector3(3.0, 1.6, -14.0), Vector3(4.75, 2.0, -20.3)],
		# the same wall from low down, so the open sky over the chamber is what shows through it (at eye level the
		# chamber's grey stone behind it has nearly the wall's own luma)
		["stairwall_up", wall, Vector3(4.75, 0.4, -17.8), Vector3(4.75, 3.0, -20.3)],
		["roofpost", post, C + Vector3(-10.0, 3.5, 0.0), C + Vector3(0, 3.0, 0)],
	]
	# art13 (spec 13 P3): a west tower corner from just outside it, looking at the Cantor's spot (the near fade thins
	# every cam_fade node within 3.0 m of the fight camera); P4 (QA11-11): nave pier 5 from the TOP-camera side of
	# Teo's QA11-11 spot (7.6, 0.9, -1.5), looking at his chest.
	var tower := bel.find_child("TowerStone2", true, false) as GeometryInstance3D
	if tower:
		var tc: Vector3 = (tower.global_transform * tower.get_aabb()).get_center()
		var out := Vector3(tc.x - C.x, 0, tc.z - C.z).normalized()
		subjects.append(["tower", tower, tc + out * 2.5 + Vector3(0, 0.5, 0), C + Vector3(0, 2.0, 0)])
	var np5 := bel.find_child("NavePier5", true, false) as GeometryInstance3D
	if np5:
		var pc: Vector3 = (np5.global_transform * np5.get_aabb()).get_center()
		var chest := Vector3(7.6, 2.1, -1.5)
		# the REAL nave TOP camera (belfry.gd zone: top_height 15, top_back 6 → Teo + (0, 15, 6)); its line to Teo's
		# chest crosses NavePier5 (checked headless 03:23). The first version (6 m behind the pier on the chest line) sat
		# under the floor looking up at the wall and could not show the fade.
		subjects.append(["navepier", np5, chest + Vector3(0, 13.8, 6.0), chest])
	# QA11-10: the camera 0.25 m behind Teo's head (spring arm squeezed against a wall); "fade" = Player's own near hide.
	var pl := bel.get("player") as Player
	if pl:
		pl.set_process(false)
		pl.set_physics_process(false)
		var hp := pl.head_point()
		subjects.append(["teohead", pl, hp + Vector3(0.0, 0.05, 0.25), hp + Vector3(0, 0, -3.0)])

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
	var i := (f - 14) / 11
	var ph := (f - 14) % 11
	if i >= subjects.size():
		var fh := FileAccess.open("%s/fp_rects.json" % out_dir, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rects))
		fh.close()
		_grab("end")
		get_tree().quit()
		return
	var s: Array = subjects[i]
	if s[1] is Player:
		_teo_step(s, ph)
		return
	var g := s[1] as GeometryInstance3D
	if ph == 0:
		if s[0] == "navepier":
			bel.set_process(false) # belfry.gd's own TOP-view nave fade would ease the pier back toward its rule
		# the HUD, area card and the typing dialogue line change between frames: hide every 2D layer
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		for c in get_tree().root.find_children("*", "Control", true, false):
			if (c as Control).get_parent() is Viewport or (c as Control).get_parent() is Window:
				(c as Control).visible = false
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
		CamFade.set_fade(g, 0.0)
		_cs = g.cast_shadow
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY # hidden, its shadow stays
	elif ph == 9:
		_grab(s[0] + "_hidden")
		g.cast_shadow = _cs

func _teo_step(s: Array, ph: int) -> void:
	var pl := s[1] as Player
	if ph == 0:
		cam.global_position = s[2]
		cam.look_at(s[3], Vector3.UP)
		cam.make_current()
		pl.view_cam = cam
		pl._set_near_hidden(false)
	elif ph == 3:
		_grab(s[0] + "_0")
		rects[s[0]] = [0, 0, 1, 1]
		pl._update_near_fade(1.0 / 60.0) # the camera is 0.25 m from the head: Player hides Teo from it
	elif ph == 6:
		_grab(s[0] + "_8")
		print("fade proof %s: near_hidden %s, cam cull has Teo layer %s" % [s[0], str(pl.near_hidden), str(cam.cull_mask & Player.TEO_VIS_LAYER != 0)])
	elif ph == 9:
		_grab(s[0] + "_hidden")
