extends Node
## art18 P1 (spec 18 MAIN "a hit you can read"): Fx.number goes to the HUD's CombatMarks and stacks (3 hits -> 3
## numbers, y pitch 1.3 x height), a number is gone after 0.9 s and hidden while paused, hit-stop lengths
## 55 / 80 / 100 (+35 on a kill), a landed hit makes a spark, the lock ring is gone (brackets instead), the blade
## trail is absent before the active window and 0.08 s after it and never spans more than 60 deg.
var fails := 0
var main: Node
var player: Player

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	add_child(main)
	player = main.get_node("Player") as Player
	await wait(0.5)
	await run()
	print("PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func wait(sec: float) -> void:
	var t := 0.0
	var frames := 0
	while t < sec and frames < 2000:
		await get_tree().physics_frame
		frames += 1
		t += (1.0 / Engine.physics_ticks_per_second) * Engine.time_scale

func check(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func run() -> void:
	var marks := get_tree().get_first_node_in_group("combat_marks") as CombatMarks
	check(marks != null, "the HUD made a CombatMarks layer")
	if marks == null:
		return
	# art27 M2 pick T4: the stop got shorter (round 26: 55 / 80 / 100, +35)
	check(Player.hit_stop_ms("light", 1, false) == 30 and Player.hit_stop_ms("light", 3, false) == 50
		and Player.hit_stop_ms("heavy", 1, false) == 65 and Player.hit_stop_ms("light", 1, true) == 50
		and Player.hit_stop_ms("heavy", 0, true) == 85, "hit-stop light 30 / finisher 50 / heavy 65, +20 on a kill")
	check(Player.hurt_clip(3.0) == "Hit_Chest" and Player.hurt_clip(7.0) == "Hit_Head" and Player.hurt_clip(10.0) == "Hit_Knockback", "P2a: hurt clip by shove size")
	if player.model:
		var lens := []
		for kbl in [3.0, 7.0, 10.0]:
			player._on_hit(1.0, Vector3(kbl, 0, 0), null)
			lens.append(snappedf(player.state_t, 0.001))
			check(is_equal_approx(player.iframes, maxf(0.6, player.state_t + 0.15)), "P2a: i-frames = max(0.6, length + 0.15) (%.3f)" % player.iframes)
			player.state = Player.State.MOVE
		check(absf(lens[0] - 0.333) < 0.02 and absf(lens[1] - 0.433) < 0.02 and lens[2] <= 0.8 and lens[2] > 0.3, "P2a: HURT lasts its clip: chest 0.333 / head 0.433 / knockback <= 0.8 (%s)" % str(lens))
		player.iframes = 0.0
		Engine.time_scale = 1.0
		await wait(0.2)
	var hare: Enemy = ChalkHare.new()
	hare.max_hp = 400.0
	main.add_child(hare)
	var p := player.global_position
	hare.global_position = Vector3(p.x, 0.2, p.z) + player._facing() * 1.8
	hare.set_physics_process(false)
	await wait(0.1)
	# numbers: three at once beside the same target, stacked up
	marks.numbers.clear()
	for i in 3:
		Fx.number(main, hare.global_position + Vector3(0, 1.4, 0), 10.0 + i)
	await get_tree().process_frame
	check(marks.numbers.size() == 3, "3 Fx.number calls -> 3 numbers on the layer (%d)" % marks.numbers.size())
	var r: Array = marks.number_rects()
	if r.size() == 3 and (r[0] as Rect2).size.y > 0.0:
		var h: float = (r[0] as Rect2).size.y
		var p1: float = (r[0] as Rect2).position.y - (r[1] as Rect2).position.y
		var p2: float = (r[1] as Rect2).position.y - (r[2] as Rect2).position.y
		check(absf(p1 - 1.3 * h) < 1.0 and absf(p2 - 1.3 * h) < 1.0, "older numbers move up, pitch 1.3 x height (%.1f, %.1f vs %.1f)" % [p1, p2, 1.3 * h])
		var bx := marks.screen_box(hare)
		check((r[0] as Rect2).position.x >= bx.end.x + 13.0 or (r[0] as Rect2).end.x <= bx.position.x - 13.0, "the newest number sits beside the target's box, not on it")
		check(h >= 13.0 and h <= 16.0, "light digits 13-16 px (%.1f)" % h)
	else:
		check(false, "number rects on screen (%s)" % str(r))
	await wait(0.95)
	check(marks.numbers.is_empty(), "numbers gone after 0.9 s (%d left)" % marks.numbers.size())
	Fx.number(main, hare.global_position + Vector3(0, 1.4, 0), 12.0)
	var hud := get_tree().get_first_node_in_group("hud")
	hud.open_menu() # the HUD owns the pause (it re-applies its own wish every frame)
	for i in 3:
		await get_tree().process_frame
	check(get_tree().paused and not marks.visible, "the marks are hidden while the game is paused")
	hud.resume()
	for i in 3:
		await get_tree().process_frame
	check(marks.visible, "shown again after the pause")
	# lock: no ring, brackets on the target
	player.toggle_lock()
	await wait(0.3)
	check(player.lock_target == hare, "locked on the hare")
	check(player.get("lock_marker") == null, "the amber ring over the target is gone")
	check(marks._lock == hare and marks.screen_box(hare).size.x >= CombatMarks.BOX_MIN, "CombatMarks frames the locked hare (box %s)" % str(marks.screen_box(hare)))
	player.toggle_lock()
	await wait(0.3)
	# a landed hit makes a spark; the trail only in the active window
	var seg_wind := 0
	var seg_active := 0
	var span_max := 0.0
	var sparks := 0
	player.press("light")
	var after_active := -1.0
	var seg_late := 0
	var t := 0.0
	while t < 0.9:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if player.state == Player.State.ATTACK and player.phase == 0:
			seg_wind = maxi(seg_wind, player.trail.segment_count())
		elif player.state == Player.State.ATTACK and player.phase == 1:
			seg_active = maxi(seg_active, player.trail.segment_count())
			span_max = maxf(span_max, player.trail.span())
		elif after_active < 0.0 and seg_active > 0:
			after_active = 0.0
		if after_active >= 0.0:
			after_active += 1.0 / Engine.physics_ticks_per_second
			if after_active > BladeTrail.LIFE + 0.02:
				seg_late = maxi(seg_late, player.trail.segment_count())
		sparks = maxi(sparks, get_tree().get_nodes_in_group(Fx.SPARK_GROUP).size())
	check(seg_wind == 0, "no trail before the active window (%d segments in the wind-up)" % seg_wind)
	check(seg_active > 0, "a trail in the active window (%d segments)" % seg_active)
	check(span_max <= deg_to_rad(60.5), "the trail never spans more than 60 deg (%.0f)" % rad_to_deg(span_max))
	check(seg_late == 0, "trail gone 0.08 s after the active window (%d segments)" % seg_late)
	check(sparks > 0, "a landed light hit made a spark burst")
	await wait(0.5)
	check(get_tree().get_nodes_in_group(Fx.SPARK_GROUP).is_empty(), "the spark is freed after its 0.15 s")
	# art19 P6 (QA18-06): kill a hare: the dead hare is freed after DISSOLVE_TIME 0.55 s, the kill number stays its 0.9 s
	if is_instance_valid(hare):
		Engine.time_scale = 1.0
		var kp := hare.global_position + Vector3(0, 1.4, 0)
		marks.numbers.clear()
		Fx.number(main, kp, 999.0)
		var tagged: bool = not marks.numbers.is_empty() and marks.numbers[0]["target"] == hare
		hare.health.hurt(100000.0)
		await wait(0.8)
		var still := false
		var drawn := false
		for i in marks.numbers.size():
			var n: Dictionary = marks.numbers[i]
			if n["text"] == "999":
				still = true
				drawn = marks.number_rect(n, 0).size.x > 0.0
		check(tagged and not is_instance_valid(hare) and still and drawn, "P6: kill a hare: the kill number is still drawn 0.8 s after the hit (tagged %s, hare freed %s, kept %s, drawn %s)" % [tagged, not is_instance_valid(hare), still, drawn])
		await wait(0.2)
		check(marks.numbers.is_empty(), "P6: and gone after its 0.9 s")
