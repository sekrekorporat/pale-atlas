## Headless test of the Sfx autoload (art loop 13, side b, spec 13 B2):
##   (art16b) trims swing_heavy / step_stone +3 dB, four stone step files, a guarded hit -> a thin hit_pale tick
##   1. bus "SFX" -> Master at BUS_DB, a pool of exactly POOL voices
##   2. every listed file that ships loads as an AudioStream (and every id that ships has all its files)
##   3. the pool never grows past POOL however many sounds are asked for at once
##   4. a missing file / folder = silent: play() returns false, no error, nothing counted
##   5. headless never calls AudioStreamPlayer.play() (play_calls stays 0)
##   6. the real game (main.tscn, arena off): light / heavy / dodge / magic / a hit on an enemy / a hit on Teo / an enemy
##      burning away / running on the floor each ask for their sound, only by listening (no game script calls Sfx);
##      footsteps never come closer than STEP_MIN_GAP and not while standing still.
##   (art19b B2.2) Teo dropped from 1.6 m -> one land_<surface> request
##   (art19b B2.1) two enemies damaged by one blow (same frame) -> ONE hit_pale; a second blow 0.1 s later -> one more
##   (art21a A1) an enemy's tell rising from 0 -> one "tell" request in the same call (pitch by class); a second
##   telegraph() while lit -> none; 3 hares telegraphing in one frame -> 2 requests (TELL_VOICES); the same enemy again
##   inside TELL_GAP -> none, after it -> one
##   (art22a A2.1) the priority duck: hit_pale with no tell sounding -> 0 dB; hit_pale / swing_light 0.1 s after a tell
##   -> DUCK_DB (-3 dB), hurt_teo then -> 0 dB (not ducked); hit_pale 0.5 s after (the tell has ended) -> 0 dB
## Ids whose files did not ship get a stand-in stream for part 3 and 6, so the wiring is tested either way.
extends Node

var fails := 0
var heard: Array[String] = []

func _ready() -> void:
	await get_tree().process_frame
	await run()
	print("PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func check(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(sec: float) -> void:
	var t := 0.0
	var frames := 0
	while t < sec and frames < 4000:
		await get_tree().physics_frame
		frames += 1
		t += 1.0 / Engine.physics_ticks_per_second

func stand_in() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 44100
	var d := PackedByteArray()
	d.resize(44100) # 0.5 s of silence
	w.data = d
	return w

func run() -> void:
	var sfx := get_node_or_null("/root/Sfx")
	check(sfx != null, "autoload Sfx is there")
	if sfx == null:
		return
	# 1
	var bi := AudioServer.get_bus_index(sfx.BUS)
	check(bi >= 0, "bus %s exists" % sfx.BUS)
	check(bi >= 0 and AudioServer.get_bus_send(bi) == &"Master", "SFX bus sends to Master")
	check(bi >= 0 and is_equal_approx(AudioServer.get_bus_volume_db(bi), sfx.BUS_DB), "SFX bus at %.1f dB" % sfx.BUS_DB)
	check(sfx.voices() == sfx.POOL and sfx.POOL == 8, "pool of 8 voices (%d)" % sfx.voices())
	# 2
	var shipped := []
	for id in sfx.SOUNDS:
		var n_ok := 0
		for f in sfx.SOUNDS[id]:
			var path: String = sfx.dir + f
			if ResourceLoader.exists(path):
				var s = load(path)
				check(s is AudioStream, "%s loads" % f)
				if s is AudioStream:
					n_ok += 1
					check((s as AudioStream).get_length() <= 3.05, "%s is <= 3 s (%.2f)" % [f, (s as AudioStream).get_length()])
		if n_ok > 0:
			shipped.append(id)
			check(n_ok == sfx.SOUNDS[id].size(), "%s: all %d files ship (%d)" % [id, sfx.SOUNDS[id].size(), n_ok])
	print("shipped ids: ", shipped)
	for id in sfx.SOUNDS:
		check(sfx.has_sound(id) == shipped.has(id), "has_sound(%s) = %s" % [id, shipped.has(id)])
	# 4: a missing folder is silent (before any stand-ins go into the cache)
	var keep_dir: String = sfx.dir
	var keep_cache: Dictionary = sfx._streams.duplicate()
	sfx.dir = "res://audio/no_such_sfx/"
	sfx._streams.clear()
	var r0: int = sfx.requests
	var ok_missing := true
	for id in sfx.SOUNDS:
		if sfx.play(id):
			ok_missing = false
	check(ok_missing and sfx.requests == r0, "missing files: every play() returns false, nothing counted")
	check(not sfx.play("no_such_id"), "unknown id: play() returns false")
	sfx.dir = keep_dir
	sfx._streams = keep_cache
	# stand-ins for ids that did not ship
	var w := stand_in()
	for id in sfx.SOUNDS:
		if not shipped.has(id):
			for f in sfx.SOUNDS[id]:
				sfx._streams[f] = w
	# 3: 40 sounds at once, the pool stays at 8
	for k in 40:
		sfx.play(sfx.SOUNDS.keys()[k % sfx.SOUNDS.size()])
	var players := 0
	for c in sfx.get_children():
		if c is AudioStreamPlayer:
			players += 1
	check(players == sfx.POOL and sfx.voices() == sfx.POOL, "40 requests at once: still %d voices (%d players)" % [sfx.POOL, players])
	# 5
	check(DisplayServer.get_name() == "headless", "running headless")
	check(sfx.play_calls == 0, "headless: AudioStreamPlayer.play() never called (%d requests, %d calls)" % [sfx.requests, sfx.play_calls])
	# art16b: trims + the four stone steps (spec 16 B1 step 2, B3)
	check(is_equal_approx(float(sfx.SOUND_DB.get("swing_heavy", 0.0)), 3.0), "heavy swing trim +3 dB (QA14-16)")
	check(is_equal_approx(float(sfx.SOUND_DB.get("step_stone", 0.0)), 3.0), "stone step trim +3 dB (MEVAL 15 2c)")
	var stones: Array = sfx.SOUNDS.get("step_stone", [])
	check(stones.size() == 4, "step_stone has 4 variants (%d)" % stones.size())
	var cache_now: Dictionary = sfx._streams.duplicate()
	sfx._streams.clear()
	check(sfx.available("step_stone").size() == 4, "all 4 stone step files load (%s)" % [sfx.available("step_stone")])
	# art16b (spec 16 B4): the three stage sounds MAIN calls guarded with has_sound
	for sid in ["area", "rumble", "unravel"]:
		var st: AudioStream = null
		if sfx.has_sound(sid):
			st = sfx.stream(sfx.available(sid)[0])
		check(st != null, "stage sound %s loads" % sid)
		if st != null:
			var want: float = {"area": 1.1, "rumble": 0.8, "unravel": 2.5}[sid]
			check(absf(st.get_length() - want) < 0.1, "stage sound %s lasts %.2f s (%.2f)" % [sid, want, st.get_length()])
	# art16b (spec 16 B4, QA15-11): wading steps in the flooded nave, read through guards
	check(sfx.available("step_wade").size() == 4, "all 4 wading step files load (%s)" % [sfx.available("step_wade")])
	check(sfx.available("orb_fire").size() == 3 and sfx.available("orb_pop").size() == 4, "art17b/18b: shot sounds load (orb_fire x3, orb_pop x4)")
	check(sfx.available("swing_light").size() == 3 and sfx.available("swing_heavy").size() == 1, "art18b: swings load (light x3 with the swish layer, heavy x1)")
	var gs := GDScript.new()
	gs.source_code = "extends Node3D\nconst WET_RECT := Rect2(-8, -20, 22, 22)\nvar dry := false\nfunc is_drained() -> bool:\n\treturn dry\n"
	gs.reload()
	var nave := Node3D.new()
	nave.set_script(gs)
	check(sfx.wading_at(nave, Vector3(3, 0.0, -9)), "wading: flooded nave floor")
	check(not sfx.wading_at(nave, Vector3(3, -14.0, -9)), "not wading: the shaft below the nave")
	check(not sfx.wading_at(nave, Vector3(20, 0.0, -9)), "not wading: outside the wet rect")
	nave.set("dry", true)
	check(not sfx.wading_at(nave, Vector3(3, 0.0, -9)), "not wading: drained")
	var plain := Node3D.new()
	check(not sfx.wading_at(plain, Vector3(3, 0.0, -9)), "not wading: a scene without is_drained")
	check(not sfx.wading_at(null, Vector3.ZERO), "not wading: no scene")
	nave.free()
	plain.free()
	# the real Belfry keeps what wading() reads: a child of the scene root with is_drained() and WET_RECT
	var bel: Node = load("res://scenes/belfry.tscn").instantiate()
	var found: Node = null
	for n in [bel] + bel.get_children():
		if n.has_method("is_drained"):
			found = n
			break
	check(found != null and found.get_script().get_script_constant_map().get("WET_RECT") is Rect2,
		"belfry.tscn: a root/child node with is_drained() and WET_RECT (%s)" % [found.name if found else "none"])
	bel.free()
	sfx._streams = cache_now
	# 6: the real game
	sfx.requested.connect(func(id: String): heard.append(id))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	add_child(main)
	var player := main.get_node("Player") as Player
	await wait(0.6)
	heard.clear()
	player.press("light")
	await wait(0.5)
	check(heard.has("swing_light"), "light attack -> swing_light (%s)" % [heard])
	await wait(0.8)
	heard.clear()
	player.press("heavy")
	await wait(0.8)
	check(heard.has("swing_heavy"), "heavy attack -> swing_heavy (%s)" % [heard])
	await wait(0.8)
	heard.clear()
	player.press("dodge")
	await wait(0.3)
	check(heard.has("roll_cloth"), "dodge -> roll_cloth (%s)" % [heard])
	await wait(0.8)
	heard.clear()
	player.press("magic")
	await wait(0.2)
	check(heard.has("flare"), "lantern flare (magic) -> flare (%s)" % [heard])
	await wait(0.5)
	# enemy hit + burn away
	var e: Enemy = ChalkHare.new()
	e.max_hp = 30.0
	main.add_child(e)
	e.global_position = player.global_position + Vector3(6, 0.2, 0)
	e.set_physics_process(false)
	await wait(0.2)
	heard.clear()
	e.health.hurt(10.0, player)
	await wait(0.05)
	check(heard.has("hit_pale"), "hit on a Pale-born -> hit_pale (%s)" % [heard])
	# art16b (QA14-14): a refused hit makes a thin tick, but not within TICK_GAP of the last hit
	heard.clear()
	e.health.invulnerable = true
	e.health.hurt(10.0, player)
	await wait(0.02)
	check(heard.is_empty(), "guarded hit within %.2f s of a real hit -> no tick (%s)" % [sfx.TICK_GAP, heard])
	await wait(0.2)
	e.health.hurt(10.0, player)
	await wait(0.05)
	check(heard.has("hit_pale") and e.health.hp >= 19.9, "guarded hit (no damage) -> a hit_pale tick (%s, hp %.0f)" % [heard, e.health.hp])
	e.health.invulnerable = false
	heard.clear()
	e.health.hurt(50.0, player)
	await wait(2.5)
	check(heard.has("burn_away"), "enemy defeated -> burn_away (%s)" % [heard])
	heard.clear()
	var ph: Health = player.get_node_or_null("Health")
	if ph == null:
		for c in player.get_children():
			if c is Health:
				ph = c
	check(ph != null, "player has a Health")
	if ph:
		ph.invulnerable = false
		ph.hurt(5.0, e if is_instance_valid(e) else null)
		await wait(0.05)
		check(heard.has("hurt_teo"), "hit on Teo -> hurt_teo (%s)" % [heard])
	await wait(1.5)
	# art19b B2.1 (MEVAL 18 §5.1): one blow that damages two enemies in the same frame = ONE hit sound; a second blow
	# 0.1 s later sounds again
	var pair: Array[Enemy] = []
	for k in 2:
		var ek: Enemy = ChalkHare.new()
		ek.max_hp = 100.0
		main.add_child(ek)
		ek.global_position = player.global_position + Vector3(-6, 0.2, 2.0 * k)
		ek.set_physics_process(false)
		pair.append(ek)
	await wait(0.3)
	heard.clear()
	var rq0: int = sfx.requests
	pair[0].health.hurt(10.0, player)
	pair[1].health.hurt(10.0, player)
	await wait(0.05)
	check(heard.count("hit_pale") == 1 and sfx.requests == rq0 + 1,
		"two enemies damaged in the same frame -> one hit_pale (%d hit, requests +%d)" % [heard.count("hit_pale"), sfx.requests - rq0])
	await wait(0.05)
	pair[0].health.hurt(10.0, player)
	await wait(0.05)
	check(heard.count("hit_pale") == 2 and sfx.requests == rq0 + 2,
		"a second blow 0.1 s later -> its own hit_pale (%d hits, requests +%d)" % [heard.count("hit_pale"), sfx.requests - rq0])
	for ek in pair:
		ek.queue_free()
	await wait(0.3)
	await tells(sfx, main, player)
	# art19b B2.2: Teo dropped from 1.6 m: air -> ground gives ONE land_* request (the surface of step_id())
	heard.clear()
	var lf0: int = player.landed_frame
	player.global_position += Vector3(0, 1.6, 0)
	player.velocity = Vector3.ZERO
	await wait(1.2)
	var lands := heard.filter(func(x): return str(x).begins_with("land_"))
	check(player.landed_frame != lf0 and lands.size() == 1 and lands[0] == sfx.step_id().replace("step_", "land_"),
		"air -> ground: one land_* request (%s, step_id %s, land_speed %.1f)" % [lands, sfx.step_id(), player.land_speed])
	await wait(0.3)
	# footsteps: none standing still, then a run
	heard.clear()
	await wait(1.0)
	check(not heard.has("step_stone") and not heard.has("step_grass"), "standing still: no footsteps (%s)" % [heard])
	var times: Array[float] = []
	var t0 := Time.get_ticks_msec()
	var clock := [0.0]
	sfx.requested.connect(func(id: String):
		if id.begins_with("step_"):
			times.append(clock[0]))
	Input.action_press("move_forward")
	for k in 150: # 2.5 s of running
		await get_tree().physics_frame
		clock[0] += 1.0 / Engine.physics_ticks_per_second
	Input.action_release("move_forward")
	var min_gap := 99.0
	for k in range(1, times.size()):
		min_gap = minf(min_gap, times[k] - times[k - 1])
	check(times.size() >= 4, "running 2.5 s -> footsteps (%d)" % times.size())
	check(times.size() < 2 or min_gap >= sfx.STEP_MIN_GAP - 0.001, "footsteps >= %.2f s apart (min %.3f)" % [sfx.STEP_MIN_GAP, min_gap])
	check(sfx.play_calls == 0, "headless after the game part: play() still never called (%d requests)" % sfx.requests)
	var _unused := t0


## art21a A1 (spec 21 A1 = MEVAL 20 §5): the wind-up sound.
func tells(sfx: Node, main: Node, player: Node3D) -> void:
	check(sfx.available("tell").size() == 3, "tell: 3 takes ship (%s)" % [sfx.available("tell")])
	var hares: Array[Enemy] = []
	for k in 3:
		var hk: Enemy = ChalkHare.new()
		hk.max_hp = 100.0
		main.add_child(hk)
		hk.global_position = player.global_position + Vector3(-6.0 - 1.5 * k, 0.2, -3.0)
		hk.set_physics_process(false) # the tell stays lit (no decay) until cancel_tell()
		hares.append(hk)
	await wait(0.8)
	var edges := [0]
	hares[0].telegraphed.connect(func(_s: float): edges[0] += 1)
	heard.clear()
	var rq0: int = sfx.requests
	hares[0].telegraph(0.45)
	check(sfx.requests == rq0 + 1 and sfx.last_id == "tell", "telegraph() from 0 -> one tell request in the same call (requests +%d, last %s)" % [sfx.requests - rq0, sfx.last_id])
	check(edges[0] == 1, "Enemy.telegraphed fired once on the rising edge (%d)" % edges[0])
	check(str(sfx.last_tell.get("cls", "")) == "hare" and is_equal_approx(float(sfx.last_tell.get("pitch", 0.0)), 1.12)
		and is_equal_approx(float(sfx.last_tell.get("db", 9.0)), 0.0), "hare tell: pitch 1.12, 0 dB (%s)" % [sfx.last_tell])
	await wait(0.05)
	hares[0].telegraph(0.3)
	hares[0].telegraph(0.45)
	await wait(0.05)
	check(heard.count("tell") == 1 and edges[0] == 1, "telegraph() while the tell is lit -> no new tell (%d tells, %d edges)" % [heard.count("tell"), edges[0]])
	# 3 hares in one frame -> TELL_VOICES (2) requests
	for h in hares:
		h.cancel_tell()
	await wait(0.8)
	heard.clear()
	for h in hares:
		h.telegraph(0.45)
	await wait(0.05)
	check(heard.count("tell") == sfx.TELL_VOICES and sfx.TELL_VOICES == 2, "3 hares telegraphing in one frame -> 2 tell requests (%d)" % heard.count("tell"))
	# the same enemy again 0.45 s later (voices free, inside TELL_GAP) -> none; 0.75 s later -> one
	await wait(0.4)
	heard.clear()
	hares[0].cancel_tell()
	hares[0].telegraph(0.45)
	await wait(0.02)
	check(heard.count("tell") == 0, "same enemy inside TELL_GAP %.1f s -> no tell (%d)" % [sfx.TELL_GAP, heard.count("tell")])
	await wait(0.3)
	hares[0].cancel_tell()
	hares[0].telegraph(0.45)
	await wait(0.02)
	check(heard.count("tell") == 1, "same enemy after TELL_GAP -> one tell (%d)" % heard.count("tell"))
	# art22a A2.1: the priority duck (hit_pale / swing_* -3 dB while a tell sounds; nothing else)
	for h in hares:
		h.cancel_tell()
	await wait(0.8)
	check(not sfx.tell_sounding(), "no tell sounding after 0.8 s")
	sfx.play("hit_pale")
	check(is_equal_approx(sfx.last_duck_db, 0.0), "hit_pale with no tell -> 0 dB duck (%.1f)" % sfx.last_duck_db)
	heard.clear()
	hares[1].telegraph(0.45)
	check(heard.count("tell") == 1 and sfx.tell_sounding(), "a tell starts (%d) and is sounding" % heard.count("tell"))
	await wait(0.1)
	sfx.play("hit_pale")
	var d_hit: float = sfx.last_duck_db
	sfx.play("swing_light")
	var d_sw: float = sfx.last_duck_db
	sfx.play("hurt_teo")
	var d_hurt: float = sfx.last_duck_db
	check(is_equal_approx(sfx.DUCK_DB, -3.0) and is_equal_approx(d_hit, -3.0) and is_equal_approx(d_sw, -3.0),
		"hit_pale / swing_light 0.1 s after a tell -> -3 dB (%.1f / %.1f)" % [d_hit, d_sw])
	check(is_equal_approx(d_hurt, 0.0), "hurt_teo while a tell sounds -> not ducked (%.1f)" % d_hurt)
	await wait(0.4)
	sfx.play("hit_pale")
	check(not sfx.tell_sounding() and is_equal_approx(sfx.last_duck_db, 0.0),
		"hit_pale 0.5 s after the tell (ended) -> 0 dB (%.1f)" % sfx.last_duck_db)
	# pitch/trim table by class (the instances are not added to the tree)
	var sm := Smudge.new()
	var cm := ChoirMoth.new()
	check(sfx.tell_class(sm) == "smudge" and sfx.tell_class(cm) == "cantor" and sfx.tell_class(hares[1]) == "hare",
		"tell classes: smudge / cantor / hare")
	check(sfx.TELL["smudge"] == [0.92, 0.0] and sfx.TELL["cantor"] == [0.80, 2.0] and sfx.TELL["hare"] == [1.12, 0.0],
		"tell table: hare 1.12, smudge 0.92, Cantor 0.80 +2 dB")
	sm.free()
	cm.free()
	for h in hares:
		h.queue_free()
	await wait(0.2)
