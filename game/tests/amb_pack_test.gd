## Headless test (art20a, spec 20 A2, QA19-03): the ambience beds leave the web build's first load.
## 1. The Web preset excludes every amb_*.ogg bed (and the music stems) but keeps the sting_*.ogg one-shots.
## 2. With the beds missing from res:// and the pack "loading", the director keeps the wanted area, starts no layer,
##    caches no null for a bed and pushes no error.
## 3. After ProjectSettings.load_resource_pack() of a pack built here (PCKPacker, the same two files per bed that
##    dev/pack_music.gd writes into amb.pck), mount_pack() starts the waiting hub bed: two layers, on bus Ambience.
## 4. (A1.3) The hub's life layer: a third loop beside the two bed layers, at LIFE_DB, ducks with the bed, fades out
##    and is freed on an area change and on stop().
## 5. (art21a A2, QA20-02) amb first: on the web Music defers its music.pck fetch until amb.pck is no longer
##    "loading" or AMB_FIRST_WAIT (3 s) has passed; driven here through Music.fetch_hook (no browser headless).
extends Node

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var A = get_node_or_null("/root/Ambience")
	check(A != null, "autoload Ambience exists")
	if A == null:
		_done()
		return
	A.auto = false
	A.stop(0.0)
	await frames(2)
	check(A.pack_state == "local", "beds are in res:// here: pack_state local (%s)" % A.pack_state)
	check(A.PACK == "amb.pck", "the lazy pack is amb.pck")

	# 1. the Web preset
	var cf := ConfigFile.new()
	check(cf.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
	var filt := str(cf.get_value("preset.0", "exclude_filter", ""))
	var pats := filt.split(",", false)
	check(str(cf.get_value("preset.0", "platform", "")) == "Web", "preset.0 is the Web preset")
	check(pats.has("audio/music/*.ogg"), "music stems still excluded (%s)" % filt)
	var beds := 0
	var stings := 0
	var bed_out := true
	var sting_in := true
	for f in DirAccess.get_files_at("res://audio/amb"):
		if not f.ends_with(".ogg"):
			continue
		var hit := false
		for p in pats:
			hit = hit or ("audio/amb/" + f).match(p.strip_edges())
		if f.begins_with("amb_"):
			beds += 1
			bed_out = bed_out and hit
		elif f.begins_with("sting_"):
			stings += 1
			sting_in = sting_in and not hit
	check(beds >= 6 and bed_out, "every bed (%d amb_*.ogg) is excluded from the main pack" % beds)
	check(stings >= 2 and sting_in, "the %d stingers stay in the main pack" % stings)

	# 2. beds missing, pack on its way: wait silently
	var keep: String = A.dir
	var lazy := "res://zz_amb_lazy/"
	A.dir = lazy
	A._streams.clear()
	A.pack_state = "loading"
	var changed := []
	var cb := func(a): changed.append(a)
	A.bed_changed.connect(cb)
	A.set_area("hub")
	check(A.area == "hub" and A.players().is_empty(), "loading: area hub kept, no layer started")
	check(not A._streams.has("amb_hub_a.ogg"), "loading: no null cached for a bed")
	check(changed == ["hub"], "loading: bed_changed(hub) once")
	await frames(30)
	check(A.players().is_empty() and A.fading_out() == 0, "loading: still silent after 0.5 s")

	# 3. build a pack with the hub bed under the missing folder, mount it: the bed starts
	var out := "user://amb_lazy_test.pck"
	var pck := PCKPacker.new()
	var ok := pck.pck_start(out) == OK
	var n := 0
	for l in A.BEDS["hub"]:
		var f: String = A.BEDS["hub"][l]
		var imp := ConfigFile.new()
		if imp.load("res://audio/amb/" + f + ".import") != OK:
			ok = false
			continue
		var imported := str(imp.get_value("remap", "path", ""))
		ok = ok and imported != "" and FileAccess.file_exists(imported)
		pck.add_file(lazy + f + ".import", ProjectSettings.globalize_path("res://audio/amb/" + f + ".import"))
		pck.add_file(imported, ProjectSettings.globalize_path(imported))
		n += 1
	ok = ok and pck.flush() == OK
	check(ok and n == 2, "test pack built (%d beds)" % n)
	check(not ResourceLoader.exists(lazy + str(A.BEDS["hub"]["a"])), "before the mount the bed is not in res://")
	var mounted: bool = A.mount_pack(ProjectSettings.globalize_path(out))
	check(mounted and A.pack_state == "ready", "mount_pack: pack loaded, state ready (%s)" % A.pack_state)
	var ps: Dictionary = A.players()
	check(A.area == "hub" and ps.size() == 2, "after the mount the hub bed plays: %d layers" % ps.size())
	var on_bus := ps.size() == 2
	for q in ps.values():
		on_bus = on_bus and q.bus == &"Ambience" and q.stream is AudioStreamOggVorbis
	check(on_bus, "both layers are Ogg streams on bus Ambience")
	check(changed.size() == 2 and changed[1] == "hub", "bed_changed(hub) again when the bed really starts")
	await frames(int(A.FADE * 60) + 20)
	var pa: AudioStreamPlayer = A.players().get("a")
	check(pa != null and pa.volume_linear > 0.99, "layer a faded in to full level")

	# clean up: back to the real folder, local state
	A.bed_changed.disconnect(cb)
	A.stop(0.0)
	A.dir = keep
	A._streams.clear()
	A.pack_state = "local"

	# 4. art20a A1.3: the hub's life layer (a third loop kept apart from the bed: players() stays 2)
	check(A.LIFE.has("hub") and ResourceLoader.exists(A.dir + str(A.LIFE["hub"])), "hub life file is here (%s)" % str(A.LIFE.get("hub", "")))
	check(str(A.LIFE["hub"]).begins_with("amb_"), "the life file is an amb_*.ogg, so it rides in amb.pck (excluded above)")
	A.set_area("hub")
	var lp: AudioStreamPlayer = A.life_player()
	check(A.players().size() == 2 and lp != null, "hub: 2 bed layers + a life layer")
	check(lp != null and lp.bus == &"Ambience" and lp.stream is AudioStreamOggVorbis, "life layer: Ogg stream on bus Ambience")
	await frames(int(A.FADE * 60) + 20)
	var want := db_to_linear(A.LIFE_DB)
	check(lp != null and absf(lp.volume_linear - want) < 0.01, "life layer fades in to LIFE_DB %+.0f dB (%.3f)" % [A.LIFE_DB, lp.volume_linear if lp else -1.0])
	A._on_song_started("test")
	await frames(int(A.DUCK_FADE * 60) + 20)
	check(lp != null and absf(lp.volume_linear - want * db_to_linear(A.DUCK_DB)) < 0.01, "life layer ducks with the bed under a song")
	A._on_song_finished("test")
	await frames(int((A.DUCK_FADE + 0.8) * 60) + 20)
	check(lp != null and absf(lp.volume_linear - want) < 0.01, "life layer back after the song")
	A.set_area("downs")
	check(A.life_player() == null and A.players().size() == 2, "downs: no life layer, its 2 bed layers")
	await frames(int(A.FADE * 60) + 20)
	check(not is_instance_valid(lp), "the hub life layer faded out and was freed")
	A.set_area("hub")
	A.stop(0.0)
	await frames(2)
	check(A.life_player() == null and not is_instance_valid(lp), "stop(): no life layer left")
	A.auto = true
	await amb_first(A)
	_done()


## 5. art21a A2: the music pack waits for the bed pack.
func amb_first(A) -> void:
	var M = get_node_or_null("/root/Music")
	check(M != null and M.has_method("amb_first_ready"), "Music has amb_first_ready()")
	if M == null or not M.has_method("amb_first_ready"):
		return
	check(is_equal_approx(M.AMB_FIRST_WAIT, 3.0), "AMB_FIRST_WAIT is 3 s (ADDENDUM 1)")
	check(not M.amb_first_ready("loading", 0.5) and not M.amb_first_ready("loading", 2.9), "amb.pck loading, < 3 s: music waits")
	check(M.amb_first_ready("loading", 3.0), "amb.pck still loading at 3 s: music starts anyway")
	check(M.amb_first_ready("ready", 0.0) and M.amb_first_ready("failed", 0.0) and M.amb_first_ready("local", 0.0),
		"amb.pck ready / failed / local: music starts at once")
	var keep_state: String = A.pack_state
	var order: Array[String] = []
	M.fetch_hook = func(): order.append("music fetch (amb %s)" % A.pack_state)
	A.pack_state = "loading"
	M._defer_ms = Time.get_ticks_msec()
	M._fetch_deferred = true
	await frames(6)
	check(order.is_empty() and M._fetch_deferred, "while amb.pck loads (< 3 s) the music fetch has not begun (%s)" % [order])
	order.append("amb landed")
	A.pack_state = "ready"
	await frames(2)
	check(order == ["amb landed", "music fetch (amb ready)"] and not M._fetch_deferred, "order: amb.pck first, then the music fetch (%s)" % [order])
	order.clear()
	A.pack_state = "loading"
	M._defer_ms = Time.get_ticks_msec() - 3100
	M._fetch_deferred = true
	await frames(2)
	check(order == ["music fetch (amb loading)"], "amb.pck slow: the music fetch begins after 3 s anyway (%s)" % [order])
	M.fetch_hook = Callable()
	M._fetch_deferred = false
	A.pack_state = keep_state


func _done() -> void:
	print("PASS" if fails == 0 else "FAILED: %d" % fails)
	get_tree().quit()
