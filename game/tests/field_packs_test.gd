## check-frames: 6000
## art22 P1 (spec 22 MAIN P1 acceptance): the field packs of the Saltgrass Downs (scripts/world/field_packs.gd).
## (a) 3-5 packs, 2-4 members, <= 1 smudge each; (b) every placement rule on every member start + <= 2 long saltgrass
## tufts within 2.5 m of a pack centre; (c) before the stone is lit: no pack member exists, none moves or hurts with Teo
## 2 m from each centre; (d) after the kindle: each pack wakes at <= its radius (12 m, 8 m in the lane) and not at
## 1.2x it; (e) a woken Pale within 20 m blocks can_rest(), one 22 m away does not; (f) clearing a pack sets
## pack_<id>, a reload keeps it down, rest() clears the flags and draws the packs in again. Prints PASS.
## art23 P1.6 (QA22-07): the packs come after the arena's third wave (Save flag downs_cleared), not at the kindle:
## (c2) after the kindle with the arena not done: 0 members; (d2) with an arena Pale alive a pack in range does not wake.
## art23 P1.1 (QA22-01): (g) a run home along x = 0 from the Belfry arrival (0, -53) to z 51 at run speed wakes >= 2
## packs (S1, then S2) with >= 20 m of road between the wake points, nothing in the arrival calm, no arena wave;
## every pack centre >= 20 m from the stone (a rest wakes nothing).
## Frame budget: ~3700 of check.sh's 4000 (the run home is ~16 s = 970 frames).
extends Node

var main: Node
var player: Player
var pro: Node
var fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		if is_instance_valid(player):
			player.iframes = 1.0 # Teo is not the subject here

func _load() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	player = main.get_node("Player") as Player
	pro = main.get_node("Prologue")
	await _frames(3)

func _members(id := "") -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("field_pack"):
		if is_instance_valid(e) and not (e as Node).is_queued_for_deletion() and (id == "" or str(e.get_meta("pack", "")) == id):
			if not (e as Enemy).health.is_dead():
				out.append(e)
	return out

func _posed_top(e: Enemy) -> float:
	var top := -99.0
	for m in e.body_root.find_children("*", "VisualInstance3D", true, false):
		var vi := m as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var b := vi.global_transform * vi.get_aabb()
		if b.size.length() > 6.0:
			continue
		top = maxf(top, b.end.y)
	var p := e.global_position
	return top - SaltgrassSet.height(p.x, p.z)

func _put(x: float, z: float) -> void:
	player.global_position = Vector3(x, 1.0, z)
	player.velocity = Vector3.ZERO

func _ready() -> void:
	Save.set_flag("saltgrass_lit", false)
	Save.set_flag("downs_cleared", false)
	# (a) + (b): the layout, as data
	var lay: Array = FieldPacks.layout()
	_check(lay.size() >= 3 and lay.size() <= 5, "(a) %d packs (3-5)" % lay.size())
	for pk in lay: # art23 P1.1: a rest at the stone wakes nothing
		var dst: float = (pk["c"] as Vector2).distance_to(SaltgrassSet.STONE_POS)
		_check(dst >= 20.0, "(g) pack %s centre %.1f m from the stone (>= 20)" % [pk["id"], dst])
	var tf: Array = SaltgrassSet.cover_layout()["tf"]
	var total := 0
	for pk in lay:
		var n: int = (pk["spots"] as Array).size()
		total += n
		var sm := (pk["kinds"] as Array).count("smudge")
		_check(n >= 2 and n <= 4 and n == (pk["kinds"] as Array).size(), "(a) pack %s has %d members (2-4)" % [pk["id"], n])
		_check(sm <= 1, "(a) pack %s has %d smudge (<= 1)" % [pk["id"], sm])
		var c: Vector2 = pk["c"]
		for sp in pk["spots"]:
			var p: Vector2 = sp
			var ok: bool = FieldPacks.spot_ok(p) and p.distance_to(c) <= 2.5
			ok = ok and SaltgrassSet.outside(p.x, p.y) == 0.0 and p.distance_to(SaltgrassSet.ARENA) >= 18.0
			ok = ok and p.distance_to(SaltgrassSet.STONE_POS) >= 6.0 and p.distance_to(Vector2(0, -53)) >= 15.0
			ok = ok and p.distance_to(Vector2(0, 4)) >= 15.0
			_check(ok, "(b) pack %s member at (%.1f, %.1f): walkable, >= 18 m arena, >= 6 m stone, >= 15 m arrivals, <= 2.5 m from centre" % [pk["id"], p.x, p.y])
		var near := 0
		for t in tf:
			var o: Vector3 = (t as Transform3D).origin
			if Vector2(o.x, o.z).distance_to(c) <= 2.5:
				near += 1
		_check(near <= 2, "(b) pack %s: %d long tufts within 2.5 m of the centre (<= 2)" % [pk["id"], near])
	await _load()
	var hp0: float = player.health.hp
	# (c) before the kindle: nothing there, nothing hurts
	for pk in lay:
		var c: Vector2 = pk["c"]
		_put(c.x + 2.0, c.y)
		await _frames(30)
	_check(_members().is_empty(), "(c) before saltgrass_lit: %d pack members (0)" % _members().size())
	player.iframes = 0.0
	await _frames(2)
	_check(player.health.hp == hp0, "(c) before saltgrass_lit: Teo's hp %.0f -> %.0f" % [hp0, player.health.hp])
	# (c2) art23 P1.6: the kindle alone draws nothing in (the arena's three waves come first)
	pro.done["waystone"] = true # no kindling dialogue in the way of the rest test
	_put(0, -2) # away from every pack and the arena (wakes at 13 m of (0, -26))
	pro._kindle_waystone(true)
	await _frames(20)
	_check(_members().is_empty(), "(c2) after the kindle, arena not done: %d pack members (0)" % _members().size())
	# (d) the arena's third wave is down (the wave_3 beat sets downs_cleared): packs drawn in; wake at <= the radius, not at 1.2x
	Save.set_flag("downs_cleared")
	await _frames(20)
	_check(_members().size() == total, "(d) after the arena's third wave: %d of %d members standing" % [_members().size(), total])
	var waiting := 0
	for e in _members():
		if (e as Enemy).dormant and not (e as Enemy).is_in_group("enemies"):
			waiting += 1
	_check(waiting == total, "(d) all %d wait (dormant, not in group enemies)" % waiting)
	await _frames(240) # past FieldPacks.ARRIVAL_CALM
	var fp: FieldPacks = pro.field_packs
	# (d2) art23 P1.6: while an arena Pale lives, a pack in range does not wake by proximity
	var ar: Arena = pro.arena
	ar.autostart = false
	pro.done["wave_1"] = true # no wave_1 dialogue box in the way of the rest test (e)
	ar.spawn_wave()
	for e in ar._enemies:
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED # parked where they spawned
	var w1c: Vector2 = lay[0]["c"]
	_put(w1c.x + 4.0, w1c.y)
	await _frames(20)
	_check(ar.alive_count() > 0 and not fp.state[lay[0]["id"]]["woken"], "(d2) arena Pale alive (%d): pack %s waits with Teo 4 m away" % [ar.alive_count(), lay[0]["id"]])
	for e in ar._enemies:
		if is_instance_valid(e):
			(e as Enemy).health.hurt(9999.0)
	await _frames(4)
	_check(ar.alive_count() == 0 and fp.state[lay[0]["id"]]["woken"], "(d2) arena wave down: pack %s wakes (woken %s)" % [lay[0]["id"], fp.state[lay[0]["id"]]["woken"]])
	_put(0, -2)
	for e in _members(lay[0]["id"]): # back to the waiting pose for (d)'s radius checks
		(e as Node).queue_free()
	await _frames(2)
	fp.state[lay[0]["id"]]["spawned"] = false
	fp._spawn(lay[0]["id"], 0.0)
	await _frames(70) # the arena's spawn puffs and burn-aways run out
	var approach := {"w1": Vector2(1, 0), "e1": Vector2(0, 1), "s1": Vector2(1, 0), "s2": Vector2(0, -1)}
	for pk in lay:
		var id: String = pk["id"]
		var c: Vector2 = pk["c"]
		var r: float = FieldPacks.wake_radius(pk["lane"])
		var dir: Vector2 = approach.get(id, Vector2(0, 1))
		var far: Vector2 = c + dir * r * 1.2
		_put(far.x, far.y)
		await _frames(20)
		_check(not fp.state[id]["woken"], "(d) pack %s still waits with Teo at %.1f m (1.2 x %.0f)" % [id, r * 1.2, r])
		var nearp: Vector2 = c + dir * r * 0.95
		_put(nearp.x, nearp.y)
		await _frames(6)
		_check(fp.state[id]["woken"], "(d) pack %s woke with Teo at %.1f m" % [id, r * 0.95])
		var fighting := 0
		for e in _members(id):
			if not (e as Enemy).dormant and (e as Node).is_in_group("enemies"):
				fighting += 1
		_check(fighting == _members(id).size(), "(d) pack %s: %d of %d fight (group enemies)" % [id, fighting, _members(id).size()])
		for e in _members(id):
			(e as Node).process_mode = Node.PROCESS_MODE_DISABLED # hold them where they are (no chase into the next test)
		if id != "e1":
			for e in _members(id):
				(e as Enemy).health.hurt(9999.0)
			await _frames(4)
			_check(Save.flag(FieldPacks.flag_name(id)), "(f) pack %s cleared -> flag %s" % [id, FieldPacks.flag_name(id)])
			var sd := get_tree().get_nodes_in_group("salt_drop").filter(func(n): return str(n.get_meta("pack", "")) == id)
			_check(sd.size() == 1, "(art26) pack %s cleared -> one stone-salt drop (%d)" % [id, sd.size()])
	# (e) rest with a woken pack 22 m away, then one of it 8 m away
	_put(0, -6)
	await _frames(30)
	_check(pro.can_rest(), "(e) can_rest() with pack e1 woken %.1f m away" % Vector2(20, -16).distance_to(Vector2(0, -6)))
	var m0 := _members("e1")[0] as Node3D
	m0.global_position = Vector3(8, 0.3, -6)
	await _frames(3)
	_check(not pro.can_rest(), "(e) can_rest() false with a woken Pale 8 m away")
	for e in _members("e1"):
		(e as Enemy).health.hurt(9999.0)
	await _frames(4)
	_check(Save.flag("pack_e1"), "(f) pack e1 cleared -> flag pack_e1")
	await _frames(60) # the burn-away runs out
	# (f) a reload keeps them down
	main.queue_free()
	await _frames(2)
	await _load()
	await _frames(30)
	_check(_members().is_empty(), "(f) reload: %d pack members up (0, all cleared)" % _members().size())
	_check(get_tree().get_nodes_in_group("salt_drop").is_empty(), "(art26) reload: no stone-salt drop left from before (%d)" % get_tree().get_nodes_in_group("salt_drop").size())
	_put(0, -6)
	pro.done["waystone"] = true
	await _frames(30)
	pro.rest()
	await _frames(10)
	var flags := 0
	for pk in lay:
		if Save.flag(FieldPacks.flag_name(pk["id"])):
			flags += 1
	_check(flags == 0, "(f) rest() cleared the pack flags (%d left)" % flags)
	_check(_members().size() == total, "(f) rest(): %d of %d members drawn in again" % [_members().size(), total])
	# (g) art23 P1.1: the run home from the Belfry arrival (a scene arrival: the calm starts again)
	main.queue_free()
	await _frames(2)
	FieldPacks.SENTINEL = false # art25 P3.3 (QA24-03): (g)/(h) measure the SHIPPED pose; the sentinel pose is case (h2) at the end
	await _load()
	await _frames(2)
	# art24 P0.1 (QA23-01): counted dissolve, not live members only (that is how the draw-in on every load passed two rounds)
	var dmax := 0.0
	for e in _members():
		dmax = maxf(dmax, float((e as Enemy).dissolve))
	_check(_members().size() == total and dmax <= 0.02, "(g) a load with downs_cleared stands every member at once: %d of %d at frame 5, max dissolve %.2f (<= 0.02)" % [_members().size(), total, dmax])
	await _frames(8)
	# (h) art24 P0.3: how tall each waiting Pale stands above its own ground (posed body: every visible mesh part)
	var low := 99.0
	var sent := 99.0
	var tops := []
	for e in _members():
		var top := _posed_top(e as Enemy)
		tops.append("%s%s %.2f" % [e.name, "*" if (e is ChalkHare and (e as ChalkHare).sentinel) else "", top])
		if e is ChalkHare and str(e.name).ends_with("_0"):
			sent = minf(sent, top)
		elif e is ChalkHare:
			low = minf(low, top)
	print("PACKTOPS shipped ", ", ".join(tops))
	_check(sent >= 1.15, "(h) shipped pose (SENTINEL off): every pack's member 0 (the look-out slot) tops >= 1.15 m above the ground (lowest %.2f)" % sent)
	_check(low >= 0.75, "(h) shipped pose: every other waiting hare tops >= 0.75 m (lowest %.2f)" % low)
	_check(_members().size() == total, "(g) arrival with the arena done: %d of %d members stand at once" % [_members().size(), total])
	var fp2: FieldPacks = pro.field_packs
	var ar2: Arena = pro.arena
	fp2._age = 0.0
	var z := -53.0
	var woke_at := {}
	var t := 0.0
	var calm_wake := false
	_put(0, z)
	while z < 51.0:
		await get_tree().physics_frame
		player.iframes = 1.0
		t += 1.0 / 60.0
		z += player.run_speed / 60.0
		_put(0, z)
		for id in fp2.state:
			if fp2.state[id]["woken"] and not woke_at.has(id):
				woke_at[id] = z
				if t < FieldPacks.ARRIVAL_CALM:
					calm_wake = true
				for e in _members(id): # a woken pack is parked (no chase), as in (d)
					(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var order := woke_at.keys()
	order.sort_custom(func(a, b): return woke_at[a] < woke_at[b])
	var desc := ", ".join(order.map(func(k): return "%s at z %.1f" % [k, woke_at[k]]))
	_check(order.size() >= 2, "(g) the run home wakes %d packs (>= 2): %s" % [order.size(), desc])
	_check(order.size() >= 2 and order[0] == "s1" and order[1] == "s2", "(g) S1 wakes first, then S2: %s" % desc)
	if order.size() >= 2:
		var gap: float = woke_at[order[1]] - woke_at[order[0]]
		_check(gap >= 20.0, "(g) %.1f m of road between the first two wake points (>= 20)" % gap)
	_check(not calm_wake, "(g) nothing wakes in the arrival calm (%.0f s)" % FieldPacks.ARRIVAL_CALM)
	_check(ar2.wave == 0 and ar2.alive_count() == 0, "(g) passing the arena after its third wave starts no wave (wave %d)" % ar2.wave)
	# (i) art24 P2.1 (QA23-03): the arena skipped, the Belfry reached: the packs stand at once on the next arrival
	main.queue_free()
	await _frames(2)
	Save.set_flag("downs_cleared", false)
	Save.set_flag("belfry_reached")
	await _load()
	await _frames(2)
	var d3 := 0.0
	for e in _members():
		d3 = maxf(d3, float((e as Enemy).dissolve))
	_check(FieldPacks.arena_done() and _members().size() == total and d3 <= 0.02 and not pro.arena.autostart, "(i) belfry_reached without downs_cleared: arena_done %s, %d of %d members stand (max dissolve %.2f), arena autostart %s" % [FieldPacks.arena_done(), _members().size(), total, d3, pro.arena.autostart])
	Save.set_flag("belfry_reached", false)
	# (h2) art24 P0.3, kept as its own named case (QA24-03): the sentinel pose (FieldPacks.SENTINEL, OFF in the game)
	main.queue_free()
	await _frames(2)
	Save.set_flag("downs_cleared")
	FieldPacks.SENTINEL = true
	await _load()
	await _frames(10)
	var sent2 := 99.0
	var ns := 0
	for e in _members():
		if e is ChalkHare and (e as ChalkHare).sentinel:
			ns += 1
			sent2 = minf(sent2, _posed_top(e as Enemy))
	FieldPacks.SENTINEL = false
	_check(ns >= 1 and sent2 >= 1.15, "(h2) sentinel pose (dev only, SENTINEL on): %d look-outs, lowest top %.2f m (>= 1.15)" % [ns, sent2])
	print("PASS" if fails.is_empty() else "FAIL (%d): %s" % [fails.size(), ", ".join(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)
