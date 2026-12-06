## Headless music test (M3): cue data + stems, bar-synced layer and cue crossfades, the automatic scene/combat/boss
## hooks of the Music autoload, the web size budget for all music OGG, and the one-shot songs (Music B).
## check-frames: 9000
## art23a A2: "-> full" waits for the next BEAT (section 3 now checks a beat line), HOLD 8 s, the pack-chain case (5b).
## art24a A2: full -> quiet over FADE_OUT 4 s, equal-power layer crossfade, a wake mid-fade starts from the current volume (3b).
extends Node

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func near_bar_line(t: float, bar: float) -> bool:
	var r := fmod(t, bar)
	return r < 0.05 or bar - r < 0.05


func _ready() -> void:
	var M = get_node("/root/Music")
	M.auto = false
	# 1. data: every cue has a json and three stems whose length matches the loop
	var total := 0
	for c in M.CUES:
		check(M.has_cue(c), "cue json " + c)
		for l in M.LAYERS:
			var s: AudioStream = M.stream(c, l)
			var ok: bool = s != null and absf(s.get_length() - M.loop_seconds(c)) < 0.06
			check(ok, "stem %s/%s length %.2f vs loop %.2f" % [c, l, s.get_length() if s else -1.0, M.loop_seconds(c)])
			if s is AudioStreamOggVorbis:
				check(s.loop, "stem %s/%s loops" % [c, l])
	for f in DirAccess.get_files_at("res://audio/music"):
		if f.ends_with(".ogg"):
			total += FileAccess.open("res://audio/music/" + f, FileAccess.READ).get_length()
	check(M.pack_state == "local", "stems read from the project here (pack_state %s); the web build fetches music.pck" % M.pack_state)
	check(total <= 28 * 1024 * 1024, "music OGG total %.1f MB <= 28 MB (six cues x three stems + three songs; all in music.pck)" % (total / 1048576.0))
	check(is_equal_approx(M.bar_seconds("boss"), 60.0 / 140.0 * 3.5), "7/8 boss bar = 1.5 s")

	# 2. first cue starts at once, quiet audible
	M.play("hub", "quiet")
	check(M.cue == "hub" and M.is_playing(), "play(hub) starts at once")
	await frames(10)
	check(M._set.size() == 3, "3 stems playing together")
	check(M._set["quiet"].volume_linear > 0.99 and M._set["full"].volume_linear < 0.01, "quiet audible, full silent")

	# 3. layer change waits for the bar line, then crossfades
	await wait_until(func(): return fmod(M.position(), M.bar_seconds()) > 0.3, 300)
	M.set_layer("full")
	check(M.pending().get("value", "") == "full" and M.layer == "quiet", "set_layer(full) waits for the next beat")
	var got: bool = await wait_until(func(): return M.layer == "full", 200)
	check(got, "layer switched to full")
	# art23a A2: was "switch on a bar line"; a fight now comes in on the next BEAT (MEVAL 22 package, round 23)
	check(near_bar_line(M.last_switch_at, M.beat_seconds()), "switch to full on a beat line (at %.3f s, beat %.3f s)" % [M.last_switch_at, M.beat_seconds()])
	M.set_layer("quiet")
	got = await wait_until(func(): return M.layer == "quiet", 400)
	check(got and near_bar_line(M.last_switch_at, M.bar_seconds()), "full -> quiet still waits for a bar line (at %.3f s, bar %.3f s)" % [M.last_switch_at, M.bar_seconds()])
	await frames(int((M.FADE + 0.3) * 60))
	await wait_until(func(): return fmod(M.position(), M.bar_seconds()) > 0.3, 300)
	M.set_layer("full")
	got = await wait_until(func(): return M.layer == "full", 200)
	await frames(int((M.FADE + 0.3) * 60))
	check(M._set["full"].volume_linear > 0.99 and M._set["quiet"].volume_linear < 0.01, "crossfade done: full up, quiet down")

	# 3b. art24a A2 (spec 24 A2): full -> quiet fades over FADE_OUT 4 s, equal power (both stems sqrt(0.5) of the target
	#     at 2 s); a wake 2 s into it comes back on the next beat from where the stems are (no step > 0.05 a frame);
	#     quiet -> full keeps FADE 1.6 s (sqrt(0.5) at 0.8 s).
	var tgt: float = M.master_volume * M._duck
	check(absf(M.FADE_OUT - 4.0) < 0.001 and absf(M.FADE - 1.6) < 0.001, "3b: FADE_OUT 4.0 s, FADE 1.6 s (%.1f / %.1f)" % [M.FADE_OUT, M.FADE])
	M.set_layer("quiet")
	got = await wait_until(func(): return M.layer == "quiet", 400)
	await frames(120)
	var qv: float = M._set["quiet"].volume_linear
	var fv: float = M._set["full"].volume_linear
	check(got and absf(qv - tgt * sqrt(0.5)) <= 0.05 and absf(fv - tgt * sqrt(0.5)) <= 0.05, "3b (a): full -> quiet 2.0 s into 4 s: quiet %.3f full %.3f (sqrt(0.5) x %.2f = %.3f +- 0.05)" % [qv, fv, tgt, tgt * sqrt(0.5)])
	M.set_layer("full")
	var t_wake: float = M._clock
	var jump := 0.0
	var pq: float = M._set["quiet"].volume_linear
	var pf: float = M._set["full"].volume_linear
	var switched := -1
	for i in int((M.FADE + 0.3) * 60) + 60:
		await frames(1)
		var cq: float = M._set["quiet"].volume_linear
		var cf: float = M._set["full"].volume_linear
		jump = maxf(jump, maxf(absf(cq - pq), absf(cf - pf)))
		pq = cq
		pf = cf
		if switched < 0 and M.layer == "full":
			switched = i
	var back_s: float = M.last_switch_at - t_wake
	check(switched >= 0 and back_s <= M.beat_seconds() + 2.0 / 60.0 and near_bar_line(M.last_switch_at, M.beat_seconds()), "3b (c): a wake 2 s into the fade-out -> full on the next beat (%.3f s later, beat %.3f)" % [back_s, M.beat_seconds()])
	check(jump <= 0.05, "3b (c): no volume step > 0.05 a frame through the wake (max %.4f)" % jump)
	check(M._set["full"].volume_linear > 0.99 and M._set["quiet"].volume_linear < 0.01, "3b (c): full back up, quiet down (%.3f / %.3f)" % [M._set["full"].volume_linear, M._set["quiet"].volume_linear])
	M.set_layer("quiet")
	got = await wait_until(func(): return M.layer == "quiet", 400)
	await frames(int((M.FADE + 0.3) * 60))
	var mid_out: float = M._set["full"].volume_linear
	await frames(int((M.FADE_OUT - M.FADE) * 60))
	check(got and mid_out > 0.3 and M._set["full"].volume_linear < 0.01 and M._set["quiet"].volume_linear > 0.99, "3b (a): the fade-out still going at 1.9 s (full %.3f) and done by 4.3 s (full %.3f, quiet %.3f)" % [mid_out, M._set["full"].volume_linear, M._set["quiet"].volume_linear])
	await wait_until(func(): return fmod(M.position(), M.bar_seconds()) > 0.3, 300)
	M.set_layer("full")
	got = await wait_until(func(): return M.layer == "full", 200)
	await frames(48)
	qv = M._set["quiet"].volume_linear
	fv = M._set["full"].volume_linear
	check(got and absf(qv - tgt * sqrt(0.5)) <= 0.05 and absf(fv - tgt * sqrt(0.5)) <= 0.05, "3b (b): quiet -> full 0.8 s into 1.6 s: quiet %.3f full %.3f (%.3f +- 0.05)" % [qv, fv, tgt * sqrt(0.5)])
	await frames(int((M.FADE - 0.8 + 0.2) * 60))
	check(M._set["full"].volume_linear > 0.99 and M._set["quiet"].volume_linear < 0.01, "3b (b): quiet -> full done by 1.8 s (%.3f / %.3f)" % [M._set["full"].volume_linear, M._set["quiet"].volume_linear])

	# 4. cue change on the bar, old stems fade and are freed; layer carries over
	M.play("field")
	check(M.cue == "hub", "play(field) waits for the bar")
	got = await wait_until(func(): return M.cue == "field", 200)
	check(got and near_bar_line(M.last_switch_at, M.bar_seconds("hub")), "cue switched to field on a hub bar line")
	await frames(int((M.CUE_FADE + 0.5) * 60))
	var players := 0
	for ch in M.get_children():
		if ch is AudioStreamPlayer and not ch.is_queued_for_deletion():
			players += 1
	check(players == 3, "old hub stems freed (%d players left)" % players)
	check(M._set["full"].volume_linear > 0.99, "field starts on the full layer it inherited")

	# 5. automatic hooks: scene cue, combat layer, boss cue
	M.stop(0.0)
	M.set_layer("quiet")
	set_meta("music_cue", "field")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	var arena := main.get_node("Arena") as Arena
	arena.autostart = false
	add_child(main)
	var player := main.get_node("Player") as Player
	player.global_position = arena.global_position + Vector3(0, 1, 60)
	M.auto = true
	got = await wait_until(func(): return M.cue == "field" and M.layer == "quiet", 120)
	check(got, "scene meta music_cue -> field, quiet layer")
	arena.spawn_wave()
	player.global_position = arena.global_position + Vector3(0, 1, 6)
	var fighting := func() -> bool:
		player.iframes = 1.0
		return M.layer == "full"
	got = await wait_until(fighting, 400)
	check(got, "enemies near the player -> full layer")
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	player.global_position = arena.global_position + Vector3(0, 1, 60)
	await frames(30)
	check(M.layer == "full", "full layer is held a moment after combat")
	got = await wait_until(func(): return M.layer == "quiet", int((M.HOLD_SECONDS + 3 * M.bar_seconds() + 1) * 60))
	check(got, "back to quiet after the hold")
	var boss := Node3D.new()
	boss.add_to_group("boss")
	add_child(boss)
	got = await wait_until(func(): return M.cue == "boss", 400)
	check(got and near_bar_line(M.last_switch_at, M.bar_seconds("field")), "boss in the scene -> boss cue on a bar line")
	boss.queue_free()
	got = await wait_until(func(): return M.cue == "field", 400)
	check(got, "boss gone -> back to field")
	# 5b. art23a A2 (MEVAL 22 package): a pack chain on the Downs. Entry within a beat + one 0.25 s poll; the full layer
	#     held >= HOLD (8 s) after the last enemy; a pack 6.7 s later emits NO change to quiet; 12 s alone -> base layer
	#     on a bar line.
	got = await wait_until(func(): return M.layer == "quiet" and M.pending().is_empty(), int((M.HOLD_SECONDS + 3 * M.bar_seconds() + 1) * 60))
	check(got, "5b: quiet before the pack chain")
	check(absf(M.HOLD_SECONDS - 8.0) < 0.001, "5b: HOLD_SECONDS 8 (%.1f)" % M.HOLD_SECONDS)
	check(absf(M.beat_seconds("field") - 0.625) < 0.001, "5b: field beat 0.625 s (%.3f)" % M.beat_seconds("field"))
	var lc: Array = []
	var on_lc := func(l): lc.append(l)
	M.layer_changed.connect(on_lc)
	var fake := Node3D.new()
	fake.add_to_group("enemies")
	add_child(fake)
	fake.global_position = player.global_position + Vector3(3, 0, 0)
	var nf := 0
	while M.layer != "full" and nf < 200:
		await get_tree().process_frame
		nf += 1
	var entry_s := nf / 60.0
	check(M.layer == "full" and entry_s <= M.beat_seconds() + 0.25 + 2.0 / 60.0, "5b: a pack near -> full in %.3f s (<= beat %.3f + poll 0.25)" % [entry_s, M.beat_seconds()])
	check(near_bar_line(M.last_switch_at, M.beat_seconds()), "5b: the entry on a beat line (at %.3f s)" % M.last_switch_at)
	fake.queue_free()
	await frames(2)
	var held := true
	for i in int(6.7 * 60):
		if M.layer != "full":
			held = false
		await get_tree().process_frame
	var fake2 := Node3D.new()
	fake2.add_to_group("enemies")
	add_child(fake2)
	fake2.global_position = player.global_position + Vector3(3, 0, 0)
	await frames(90)
	check(held and M.layer == "full", "5b: the full layer held through 6.7 s without an enemy")
	check(not lc.has("quiet"), "5b: the next pack 6.7 s after the last: no layer_changed to quiet (%s)" % str(lc))
	fake2.queue_free()
	await frames(2)
	var t_full := 0
	while M.layer == "full" and t_full < 12 * 60:
		await get_tree().process_frame
		t_full += 1
	check(t_full >= int(M.HOLD_SECONDS * 60), "5b: full held %.2f s after the last enemy (>= %.0f s)" % [t_full / 60.0, M.HOLD_SECONDS])
	check(M.layer == M.base_layer and M.layer == "quiet", "5b: gone 12 s -> back to the base layer %s (now %s)" % [M.base_layer, M.layer])
	check(near_bar_line(M.last_switch_at, M.bar_seconds("field")), "5b: the exit on a bar line (at %.3f s, bar %.3f s)" % [M.last_switch_at, M.bar_seconds("field")])
	M.layer_changed.disconnect(on_lc)
	M.auto = false
	M.stop(0.0)

	# 6. songs (Music B): data, one-shot play over the ducked cue, end by itself, give way to a fight
	for id in M.SONGS:
		check(M.has_song(id), "song json " + id)
		var path: String = M.DIR + "song_%s.ogg" % id
		var st = load(path) if ResourceLoader.exists(path) else null
		check(st is AudioStream and absf(st.get_length() - M.song_seconds(id)) < 0.1, "song %s length matches its json (%.1f s)" % [id, M.song_seconds(id)])
		check(st != null and FileAccess.open(path, FileAccess.READ).get_length() <= 3 * 1024 * 1024, "song %s <= 3 MB" % id)
	check(not M.play_song("nope"), "unknown song is refused")
	M.play("hub", "quiet")
	await frames(5)
	var events: Array = []
	M.song_started.connect(func(id): events.append("start " + id))
	M.song_finished.connect(func(id): events.append("end " + id))
	check(M.play_song("lantern") and M.song == "lantern", "play_song(lantern) starts")
	check(not M.play_song("lament"), "a second song is refused while one sounds")
	await frames(int((M.DUCK_FADE + 0.3) * 60))
	check(absf(M._set["quiet"].volume_linear - M.DUCK) < 0.02, "the area cue ducks under the song (%.2f)" % M._set["quiet"].volume_linear)
	check(M._song_player != null and not (M._song_player.stream as AudioStreamOggVorbis).loop, "the song does not loop")
	M._song_left = 0.05 # jump to its end
	await frames(int((M.DUCK_FADE + 1.2) * 60))
	check(M.song == "" and M._set["quiet"].volume_linear > 0.98, "song over -> the cue is back at full level")
	check(events == ["start lantern", "end lantern"], "song_started / song_finished fired once each: %s" % str(events))
	check(M.play_song("lament"), "play_song(lament) starts")
	M.auto = true
	arena.spawn_wave()
	player.global_position = arena.global_position + Vector3(0, 1, 6)
	var cut := func() -> bool:
		player.iframes = 1.0
		return M.song == ""
	got = await wait_until(cut, 400)
	check(got, "a fight starts -> the song gives way")
	M.auto = false
	M.play("end", "quiet")
	await frames(int(M.CUE_FADE * 60) + 30)
	check(M.play_song("kindled", true), "play_song(kindled, alone) starts")
	await frames(int((M.DUCK_FADE + 0.3) * 60))
	check(M._set.has("quiet") and M._set["quiet"].volume_linear < 0.01, "alone: the cue is silent under the credits song")
	M.stop_song(0.1)
	await frames(int((M.DUCK_FADE + 1.2) * 60))
	check(M._set["quiet"].volume_linear > 0.98, "after the credits song the end cue is back")
	# the title screen sings the Lantern Hymn after a minute without input
	var title: Node = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await frames(3)
	check(M.song == "", "title: no song at once")
	title._idle = title.IDLE_SONG_AFTER - 0.05
	await frames(8)
	check(M.song == "lantern", "title: left alone for %d s -> Lantern Hymn" % int(title.IDLE_SONG_AFTER))
	M.stop_song(0.0)
	title.queue_free()
	await frames(2)
	M.stop(0.0)
	# 7. art16b (spec 16 B2, QA13-12): the web branch. Stems load with loop OFF and the whole set restarts in ONE
	#    frame when the cue clock passes loop_seconds(); native keeps looping streams.
	await frames(2)
	check(M.web_loops == OS.has_feature("web"), "web_loops follows the platform (%s)" % M.web_loops)
	M._streams.clear()
	var nat: AudioStream = M.stream("hub", "quiet")
	check(nat is AudioStreamOggVorbis and nat.loop, "native: stems loop by themselves")
	M.web_loops = true
	M._streams.clear()
	var ws: AudioStream = M.stream("hub", "quiet")
	check(ws is AudioStreamOggVorbis and not ws.loop and ws != nat, "web: a loop-off copy of the stem")
	check(nat.loop, "web: the cached native resource still loops")
	M.auto = false
	M.play("hub", "quiet")
	await frames(2)
	var all_off: bool = M._set.size() == 3
	for p in M._set.values():
		all_off = all_off and not (p.stream as AudioStreamOggVorbis).loop
	check(all_off, "web: all 3 stems of the cue play loop-off (%d players)" % M._set.size())
	var r0: int = M.loop_restarts
	var lp: float = M.loop_seconds("hub")
	M._clock = lp - 0.01
	await frames(3)
	check(M.loop_restarts == r0 + 1, "web: the clock passing loop_seconds restarts the stem set once (%d)" % (M.loop_restarts - r0))
	check(M.position() < 0.2, "web: the cue clock wrapped (%.2f s)" % M.position())
	await frames(30)
	check(M.loop_restarts == r0 + 1, "web: no second restart before the next loop end")
	M.stop(0.0)
	M.web_loops = OS.has_feature("web")
	M._streams.clear()
	await frames(2)
	print("music checks failed: ", fails)
	print("PASS" if fails == 0 else "FAIL")
	get_tree().quit(0 if fails == 0 else 1)
