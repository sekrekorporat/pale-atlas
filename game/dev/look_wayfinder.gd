## Native look frames for the HUD package (art loop 14 side a; round 13's wayfinding frames replaced). One process,
## 1280x720 frames into <out_dir>:
##   hud_hub.png        - hub spawn with the lantern, camera north: minimap (west gate goal on its left edge side),
##                        a quest toast top-left and the "move" prompt at the bottom centre
##   hud_downs.png      - the Downs next to the waystone (unlit): the waystone glyph + goal blob on the minimap
##   hud_belfry.png     - the Belfry nave, braziers I lit: brazier numerals on the minimap, goal = bell stair
##   hud_boss.png       - the Cantor let go, at 2/3 hp after a hit: boss bar top centre (ember lag), red minimap
##   hud_map.png        - the paper map open (MAP page) on the Downs, waystone lit: the ember goal cross + legend
##   hud_map_quests.png - the same map on the QUESTS page
## Run through game/dev/look_wayfinder.sh (Xvfb + llvmpipe, own XDG_DATA_HOME), then look_wayfinder_measure.py.
extends Node

var out_dir := "/tmp/look_wayfinder"
var only := ""
var _scene: Node
var _f := 0
var _step := 0
var _wait := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # the open map pauses the tree; this driver must keep counting frames
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		only = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	Save.path = "user://look_wayfinder_save.json"
	Save.delete()
	Save.data = Save._fresh()
	Save.set_flag("intro_seen")
	match only:
		"boss": _step = 30
		"map": _step = 40
		"belfry": _step = 20
		"menu": _step = 50
		"downs": _step = 10
		_: _step = 0

func _load(path: String) -> void:
	if _scene:
		_scene.queue_free()
		_scene = null
	_scene = load(path).instantiate()
	add_child(_scene)
	var hub := _scene.get_node_or_null("Hub")
	if hub:
		hub.travel_enabled = false
	var ar := _scene.get_node_or_null("Arena") as Arena
	if ar:
		ar.autostart = false

func _player() -> Player:
	return _scene.get_node("Player") as Player

func _hud() -> Node:
	return _scene.get_node("HUD")

func _wf() -> Wayfinder:
	return _hud().wayfinder

## No area card, no intro lines: the frames show the HUD as it looks after the first seconds in an area.
func _settle() -> void:
	for c in get_tree().get_nodes_in_group("area_card"):
		c.queue_free()
	var h := _hud()
	h.set("_t", 40.0)
	if h.wayfinder:
		h.wayfinder._age = 10.0
		var b: Node = h.wayfinder.belfry_node()
		if b and is_instance_valid(b.get("_card_ui")):
			b.get("_card_ui").queue_free()
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box and box.panel and box.panel.visible:
		box.queue.clear()
		box._next()

func _save(n: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])
	var wf := _wf()
	var bb: BossBar = _hud().boss_bar
	print("look_wayfinder %s: shown %s (%s) heading %.1f goal %s inside %s target %s locked %s toast '%s' prompt '%s' bossbar %s frac %.2f lag %.2f guarded %s toast_rect %s" % [n, wf.shown, wf.hide_reason(), wf.heading, wf.minimap.goal_local, wf.minimap.goal_inside, wf.target.get("id", "-"), wf.minimap.locked, _hud().toast_text, _hud().prompt.text if _hud().prompt.visible else "", bb.active, bb.frac, bb.lag, bb.guarded, _toast_rect()])

## art15 P2.1: Teo 1 m inside each nave wall (n, e, s, w), clear of the gaps (stair x -1.5..1.5, door x -2..2,
## vestry door z -6..-12), for top_wall_*.png: >= 60 % of his box must still show (pixel difference vs Teo hidden).
## "o" = the same settled pose in the open nave (no wade rings: he stands still), the reference figure for the share.
## n moved off the altar (x -4.6) to x 4.8 (art15: the altar slab hid his legs, not the wall).
const WALLS := [["n", Vector3(4.8, 0, -19)], ["e", Vector3(7, 0, -2.5)], ["s", Vector3(-5, 0, 1)], ["w", Vector3(-7, 0, -9)], ["o", Vector3(3, 0, -8.5)]]
var _wall_i := 0

func _place_wall() -> void:
	var p := _player()
	var w: Vector3 = WALLS[_wall_i][1]
	p.global_position = Vector3(w.x, p.global_position.y, w.z)
	p.velocity = Vector3.ZERO
	_settle()

func _hide_teo(on: bool) -> void:
	var p := _player()
	if p and p.body:
		p.body.visible = not on

## Teo's height on screen in the TOP view: the projected top and bottom of his body's visual AABB.
func _teo_px() -> void:
	var p := _player()
	var cam := get_viewport().get_camera_3d()
	if p == null or cam == null or p.body == null:
		return
	var box := AABB()
	var first := true
	for n in p.body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() > 4.0:
			continue
		box = bb if first else box.merge(bb)
		first = false
	var c := box.get_center()
	var top := Vector3(c.x, box.end.y, c.z)
	var bot := Vector3(c.x, box.position.y, c.z)
	var px := cam.unproject_position(top).distance_to(cam.unproject_position(bot))
	var cam_d := cam.global_position.distance_to(p.global_position)
	print("look_wayfinder TOP teo px %.1f (body %.2f m tall, camera %.1f m away, pitch %.0f deg) screen %s" % [px, box.size.y, cam_d, rad_to_deg(asin(clampf((cam.global_position.y - p.global_position.y) / maxf(cam_d, 0.01), -1, 1))), cam.unproject_position(c)])

func _toast_rect() -> String:
	var t: Control = _hud().toast_plate
	if not t.visible or t.modulate.a < 0.01:
		return "none"
	var r := t.get_global_rect()
	return "%d,%d,%d,%d" % [int(r.position.x), int(r.position.y), int(ceil(r.end.x)), int(ceil(r.end.y))]

func _hud_shown(on: bool) -> void:
	_hud().visible = on
	if _wf():
		_wf().visible = on
		_wf().minimap.visible = on

func _next(step: int, wait: int) -> void:
	_step = step
	_wait = wait

func _process(_d: float) -> void:
	_f += 1
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_shoot()
		return
	match _step:
		0: # hub
			Save.set_flag("has_lantern")
			_load(Save.HUB)
			_next(1, 6)
		10: # Downs, waystone unlit
			Save.data = Save._fresh()
			Save.set_flag("intro_seen")
			Save.set_flag("has_lantern")
			_load(Save.FIELD)
			_next(11, 6)
		20: # Belfry nave
			Save.data = Save._fresh()
			Save.set_flag("intro_seen")
			Save.set_flag("has_lantern")
			Save.set_flag("saltgrass_lit")
			_load(Save.BELFRY)
			_next(21, 6)
		30: # boss
			Save.data = Save._fresh()
			Save.set_flag("intro_seen")
			Save.set_flag("has_lantern")
			Save.set_flag("saltgrass_lit")
			Save.set_flag("belfry_water_low")
			_load(Save.BELFRY)
			_next(31, 10)
		40: # paper map
			Save.data = Save._fresh()
			Save.set_flag("intro_seen")
			Save.set_flag("has_lantern")
			Save.set_flag("saltgrass_lit")
			Save.set_flag("downs_cleared")
			_load(Save.FIELD)
			_next(41, 10)
		50: # art15 P1h + P5 + P3: the hub's corner area card, a line, the pause card over it, its Options page
			Save.data = Save._fresh()
			Save.set_flag("intro_seen")
			Save.set_flag("has_lantern")
			_load(Save.HUB)
			_next(51, 6)
		99:
			get_tree().quit()

func _shoot() -> void:
	match _step:
		1:
			var p := _player()
			p.global_position = Vector3(0, 1, 4) # the hub spawn
			p.cam_yaw.rotation.y = 0.0 # north
			p.body.rotation.y = PI # body faces north (-Z), walking away from the camera
			_settle()
			_hud().toast("Quest updated: Light the Saltgrass waystone (west gate)")
			_hud().tip("move")
			_next(2, 40)
		2:
			_settle()
			_player().global_position = Vector3(0, _player().global_position.y, 4)
			_save("hud_hub")
			_hud_shown(false)
			_next(3, 1)
		3: # the same view without any HUD: the measure script counts HUD pixels in the round-13 crops by difference
			_save("hud_hub_nohud")
			_hud_shown(true)
			_next(10 if only == "" else 99, 1)
		11:
			var p := _player()
			p.global_position = Vector3(6, p.global_position.y, 6)
			p.cam_yaw.rotation.y = deg_to_rad(20.0)
			_settle()
			_next(12, 40)
		12:
			_settle()
			_save("hud_downs")
			_hud_shown(false)
			_next(13, 1)
		13:
			_save("hud_downs_nohud")
			_hud_shown(true)
			_next(20 if only == "" else 99, 1)
		21:
			var b: Node = _wf().belfry_node()
			if b:
				b.light(0)
			var p := _player()
			p.global_position = Vector3(0, p.global_position.y, -6)
			p.cam_yaw.rotation.y = 0.0
			_settle()
			_next(22, 40)
		22:
			_settle()
			_save("hud_belfry")
			_teo_px()
			_hide_teo(true)
			_next(220, 1)
		220: # art15 P2: the same view with Teo hidden (reference for the wall-visibility ratio)
			_save("top_open_noteo")
			_hide_teo(false)
			_wall_i = 0
			_place_wall()
			_next(221, 30)
		221:
			_settle()
			_save("top_wall_" + WALLS[_wall_i][0])
			_hide_teo(true)
			_next(222, 1)
		222:
			_save("top_wall_%s_noteo" % WALLS[_wall_i][0])
			_hide_teo(false)
			_wall_i += 1
			if _wall_i < WALLS.size():
				_place_wall()
				_next(221, 30)
			else:
				_next(30 if only == "" else 99, 1)
		31:
			var b: Node = _wf().belfry_node()
			var p := _player()
			p.global_position = Vector3(0, p.global_position.y, -27)
			_settle()
			if b:
				b.start_boss()
			_next(32, 20)
		32:
			_settle()
			var b: Node = _wf().belfry_node()
			var m = b.get("moth") if b else null
			if m:
				m.hold = false
			_next(33, 30)
		33:
			var b: Node = _wf().belfry_node()
			var m = b.get("moth") if b else null
			if m:
				m.health.hp = m.health.max_hp * 0.80 # bar settles at 80 %
			_next(34, 30)
		34:
			var b: Node = _wf().belfry_node()
			var m = b.get("moth") if b else null
			if m:
				m.health.hp = m.health.max_hp * 0.70 # a fresh hit: the ember lag shows 80 -> 70
			_settle()
			_next(35, 3)
		35:
			_save("hud_boss")
			# art15 P1d: a line said in the fight keeps the bar and the minimap on
			DialogueBox.say(get_tree(), [["Teo", "It sings the same three notes. Listen for the third."]])
			_next(36, 12)
		36:
			_save("boss_line")
			_next(40 if only == "" else 99, 1)
		51:
			var p := _player()
			p.global_position = Vector3(0, 1, 4)
			p.cam_yaw.rotation.y = 0.0
			p.body.rotation.y = PI
			_next(52, 40) # no _settle here: it frees the area card; the card is fully in from 0.6 s to 3.2 s
		52:
			_save("card_hub")
			_next(53, 120) # past the card (4.0 s)
		53:
			_settle()
			DialogueBox.say(get_tree(), [["Oona", "Mind the west gate, Teo. It sticks."]])
			_next(54, 20)
		54:
			_save("hub_line")
			_hud().open_menu()
			_next(55, 8)
		55:
			_save("menu_hub")
			_hud().open_options()
			_next(56, 8)
		56:
			_save("menu_options")
			_next(99, 1)
		41:
			var p := _player()
			p.global_position = Vector3(3, p.global_position.y, 2)
			_settle()
			_wf().open_map("map")
			_next(42, 8)
		42:
			_save("hud_map")
			_wf().map.set_page("quests")
			_next(43, 6)
		43:
			_save("hud_map_quests")
			_next(99, 1)
