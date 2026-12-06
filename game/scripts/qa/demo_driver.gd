## Demo driver (autoload `Demo`): plays the game by itself on a timeline, for clip recording with Godot Movie Maker
## (tools/record_clip.sh). Only active with the user arg `-- demo=<name>`; in normal play it does nothing at all.
## It feeds the same input actions a keyboard would (Input.parse_input_event / action_press), so what the clip shows
## is the real game. Demos: title_hub, combat, waystone, belfry, moth, shaft. Ends with get_tree().quit().
extends Node

var demo := ""
var active := false
var player: Player
var log_t := 0.0
var leash_center := Vector3.ZERO
var leash_r := 0.0
var _lock_off := false
const MOVES := ["move_left", "move_right", "move_forward", "move_back"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("demo="):
			demo = a.substr(5)
		elif a == "autopilot=1": # art27a A1 (tools/autopilot.sh): the watch below, also for a test scene (boss_pace_test)
			_ap = true
	set_physics_process(_ap)
	if demo == "":
		set_process(false)
		return
	active = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tells_setup()
	Save.path = "user://demo_save.json"
	Save.delete()
	seed(7)
	match demo:
		"combat":
			Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true}
		"waystone":
			Save.data["flags"] = {"has_lantern": true, "intro_seen": true}
		"belfry", "moth", "shaft", "wayout", "cantor5", "dodgecam", "stage16":
			Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true}
		"packs", "packs2": # art23 P1.4: the road home after the arena's three waves (the packs stand at once)
			Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true, "downs_cleared": true}
			if demo == "packs2": # take 2 goes on from take 1: S1 is down (its centre is 10.8 m from take 2's start, inside WAKE_R)
				Save.data["flags"]["pack_s1"] = true
		"hudwalk":
			Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "talked_mirela": true, "talked_oona": true}
	_run.call_deferred()

func _process(delta: float) -> void:
	log_t += delta
	if is_instance_valid(_music): # art23 P1.4: the music log for MEVAL (the duck of a stinger, in and out)
		var dd: float = _music.get("duck_db")
		if (dd < -0.5) != _ducked:
			_ducked = dd < -0.5
			note("music duck %s (%.1f dB)" % ["in" if _ducked else "out", dd])

var _music: Node = null
var _ducked := false

# ---------------------------------------------------------------- art27a A1: the autopilot watch (spec 27 PARALLEL A1)
## Only with the user arg `autopilot=1` (tools/autopilot.sh); clips and normal play never see it. Per physics frame, in
## game seconds (scaled delta, nothing counted while the tree is paused): Teo's lowest hp, his deaths, double hits (two
## Health.damaged from the same source < 0.10 s apart) and, in a demo, a stuck watch: no note() and Teo moved < 0.5 m
## for 20 s -> `AUTOPILOT STUCK <demo> at <x> <z> state <...>` and quit 4. One `AUTOPILOT_STATS` line at the end.
const AP_STUCK_S := 20.0
const AP_MOVE_M := 0.5
const AP_DOUBLE_S := 0.10
var _ap := false
var _ap_done := false
var _ap_game := 0.0
var _ap_note_t := 0.0
var _ap_move_t := 0.0
var _ap_anchor := Vector3.ZERO
var _ap_teo_id := 0
var _ap_hp_min := INF
var _ap_deaths := 0
var _ap_double := 0
var _ap_last_hit := {}
var _ap_healths := {}

func _physics_process(delta: float) -> void:
	if not _ap or _ap_done or get_tree().paused:
		return
	_ap_game += delta
	var teo := get_tree().get_first_node_in_group("player") as Node3D
	if is_instance_valid(teo):
		if teo.get_instance_id() != _ap_teo_id: # a new scene = a new Teo: progress, the watch starts again
			_ap_teo_id = teo.get_instance_id()
			_ap_anchor = teo.global_position
			_ap_move_t = _ap_game
		elif teo.global_position.distance_to(_ap_anchor) >= AP_MOVE_M:
			_ap_anchor = teo.global_position
			_ap_move_t = _ap_game
		var h = teo.get("health")
		if h is Health:
			if not _ap_healths.has(h.get_instance_id()):
				_ap_healths[h.get_instance_id()] = true
				h.damaged.connect(_ap_on_hit)
				h.died.connect(_ap_on_died)
			_ap_hp_min = minf(_ap_hp_min, h.hp)
	if demo != "" and _ap_game - maxf(_ap_note_t, _ap_move_t) >= AP_STUCK_S:
		var p := teo.global_position if is_instance_valid(teo) else Vector3.ZERO
		var cs := get_tree().current_scene
		print("AUTOPILOT STUCK %s at %.1f %.1f state %s scene %s dialogue %s" % [demo, p.x, p.z,
			str(teo.get("state")) if is_instance_valid(teo) else "no_teo", cs.name if cs else "none", str(dialogue_busy())])
		_ap_report("STUCK")
		stop()
		get_tree().quit(4)

func _ap_on_hit(amount: float, source: Node) -> void:
	var k: int = source.get_instance_id() if is_instance_valid(source) else 0
	if _ap_last_hit.has(k) and _ap_game - float(_ap_last_hit[k]) < AP_DOUBLE_S:
		_ap_double += 1
		print("AUTOPILOT double hit %.0f from %s %.3f s after the last (game %.2f)" % [amount, str(source.name) if is_instance_valid(source) else "null", _ap_game - float(_ap_last_hit[k]), _ap_game])
	_ap_last_hit[k] = _ap_game

func _ap_on_died() -> void:
	_ap_deaths += 1

func _ap_report(result: String) -> void:
	if not _ap or _ap_done:
		return
	_ap_done = true
	print("AUTOPILOT_STATS %s %s game_s %.1f teo_hp_min %s deaths %d double_hits %d" % [demo if demo != "" else "test", result,
		_ap_game, ("%.0f" % _ap_hp_min) if _ap_hp_min < INF else "na", _ap_deaths, _ap_double])

func _exit_tree() -> void:
	_ap_report("end") # a test scene (boss_pace_test) quits on its own: its numbers still get a line

# ---------------------------------------------------------------- art25 P2.1: tell events in the take log
## Every Enemy's `telegraphed` (the pink tell rising from 0, the moment Sfx plays the wind-up) becomes a "tell" line in
## the take log (same note() and clock as the kill lines) and an entry of <take>.tells.json next to the clip, the format
## music_ref/eval21/telltonal.py reads: {"latency": [{"tell_frame": <frame at 30 fps of the clip>}]}. A clip recorded at
## another fps gets tell_frame = clip seconds x 30 (frames drawn / fps x 30), so the script's /30 stays right.
var _tells: Array = []
var _tells_path := ""
var _clip_fps := 30.0
var _tell_hooked := {}

func _tells_setup() -> void:
	# art26 P2 (QA25-06): on Godot 4.7.2 OS.get_cmdline_args() holds no engine options, so the take never wrote its
	# tells.json. The path comes from the Movie Maker itself; the clip fps from a user arg `-- clip_fps=15`, else
	# editor/movie_writer/fps. The old reading stays as a fallback.
	var mp := Engine.get_write_movie_path()
	if mp != "":
		_tells_path = mp.get_basename() + ".tells.json"
		_clip_fps = maxf(float(ProjectSettings.get_setting("editor/movie_writer/fps", 60)), 1.0)
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "--fixed-fps" and i + 1 < args.size():
			_clip_fps = maxf(float(args[i + 1]), 1.0)
		elif args[i] == "--write-movie" and i + 1 < args.size() and _tells_path == "":
			_tells_path = args[i + 1].get_basename() + ".tells.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("clip_fps="):
			_clip_fps = maxf(float(a.trim_prefix("clip_fps=")), 1.0)
	get_tree().node_added.connect(_on_node_added_tell)

## art26 P2 (QA25 addendum 2 item 5): Teo's hits in the take log, so a take shows tell -> hit pairs.
var _hit_hooked := false
func _hook_teo_hits() -> void:
	if _hit_hooked or player == null or player.health == null:
		return
	_hit_hooked = true
	player.health.damaged.connect(func(_a, _s): note("Teo hit %.0f" % player.health.hp))

func _on_node_added_tell(n: Node) -> void:
	if n is Enemy and not _tell_hooked.has(n.get_instance_id()):
		_tell_hooked[n.get_instance_id()] = true
		(n as Enemy).telegraphed.connect(_on_tell.bind(n))

func _on_tell(_seconds: float, enemy: Node) -> void:
	note("tell %s f%d %.3f" % [enemy.name, Engine.get_process_frames(), log_t])
	_tells.append({"tell_frame": roundi(float(Engine.get_frames_drawn()) / _clip_fps * 30.0), "enemy": str(enemy.name), "t": snappedf(log_t, 0.001)})
	if _tells_path != "":
		var f := FileAccess.open(_tells_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"latency": _tells, "fps": _clip_fps}, " "))
			f.close()

func note(s: String) -> void:
	# art22: + the frame count (Movie Maker writes one frame per drawn frame at the fixed fps, so frame / 30 = the time
	# in the clip even under a slowed time scale, where log_t runs slow); the clip cutters read "f<N>"
	print("[demo %5.1f f%d] %s" % [log_t, Engine.get_frames_drawn(), s])
	_ap_note_t = _ap_game

# ---------------------------------------------------------------- helpers
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)

func stop() -> void:
	for m in MOVES:
		Input.action_release(m)

## Push the stick so Teo runs along the world direction `dir` (works in orbit, top-down and side-scroll views).
func steer(dir: Vector3, strength := 1.0) -> void:
	if not is_instance_valid(player):
		return
	dir.y = 0.0
	if dir.length() < 0.01:
		stop()
		return
	dir = dir.normalized()
	var x := 0.0
	var y := 0.0
	if player.cam_mode == CameraZone.Mode.SIDE and is_instance_valid(player.cam_zone):
		x = signf(dir.dot(player.cam_zone.lane_axis()))
	else:
		var b: Basis = player.cam_yaw.global_basis
		if player.cam_mode == CameraZone.Mode.TOP and is_instance_valid(player.cam_zone):
			b = player.cam_zone.top_basis()
		var l := b.inverse() * dir
		x = l.x
		y = l.z
	_axis("move_left", "move_right", x * strength)
	_axis("move_forward", "move_back", y * strength)

func _axis(neg: String, pos: String, v: float) -> void:
	if v < -0.05:
		Input.action_press(neg, minf(-v, 1.0))
		Input.action_release(pos)
	elif v > 0.05:
		Input.action_press(pos, minf(v, 1.0))
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)

func walk_to(pos: Vector3, near := 0.8, timeout := 8.0) -> void:
	var t := 0.0
	while is_instance_valid(player) and t < timeout:
		var d := pos - player.global_position
		d.y = 0.0
		if d.length() < near:
			break
		steer(d)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	stop()

## Turn the orbit camera to `yaw` (radians) over `secs`.
func cam_to(yaw: float, secs: float, pitch := -0.32) -> void:
	if not is_instance_valid(player):
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(player.cam_yaw, "rotation:y", yaw, secs).set_trans(Tween.TRANS_SINE)
	tw.tween_property(player.cam_pitch, "rotation:x", pitch, secs).set_trans(Tween.TRANS_SINE)

func find_player() -> void:
	for i in 240:
		player = get_tree().get_first_node_in_group("player") as Player
		if is_instance_valid(player):
			_hook_teo_hits()
			return
		await get_tree().process_frame

func dialogue_busy() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.panel.visible

## Let each dialogue line stay up `read` seconds, then press F, until the box closes (or `max_s` passes).
func read_dialogue(read := 2.2, max_s := 12.0) -> void:
	var t := 0.0
	while dialogue_busy() and t < max_s:
		await wait(read)
		t += read
		if dialogue_busy():
			await tap("interact") # finish the typewriter
			await wait(0.5)
			if dialogue_busy():
				await tap("interact")
			await wait(0.3)
			t += 0.8

func keep_alive(min_hp := 45.0) -> void:
	if is_instance_valid(player) and player.health and player.health.hp < min_hp and not player.health.is_dead():
		player.health.hp = min_hp

func finish() -> void:
	stop()
	note("done")
	_ap_report("ok")
	await wait(0.3)
	get_tree().quit()

# ---------------------------------------------------------------- combat bot
var _atk_t := 0.0
var _press_n := 0
var _ember_t := 1.0
var _dodge_t := 0.0

## One step of a simple fighter: lock on, close in, light-light-light-heavy, embers at range, dodge hare lunges.
func fight_step(dt: float, use_ember := true) -> void:
	if not is_instance_valid(player) or player.health.is_dead():
		stop()
		return
	keep_alive()
	_atk_t -= dt
	_ember_t -= dt
	_dodge_t -= dt
	var tgt: Node3D = player.lock_target
	if not is_instance_valid(tgt):
		if not _lock_off and not player.lock_candidates().is_empty() and player.cam_mode == CameraZone.Mode.ORBIT:
			player.toggle_lock()
			tgt = player.lock_target
		if not is_instance_valid(tgt):
			tgt = _nearest_enemy()
	# dodge a hare that is about to land its lunge
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is ChalkHare and (e as ChalkHare).state == ChalkHare.LUNGE and _dodge_t <= 0.0:
			var d: Vector3 = (e as Node3D).global_position - player.global_position
			if d.length() < 4.2:
				steer(d.cross(Vector3.UP))
				player.press("dodge")
				_dodge_t = 0.9
				note("dodge")
				return
	if not is_instance_valid(tgt):
		stop()
		return
	var to := tgt.global_position - player.global_position
	to.y = 0.0
	var dist := to.length()
	# leash: don't chase out of the arena (keeps the clip on the fight, not on a walk up the road). Prefer an enemy
	# inside the leash; with none, circle the centre (a moving target for the glyph-shots) and throw embers.
	if leash_r > 0.0 and tgt.global_position.distance_to(leash_center) > leash_r:
		var inside: Node3D = null
		var bd := 1e9
		for e in get_tree().get_nodes_in_group("enemies"):
			var n := e as Node3D
			if n == null or (n.get("health") and n.health.is_dead()):
				continue
			var dd := n.global_position.distance_to(player.global_position)
			if n.global_position.distance_to(leash_center) <= leash_r and dd < bd:
				bd = dd
				inside = n
		if inside != null:
			if is_instance_valid(player.lock_target):
				player.toggle_lock()
				_lock_off = true # free camera from here on, or the lock would flip back to the far one every frame
			tgt = inside
			to = tgt.global_position - player.global_position
			to.y = 0.0
			dist = to.length()
		else:
			var rel := player.global_position - leash_center
			rel.y = 0.0
			var want := leash_center + rel.normalized().rotated(Vector3.UP, 0.5) * 5.0 if rel.length() > 0.5 else leash_center + Vector3(5, 0, 0)
			steer(want - player.global_position)
			if use_ember and _ember_t <= 0.0:
				player.press("magic")
				_ember_t = 1.1
			return
	if dist > 2.0:
		steer(to)
		if use_ember and _ember_t <= 0.0 and dist > 4.5:
			player.press("magic")
			_ember_t = 1.1
	else:
		steer(to, 0.3)
		if _atk_t <= 0.0:
			_press_n += 1
			player.press("heavy" if _press_n % 4 == 0 else "light")
			_atk_t = 0.5 if _press_n % 4 == 0 else 0.3

func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or (n.get("health") and n.health.is_dead()):
			continue
		var d := n.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = n
	return best

func fight(seconds: float, use_ember := true) -> void:
	var t := 0.0
	while t < seconds:
		fight_step(1.0 / 60.0, use_ember)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	stop()

# ---------------------------------------------------------------- demos
func _run() -> void:
	note("start " + demo)
	match demo:
		"title_hub":
			await _title_hub()
		"combat":
			await _combat()
		"waystone":
			await _waystone()
		"belfry":
			await _belfry()
		"moth":
			await _moth(false)
		"shaft":
			await _moth(true)
		"wayout":
			await _wayout()
		"cantor5":
			await _cantor5()
		"dodgecam":
			await _dodgecam()
		"hudwalk":
			await _hudwalk()
		"soundtour":
			await _soundtour()
		"stage16":
			await _stage16()
		"packs":
			await _packs(false)
		"packs2":
			await _packs(true)
		_:
			push_warning("unknown demo " + demo)
	await finish()

func _title_hub() -> void:
	await wait(3.0)
	var title := get_tree().current_scene
	if title and title.get("new_btn"):
		title.new_btn.grab_focus()
		await wait(0.8)
		title.new_btn.pressed.emit()
	await wait(0.3)
	await find_player()
	note("hub")
	await wait(1.6)
	cam_to(-0.5, 2.5, -0.28)
	await walk_to(Vector3(4.6, 0, -5.2), 0.5)
	await wait(0.4)
	await tap("interact")
	note("talk")
	await wait(0.4)
	await read_dialogue(2.4, 9.0)
	cam_to(1.4, 2.0, -0.25)
	await walk_to(Vector3(-9, 0, 0), 1.0, 4.0)
	await wait(0.6)

## art14 (spec 14 end of run 6, clip hud_walk.mp4; record with `tools/record_clip.sh hudwalk <dir> qa=hub`): the hub with
## the lantern taken: the HUD as the real games lay it out (minimap bottom-right, quest toast), then Oona by the well,
## her repeat line, the choice list held on screen, "Where should I go?" and her answer; then a few steps west.
func _hudwalk() -> void:
	await find_player()
	note("hub")
	await wait(2.5) # the quest toast slides in
	cam_to(0.8, 2.0, -0.3)
	await walk_to(Vector3(2.2, 0, 3.4), 0.9, 6.0)
	await wait(0.4)
	await tap("interact")
	note("talk Oona")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var t := 0.0
	while is_instance_valid(box) and not box.choosing and dialogue_busy() and t < 10.0:
		await wait(2.2)
		t += 2.2
		if is_instance_valid(box) and not box.choosing and dialogue_busy():
			await tap("interact")
			await wait(0.4)
			t += 0.4
	note("choices shown: %s" % str(is_instance_valid(box) and box.choosing))
	await wait(1.8)
	await tap("interact") # the first option is "Where should I go?"
	note("asked where")
	await read_dialogue(2.6, 12.0)
	cam_to(1.4, 2.0, -0.25)
	await walk_to(Vector3(-6, 0, 1), 1.0, 3.5)
	await wait(0.8)

## art14 (Music package step 6, clip sound_title_hub.mp4 WITH sound: `tools/record_clip.sh soundtour <dir>`): 8 s on
## the title (its music), New game, then ~12 s walking the hub square without talking (hub cue + the wind bed).
func _soundtour() -> void:
	await wait(8.0)
	var title := get_tree().current_scene
	if title and title.get("new_btn"):
		title.new_btn.grab_focus()
		await wait(0.5)
		title.new_btn.pressed.emit()
	await wait(0.3)
	await find_player()
	note("hub")
	await wait(1.5)
	cam_to(-0.5, 3.0, -0.28)
	await walk_to(Vector3(3.0, 0, -3.0), 0.8, 5.0)
	cam_to(1.2, 3.0, -0.25)
	await walk_to(Vector3(-5.0, 0, 1.0), 0.8, 5.0)
	await wait(1.0)
	cam_to(2.4, 3.0, -0.25)
	await walk_to(Vector3(-2.0, 0, 6.0), 0.8, 5.0)
	await wait(4.0) # stand and listen

func _combat() -> void:
	await find_player()
	await wait(1.0)
	note("fight")
	leash_center = Vector3(0, 0, -26)
	leash_r = 12.0
	await fight(19.0)
	await wait(0.5)

func _waystone() -> void:
	await find_player()
	var arena := get_tree().get_first_node_in_group("arena")
	if arena:
		arena.set("wake_distance", -1.0)
		arena.set("autostart", false)
	await wait(1.5)
	await walk_to(Vector3(0.8, 0, -4.6), 0.4)
	note("at stone")
	await wait(0.8)
	cam_to(0.9, 5.0, -0.42)
	await wait(4.2)
	await read_dialogue(2.2, 6.0)
	cam_to(2.2, 3.0, -0.3)
	await walk_to(Vector3(-5, 0, -2), 0.6, 3.0)
	await wait(1.0)

## art23 P1.4: the road home on film (tools/record_clip.sh packs|packs2 with CLIP_RES=640x360 CLIP_FPS=15, qa=field).
## The arena's waves are done (downs_cleared), so the four packs stand at once. Take 1 (packs): Teo runs south along the
## road (x 0) from z -4, S1 (-9, 18) wakes off the road's west side, a fight in a player's rhythm, then the walk on south.
## Take 2 (packs2): a dev start point 10 m before S2's wake (z 24): the walk, S2 (0, 42) on the road wakes, its fight.
## Every pack wake, kill, music layer change and duck is a "[demo t fN]" line in the clip's log (MEVAL 23 reads it).
func _packs(take2: bool) -> void:
	await find_player()
	_music = get_node_or_null("/root/Music")
	if _music:
		_music.layer_changed.connect(func(l): note("music layer_changed %s (cue %s)" % [l, _music.get("cue")]))
		_music.cue_changed.connect(func(c): note("music cue_changed %s" % c))
		note("music cue %s layer %s" % [_music.get("cue"), _music.get("layer")])
	var arena := get_tree().get_first_node_in_group("arena")
	if arena:
		arena.set("wake_distance", -1.0)
		arena.set("autostart", false)
	# the prologue builds the set and FieldPacks a frame after the scene loads, and the packs stand a frame after that
	var fp: Node = null
	var first := "s2" if take2 else "s1"
	for i in 240:
		fp = get_tree().get_first_node_in_group("field_packs")
		if fp and fp.state.has(first) and fp.state[first]["spawned"]:
			break
		await get_tree().process_frame
	if not is_instance_valid(player):
		return
	player.global_position = Vector3(0, 1, 24.0 if take2 else -4.0)
	player.velocity = Vector3.ZERO
	player.body.rotation.y = 0.0
	player.cam_yaw.rotation.y = PI # facing south (+z), down the road home
	cam_to(PI, 0.2, -0.3)
	if fp:
		fp.set("_age", FieldPacks.ARRIVAL_CALM) # a dev start point mid-road, not an arrival
		note("packs waiting %d" % fp.call("waiting_centres").size())
	note("Teo at %s" % str(player.global_position.snapped(Vector3.ONE * 0.1)))
	await wait(1.2)
	var legs := [["s2", Vector3(0, 0, 42), 11.0]] if take2 else [["s1", Vector3(-9, 0, 18), 16.0]]
	for leg in legs:
		var id: String = leg[0]
		var c: Vector3 = leg[1]
		note("run south on the road toward pack " + id)
		var t := 0.0
		while t < 8.0 and is_instance_valid(player) and fp and not fp.state[id]["woken"]:
			steer(Vector3(-player.global_position.x * 0.5, 0, 1))
			await get_tree().physics_frame
			t += 1.0 / 60.0
		stop()
		if fp and fp.state[id]["woken"]:
			note("pack %s woke, Teo at z %.1f, %.1f m from its centre" % [id, player.global_position.z, Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length()])
		await _pack_fight(fp, id, c, leg[2])
		note("pack %s alive %d" % [id, _pack_left(fp, id)])
	if not take2:
		# the walk on: back to the road and south toward S2 (take 2 picks up 10 m before its wake)
		note("walk on south")
		var t2 := 0.0
		while t2 < 4.0 and is_instance_valid(player) and player.global_position.z < 23.0:
			steer(Vector3(-player.global_position.x * 0.6, 0, 1))
			await get_tree().physics_frame
			t2 += 1.0 / 60.0
		stop()
		note("Teo at %s" % str(player.global_position.snapped(Vector3.ONE * 0.1)))
	else:
		# art25 P2.3: a fight that ends softly, on film: the take runs 13 s on after the last kill of the last pack
		# (the music's HOLD 8 s, then its thin-out over ~4 s). Teo stands where the fight ended.
		note("after the last kill: the take runs 13 s on")
		var t3 := 0.0
		while t3 < 13.0:
			stop()
			await get_tree().physics_frame
			t3 += 1.0 / 60.0
		note("take end, %.1f s after the last kill" % t3)
	await wait(0.8)

## One pack's fight in a player's rhythm; returns its length (s). Notes each kill.
func _pack_fight(fp: Node, id: String, c: Vector3, max_s: float) -> float:
	note("fight pack " + id)
	leash_center = c
	leash_r = 10.0
	var left := _pack_left(fp, id)
	var t := 0.0
	while t < max_s and left > 0:
		var cyc := fmod(t, 2.6)
		if cyc < 1.0:
			fight_step(1.0 / 60.0, false)
		else:
			keep_alive()
			var tgt := _nearest_enemy()
			if is_instance_valid(tgt):
				var away := player.global_position - tgt.global_position
				away.y = 0.0
				steer(away if away.length() < 3.5 else away.rotated(Vector3.UP, 1.4), 0.6)
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var n := _pack_left(fp, id)
		if n < left:
			note("kill, pack %s left %d" % [id, n])
			left = n
	stop()
	return t

func _pack_left(fp: Node, id: String) -> int:
	if fp == null:
		return -1
	var n := 0
	for e in fp.alive_members():
		if (e as Node).get_meta("pack", "") == id:
			n += 1
	return n

func _belfry() -> void:
	await find_player()
	var bel := get_tree().current_scene.get_node_or_null("Belfry")
	await wait(1.8)
	for i in 3:
		var b: Vector3 = bel.BRAZIERS[i]
		var stand := b + Vector3(-1.5 if b.x > 0 else 1.5, 0, 0.3)
		# keep trying until THIS brazier burns: a press can be eaten by a dialogue line, or a Smudge can shove Teo
		# out of range (lighting the next one first would be the wrong order and reset the puzzle)
		for attempt in 14:
			if bel.braziers[i]["lit"] or bel.is_drained():
				break
			var t := 0.0
			while player.global_position.distance_to(Vector3(stand.x, player.global_position.y, stand.z)) > 0.5 and t < 7.0:
				steer(stand - player.global_position)
				keep_alive(60.0)
				await get_tree().physics_frame
				t += 1.0 / 60.0
			stop()
			await wait(0.2)
			await tap("interact")
			await wait(0.3)
		note("lit %d %s" % [i, str(bel.braziers[i]["lit"] or bel.is_drained())])
		await wait(0.4)
	await wait(4.5)

func _moth(to_shaft: bool) -> void:
	await find_player()
	var bel := get_tree().current_scene.get_node_or_null("Belfry")
	if bel == null:
		# art22 P2 (QA21-01): a demo started without qa=moth runs in another scene; say so and stop, no SCRIPT ERROR
		note("no belfry")
		return
	await wait(0.6)
	await walk_to(Vector3(0, 0, -27.5), 0.6)
	await wait(0.4)
	if not is_instance_valid(bel):
		note("no belfry")
		return
	var moth: ChoirMoth = bel.moth
	if not is_instance_valid(moth):
		note("no moth")
		return
	for k in 6: # skip the boss lines
		if not dialogue_busy():
			break
		await tap("interact")
		await wait(0.3)
	if to_shaft:
		# straight to the last third: a short look at phase 2, then the collapse
		moth.health.hp = moth.health.max_hp * 0.36
		moth.set_phase(2)
		await _phase2(moth, 3.0)
		moth.health.invulnerable = false
		moth.health.hp = moth.health.max_hp * 0.33
		moth.set_phase(3)
		note("collapse")
		var t := 0.0
		var t_max := 13.0
		if demo == "wayout": # the drop clip wants the last blow, not the fight: a few hp left, ≤ 5 s
			moth.pacing = false # no hit windows / caps: any landed blow counts
			moth.health.invulnerable = false
			moth.health.hp = maxf(1.0, moth.health.max_hp * 0.02)
			t_max = 5.0
		while t < t_max and is_instance_valid(moth) and not moth.health.is_dead():
			keep_alive(60.0)
			var to := moth.global_position - player.global_position
			if absf(to.x) > 1.6:
				steer(Vector3(to.x, 0, 0))
			else:
				stop()
				if moth.global_position.y - player.global_position.y < 2.2:
					player.press("light")
			if fmod(t, 1.2) < 0.02:
				player.press("magic")
			if fmod(t, 2.6) > 2.55:
				player.press("jump")
			await get_tree().physics_frame
			t += 1.0 / 60.0
		stop()
		if demo == "wayout" and is_instance_valid(moth) and not moth.health.is_dead():
			note("bot missed: the last blow is dealt directly")
			moth.pacing = false
			moth.health.invulnerable = false
			moth.health.hurt(moth.health.hp + 1.0, player)
		note("kill" if (not is_instance_valid(moth) or moth.health.is_dead()) else "no kill")
		await wait(4.0) # the moth comes apart into lines; let that play
		return
	# phase 1: lock on, flare the lantern until it drops, then cut it while it is stunned
	player.toggle_lock()
	var t1 := 0.0
	while t1 < 12.0 and is_instance_valid(moth) and moth.phase == 1:
		keep_alive(60.0)
		if not is_instance_valid(player.lock_target):
			player.toggle_lock()
		var to := moth.global_position - player.global_position
		to.y = 0.0
		if moth.is_stunned():
			if to.length() > 1.9:
				steer(to)
			else:
				steer(to, 0.3)
				_atk_t -= 1.0 / 60.0
				if _atk_t <= 0.0:
					_press_n += 1
					player.press("heavy" if _press_n % 3 == 0 else "light")
					_atk_t = 0.34
					if moth.health.hp > moth.health.max_hp * 0.7:
						moth.health.hp -= 6.0 # the clip is short: hits count a little extra
		else:
			if to.length() > 6.0:
				steer(to)
			else:
				stop()
			if fmod(t1, 0.7) < 0.02:
				player.press("magic")
		await get_tree().physics_frame
		t1 += 1.0 / 60.0
	note("phase %d" % moth.phase)
	await _phase2(moth, 8.5)

## Phase 2: stand off, jump every bell shockwave, throw embers between them.
## art19 P4.4: the way out for the drop clip: the shaft kill (as "shaft"), then up the rubble into the lit doorway,
## the white cut, south through the drained nave, the chapter card one step outside.
func _wayout() -> void:
	await _moth(true)
	note("to the door")
	var t := 0.0
	while t < 9.0 and not Save.flag("belfry_way_out"):
		keep_alive(60.0)
		if is_instance_valid(player):
			var dx: float = 6.0 - player.global_position.x
			if absf(dx) > 0.3:
				steer(Vector3(signf(dx), 0, 0))
			else:
				stop()
		await get_tree().physics_frame
		t += 1.0 / 60.0
	stop()
	note("cut" if Save.flag("belfry_way_out") else "no cut")
	await wait(1.0)
	note("south")
	t = 0.0
	while t < 8.0 and not Save.flag("chapter1_done"):
		steer(Vector3(0, 0, 1))
		await get_tree().physics_frame
		t += 1.0 / 60.0
	stop()
	note("card" if Save.flag("chapter1_done") else "no card")
	await wait(2.0)

func _phase2(moth: ChoirMoth, seconds: float) -> void:
	var t := 0.0
	var jumps := 0
	while t < seconds and is_instance_valid(moth) and moth.phase == 2:
		keep_alive(60.0)
		var flat := player.global_position - moth.center
		flat.y = 0.0
		var d := flat.length()
		if d < 6.0:
			steer(flat if d > 0.1 else Vector3(0, 0, 1))
		elif d > 8.0:
			steer(-flat)
		else:
			steer(flat.cross(Vector3.UP), 0.55)
		for w in moth.waves:
			var gap: float = d - float(w["r"])
			if gap > 0.4 and gap < 1.5 and player.is_on_floor():
				player.press("jump")
				jumps += 1
		if fmod(t, 1.0) < 0.02:
			player.press("magic")
		await get_tree().physics_frame
		t += 1.0 / 60.0
	stop()
	note("phase2 jumps %d" % jumps)


## art13 clip (spec 13 MAIN, clips/boss_cantor5.mp4): the paced fight in under 20 s. The Cantor starts at 455 hp so
## one stun spends its 50-hp window (hits after that are refused: "guarded"), the second stun takes it to 400 =
## phase 2, and the first bell ring follows. Honest play otherwise: ember to stun, light/light/heavy while stunned.
func _cantor5() -> void:
	await find_player()
	var bel := get_tree().current_scene.get_node_or_null("Belfry")
	await wait(0.6)
	await walk_to(Vector3(0, 0, -27.5), 0.6)
	await wait(0.4)
	var moth: ChoirMoth = bel.moth
	if not is_instance_valid(moth):
		note("no moth")
		return
	for k in 10: # the intro line holds the Cantor (QA12-03); skip it
		if not dialogue_busy():
			break
		await tap("interact")
		await wait(0.3)
	moth.health.hp = 455.0
	note("fight, hp %.0f" % moth.health.hp)
	var t := 0.0
	var stuns := moth.stuns
	var guarded := moth.guarded
	var ring_t := -1.0
	var atk := 0.0
	var ember := 0.0
	var dodged := false
	while t < 32.0 and is_instance_valid(moth):
		keep_alive(60.0)
		if not is_instance_valid(player.lock_target):
			player.toggle_lock()
		if moth.stuns != stuns:
			stuns = moth.stuns
			note("stun %d (hp %.0f)" % [stuns, moth.health.hp])
		if moth.guarded != guarded:
			if guarded == 0 or moth.guarded - guarded >= 3:
				note("guarded %d (hp %.0f)" % [moth.guarded, moth.health.hp])
			guarded = moth.guarded
		if moth.phase >= 2 and ring_t < 0.0 and moth.rings > 0:
			ring_t = t
			note("phase %d, bell ring (hp %.0f)" % [moth.phase, moth.health.hp])
		if ring_t >= 0.0 and t > ring_t + 2.5:
			break
		var to := moth.global_position - player.global_position
		to.y = 0.0
		atk -= 1.0 / 60.0
		ember -= 1.0 / 60.0
		if moth.dive <= 0.0:
			dodged = false
		if moth.phase == 1:
			if moth.dive > 0.0 and moth.dive < 0.95 and not dodged and to.length() < 6.0:
				dodged = true
				steer(to.cross(Vector3.UP))
				player.press("dodge")
			elif moth.is_stunned():
				if to.length() > 1.9:
					steer(to)
				else:
					steer(to, 0.3)
					if atk <= 0.0:
						_press_n += 1
						player.press("heavy" if _press_n % 3 == 0 else "light")
						atk = 0.34
			else:
				if to.length() > 5.0:
					steer(to)
				elif to.length() < 3.0:
					steer(-to)
				else:
					stop()
				if ember <= 0.0:
					ember = 0.7
					player.press("magic")
		else:
			var flat := player.global_position - moth.center
			flat.y = 0.0
			var d := flat.length()
			if d < 6.0:
				steer(flat if d > 0.1 else Vector3(0, 0, 1))
			else:
				stop()
			for w in moth.waves:
				var gap: float = d - float(w["r"])
				if gap > 0.4 and gap < 1.5 and player.is_on_floor():
					player.press("jump")
		await get_tree().physics_frame
		t += 1.0 / 60.0
	stop()
	note("clip end")

## art13: the web boss shot lost Teo after a no-stick dodge (backstep) at the stair head (shots/boss/dodge.png).
## Headless check: from several spots on the deck's south side, lock on, backstep, and log the camera's distance to
## Teo's head (near-hide below Player.NEAR_FADE_IN) and where he ends up.
func _dodgecam() -> void:
	await find_player()
	await wait(0.6)
	# art14 P2: QA 13's spots + both chamber corners by the stair head (x +-10, z -24.6); summary line at the end
	var spots := [Vector3(0, 0, -23.0), Vector3(0, 0, -24.0), Vector3(0, 0, -25.0), Vector3(0, 0, -26.0),
		Vector3(0, 0, -27.5), Vector3(-10.0, 0, -24.6), Vector3(10.0, 0, -24.6)]
	var worst := 99.0
	var max_z := -99.0
	var modes := {}
	for sp in spots:
		var z: float = sp.z
		await walk_to(sp, 0.3)
		stop()
		await wait(1.2)
		if not is_instance_valid(player.lock_target):
			player.toggle_lock()
		await wait(0.8)
		var head := player.head_point()
		note("z %.1f before: teo %s cam %s d %.2f arm %.2f hit %.2f lock %s" % [z, player.global_position, player.view_cam.global_position, player.view_cam.global_position.distance_to(head), player.arm.spring_length, player.arm.get_hit_length(), is_instance_valid(player.lock_target)])
		_arm_blocker(z)
		player.press("dodge")
		var dmin := 99.0
		var hid := 0
		for i in 90:
			await get_tree().physics_frame
			var d := player.view_cam.global_position.distance_to(player.head_point())
			dmin = minf(dmin, d)
			if player.near_hidden:
				hid += 1
		note("z %.1f after 1.5 s: teo %s cam %s d %.2f (min %.2f) hit %.2f near_hidden frames %d/90 now %s" % [z, player.global_position, player.view_cam.global_position, player.view_cam.global_position.distance_to(player.head_point()), dmin, player.arm.get_hit_length(), hid, player.near_hidden])
		_arm_blocker(z)
		var scene := get_tree().current_scene.get_node_or_null("Belfry")
		var fighting: bool = scene != null and scene.get("boss_started") == true and not Save.flag("belfry_moth_down")
		if fighting: # z -23 is before the fight (normal exploration): not counted
			worst = minf(worst, dmin)
			max_z = maxf(max_z, player.global_position.z)
			modes[str(player.cam_mode)] = true
		if scene and scene.has_method("seal_info"):
			note("seal %s" % str(scene.seal_info()))
	note("DODGECAM SUMMARY min cam-head %.2f m (>= 1.5: %s) · max Teo z after backsteps %.2f (<= -23.9: %s) · cam modes %s" % [worst, str(worst >= 1.5), max_z, str(max_z <= -23.9), str(modes.keys())])

## Which collider shortens the camera arm right now (ray from the arm's origin along its length).
func _arm_blocker(z: float) -> void:
	var a := player.arm
	var from := a.global_position
	var to := from + a.global_transform.basis.z * a.spring_length
	var q := PhysicsRayQueryParameters3D.create(from, to, a.collision_mask)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		note("z %.1f arm clear (mask %d)" % [z, a.collision_mask])
	else:
		var c: Node = hit.collider
		var lay: int = c.get("collision_layer") if c.get("collision_layer") != null else -1
		note("z %.1f arm blocked by %s (%s, layer %d) at %s, %.2f m from the arm origin" % [z, str(c.get_path()), c.get_class(), lay, hit.position, from.distance_to(hit.position)])


## art16 clip (spec 16 MAIN, clips/boss_stage.mp4, ~28 s): the Cantor's entrance (the 4.2 s reveal played in full),
## a few seconds of phase 1 (Teo's sky-side rim), the pause card (no bars), the camera change when the fight turns
## (phase 2's high framing), the floor's fall, and his end (the death beat). Notes "[demo t] MARK <name>" give the
## frame times for the stills: boss_reveal = reveal + 1.5 s, boss_death = beat + 1.2 s.
func _stage16() -> void:
	await find_player()
	var bel := get_tree().current_scene.get_node_or_null("Belfry")
	await wait(0.6)
	var w := 0.0
	while w < 8.0 and not bel.reveal_running():
		var d := Vector3(0, 0, -27.5) - player.global_position
		d.y = 0.0
		if d.length() > 0.6:
			steer(d)
		else:
			stop()
		await get_tree().physics_frame
		w += 1.0 / 60.0
	stop()
	var moth: ChoirMoth = bel.moth
	if not is_instance_valid(moth):
		note("no moth")
		return
	note("MARK reveal")
	while bel.reveal_running():
		await get_tree().physics_frame
	note("MARK reveal_end")
	await wait(1.6)
	for k in 6: # his line plays while he moves; close it after a read
		if not dialogue_busy():
			break
		await tap("interact")
		await wait(0.3)
	# phase 1: lock on, embers, cut while stunned
	if not is_instance_valid(player.lock_target):
		player.toggle_lock()
	var t1 := 0.0
	var rim_marked := false
	while t1 < 5.0 and is_instance_valid(moth):
		keep_alive(60.0)
		var to := moth.global_position - player.global_position
		to.y = 0.0
		if moth.is_stunned():
			if to.length() > 1.9:
				steer(to)
			else:
				steer(to, 0.3)
				_atk_t -= 1.0 / 60.0
				if _atk_t <= 0.0:
					_press_n += 1
					player.press("heavy" if _press_n % 3 == 0 else "light")
					_atk_t = 0.34
		else:
			if to.length() > 6.0:
				steer(to)
			else:
				stop()
			if fmod(t1, 0.7) < 0.02:
				player.press("magic")
		if not rim_marked and t1 > 2.0 and player.is_on_floor():
			rim_marked = true
			note("MARK teo_rim")
		await get_tree().physics_frame
		t1 += 1.0 / 60.0
	stop()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.open_menu()
		await wait(0.6)
		note("MARK pause_nobars")
		await wait(0.9)
		hud.resume()
		await wait(0.4)
	# phase 2: the camera rises (art16 P2b)
	moth.health.hp = moth.health.max_hp * 0.36
	moth.set_phase(2)
	note("MARK p2_start")
	await _phase2(moth, 4.5)
	note("MARK p2_end")
	moth.health.invulnerable = false
	moth.health.hp = moth.health.max_hp * 0.33
	moth.set_phase(3)
	note("MARK collapse")
	var t3 := 0.0
	while t3 < 3.0:
		keep_alive(60.0)
		await get_tree().physics_frame
		t3 += 1.0 / 60.0
	if is_instance_valid(moth) and not moth.health.is_dead():
		moth.pacing = false
		moth.health.invulnerable = false
		moth.health.hurt(moth.health.hp + 1.0, player)
	note("MARK death")
	await wait(6.0)
