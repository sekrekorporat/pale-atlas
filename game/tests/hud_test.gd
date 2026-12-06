## HUD checks (art loop 14 side a, spec 14 A6): minimap rect + a goal 200 m away on the frame, hidden in dialogue; quest toast
## timing (in 0.25 s, hold 4 s, out 0.6 s), queue <= 3, waits while someone talks, a quest change while playing makes
## "Quest updated/complete" toasts but the start state does not, "M: map" once per save; one-line prompts once per save;
## the boss bar shows after the intro, names the boss, notches at 1/3 + 2/3, lag fill, 55 % fill while guarded, fades
## out after his death; the lock label is gone for a boss; the Quests page lists the open quests first.
## Headless, run with --fixed-fps 60 (tools/check.sh does).
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func secs(s: float) -> void:
	await frames(int(round(s * 60.0)))

func _ready() -> void:
	Save.path = "user://hud_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	Save.set_flag("intro_seen")
	Save.set_flag("tip_move") # keep the move prompt out of the toast timings below

	var hub_scene: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	var hub := hub_scene.get_node("Hub")
	hub.travel_enabled = false
	var player := hub_scene.get_node("Player") as Player
	var hud := hub_scene.get_node("HUD")
	await frames(3)
	check("HUD in group hud with toast()", hud.is_in_group("hud") and hud.has_method("toast"))
	await secs(4.8) # past the area card (art15: 4.0 s) and the quest snapshot
	var wf: Wayfinder = hud.wayfinder
	player.global_position = Vector3(0, player.global_position.y, 4)

	# --- minimap: rect bottom-right, a goal 200 m away sits on the frame, hidden in dialogue ---
	var mm: Minimap = wf.minimap
	var vis := get_viewport().get_visible_rect().size
	var r := mm.get_global_rect()
	check("minimap 132 x 132 (art17b B1, was 170), 20 px in from the bottom-right corner", r.size == Vector2(132, 132) and r.end.distance_to(vis - Vector2(20, 20)) < 1.0)
	# --- art17b B1: HP + ember top-right in a 1 px dark backing; hub rule; lines during play = a strip bottom-left ---
	var hb: Control = hud._bars_box
	var hr := hb.get_global_rect()
	print("     bars block %s, minimap %s, vis %s" % [hr, r, vis])
	check("B1: HP + ember block <= 140 x 16, right edge 20 px in (x 1260 at 1280), top y 21, bottom <= 44", hr.size.x <= 140.0 and hr.size.y <= 16.0 and absf(hr.end.x - (vis.x - 19.0)) < 1.5 and hr.position.y >= 20.0 and hr.end.y <= 44.0)
	check("B1: HP bar 132 x 7, ember bar 132 x 3 (the code says what it draws)", hud.hp_bar.size == Vector2(132, 7) and hud.ember_bar.size == Vector2(132, 3) and hud.ember_bar.position.y - (hud.hp_bar.position.y + 7.0) == 4.0)
	check("B1: bars and minimap inside the right margin (x >= vis.x - 160)", hr.position.x >= vis.x - 160.0 and r.position.x >= vis.x - 160.0)
	check("B1: nothing of the bars in the old bar rectangle (24-304, 636-668)", not hr.intersects(Rect2(24, 636, 280, 32)))
	check("B1 hub rule: bars hidden in Thistlecombe at full HP", not hb.visible and hud.hub_a == 0.0)
	player.health.hp = player.health.max_hp - 10.0
	await secs(0.3)
	check("B1 hub rule: bars back once HP is below full", hb.visible and hud.hub_a == 1.0)
	player.health.hp = player.health.max_hp
	await secs(0.3)
	var bs := DialogueBox.say(get_tree(), [["Teo", "Three braziers. Someone cut marks into the stone."]])
	await secs(0.3)
	var pr := bs.panel.get_global_rect()
	print("     strip one line: %s" % pr)
	check("B1 strip: a line while Teo is free is ONE line on a plate <= 620 x 30, bottom-left (24, vis.y - 52)", bs.strip and pr.size.x <= 620.0 and pr.size.y <= 30.5 and absf(pr.position.x - 24.0) < 0.5 and absf(pr.end.y - (vis.y - 22.0)) < 0.5)
	check("B1 strip: speaker as an amber prefix in the same line, no name row", bs.strip_name.visible and bs.strip_name.text == "Teo" and not bs.name_label.visible and absf(bs.strip_name.get_global_rect().position.y - bs.text_label.get_global_rect().position.y) < 3.0)
	check("B1 strip: clear of the minimap and the bars", not pr.intersects(r) and not pr.intersects(hr))
	bs.queue.clear()
	bs._next()
	await secs(0.3)
	var b17l := DialogueBox.say(get_tree(), [["Mirela", "The bell has not rung since the water came in, and the ringers went down with the ropes."]])
	await secs(0.3)
	var pl := b17l.panel.get_global_rect()
	print("     strip long line: %s (%d lines)" % [pl, b17l.text_label.get_line_count()])
	check("B1 strip: a long line wraps to 2 lines at most, plate <= 620 x 52, growing upward", b17l.strip and pl.size.x <= 620.0 and pl.size.y <= 52.5 and pl.size.y > 31.0 and absf(pl.end.y - (vis.y - 22.0)) < 0.5 and b17l.text_label.get_line_count() == 2)
	b17l.queue.clear()
	b17l._next()
	await secs(0.3)
	b17l = DialogueBox.say(get_tree(), [["Mirela", "The bell has not rung since the water came in, and the people who rang it went down into the dark with the ropes still in their hands, every one of them."]])
	await secs(0.2)
	check("B1: a line longer than two strip lines takes the BOX (never clipped)", not b17l.strip and absf(b17l.panel.get_global_rect().size.x - 620.0) < 0.5)
	var focus := Node3D.new()
	hub_scene.add_child(focus)
	player.set_talk_focus(focus)
	await secs(0.1)
	var pb := b17l.panel.get_global_rect()
	print("     box with talk focus: %s" % pb)
	check("B1 BOX: with a talk focus the line moves into the 620-wide box, bottom centre", not b17l.strip and absf(pb.size.x - 620.0) < 0.5 and absf(pb.position.x - 330.0) < 0.5 and b17l.name_label.visible and not b17l.strip_name.visible)
	player.set_talk_focus(null)
	focus.queue_free()
	b17l.queue.clear()
	b17l._next()
	await secs(0.5)
	check("minimap shown after the area card", wf.shown and mm.modulate.a > 0.95)
	player.global_position = Vector3(206, player.global_position.y, -7) # 200 m east of Mirela's door (the goal)
	await frames(4)
	var e := mm.goal_local - Vector2(66, 66)
	print("     far goal: inside %s at %s" % [mm.goal_inside, mm.goal_local])
	check("a goal 200 m away clamps to the frame (8 px in)", not mm.goal_inside and absf(maxf(absf(e.x), absf(e.y)) - 58.0) < 0.5)
	player.global_position = Vector3(0, player.global_position.y, 4)
	await frames(2)
	var b0 := DialogueBox.say(get_tree(), [["Oona", "test line"]])
	await secs(0.4)
	check("minimap hidden in dialogue (faded out in 0.25 s)", not wf.shown and mm.modulate.a < 0.05)
	b0.queue.clear()
	b0._next()
	await secs(0.4)
	check("minimap back after the dialogue", wf.shown and mm.modulate.a > 0.95)

	# --- art25 P0.3: hud.obtained(text) = one line right-aligned above the minimap (Automata's "obtained" lines) ---
	var toasts0: int = hud.toasts_shown
	hud.obtained("the Cantor's baton")
	await secs(0.4)
	var orr: Array = hud.obtained_rects()
	var o0: Rect2 = orr[0] if orr.size() > 0 else Rect2()
	var op: Control = hud.obtained_rows[0]["plate"] if hud.obtained_rows.size() > 0 else null
	print("     obtained plate %s, minimap %s" % [o0, r])
	check("P0.3 obtained: one plate clear of the minimap, right edge on the minimap's (+-2 px), y 532-562 at 720 (%s)" % o0, orr.size() == 1 and not o0.intersects(r) and absf(o0.end.x - r.end.x) <= 2.0 and absf(o0.end.y - (vis.y - 158.0)) <= 1.0 and absf(o0.size.y - 30.0) <= 1.0)
	check("P0.3 obtained: shown (alpha %.2f) in 0.25 s, the quest toasts untouched (%d new)" % [op.modulate.a if op else -1.0, hud.toasts_shown - toasts0], op != null and op.modulate.a > 0.95 and hud.toasts_shown == toasts0)
	hud.obtained("a second line")
	hud.obtained("a third line")
	await secs(0.3)
	orr = hud.obtained_rects()
	check("P0.3 obtained: max 2 stacked, the newer below, the older above it (%s)" % [orr], orr.size() == 2 and orr[0].end.y <= orr[1].position.y + 0.5 and not orr[0].intersects(r) and not orr[1].intersects(r))
	var bo := DialogueBox.say(get_tree(), [["Oona", "test line"]])
	await secs(0.4)
	var oa: float = (hud.obtained_rows[0]["plate"] as Control).modulate.a if hud.obtained_rows.size() > 0 else 1.0
	check("P0.3 obtained: hidden in dialogue with the minimap (alpha %.2f)" % oa, oa < 0.05)
	bo.queue.clear()
	bo._next()
	await secs(4.6)
	check("P0.3 obtained: gone after in 0.25 + hold 3.5 + out 0.6 (%d left)" % hud.obtained_rows.size(), hud.obtained_rows.is_empty())

	# --- start state makes no toast ---
	check("no toast for the state the scene starts with", hud.toasts_shown == 0 and hud.toast_t < 0.0)

	# --- toast timing ---
	hud.toast("Road saved.")
	await frames(2)
	check("toast starts at once, top-left at (24, 20)", hud.toast_t >= 0.0 and hud.toast_text == "Road saved." and hud.toast_plate.position == Vector2(24, 20))
	await secs(0.12)
	check("fading in during the first 0.25 s", hud.toast_alpha() > 0.1 and hud.toast_alpha() < 0.95)
	await secs(2.0)
	check("held at full", is_equal_approx(hud.toast_alpha(), 1.0) and hud.toast_plate.visible)
	await secs(2.6) # t ~ 4.75: fading out
	check("fading out after 4.25 s", hud.toast_alpha() < 0.9 and hud.toast_alpha() > 0.0)
	await secs(0.5)
	check("gone after 4.85 s", hud.toast_t < 0.0 and not hud.toast_plate.visible)

	# --- queue <= 3, one at a time ---
	for t in ["a", "b", "c", "d", "e"]:
		hud.toast(t)
	await frames(2)
	check("one at a time, queue capped at 3 behind it", hud.toast_text == "b" or hud.toast_text == "c")
	print("     showing '%s', queued %s" % [hud.toast_text, hud.toast_queue])
	check("queue <= 3", hud.toast_queue.size() <= 3)
	hud.toast_queue.clear()
	hud.toast_t = -1.0
	await frames(2)

	# --- art19 P1c: a strip line (Teo free) does not hold a toast; a box that holds Teo does ---
	var box := DialogueBox.say(get_tree(), [["Teo", "test line"], ["Teo", "second line"]]) # Teo: no Npc takes the focus
	await frames(2)
	hud.toast("strip")
	await frames(10)
	check("art19: a toast shows over a strip line (Teo free)", hud.toast_text == "strip" and hud.toast_plate.visible)
	hud.toast_t = -1.0
	hud.toast_text = ""
	player.input_locked = true
	hud.toast("later")
	await frames(10)
	check("toast waits while the box holds Teo", hud.toast_t < 0.0 and hud.toast_queue.has("later"))
	box.queue.clear()
	box._next()
	await frames(4)
	player.input_locked = false
	await frames(4)
	check("toast shows once the box closes", hud.toast_text == "later")
	hud.toast_queue.clear()
	hud.toast_t = -1.0
	await frames(2)

	# --- quest change while playing -> toasts, then "M: map" once ---
	var shown_before: int = hud.toasts_shown
	Save.set_flag("has_lantern")
	await frames(3)
	print("     after the lantern: '%s' queued %s" % [hud.toast_text, hud.toast_queue])
	check("lantern -> 'Quest complete: Visit Mirela's map shop' first", hud.toast_text == "Quest complete: Visit Mirela's map shop" and hud.toasts_shown == shown_before + 1)
	check("... then 'Quest updated: Light the Saltgrass waystone (west gate)' queued", hud.toast_queue.has("Quest updated: Light the Saltgrass waystone (west gate)"))
	await secs(5.2)
	await frames(3)
	check("'M: map' toast 5 s after the first quest toast, flag saved", Save.flag("map_hint_seen") and (hud.toast_text == "M: map" or hud.toast_queue.has("M: map")))
	hud.toast_queue.clear()
	hud.toast_t = -1.0
	Save.set_flag("saltgrass_lit")
	await frames(3)
	var all := [hud.toast_text] + Array(hud.toast_queue)
	print("     after lighting: %s" % [all])
	check("lighting the waystone -> 'Quest complete: Saltgrass waystone lit' first", all[0] == "Quest complete: Saltgrass waystone lit")
	check("... then 'Quest updated: Climb the Drowned Belfry …'", all.size() > 1 and String(all[1]).begins_with("Quest updated: Climb the Drowned Belfry"))
	hud.toast_queue.clear()
	hud.toast_t = -1.0
	await frames(2)

	# --- art15 P1c (QA14-04): Tamsin's bell makes no "Quest updated" toast ---
	var shown_b: int = hud.toasts_shown
	Save.set_flag("bell_quest")
	await frames(4)
	var allb := [hud.toast_text] + Array(hud.toast_queue)
	check("P1c: no 'Quest updated' toast for Tamsin's bell (%s)" % [allb], hud.toasts_shown == shown_b and not str(allb).contains("Tamsin"))
	wf.open_map("quests")
	await frames(3)
	var detb: Array = wf.details()
	check("P1c: the Quests page lists the bell last, under LATER", detb[detb.size() - 1].get("later", false))
	wf.close_map()
	await frames(3)
	hud.toast_queue.clear()
	hud.toast_t = -1.0

	# --- art15 P2.6: the minimap is a room plan at 4 px/m in the Belfry, 2 px/m in the hub and on the Downs ---
	check("P2.6: minimap scale 4 px/m in the Belfry, 2 in the hub and the Downs (hub now %.1f)" % wf.minimap.ppm(), Minimap.px_per_m("belfry") == 4.0 and Minimap.px_per_m("hub") == 2.0 and Minimap.px_per_m("downs") == 2.0 and wf.minimap.ppm() == 2.0)
	check("P2.6: nave 23 m -> 92 px at the Belfry scale", is_equal_approx(Minimap.to_map(Vector2(23, 0), 0.0, Minimap.px_per_m("belfry")).x, 92.0))

	# --- art15 P1i (QA14-10, QA14-12): no stale "Quest updated" toasts ---
	hud.toast("Quest updated: Climb to the bell chamber")
	hud.toast("Quest complete: Climb to the bell chamber")
	check("P1i: 'complete' queued drops the queued 'updated' of the same quest (%s)" % [hud.toast_queue], not hud.toast_queue.has("Quest updated: Climb to the bell chamber") and hud.toast_queue.has("Quest complete: Climb to the bell chamber"))
	hud.toast_queue.clear()
	hud.toast_t = -1.0
	hud.toast("Quest updated: A line that is not open here")
	await frames(3)
	check("P1i: an 'updated' toast whose line is no longer open is skipped", hud.toast_text != "Quest updated: A line that is not open here" and not hud.toast_queue.has("Quest updated: A line that is not open here"))
	hud.toast_queue.clear()
	hud.toast_t = -1.0

	# --- art15 P1h (QA14-08): nothing of play shows with the pause card up ---
	var bh := DialogueBox.say(get_tree(), [["Oona", "under the card"]])
	await frames(3)
	hud.open_menu()
	await frames(3)
	var dl := get_tree().get_first_node_in_group("dialogue_box") as CanvasLayer
	check("P1h: pause card up -> the dialogue box layer is hidden", hud.is_menu_open() and dl != null and not dl.visible)
	await secs(0.25)
	check("art16 P4a: pause card up -> HP / ember bars and the boss bar faded out within 0.15 s (a %.2f)" % hud.bars_a, hud.bars_a == 0.0 and not hud._bars_box.visible and hud.boss_bar.self_modulate.a == 0.0)
	hud.resume()
	await frames(3)
	check("P1h: card closed -> the dialogue box is back as it was", dl != null and dl.visible and bh.panel.visible)
	await secs(0.25)
	check("art16 P4a: card closed -> the bars are back", hud.bars_a == 1.0 and is_equal_approx(hud._bars_box.modulate.a, hud.hub_a)) # art17b: x hub_a (hub rule: hidden at full HP in Thistlecombe)
	# art16 P4b (QA15-07): an area card that comes up while a box is open sits above it, and goes back down after
	var cardl := AreaCard.show(self, "The Drowned Belfry")
	await secs(0.9)
	var cband := cardl.get_node("Root/Band") as Control
	var box_top := bh.panel.position.y
	check("art16 P4b: area card band ends above the dialogue box (band bottom %.0f, box top %.0f)" % [cband.global_position.y + cband.size.y, box_top], bh.panel.visible and cband.global_position.y + cband.size.y <= box_top - 3.0)
	bh.queue.clear()
	bh._next()
	await secs(2.0) # this test's viewport is 1280 high, so the card had to climb ~600 px (in play ~50 px)
	check("art16 P4b: box closed -> the card slides back to its place (y %.0f)" % (cardl.get_node("Root") as Control).position.y, absf((cardl.get_node("Root") as Control).position.y) < 1.0)
	cardl.queue_free()
	await secs(0.4)
	hud.toast_queue.clear()
	hud.toast_t = -1.0

	# --- prompts: once per save, one line at the bottom centre ---
	check("prompt queued once", hud.tip("lock") and not hud.tip("lock"))
	await frames(3)
	check("prompt shows 'Tab: lock on · Q: switch' near y 560, flag saved", hud.prompt.visible and hud.prompt.text == "Tab: lock on · Q: switch" and Save.flag("tip_lock") and absf(hud.prompt.position.y + hud.prompt.size.y * 0.5 - (get_viewport().get_visible_rect().size.y - 160.0)) < 2.0)
	await secs(6.3)
	check("prompt gone after 6 s and never again", not hud.prompt.visible and not hud.tip("lock"))
	check("the old controls card never shows (debug read-out only)", not hud.info.visible)

	# --- art15 P1g (QA14-06): the pause card's rest-point button is an unstuck, never a heal ---
	player.spawn_point = Vector3(0, 0, 4)
	player.global_position = Vector3(6, player.global_position.y, 10)
	player.health.hp = 10.0
	hud.open_menu()
	await frames(3)
	check("P1g: rest-point button enabled in the hub, label 'Back to the last rest point'", not hud.waystone_btn.disabled and hud.waystone_btn.text == "Back to the last rest point")
	hud.return_to_waystone()
	await frames(3)
	check("P1g: it moves Teo to the rest point (%.1f m off)" % player.global_position.distance_to(Vector3(0, 0.5, 4)), player.global_position.distance_to(Vector3(0, 0.5, 4)) < 1.0)
	check("P1g: it does NOT heal (hp %.0f, want 10)" % player.health.hp, is_equal_approx(player.health.hp, 10.0))
	check("P1g: card closed, game resumed", not get_tree().paused and not hud.is_menu_open())
	player.health.hp = player.health.max_hp
	# --- art16 P1c (QA15-03 / QA15-04): the rest-point row is off mid-talk and while dying ---
	var talk := DialogueBox.say(get_tree(), [["Mirela", "a line"], ["Mirela", "another line"]])
	await frames(2)
	var at := player.global_position
	hud.open_menu()
	await frames(2)
	check("P1c: rest-point button disabled while someone is talking", hud.waystone_btn.disabled)
	hud.return_to_waystone()
	await frames(2)
	check("P1c: no move mid-talk (%.2f m)" % player.global_position.distance_to(at), player.global_position.distance_to(at) < 0.05)
	talk.queue.clear()
	talk._next()
	await frames(2)
	player.health.hp = 0.0
	hud.open_menu()
	await frames(2)
	check("P1c: rest-point button disabled while Teo is dying", hud.waystone_btn.disabled)
	player.health.hp = player.health.max_hp
	hud.resume()
	await frames(2)

	# --- art15 P5 (QA14-07): Music / Sound on the pause card ---
	hud.open_menu()
	await frames(3)
	hud.open_options()
	await frames(2)
	var ms := hud.options_box.find_child("MusicVolume", true, false) as HSlider
	check("P5: Options shows Music + Sound + Back, the card's own rows hidden", ms != null and hud.options_box.find_child("SoundVolume", true, false) != null and hud.options_box.find_child("Back", true, false) != null and not hud.resume_btn.visible)
	var old_m: float = Save.music_volume
	ms.value = 0.0
	await frames(2)
	var mdb := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	check("P5: music 0 -> bus Music %.0f dB (<= -60), Save.music_volume %.2f" % [mdb, Save.music_volume], mdb <= -60.0 and Save.music_volume == 0.0)
	hud.close_options()
	await frames(2)
	check("P5: Back -> the card's rows again", hud.resume_btn.visible and not hud.options_box.visible and hud.is_menu_open())
	Save.set_volumes(old_m, Save.sound_volume)
	hud.resume()
	await frames(3)

	# --- boss bar + lock label ---
	var gs := GDScript.new()
	gs.source_code = "extends Node3D\nvar health: Health\nvar hold := true\nvar display_name := \"Cantor\"\nfunc _ready():\n\tadd_to_group(\"boss\")\n\thealth = Health.new()\n\thealth.max_hp = 600.0\n\tadd_child(health)\n"
	gs.reload()
	var fake := Node3D.new()
	fake.set_script(gs)
	add_child(fake)
	fake.global_position = Vector3(0, 0, -6)
	var bb: BossBar = hud.boss_bar
	await frames(10)
	check("boss bar in group boss_bar, hidden during the intro hold", bb.is_in_group("boss_bar") and not bb.active and bb.modulate.a < 0.01)
	fake.set("hold", false)
	await secs(0.5)
	check("boss bar shown once he is let go, named 'The Cantor'", bb.active and bb.visible and bb.modulate.a > 0.95 and bb.title == "The Cantor")
	check("bar 520 x 8 centred, y 46", BossBar.BAR == Vector2(520, 8) and is_equal_approx(BossBar.left_x(1280.0), 380.0) and BossBar.BAR_Y == 46.0)
	var h: Health = fake.get("health")
	h.hp = 450.0
	await frames(3)
	check("fill drops at once to 75 %, ember lag still behind it", is_equal_approx(bb.frac, 0.75) and bb.lag > 0.9)
	await secs(0.8)
	check("lag caught up within ~0.65 s", is_equal_approx(bb.lag, bb.frac))
	h.invulnerable = true
	await frames(2)
	check("guarded -> fill at 55 % alpha (flag)", bb.guarded)
	h.invulnerable = false
	# art15 P1d: a line said in the fight (boss alive, nobody holding Teo) keeps the bar and the minimap on
	var bl := DialogueBox.say(get_tree(), [["Teo", "fight line"]])
	await secs(0.5)
	check("P1d: boss alive + a line open -> minimap and boss bar both still on (hide '%s')" % wf.hide_reason(), wf.shown and mm.modulate.a > 0.95 and bb.visible and bb.modulate.a > 0.95)
	bl.queue.clear()
	bl._next()
	await secs(0.3)
	# art15 P1g: with the boss alive and let go the rest-point button is disabled and does nothing
	player.health.hp = 10.0
	var before := player.global_position
	hud.open_menu()
	await frames(3)
	check("P1g: rest-point button disabled while the boss is alive", hud.waystone_btn.disabled)
	hud.return_to_waystone()
	await frames(3)
	check("P1g: no move and no heal mid-boss (hp %.0f)" % player.health.hp, is_equal_approx(player.health.hp, 10.0) and player.global_position.distance_to(before) < 0.6)
	player.health.hp = player.health.max_hp
	player.lock_target = fake
	await frames(3)
	check("no lock label for a boss (the bar names him)", hud.status.text == "")
	player.lock_target = null
	fake.set("hold", true)
	await frames(5)
	check("a later hold keeps the bar", bb.active)
	h.hp = 0.0
	h.died.emit()
	await frames(3)
	check("bar stays a moment after his death", bb.visible)
	await secs(1.5)
	check("bar faded out ~1.2 s after his death", not bb.visible and not bb.active)
	fake.queue_free()
	await frames(2)

	# --- Quests page lists the lines ---
	wf.open_map("quests")
	await frames(3)
	var det: Array = wf.details()
	var det_main := det.filter(func(q): return not q.get("later", false))
	check("Quests page open, open quests first", wf.map.page == "quests" and wf.map.visible and not det_main[0]["done"] and det_main[det_main.size() - 1]["done"])
	check("each open quest has one sentence with a landmark", String(det[0]["detail"]).length() > 20 and String(det[0]["detail"]).ends_with("."))
	wf.close_map()
	await frames(3)

	hub_scene.queue_free()
	await frames(3)
	Save.delete()
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
