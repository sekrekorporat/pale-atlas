## Native look frames for the wayfinding package (art loop 13, side a). One process, three 1280x720 frames:
##   wf_edge.png  - hub spawn, has the lantern, camera north: the west-gate marker clamped at the left edge
##   wf_front.png - same spot, camera turned to face the west gate: marker over the gate, compass diamond centred
##   wf_map.png   - the paper map open on the Downs with the waystone lit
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
	Save.set_flag("has_lantern")
	if only == "wf_map": # second arg "wf_map": render the map frame alone
		_step = 4
		return
	_load(Save.HUB)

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

## No area card, no controls card: the frames show the wayfinding as it looks after the first seconds in an area.
func _settle() -> void:
	for c in get_tree().get_nodes_in_group("area_card"):
		c.queue_free()
	var h := _hud()
	h.set("_t", 40.0)
	if h.wayfinder:
		h.wayfinder._age = 10.0

func _save(n: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])
	var wf: Wayfinder = _hud().wayfinder
	print("look_wayfinder %s: shown %s (%s) heading %.1f strip_x %.1f clamped %s marker %s clamped %s alpha %.2f dist %d target %s" % [n, wf.shown, wf.hide_reason(), wf.heading, wf.strip_x, wf.strip_clamped, wf.marker_pos, wf.marker_clamped, wf.marker_alpha, wf.distance_m, wf.target.get("label", "-")])

func _process(_d: float) -> void:
	_f += 1
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_shoot()
		return
	match _step:
		0:
			if _f < 3:
				return
			var p := _player()
			p.global_position = Vector3(0, 1, 4) # the hub spawn
			p.cam_yaw.rotation.y = 0.0 # north
			_settle()
			_step = 1
			_wait = 40
		2:
			var p := _player()
			p.cam_yaw.rotation.y = deg_to_rad(90.0) # face the west gate
			_settle()
			_step = 3
			_wait = 40
		4:
			Save.set_flag("saltgrass_lit")
			Save.set_flag("downs_cleared")
			_load(Save.FIELD)
			_step = 5
			_wait = 30
		6:
			get_tree().quit()

func _shoot() -> void:
	match _step:
		1:
			_settle()
			_player().global_position = Vector3(0, _player().global_position.y, 4)
			_save("wf_edge")
			_step = 2
		3:
			_save("wf_front")
			_step = 4
		5:
			_settle()
			var p := _player()
			p.global_position = Vector3(3, p.global_position.y, 2)
			var wf: Wayfinder = _hud().wayfinder
			wf.open_map()
			_step = 51
			_wait = 8
		51:
			_save("wf_map")
			_step = 6
