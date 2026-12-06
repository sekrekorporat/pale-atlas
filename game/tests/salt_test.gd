## check-frames: 3600
## art26 P0 (spec 26 MAIN P0 acceptance): stone salt. A cleared Downs pack leaves exactly one drop where its last member
## fell (inside the field, none while one member stands); walking over takes it (salt +1, one "Obtained" line, gone in
## <= 0.4 s); with 3 carried it stays and says nothing; the bite (R / D-pad up) heals 35 hp over 1.0 s with no input
## lock, a hit does not stop it; full hp or no salt does nothing; the count survives save -> load (old saves: 0); a rest
## removes untaken drops and the packs come back. Prints PASS.
extends Node

var main: Node
var player: Player
var pro: Node
var hud: Node
var fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _frames(n: int, guard := true) -> void:
	for i in n:
		await get_tree().physics_frame
		if guard and is_instance_valid(player):
			player.iframes = 1.0

func _put(x: float, z: float) -> void:
	player.global_position = Vector3(x, SaltgrassSet.height(x, z) + 0.05, z)
	player.velocity = Vector3.ZERO

func _members(id: String) -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("field_pack"):
		if is_instance_valid(e) and not (e as Node).is_queued_for_deletion() and str(e.get_meta("pack", "")) == id:
			if not (e as Enemy).health.is_dead():
				out.append(e)
	return out

func _drops(id := "") -> Array:
	var out := []
	for d in get_tree().get_nodes_in_group("salt_drop"):
		if is_instance_valid(d) and not (d as Node).is_queued_for_deletion() and (id == "" or str(d.get_meta("pack", "")) == id):
			out.append(d)
	return out

func _ready() -> void:
	Save.path = "user://salt_test_save.json"
	Save.delete()
	Save.data = Save._fresh()
	Save.set_flag("intro_seen")
	Save.set_flag("saltgrass_lit")
	Save.set_flag("downs_cleared")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	player = main.get_node("Player") as Player
	pro = main.get_node("Prologue")
	hud = get_tree().get_first_node_in_group("hud")
	pro.done["waystone"] = true
	_put(0, -2)
	await _frames(260) # past FieldPacks.ARRIVAL_CALM
	var fp: FieldPacks = pro.field_packs
	var w1 := _members("w1")
	_check(w1.size() >= 2, "w1 standing: %d members" % w1.size())
	for e in w1:
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
	# all but one down: no drop
	for i in w1.size() - 1:
		(w1[i] as Enemy).health.hurt(9999.0)
	await _frames(4)
	_check(_drops().is_empty(), "%d of %d of w1 down: no drop (%d)" % [w1.size() - 1, w1.size(), _drops().size()])
	var last := w1[w1.size() - 1] as Enemy
	var at := last.global_position
	last.health.hurt(9999.0)
	await _frames(2)
	var ds := _drops("w1")
	_check(ds.size() == 1 and _drops().size() == 1, "w1 cleared: exactly one drop (%d)" % ds.size())
	if ds.is_empty():
		_finish()
		return
	var d := ds[0] as Pickup
	var dp := d.global_position
	var f: Rect2 = SaltgrassSet.FIELD
	_check(Vector2(dp.x - at.x, dp.z - at.z).length() <= 3.0 and f.has_point(Vector2(dp.x, dp.z)), "drop at (%.2f, %.2f), last death (%.2f, %.2f): within 3 m, inside FIELD" % [dp.x, dp.z, at.x, at.z])
	_check(absf(dp.y - SaltgrassSet.height(dp.x, dp.z)) < 0.02, "drop on the ground (y %.3f, ground %.3f)" % [dp.y, SaltgrassSet.height(dp.x, dp.z)])
	_check(not d.visible, "not shown before 0.5 s")
	await _frames(32)
	_check(d.visible and d.get_node_or_null("Glint") != null, "shown with its glint 0.5 s after the kill")
	# walk over it
	var ob0: int = hud.obtained_shown
	_put(dp.x + 0.5, dp.z)
	var t := 0.0
	var gone_t := -1.0
	while t < 0.6:
		await _frames(1)
		t += 1.0 / 60.0
		if gone_t < 0.0 and not is_instance_valid(d):
			gone_t = t
	_check(Save.salt() == 1, "walk-over: salt %d (1)" % Save.salt())
	var last_text: String = str(hud.obtained_rows[-1]["text"]) if hud.obtained_rows.size() > 0 else ""
	_check(hud.obtained_shown - ob0 == 1 and last_text == "stone salt", "one Obtained line (%d), text '%s'" % [hud.obtained_shown - ob0, last_text])
	_check(gone_t > 0.0 and gone_t <= 0.4, "drop gone %.2f s after the walk-over (<= 0.4)" % gone_t)
	_check(Save.flag("salt_seen") and (hud.toast_queue.has("Stone salt. R to eat it.") or hud.toast_text == "Stone salt. R to eat it."), "first take: salt_seen and the toast 'Stone salt. R to eat it.'")
	# carry full: it stays, no line
	Save.set_salt(3)
	var d2 := Pickup.salt_drop(main, Vector3(dp.x + 4.0, SaltgrassSet.height(dp.x + 4.0, dp.z), dp.z))
	await _frames(35)
	var ob1: int = hud.obtained_shown
	_put(dp.x + 4.0, dp.z)
	await _frames(30)
	_check(is_instance_valid(d2) and not d2.taken and d2.visible, "3 carried: the drop stays, glint on")
	_check(Save.salt() == 3 and hud.obtained_shown == ob1, "3 carried: salt %d, no line (%d new)" % [Save.salt(), hud.obtained_shown - ob1])
	_put(dp.x - 6.0, dp.z)
	await _frames(2)
	# the bite: hp 50 -> 85 over 1.0 s, no input lock
	Save.set_salt(2)
	player.health.hp = 50.0
	var locked := false
	var ok_bite := player.eat_salt()
	var hp_at := []
	for i in 66:
		await _frames(1)
		locked = locked or player.input_locked
		if i + 1 >= 60:
			hp_at.append(player.health.hp)
	_check(ok_bite and Save.salt() == 1, "bite: salt 2 -> %d" % Save.salt())
	var hp_ok := true
	for h in hp_at:
		hp_ok = hp_ok and absf(float(h) - 85.0) <= 0.5
	_check(hp_ok, "hp 50 -> %s at 1.00-1.10 s (85 +-0.5)" % str(hp_at.map(func(v): return snappedf(v, 0.1))))
	_check(not locked, "input_locked never true during the bite")
	_check(player.rim_on() == false, "Teo's cream rim gone after 0.4 s")
	# nothing at full hp or with no salt
	player.health.hp = player.health.max_hp
	var sh0: int = hud.salt_pips.shakes
	var no1 := player.eat_salt()
	await _frames(10)
	_check(not no1 and Save.salt() == 1 and hud.salt_pips.shakes == sh0 + 1, "full hp: nothing (salt %d), the pips shake" % Save.salt())
	Save.set_salt(0)
	player.health.hp = 50.0
	var no2 := player.eat_salt()
	await _frames(70)
	_check(not no2 and absf(player.health.hp - 50.0) < 0.01 and hud.salt_pips.shakes == sh0 + 2, "no salt: nothing (hp %.1f), the pips shake" % player.health.hp)
	# a hit of 8 during the bite
	Save.set_salt(1)
	player.health.hp = 50.0
	player.eat_salt()
	await _frames(30)
	player.iframes = 0.0
	player.health.invulnerable = false
	var hit := player.health.hurt(8.0)
	await _frames(45)
	_check(hit and absf(player.health.hp - 77.0) <= 0.5, "hit of 8 during the bite: ends at %.1f (77)" % player.health.hp)
	# art27 M0 (QA26-01): a mashed R does not eat a second salt while the first bite still fills the bar
	await _frames(70)
	Save.set_salt(3)
	player.health.hp = 70.0
	player.eat_salt()
	await _frames(12)
	player.eat_salt()
	await _frames(54)
	_check(Save.salt() == 2 and absf(player.health.hp - player.health.max_hp) < 0.5, "M0 hp 70, R twice 0.2 s apart: salt 3 -> %d (2), hp %.1f 1.1 s later (100)" % [Save.salt(), player.health.hp])
	await _frames(30)
	Save.set_salt(3)
	player.health.hp = 40.0
	player.eat_salt()
	await _frames(12)
	player.eat_salt()
	await _frames(120)
	_check(Save.salt() == 1 and absf(player.health.hp - player.health.max_hp) < 0.5, "M0 hp 40, R twice 0.2 s apart: salt 3 -> %d (1), hp %.1f 2.2 s later (100)" % [Save.salt(), player.health.hp])
	# HUD pips: under the bars' left end, clear of the bars, the minimap and the Obtained plates
	var sp: Control = hud.salt_pips
	Save.set_salt(2)
	await _frames(3)
	var spr := sp.get_global_rect()
	var hr: Rect2 = hud._bars_box.get_global_rect()
	var mm: Rect2 = hud.wayfinder.minimap.get_global_rect()
	var clear := not spr.intersects(hr) and not spr.intersects(mm)
	for orr in hud.obtained_rects():
		clear = clear and not spr.intersects(orr)
	_check(clear and absf(spr.position.y - 44.0) < 0.5 and spr.end.y <= 52.5 and absf(spr.position.x - (hr.position.x + 1.0)) < 1.5, "pips %s: y 44-52 under the bars' left end (bars %s), clear of bars, minimap %s, Obtained" % [spr, hr, mm])
	_check(sp.visible and sp.count == 2, "pips shown (salt_seen) with 2 filled (%d)" % sp.count)
	# save -> load keeps the count; an old save has none
	var keep: Dictionary = Save._load_valid()
	Save.data = keep
	_check(Save.salt() == 2, "save -> load: salt %d (2)" % Save.salt())
	var old := FileAccess.open(Save.path, FileAccess.WRITE)
	old.store_string("{\"version\": 1, \"scene\": \"res://scenes/main.tscn\", \"flags\": {}, \"saved_at\": \"\"}")
	old = null
	Save.data = Save._load_valid()
	_check(Save.salt() == 0, "old save without salt: %d (0)" % Save.salt())
	Save.data = keep
	Save.write()
	# a rest removes the untaken drop and the packs come back
	var e1 := _members("e1")
	for e in e1:
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
		(e as Enemy).health.hurt(9999.0)
	await _frames(40)
	_check(_drops("e1").size() == 1, "e1 cleared: its drop lies there (%d)" % _drops("e1").size())
	_put(SaltgrassSet.STONE_POS.x + 2.0, SaltgrassSet.STONE_POS.y)
	await _frames(70)
	pro.rest()
	await _frames(10)
	_check(_drops().is_empty(), "rest: no drop left (%d)" % _drops().size())
	_check(_members("w1").size() >= 2 and _members("e1").size() >= 2, "rest: w1 (%d) and e1 (%d) drawn in again" % [_members("w1").size(), _members("e1").size()])
	_finish()

func _finish() -> void:
	if fails.is_empty():
		print("PASS")
	else:
		print("FAILED %d: %s" % [fails.size(), str(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)
