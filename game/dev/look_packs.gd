extends Node3D
# art22 P1: look frames of the field packs (FieldPacks) on the lit Downs, native render.
#   godot ... res://dev/look_packs.tscn -- <out_dir>   -> pk_w1_wait.png, pk_e1_wait.png (from the stone), pk_s1_wake.png
#   (S1 just woken, the puff), pk_perf_waystone.png (look_field's "waystone" view, for the draw-call budget) and
#   pk_end.png; prints one "LOOKPACKS box <shot> <id> <kind> x0 y0 x1 y1" per member in frame (the projected AABB of its
#   visible meshes in their posed transforms, px at 1280x720) and "LOOKPACKS perf <shot> draw_calls N primitives N".
#   Ruler: iter_24/visual/pack_seen.py <out_dir> <log>.
# art24 P0.2 (QA23-01 / QA23-06):
#   - the wait frames are shot only after EVERY member reports dissolve 0 ("LOOKPACKS ready" line); rounds 22-23 shot
#     at frames 40-51 while the packs were still dissolved (0 hare px);
#   - variants in ONE process: env PA_LOOK_VARIANTS="1.0,1.6,1.0s" (chalk lift; "s" = with the look-out pose
#     FieldPacks.SENTINEL) -> <out_dir>/<variant>/pk_*.png, every log line prefixed "[<variant>] ";
#   - new frames pk_w1_6m / pk_w1_12m (same bearing as the stone eye) and pk_hud_minimap (the HUD minimap forced on,
#     its rings visible; "LOOKPACKS rings" prints the wayfinder's hide reason);
#   - perf breakdown on the waystone view in the first variant: packs as built (far LOD on), LOD off, packs hidden,
#     HUD hidden ("LOOKPACKS perf pk_perf_waystone_<cfg>").
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var fp: Node
const STONE_EYE := Vector3(0.6, 2.2, -4.2) # Teo's camera standing at the waystone (0, -8), looking out
const W1_AIM := Vector3(-20, 0.7, 0)
var variants: Array = ["1.0"]
var vi := 0            # current variant
var plan: Array = []   # [name, eye, aim, frames, cfg]
var step := 0
var ph := 0
var ready_f := -1
var hud: Node

func _w1_at(d: float) -> Vector3:
	# a point on the stone-eye -> W1 bearing, d metres short of W1's centre (eye height kept)
	var flat := Vector3(W1_AIM.x - STONE_EYE.x, 0, W1_AIM.z - STONE_EYE.z)
	var p := Vector3(W1_AIM.x, 0, W1_AIM.z) - flat.normalized() * d
	return Vector3(p.x, STONE_EYE.y, p.z)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	var ev := OS.get_environment("PA_LOOK_VARIANTS")
	if ev != "":
		variants = Array(ev.split(","))
	Save.path = "user://look_packs_save.json"
	Save.data = Save._fresh()
	Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true, "downs_cleared": true} # art23 P1.6: packs after the arena
	add_child(load("res://scenes/main.tscn").instantiate())
	cam = Camera3D.new()
	cam.fov = 65
	add_child(cam)

func _say(s: String) -> void:
	print("[%s] %s" % [variants[vi], s])

func _vdir() -> String:
	var d := "%s/%s" % [out_dir, variants[vi]] if variants.size() > 1 else out_dir
	DirAccess.make_dir_recursive_absolute(d)
	return d

func _members() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("field_pack"):
		if is_instance_valid(e) and not (e as Node).is_queued_for_deletion():
			out.append(e)
	return out

func _make_plan() -> void:
	plan = [
		["pk_w1_wait", STONE_EYE, W1_AIM, 6, ""],
		["pk_e1_wait", STONE_EYE, Vector3(20, 0.7, -16), 6, ""],
		["pk_w1_12m", _w1_at(12.0), W1_AIM, 6, ""],
		["pk_w1_6m", _w1_at(6.0), W1_AIM, 6, ""],
		["pk_perf_waystone", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8), 6, ""],
	]
	if vi == 0:
		plan += [
			["pk_perf_waystone_lodoff", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8), 6, "lodoff"],
			["pk_perf_waystone_lod30", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8), 6, "lod30"],
			["pk_perf_waystone_nopacks", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8), 5, "nopacks"],
			["pk_perf_waystone_nohud", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8), 5, "nohud"],
		]
	# the forced minimap last: its fade-out drew into the next perf frame (09:44 render: 358 calls, rings alpha 0.20)
	plan += [["pk_hud_minimap", STONE_EYE, W1_AIM, 8, "hud"]]
	if vi == variants.size() - 1:
		plan += [
			["pk_s1_wake", Vector3(1.0, 2.6, 11.5), Vector3(-9, 0.8, 18), WAKE_FRAMES + 1, "wake"],
			["pk_end", Vector3(0.0, 2.6, 11.5), Vector3(-10, 0.8, 18.5), 6, ""],
		]

func _apply_variant() -> void:
	var v: String = variants[vi]
	var sent := v.ends_with("s")
	var lift := float(v.trim_suffix("s"))
	FieldPacks.SENTINEL = sent
	for e in _members():
		if (e as Enemy).dormant:
			(e as Enemy)._set_lift(lift)
		if e is ChalkHare and str(e.name).ends_with("_0"):
			(e as ChalkHare).sentinel = sent
	_say("LOOKPACKS variant lift %.2f sentinel %s far_lod_m %.0f" % [lift, str(sent), Enemy.far_lod_m])

var _lod0: float = Enemy.far_lod_m # the shipped threshold, restored after a perf config

func _cfg(cfg: String, on: bool) -> void:
	match cfg:
		"lodoff":
			Enemy.far_lod_m = -1.0 if on else _lod0
		"lod30":
			Enemy.far_lod_m = 30.0 if on else _lod0 # round 24's first threshold, for the before / after
		"nopacks":
			for e in _members():
				(e as Node3D).visible = not on
		"nohud":
			if hud:
				(hud as CanvasLayer).visible = not on
	if cfg in ["lodoff", "lod30"]:
		for e in _members():
			(e as Enemy).set("_lod_tick", 0) # re-check on the next physics frame

func _process(_d: float) -> void:
	f += 1
	if f < 40:
		return
	if fp == null:
		fp = get_child(0).get_node_or_null("FieldPacks")
		hud = get_child(0).get_node_or_null("HUD")
		var arena := get_tree().get_first_node_in_group("arena")
		if arena:
			arena.set("wake_distance", -1.0)
			arena.set("autostart", false)
		var pl0 := get_tree().get_first_node_in_group("player") as Node3D
		if pl0:
			pl0.global_position = Vector3(2.5, 1.0, -4.2) # behind the stone eye, out of the wait frames
			pl0.process_mode = Node.PROCESS_MODE_DISABLED
		cam.global_position = STONE_EYE
		cam.look_at(W1_AIM)
		cam.make_current()
	if ready_f < 0:
		# art24 P0.2: wait until every member stands drawn (dissolve 0), at most 400 frames
		var ms := _members()
		var dmax := 0.0
		for e in ms:
			dmax = maxf(dmax, float((e as Enemy).dissolve))
		if (ms.size() >= 12 and dmax <= 0.001) or f > 440:
			ready_f = f
			_say("LOOKPACKS ready frame %d members %d max dissolve %.3f" % [f, ms.size(), dmax])
			_make_plan()
			_apply_variant()
			ph = -12 # pose settles (sentinel lerp) before the first shot
		return
	if ph < 0:
		ph += 1
		return
	if step >= plan.size():
		vi += 1
		if vi >= variants.size():
			get_tree().quit()
			return
		step = 0
		_make_plan()
		_apply_variant()
		ph = -12
		return
	var shot: Array = plan[step]
	var name_: String = shot[0]
	var cfg: String = shot[4]
	if cfg == "hud" and hud and hud.get("wayfinder"):
		var mm = hud.wayfinder.minimap
		mm.modulate.a = 1.0
		mm.visible = true
		mm.want = true
		mm.queue_redraw()
	if ph == 0:
		if cfg == "wake" and fp:
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			if pl:
				pl.global_position = Vector3(-4.5, 1.0, 18.0) # Teo 4.5 m from S1 (road side), so a hare winds up in the 0.6 s
				pl.process_mode = Node.PROCESS_MODE_INHERIT
			fp.set("_age", FieldPacks.ARRIVAL_CALM) # QA22-06: the call was inside the arrival calm and returned
			fp.wake_pack("s1")
		elif cfg != "" and cfg != "hud":
			_cfg(cfg, true)
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		cam.make_current()
	elif ph == int(shot[3]) - 1:
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("%s/%s.png" % [_vdir(), name_])
			if name_ == "pk_end" and variants.size() > 1:
				img.save_png("%s/pk_end.png" % out_dir) # look.sh's "rendered" check
		_say("LOOKPACKS perf %s draw_calls %d primitives %d" % [name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		_boxes(name_)
		var nlod := 0
		var dmax := 0.0
		for e in _members():
			if (e as Enemy).far_lod_on():
				nlod += 1
			dmax = maxf(dmax, float((e as Enemy).dissolve))
		_say("LOOKPACKS state %s lod_merged %d of %d max dissolve %.3f" % [name_, nlod, _members().size(), dmax])
		if hud and hud.get("wayfinder"):
			var mm = hud.wayfinder.minimap
			_say("LOOKPACKS rings %s %d visible %s alpha %.2f hide_reason '%s' pts %s" % [name_, mm.pack_marks().size(), mm.visible, mm.modulate.a, hud.wayfinder.hide_reason(), str(mm.pack_marks())])
		if cfg != "" and cfg != "hud" and cfg != "wake":
			_cfg(cfg, false)
	ph += 1
	if ph >= int(shot[3]):
		ph = 0
		step += 1

const WAKE_FRAMES := 18

func _boxes(shot: String) -> void:
	var sz := get_viewport().get_visible_rect().size
	var sc := 720.0 / maxf(sz.y, 1.0)
	for e in _members():
		var en := e as Node3D
		if not en.is_visible_in_tree():
			continue
		var bb := AABB()
		var first := true
		for m in (en as Enemy).body_root.find_children("*", "VisualInstance3D", true, false):
			var v := m as VisualInstance3D
			if not v.is_visible_in_tree():
				continue
			var b := v.global_transform * v.get_aabb()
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
		var top := bb.end.y - SaltgrassSet.height(en.global_position.x, en.global_position.z)
		_say("LOOKPACKS box %s %s %s %d %d %d %d dist %.1f dormant %s top %.2f lod %s" % [shot, en.get_meta("pack", "?"), kind, int(lo.x * sc), int(lo.y * sc), int(hi.x * sc), int(hi.y * sc), en.global_position.distance_to(cam.global_position), (en as Enemy).dormant, top, str((en as Enemy).far_lod_on())])
