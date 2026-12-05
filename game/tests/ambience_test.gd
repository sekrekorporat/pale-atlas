## Headless ambience test (art loop 12, side b): the "Ambience" autoload's bus, area beds (two looping layers each),
## 2 s crossfade on area change, ducking under a Music song, stingers (incl. the boss phase and waystone hooks), the
## file size budget, and silence without errors when the files are missing.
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


func _ready() -> void:
	var A = get_node_or_null("/root/Ambience")
	check(A != null, "autoload Ambience exists")
	if A == null:
		_done()
		return
	A.auto = false
	A.set_area("") # the test scene itself has no bed
	await frames(2)

	# 1. bus
	var bi := AudioServer.get_bus_index("Ambience")
	check(bi >= 0, "bus Ambience exists")
	check(bi >= 0 and AudioServer.get_bus_send(bi) == &"Master", "bus Ambience sends to Master")
	check(bi >= 0 and absf(AudioServer.get_bus_volume_db(bi)) < 0.01, "bus Ambience at 0 dB")

	# 2. files: every bed layer and stinger exists, beds loop, stingers don't; layer a >= 40 s, b a different length
	var total := 0
	for f in DirAccess.get_files_at("res://audio/amb"):
		if f.ends_with(".ogg"):
			total += FileAccess.open("res://audio/amb/" + f, FileAccess.READ).get_length()
	check(total > 0 and total <= 4 * 1024 * 1024, "ambience OGG total %.2f MB <= 4 MB (in the main pack)" % (total / 1048576.0))
	check(A.BEDS.has("downs") and A.BEDS.has("hub") and A.BEDS.has("belfry"), "beds shipped: downs, hub and belfry (art15b)")
	for a in A.BEDS:
		var la: AudioStream = A.stream(A.BEDS[a]["a"])
		var lb: AudioStream = A.stream(A.BEDS[a]["b"])
		check(la is AudioStreamOggVorbis and lb is AudioStreamOggVorbis, "bed %s: both layers load as Ogg Vorbis" % a)
		if la is AudioStreamOggVorbis and lb is AudioStreamOggVorbis:
			check(la.loop and lb.loop, "bed %s: both layers loop" % a)
			check(la.get_length() >= 40.0, "bed %s: layer a %.1f s >= 40 s" % [a, la.get_length()])
			check(absf(la.get_length() - lb.get_length()) > 5.0, "bed %s: layer b %.1f s differs from a %.1f s" % [a, lb.get_length(), la.get_length()])
	for id in A.STINGERS:
		var s: AudioStream = A.stream(A.STINGERS[id])
		check(s is AudioStreamOggVorbis and not s.loop, "stinger %s loads and does not loop" % id)

	# 3. area per scene
	check(A.area_for_path("res://scenes/main.tscn") == "downs", "main.tscn -> downs")
	check(A.area_for_path("res://scenes/thistlecombe.tscn") == "hub", "thistlecombe.tscn -> hub")
	check(A.area_for_path("res://scenes/belfry.tscn") == "belfry", "belfry.tscn -> belfry")
	check(A.area_for_path("res://scenes/title.tscn") == "", "title.tscn -> no bed")
	var fake := Node.new()
	fake.set_meta("ambience_area", "belfry")
	check(A.area_for(fake) == "belfry", "scene meta ambience_area wins")
	fake.free()

	# 4. first bed fades in over FADE, layer b quieter than a
	A.set_area("downs")
	check(A.area == "downs" and A.players().size() == 2, "set_area(downs): 2 layers")
	var pa: AudioStreamPlayer = A.players().get("a")
	var pb: AudioStreamPlayer = A.players().get("b")
	check(pa != null and pa.bus == &"Ambience" and pb != null and pb.bus == &"Ambience", "layers play on bus Ambience")
	var f0 := Engine.get_process_frames()
	var up: bool = await wait_until(func(): return pa.volume_linear > 0.99, int(A.FADE * 60) + 30)
	var nf := Engine.get_process_frames() - f0
	check(up and nf >= int(A.FADE * 60 * 0.85), "layer a reaches full level after the %.1f s fade (%d frames at 60 fps)" % [A.FADE, nf])
	check(absf(pb.volume_linear - db_to_linear(A.LAYER_DB["b"])) < 0.02, "layer b at %.1f dB (%.3f)" % [A.LAYER_DB["b"], pb.volume_linear])

	# 5. crossfade to another area: old layers fade out and are freed, new ones fade in, both within FADE + margin
	A.set_area("hub")
	check(A.area == "hub" and A.players().size() == 2 and A.fading_out() == 2, "set_area(hub): 2 new layers, 2 fading out")
	var na: AudioStreamPlayer = A.players().get("a")
	check(na.volume_linear < 0.1, "new layer starts silent (%.3f)" % na.volume_linear)
	await frames(int(A.FADE * 60 * 0.5))
	check(na.volume_linear > 0.2 and na.volume_linear < 0.8 and is_instance_valid(pa) and pa.volume_linear > 0.2,
		"half way: both beds audible (crossfade, not a cut)")
	var done: bool = await wait_until(func(): return A.fading_out() == 0 and na.volume_linear > 0.99, int(A.FADE * 60 * 0.5) + 30)
	check(done, "crossfade finished: old layers freed, new at full level")
	await frames(2)
	check(not is_instance_valid(pa), "old layer a node is gone")
	A.set_area("hub")
	check(A.fading_out() == 0, "same area again: no restart")

	# 6. ducking while a Music song plays (the real signal of the Music autoload)
	var M = get_node_or_null("/root/Music")
	check(M != null, "Music autoload exists")
	if M != null:
		M.song_started.emit("test")
		await wait_until(func(): return absf(na.volume_linear - db_to_linear(A.DUCK_DB)) < 0.02, int(A.DUCK_FADE * 60) + 30)
		check(absf(na.volume_linear - db_to_linear(A.DUCK_DB)) < 0.02, "ducked %.0f dB under a song (%.3f)" % [A.DUCK_DB, na.volume_linear])
		M.song_finished.emit("test")
		await wait_until(func(): return na.volume_linear > 0.99, int((A.DUCK_FADE + 0.8) * 60) + 30)
		check(na.volume_linear > 0.99, "back to full level after the song")

	# 7. stingers: by id, the boss phase hook and the waystone hook
	var heard := []
	A.stinger_played.connect(func(id): heard.append(id))
	check(A.play_stinger("bell"), "play_stinger(bell)")
	check(not A.play_stinger("nope"), "unknown stinger: false, no error")
	check(A.stingers_sounding() == 1, "one stinger sounding")
	var boss := Node.new()
	boss.add_user_signal("phase_changed", [{"name": "phase", "type": TYPE_INT}])
	add_child(boss)
	boss.add_to_group("boss")
	await frames(20) # the director polls every 0.25 s
	boss.emit_signal("phase_changed", 2)
	check(heard.count("bell") == 2, "boss phase_changed -> bell stinger")
	var way := Node3D.new()
	way.set_meta("lit", false)
	add_child(way)
	way.add_to_group("waystones")
	await frames(20)
	check(heard.count("shimmer") == 0, "unlit waystone: no shimmer yet")
	way.set_meta("lit", true)
	await frames(20)
	check(heard.count("shimmer") == 1, "waystone kindled while watched -> shimmer stinger")
	await frames(20)
	check(heard.count("shimmer") == 1, "shimmer only once")
	var bell_len: float = A.stream(A.STINGERS["bell"]).get_length()
	var gone: bool = await wait_until(func(): return A.stingers_sounding() == 0, int(bell_len * 60) + 60)
	check(gone, "stingers freed after their length (%.1f s)" % bell_len)
	boss.queue_free()
	way.queue_free()

	# 7c. round 13: the bell dips the Music bus (Music.duck_for(2.5, -6)) so it cuts through the boss cue:
	#     <= -5.5 dB within 0.2 s, back to 0 dB by 3 s; the shimmer leaves the music alone
	if M != null:
		check(M.has_method("duck_for"), "Music.duck_for exists")
		var mb := AudioServer.get_bus_index("Music")
		check(mb >= 0 and absf(AudioServer.get_bus_volume_db(mb)) < 0.01, "Music bus at 0 dB before the bell")
		A.play_stinger("bell")
		await frames(12) # 0.2 s at --fixed-fps 60
		var dip := AudioServer.get_bus_volume_db(mb)
		check(dip <= -5.5, "bell: Music bus at %.2f dB after 0.2 s (<= -5.5)" % dip)
		await frames(168) # 3.0 s after the bell
		var back := AudioServer.get_bus_volume_db(mb)
		check(absf(back) < 0.05, "bell: Music bus back to %.2f dB by 3 s" % back)
		A.play_stinger("shimmer")
		await frames(12)
		check(absf(AudioServer.get_bus_volume_db(mb)) < 0.01, "shimmer: no dip")
		# a slider level is kept: the dip is relative to the player's Music slider (art16b, QA15-09: Save, not the
		# bus level found at the start of the dip)
		var keep_m: float = Save.music_volume
		var keep_s: float = Save.sound_volume
		Save.set_volumes(db_to_linear(-10.0), keep_s, false)
		M.duck_for(0.5, -6.0)
		await frames(9)
		check(absf(AudioServer.get_bus_volume_db(mb) + 16.0) < 0.3, "dip relative to a -10 dB slider (%.2f)" % AudioServer.get_bus_volume_db(mb))
		await frames(40)
		check(absf(AudioServer.get_bus_volume_db(mb) + 10.0) < 0.05, "back to the slider level after the dip")
		# QA15-09: the slider moved to 0 DURING a dip -> when the dip is over the bus stays at the new level (-80 dB)
		M.duck_for(1.0, -6.0)
		await frames(9)
		Save.set_volumes(0.0, keep_s, false)
		await frames(90)
		check(AudioServer.get_bus_volume_db(mb) <= -79.9, "duck over after a slider change to 0: Music bus %.1f dB (<= -80)" % AudioServer.get_bus_volume_db(mb))
		Save.set_volumes(keep_m, keep_s, false)
		check(absf(AudioServer.get_bus_volume_db(mb) - Save.vol_db(keep_m)) < 0.05, "slider restored")
		var drained: bool = await wait_until(func(): return A.stingers_sounding() == 0, int(bell_len * 60) + 60)
		check(drained, "round-13 stingers freed")

	# 7b. an area without a bed: the current bed fades out, nothing new starts
	A.set_area("hub")
	await frames(2)
	A.set_area("cellar")
	check(A.area == "cellar" and A.players().is_empty() and A.fading_out() > 0, "area without a bed: no new layers, old bed fading out")
	var bedless: bool = await wait_until(func(): return A.fading_out() == 0, int(A.FADE * 60) + 30)
	check(bedless, "area without a bed: old bed gone after the fade")

	# 8. files missing (a build without audio/amb): silent, no errors
	A.stop(0.0)
	await frames(2)
	var keep: String = A.dir
	A.dir = "res://audio/amb_missing/"
	A._streams.clear()
	A.set_area("hub")
	check(A.area == "hub" and A.players().is_empty(), "missing files: area set, no players, no error")
	check(not A.play_stinger("bell"), "missing files: stinger returns false")
	A.dir = keep
	A._streams.clear()
	A.stop(0.0)
	# 9. art16b (spec 16 B2, QA13-12): the web branch. Beds load with loop OFF; each layer restarts by itself in the
	#    frame its own length has passed; stingers and native beds unchanged.
	await frames(2)
	check(A.web_loops == OS.has_feature("web"), "web_loops follows the platform (%s)" % A.web_loops)
	A._streams.clear()
	var wnat: AudioStream = A.stream("amb_hub_a.ogg")
	check(wnat is AudioStreamOggVorbis and wnat.loop, "native: bed layers loop by themselves")
	A.web_loops = true
	A._streams.clear()
	var wb: AudioStream = A.stream("amb_hub_a.ogg")
	check(wb is AudioStreamOggVorbis and not wb.loop, "web: a loop-off copy of the bed layer")
	var wst: AudioStream = A.stream("sting_bell.ogg")
	check(wst == null or not (wst as AudioStreamOggVorbis).loop, "web: stingers stay one-shots")
	A.set_area("hub")
	await frames(2)
	var wps: Dictionary = A.players()
	var woff: bool = wps.size() == 2
	for q in wps.values():
		woff = woff and not (q.stream as AudioStreamOggVorbis).loop and q.has_meta("t0_us")
	check(woff, "web: both hub layers play loop-off with a start time (%d players)" % wps.size())
	var wr0: int = A.loop_restarts
	var wa: AudioStreamPlayer = wps["a"]
	wa.set_meta("t0_us", Time.get_ticks_usec() - int((wa.stream.get_length() + 0.05) * 1000000.0))
	await frames(2)
	check(A.loop_restarts == wr0 + 1, "web: layer a restarts once its length has passed (%d), layer b runs on" % (A.loop_restarts - wr0))
	await frames(10)
	check(A.loop_restarts == wr0 + 1, "web: no second restart right after")
	A.stop(0.0)
	A.web_loops = OS.has_feature("web")
	A._streams.clear()
	A.auto = true
	_done()


func _done() -> void:
	print("PASS" if fails == 0 else "FAILED: %d" % fails)
	get_tree().quit()
