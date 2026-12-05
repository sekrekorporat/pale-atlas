## art22 P1 (spec 22 MAIN P1 acceptance): the field packs of the Saltgrass Downs (scripts/world/field_packs.gd).
## (a) 3-5 packs, 2-4 members, <= 1 smudge each; (b) every placement rule on every member start + <= 2 long saltgrass
## tufts within 2.5 m of a pack centre; (c) before the stone is lit: no pack member exists, none moves or hurts with Teo
## 2 m from each centre; (d) after the kindle: each pack wakes at <= its radius (12 m, 8 m in the lane) and not at
## 1.2x it; (e) a woken Pale within 20 m blocks can_rest(), one 22 m away does not; (f) clearing a pack sets
## pack_<id>, a reload keeps it down, rest() clears the flags and draws the packs in again. Prints PASS.
## Frame budget: ~2600 of check.sh's 4000.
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

func _put(x: float, z: float) -> void:
	player.global_position = Vector3(x, 1.0, z)
	player.velocity = Vector3.ZERO

func _ready() -> void:
	Save.set_flag("saltgrass_lit", false)
	# (a) + (b): the layout, as data
	var lay: Array = FieldPacks.layout()
	_check(lay.size() >= 3 and lay.size() <= 5, "(a) %d packs (3-5)" % lay.size())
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
	# (d) the kindle: packs drawn in; wake at <= the radius, not at 1.2x
	pro.done["waystone"] = true # no kindling dialogue in the way of the rest test
	_put(0, -2) # away from every pack and the arena (wakes at 13 m of (0, -26))
	pro._kindle_waystone(true)
	await _frames(20)
	_check(_members().size() == total, "(d) after the kindle: %d of %d members standing" % [_members().size(), total])
	var waiting := 0
	for e in _members():
		if (e as Enemy).dormant and not (e as Enemy).is_in_group("enemies"):
			waiting += 1
	_check(waiting == total, "(d) all %d wait (dormant, not in group enemies)" % waiting)
	await _frames(240) # past FieldPacks.ARRIVAL_CALM
	var fp: FieldPacks = pro.field_packs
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
	print("PASS" if fails.is_empty() else "FAIL (%d): %s" % [fails.size(), ", ".join(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)
