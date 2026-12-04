## Headless title test (art loop 11, spec 11 P2): the title loads with no ?qa flag and builds its 3D backdrop
## (TitleBackdrop, a current Camera3D, the lit lantern), the four text-only buttons exist with no box drawn, the first
## enabled one has focus, leaving the title resets the static WorldKit.pale_x, and with a QA flag the backdrop is NOT
## built (old QA URLs skip the title exactly as before). art12 (spec 12 A): the dusk sun at -9 deg, the title glow on, the
## lantern = an emissive flame core in a glass ball, embers, three far hills.
extends Node

const TITLE := preload("res://scenes/title.tscn")
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func mesh_tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx != null and idx.size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n


func _ready() -> void:
	var t: Control = TITLE.instantiate()
	add_child(t)
	await frames(3)
	var bd := t.get_node_or_null("TitleBackdrop")
	check(bd != null, "TitleBackdrop built without a QA flag")
	var cam := get_viewport().get_camera_3d()
	check(cam != null and cam.current and bd != null and bd.is_ancestor_of(cam), "the backdrop's Camera3D is current")
	check(is_equal_approx(WorldKit.pale_x, TitleBackdrop.PALE_X), "WorldKit.pale_x = %.1f while the title shows" % WorldKit.pale_x)
	if bd:
		check(bd.get_node_or_null("Level/Waystone") != null and bd.get_node_or_null("WaystoneDressing") != null, "dressed waystone")
		var ll := bd.get_node_or_null("LanternLight") as OmniLight3D
		check(ll != null and absf(ll.light_energy / TitleBackdrop.LAMP_ENERGY - 1.0) <= 0.09 and ll.omni_range >= 11.9 and not ll.shadow_enabled, "lantern light lit (energy %.2f, +-8 %% flicker), range 12, no shadow" % (ll.light_energy if ll else 0.0))
		# art12 (spec 12 A1/A2/A5/A7): dusk sun, title glow, flame core in glass, embers, far hills
		var sun := bd.get_node_or_null("Sun") as DirectionalLight3D
		check(sun != null and absf(sun.rotation_degrees.x - (-9.0)) <= 0.5, "sun elevation -9 +- 0.5 (%.1f)" % (sun.rotation_degrees.x if sun else 99.0))
		var we := bd.get_node_or_null("WorldEnvironment") as WorldEnvironment
		var env := we.environment if we else null
		check(env != null and env.glow_enabled and is_equal_approx(env.glow_intensity, TitleBackdrop.GLOW_INTENSITY) and is_equal_approx(env.glow_hdr_threshold, 0.9), "title glow on (intensity %.1f, threshold 0.9)" % TitleBackdrop.GLOW_INTENSITY)
		var flame := bd.get_node_or_null("Level/LampFlame") as MeshInstance3D
		var fmat := flame.material_override as StandardMaterial3D if flame else null
		check(fmat != null and fmat.emission_enabled and fmat.emission_energy_multiplier >= 3.0, "lantern flame core is emissive")
		var glass := bd.get_node_or_null("Level/WaystoneLamp") as CSGSphere3D
		var gmat := glass.material as StandardMaterial3D if glass else null
		check(gmat != null and gmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and gmat.albedo_color.a < 0.3, "lantern ball is glass (alpha %.2f)" % (gmat.albedo_color.a if gmat else 1.0))
		var em := bd.get_node_or_null("Embers") as CPUParticles3D
		check(em != null and em.emitting and em.amount == 24, "embers rise from the lantern")
		var hills := 0
		for c in bd.get_children():
			if c.name.begins_with("FarHill"):
				hills += 1
		check(hills == 3, "three far hills (%d)" % hills)
		var tris := 0
		var draws := 0
		for mm: MultiMeshInstance3D in bd.find_children("*", "MultiMeshInstance3D", true, false):
			check(mm.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow from cover " + mm.name)
			var m := mm.multimesh
			tris += m.instance_count * mesh_tris(m.mesh)
			draws += 1
		for mi: MeshInstance3D in bd.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh and mi.is_visible_in_tree():
				tris += mesh_tris(mi.mesh)
				draws += mi.mesh.get_surface_count()
		print("title backdrop: %d tris, %d mesh surfaces" % [tris, draws])
		check(tris <= 60000, "backdrop <= 60k triangles (%d)" % tris)
		check(draws <= 60, "backdrop <= 60 draw calls (%d mesh surfaces)" % draws)
	var names := ["New game", "Continue", "Options", "Credits"]
	var buttons: Array[Button] = []
	for b: Button in t.find_children("*", "Button", true, false):
		if b.text in names:
			buttons.append(b)
	check(buttons.size() == 4, "four menu buttons")
	for b in buttons:
		var boxed := false
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			if b.get_theme_stylebox(st) is StyleBoxFlat:
				boxed = true
		check(not boxed, "no box behind '%s'" % b.text)
	var first: Button = null
	for b in buttons:
		if not b.disabled:
			first = b
			break
	var fo := get_viewport().gui_get_focus_owner()
	check(first != null and (fo == first or (t.cont_btn and not t.cont_btn.disabled and fo == t.cont_btn)), "first enabled button has focus (%s)" % (fo.name if fo else "none"))
	var ember := t.get_node_or_null("Ember") as Control
	check(ember != null and ember.visible, "ember dot beside the focused button")
	# QA11-09 / QA11-08 (art12): one panel at a time, Esc closes, the credits fit their plate and roll to the last
	# line, the hint hides under them; hovering a button focuses it
	t._on_options()
	t._on_credits()
	check(t._credits_open() and not t.options.visible, "Credits closes Options")
	check(t.hint == null, "no controls line under the title menu (art14 B4: the pause card keeps the keys)")
	check(t.credits_plate.get_rect().encloses(t.credits_scroll.get_rect()), "credits scroll box inside its plate")
	check(t.credits_plate.get_rect().end.y <= 720 and t.credits_plate.get_rect().position.y >= t.title_lbl.get_global_rect().end.y, "credits plate below the wordmark and on screen")
	await frames(2)
	t._roll_t = 1000.0
	t._roll_credits(0.0)
	await frames(1)
	var bar: ScrollBar = t.credits_scroll.get_v_scroll_bar()
	check(t.credits.size.y <= t.credits_scroll.size.y or t.credits_scroll.scroll_vertical >= int(bar.max_value - bar.page) - 1, "credits roll down to the last line (%d of %d)" % [t.credits_scroll.scroll_vertical, int(bar.max_value - bar.page)])
	t._on_options()
	check(t.options.visible and not t._credits_open(), "Options closes Credits")
	# art14 B3 (QA12-06): two volume rows. Music 0 leaves Ambience/SFX where they were, and back.
	check(t.vol != null and t.vol_sound != null and t.vol.name == "MusicVolume" and t.vol_sound.name == "SoundVolume", "Options: Music and Sound rows")
	var mb := AudioServer.get_bus_index("Music")
	var ab := AudioServer.get_bus_index("Ambience")
	var sb := AudioServer.get_bus_index("SFX")
	if mb >= 0 and ab >= 0 and sb >= 0:
		var a0 := AudioServer.get_bus_volume_db(ab)
		var s0 := AudioServer.get_bus_volume_db(sb)
		t.vol.value = 0.0
		check(AudioServer.get_bus_volume_db(mb) <= -60.0 and is_equal_approx(AudioServer.get_bus_volume_db(ab), a0) and is_equal_approx(AudioServer.get_bus_volume_db(sb), s0), "Music 0: Music bus silent, Ambience/SFX unchanged (%.1f / %.1f dB)" % [a0, s0])
		t.vol_sound.value = 0.5
		check(absf(AudioServer.get_bus_volume_db(ab) - linear_to_db(0.5)) < 0.1 and absf(AudioServer.get_bus_volume_db(sb) - (Save.SFX_BASE_DB + linear_to_db(0.5))) < 0.1, "Sound 0.5: Ambience -6 dB, SFX base -6 dB")
		var cfg := ConfigFile.new()
		check(cfg.load(Save.settings_path) == OK and float(cfg.get_value("audio", "music", -1.0)) == 0.0 and absf(float(cfg.get_value("audio", "sound", -1.0)) - 0.5) < 0.01, "volumes saved in the settings file")
		t.vol.value = 1.0
		t.vol_sound.value = 1.0
		check(is_equal_approx(AudioServer.get_bus_volume_db(mb), 0.0) and is_equal_approx(AudioServer.get_bus_volume_db(ab), 0.0) and is_equal_approx(AudioServer.get_bus_volume_db(sb), Save.SFX_BASE_DB), "back to full: 0 / 0 / %.0f dB" % Save.SFX_BASE_DB)
		Save.load_settings()
		check(Save.music_volume == 1.0 and Save.sound_volume == 1.0, "settings read back")
	else:
		check(false, "audio buses exist (Music %d, Ambience %d, SFX %d)" % [mb, ab, sb])
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(2)
	check(not t.options.visible and not t._credits_open(), "Esc closes the open panel")
	t._hover(t.credits_btn)
	check(get_viewport().gui_get_focus_owner() == t.credits_btn, "hovering a button focuses it (QA11-08)")
	t._fade_t0 = Time.get_ticks_msec() - 5000 # wall clock: 5 s after start the fade is over whatever the frame rate
	t._fade_step()
	check(t.veil == null and t.title_lbl.modulate.a > 0.99 and t.credits_btn.modulate.a > 0.99, "fade finished by wall clock")
	t.queue_free()
	await frames(2)
	check(WorldKit.pale_x == -100000.0, "pale_x reset when the title leaves the tree")
	# with a QA flag the title redirects before building anything (qa_test = a flag without the scene change)
	var t3: Control = TITLE.instantiate()
	t3.qa_test = true
	add_child(t3)
	await frames(2)
	check(t3.get_node_or_null("TitleBackdrop") == null, "QA flag: no backdrop built")
	check(WorldKit.pale_x == -100000.0, "QA flag: pale_x untouched")
	t3.queue_free()
	await frames(2)
	# last: New game resets the Pale at once (it then changes scene to the hub, so nothing runs after this)
	var t4: Control = TITLE.instantiate()
	add_child(t4)
	await frames(2)
	check(is_equal_approx(WorldKit.pale_x, TitleBackdrop.PALE_X), "pale_x set again by a new title")
	t4._on_new()
	check(WorldKit.pale_x == -100000.0, "pale_x reset by _on_new()")
	print("PASS" if fails == 0 else "FAIL title_test: %d checks failed" % fails)
	get_tree().quit(0 if fails == 0 else 1)
