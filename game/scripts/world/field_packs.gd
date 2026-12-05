## art22 P1 (spec 22 MAIN P1, NieR gap 4.1b): small fights out in the open on the Saltgrass Downs.
## Real game: Automata City Ruins free roam (automata_full/GUIDE.md §1 @ 0:42:30-0:49:00, §9): small groups of
## machines stand VISIBLE in the open, idle, and come at you when you get close; no ring, no wave counter.
## Replicant: small groups (3-6) in the field. Ours: 4 packs of 2-4 Pale, waiting in their idle pose.
##  - Before the waystone is lit there are no packs (the Downs are blank paper; Mirela's "walk on past the stone and
##    they'll wake for you" is the arena's). At the kindle each pack is drawn in (the dissolve run backwards) as the
##    colour ring reaches it.
##  - A pack wakes when Teo comes within WAKE_R (WAKE_R_LANE in the 8-m south lane) of its centre, or when one of it
##    is hit: the arena's spawn puff over each member, then they fight as the arena's Pale do (the round-21 wind-up
##    sound plays on the first tell, through Sfx). Nothing wakes in the first ARRIVAL_CALM s after a scene arrival.
##  - A cleared pack stays down (Save flag "pack_<id>") until Teo rests at the waystone: rest() clears the flags and
##    the packs are drawn in again (the waystone is the "respawn" point, as the real games' save points are).
## Added by prologue.gd _ready() after SaltgrassSet.build. Tests: tests/field_packs_test.
class_name FieldPacks
extends Node3D

const WAKE_R := 12.0
const WAKE_R_LANE := 8.0
const ARRIVAL_CALM := 4.0
const SPREAD := 2.2 # every member within this of its pack centre (spec: <= 2.5 m)
## Hub arrival = main.tscn Player start; the Belfry arrival = Prologue.NORTH_ROAD_ARRIVAL.
const HUB_ARRIVAL := Vector2(0, 4)
const NORTH_ARRIVAL := Vector2(0, -53)
## The packs. "c" = centre (x, z); "face" = where they look (the road they watch); "lane" = in the 8-m lane.
## W1 / E1 are fights you choose (seen from the stone); S1 watches the trodden line to the south gate; S2 stands in
## the south lane on the walk home (spec 22 packs_plan.png; S1 moved from (-8, 14), 12.8 m from the hub arrival, then
## to (-16, 20): at (-12, 17) 19 long tufts stood within 2.5 m and hid the pack; W1 from (-18, -12), 43 tufts, to (-25, 2),
## the nearest open patch west of the stone that keeps 15 m from the hub arrival).
const PACKS := [
	{"id": "w1", "c": Vector2(-25, 2), "hares": 3, "smudges": 0, "face": Vector2(0, -3), "lane": false},
	{"id": "e1", "c": Vector2(20, -16), "hares": 2, "smudges": 1, "face": Vector2(0, -16), "lane": false},
	{"id": "s1", "c": Vector2(-16, 20), "hares": 3, "smudges": 0, "face": Vector2(0, 15), "lane": false},
	{"id": "s2", "c": Vector2(0, 42), "hares": 3, "smudges": 0, "face": Vector2(0, 30), "lane": true},
]

var player: Node3D
var _age := 0.0
## id -> {"members": Array[Enemy], "woken": bool, "spawned": bool}
var state := {}
var _lit_seen := false

## The member start points of every pack, as data (the test checks them here; deterministic).
static func layout() -> Array:
	var out := []
	for i in PACKS.size():
		var pk: Dictionary = PACKS[i]
		var c: Vector2 = pk["c"]
		var n: int = int(pk["hares"]) + int(pk["smudges"])
		var spots: Array[Vector2] = []
		var rng := RandomNumberGenerator.new()
		rng.seed = 2200 + i * 17
		var tries := 0
		while spots.size() < n and tries < 400:
			tries += 1
			var a := rng.randf() * TAU
			var r := 0.0 if spots.is_empty() else rng.randf_range(1.1, SPREAD)
			var p := c + Vector2(cos(a), sin(a)) * r
			var ok := true
			for q in spots:
				if q.distance_to(p) < 1.2:
					ok = false
			if ok and spot_ok(p):
				spots.append(p)
		var kinds: Array[String] = []
		for k in n:
			kinds.append("smudge" if k >= int(pk["hares"]) else "hare")
		out.append({"id": pk["id"], "c": c, "spots": spots, "kinds": kinds, "face": pk["face"], "lane": pk["lane"]})
	return out

## The spec's placement rules for one member start point (spec 22 P1 step 1).
static func spot_ok(p: Vector2) -> bool:
	if SaltgrassSet.outside(p.x, p.y) > 0.0:
		return false
	if p.distance_to(SaltgrassSet.ARENA) < 18.0 or p.distance_to(SaltgrassSet.STONE_POS) < 6.0:
		return false
	if p.distance_to(NORTH_ARRIVAL) < 15.0 or p.distance_to(HUB_ARRIVAL) < 15.0:
		return false
	return SaltgrassSet.ground_at(p.x, p.y).x <= 0.25 # not on paving (chapel, stone)

static func flag_name(id: String) -> String:
	return "pack_" + id

static func wake_radius(lane: bool) -> float:
	return WAKE_R_LANE if lane else WAKE_R

func _ready() -> void:
	name = "FieldPacks"
	for pk in layout():
		state[pk["id"]] = {"members": [], "woken": false, "spawned": false, "pk": pk}
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player") as Node3D
	if Save.flag("saltgrass_lit"):
		_lit_seen = true
		spawn_all(false)

## Draw in every pack that is not cleared and not up yet. `drawn` = the dissolve run backwards as the kindle's colour
## ring reaches the pack; false = already standing (a loaded game, a scene arrival).
func spawn_all(drawn := true) -> void:
	var stone := Vector3(SaltgrassSet.STONE_POS.x, 0, SaltgrassSet.STONE_POS.y)
	for id in state:
		var st: Dictionary = state[id]
		if st["spawned"] or Save.flag(flag_name(id)):
			continue
		var pk: Dictionary = st["pk"]
		var c: Vector2 = pk["c"]
		var delay: float = (0.6 + Vector3(c.x, 0, c.y).distance_to(stone) * 0.05) if drawn else 0.0
		_spawn(id, delay)

func _spawn(id: String, delay: float) -> void:
	var st: Dictionary = state[id]
	st["spawned"] = true
	st["woken"] = false
	st["members"] = []
	var pk: Dictionary = st["pk"]
	var face: Vector2 = pk["face"]
	var host := get_parent()
	for k in (pk["spots"] as Array).size():
		var sp: Vector2 = pk["spots"][k]
		var e: Enemy = Smudge.new() if pk["kinds"][k] == "smudge" else ChalkHare.new()
		e.dormant = true
		e.name = "Pack_%s_%d" % [id, k]
		host.add_child(e)
		e.global_position = Vector3(sp.x, SaltgrassSet.height(sp.x, sp.y) + 0.3, sp.y)
		var d := Vector2(face.x - sp.x, face.y - sp.y)
		if d.length() > 0.01:
			e.body_root.rotation.y = atan2(d.x, d.y)
		e.add_to_group("field_pack")
		e.set_meta("pack", id)
		e.woke.connect(_on_member_woke.bind(id))
		e.defeated.connect(_on_member_defeated.bind(id))
		(st["members"] as Array).append(e)
		if delay > 0.0:
			e.set_dissolve(1.0)
			var t := e.create_tween()
			t.tween_interval(delay + k * 0.12)
			t.tween_method(e.set_dissolve, 1.0, 0.0, 0.8)

func _process(delta: float) -> void:
	_age += delta
	if not _lit_seen and Save.flag("saltgrass_lit"):
		_lit_seen = true
		spawn_all(true)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
		return
	if _age < ARRIVAL_CALM:
		return
	var pp := Vector2(player.global_position.x, player.global_position.z)
	for id in state:
		var st: Dictionary = state[id]
		if not st["spawned"] or st["woken"]:
			continue
		var pk: Dictionary = st["pk"]
		if pp.distance_to(pk["c"]) <= wake_radius(pk["lane"]):
			wake_pack(id)

## Wake every member of a pack: the arena's spawn puff over each, then they fight as the arena's Pale do.
func wake_pack(id: String) -> void:
	var st: Dictionary = state.get(id, {})
	if st.is_empty() or st["woken"]:
		return
	if _age < ARRIVAL_CALM and not _hit_woke:
		return
	st["woken"] = true
	for e in st["members"]:
		if is_instance_valid(e) and not (e as Enemy).health.is_dead():
			Fx.puff(get_parent(), (e as Node3D).global_position + Vector3(0, 0.5, 0), Color(0.95, 0.95, 0.9), 1.2, 0.4)
			(e as Enemy).wake()
	print("FieldPacks: %s woke at %.1f s" % [id, _age])

var _hit_woke := false

func _on_member_woke(_e: Enemy, id: String) -> void:
	# a member woke by itself (a hit): the whole pack wakes with it, arrival calm or not
	_hit_woke = true
	wake_pack(id)
	_hit_woke = false

func _on_member_defeated(_e: Enemy, id: String) -> void:
	var st: Dictionary = state[id]
	for m in st["members"]:
		if is_instance_valid(m) and m != _e and not (m as Enemy).health.is_dead():
			return
	Save.set_flag(flag_name(id))
	st["spawned"] = false
	print("FieldPacks: %s cleared" % id)

## The waystone rest (Prologue.rest): every cleared pack comes back, drawn in where it stood.
func reset_cleared() -> void:
	for id in state:
		if Save.flag(flag_name(id)):
			Save.set_flag(flag_name(id), false)
	spawn_all(true)

## Woken Pale of the packs within `r` m of `at` (for Prologue._enemies_up).
func woken_near(at: Vector3, r: float) -> bool:
	for id in state:
		for e in state[id]["members"]:
			if is_instance_valid(e) and not (e as Enemy).dormant and not (e as Enemy).health.is_dead():
				if (e as Node3D).global_position.distance_to(at) <= r:
					return true
	return false

func alive_members() -> Array:
	var out := []
	for id in state:
		for e in state[id]["members"]:
			if is_instance_valid(e) and not (e as Enemy).health.is_dead():
				out.append(e)
	return out
