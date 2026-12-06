## check-frames: 20000
## art27 M1: the feel rig, part A — every attack x every enemy, measured through the player's own entry
## (`Player.press()`), on the real main scene (arena off), Teo on the fighting ground at (0, 1, -26).
## One fresh enemy per cell, its AI held (`Enemy.ai_hold` / the Cantor's `hold`) but its hit reaction live, hp 999,
## 1.6 m ahead (ember: 6 m). Prints `RIG hit ...` (15), `RIG chain ...` (3), `RIG kill ...` (1) and `RIG FINDING ...`
## lines, then part B (M3): `RIG move / dodge / window` for the hare's lunge, the Smudge's fan, the Cantor's fan and
## dive against a sideways roll k = 18..0 frames before the hit; PASSes when the matrix ran completely (the numbers are reported, not asserted, this round).
## `PA_FEEL_TAKE=T4` (env) measures a look take instead of the shipped defaults.
extends Node

const ATTACKS := ["light1", "light2", "finisher", "heavy", "ember"]
const ENEMIES := ["hare", "smudge", "cantor"]
const TABLE := {"light1": 10.0, "light2": 12.0, "finisher": 20.0, "heavy": 32.0, "ember": 8.0}
const SPOT := Vector3(0, 1, -26)
const MOVES := [["hare", "lunge"], ["smudge", "fan"], ["cantor", "fan"], ["cantor", "dive"]]
const ROLL_K := [18, 15, 12, 9, 6, 3, 0]

var main: Node
var player: Player
var enemy: Enemy
var hits := 0
var chains := 0
var kills := 0
var findings := 0
var moves := 0
var _hurt := 0
var _hurt_in_iframes := 0
var _iframes_at_hit := -1.0
var _dmg := 0.0
var _events := 0

func _frame() -> void:
	await get_tree().physics_frame

func _wait(n: int) -> void:
	for i in n:
		await _frame()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Save.path = "user://feel_rig_save.json"
	Fx.frame_clock = true
	var take := OS.get_environment("PA_FEEL_TAKE")
	if take != "":
		Fx.apply_feel(take)
	print("RIG take %s" % (take if take != "" else "shipped"))
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	player = main.get_node("Player") as Player
	player.health.damaged.connect(_on_teo_damaged)
	await _wait(2)
	for e in ENEMIES:
		for a in ATTACKS:
			await _cell(a, e)
	for e in ENEMIES:
		await _chain(e)
	await _kill()
	# part B (M3): every enemy move against a sideways roll (cut this round: the Smudge's ring + spiral, the Cantor's
	# bell ring + spiral — spec 27 M3's inner cut list)
	for mv in MOVES:
		await _move(mv[0], mv[1])
	Engine.time_scale = 1.0
	var ok := hits == 15 and chains == 3 and kills == 1 and moves == MOVES.size()
	print("RIG done hits %d chains %d kills %d moves %d findings %d" % [hits, chains, kills, moves, findings])
	print("PASS" if ok else "FAIL feel rig incomplete")
	get_tree().quit(0 if ok else 1)

func _finding(what: String) -> void:
	findings += 1
	print("RIG FINDING " + what)

## Teo back on the spot, idle, unlocked, facing -z; the old enemy gone.
func _reset() -> void:
	if is_instance_valid(enemy):
		enemy.queue_free()
	enemy = null
	if is_instance_valid(player.lock_target):
		player.toggle_lock()
	Engine.time_scale = 1.0
	for i in 120:
		await _frame()
		player.iframes = 1.0
		if player.state == Player.State.MOVE and Engine.time_scale >= 1.0 and i > 20:
			break
	player.global_position = SPOT
	player.velocity = Vector3.ZERO
	player.body.rotation.y = PI
	player.health.hp = player.health.max_hp
	player.combo_step = 0
	player.combo_timer = 0.0
	await _wait(10)

func _spawn(kind: String, dist: float, hp := 999.0) -> Enemy:
	var e: Enemy
	match kind:
		"hare":
			e = ChalkHare.new()
		"smudge":
			e = Smudge.new()
		_:
			var m := ChoirMoth.new()
			m.hold = true
			e = m
	e.max_hp = hp
	e.ai_hold = true
	main.add_child(e)
	var p := player.global_position + player._facing() * dist
	var y := SaltgrassSet.height(p.x, p.z)
	e.global_position = Vector3(p.x, y + (0.5 if kind == "cantor" else 0.3), p.z)
	e.velocity = Vector3.ZERO
	if e is ChoirMoth:
		(e as ChoirMoth).center = e.global_position
	e.health.damaged.connect(_on_damaged)
	enemy = e
	await _wait(20)
	if kind == "hare":
		(e as ChalkHare).state = ChalkHare.CHASE # a hit interrupts a chasing hare into RECOVER (held there by ai_hold)
	player.toggle_lock()
	await _wait(10)
	if e is ChoirMoth:
		(e as ChoirMoth).stun() # his window: the hit counts (as the lantern opens it in the fight)
	await _wait(2)
	return e

func _on_damaged(amount: float, _source: Node) -> void:
	_dmg += amount
	_events += 1

func _chest(e: Enemy) -> Vector3:
	return e.global_position + Vector3(0, 1.2 if e is ChoirMoth else 0.7, 0)

func _tilt(e: Enemy) -> float:
	var up := Basis.from_euler(e.body_root.rotation).y
	return rad_to_deg(acos(clampf(up.normalized().dot(Vector3.UP), -1.0, 1.0)))

func _at_rest(e: Enemy) -> bool:
	var s := e.body_root.scale
	return absf(s.x - 1.0) <= 0.02 and absf(s.y - 1.0) <= 0.02 and absf(s.z - 1.0) <= 0.02 and _tilt(e) <= 1.0

func _press(attack: String) -> void:
	match attack:
		"light1":
			player.combo_step = 0
			player.combo_timer = 0.0
			player.press("light")
		"light2":
			player.combo_step = 1
			player.combo_timer = 0.45
			player.press("light")
		"finisher":
			player.combo_step = 2
			player.combo_timer = 0.45
			player.press("light")
		"heavy":
			player.press("heavy")
		"ember":
			player.ember_cd = 0.0
			player.press("magic")

func _cell(attack: String, kind: String) -> void:
	await _reset()
	var e := await _spawn(kind, 6.0 if attack == "ember" else 1.6)
	var chest := _chest(e)
	_dmg = 0.0
	_events = 0
	_press(attack)
	var contact_f := -1
	var blade_f := -1
	var best := 1e9
	var swinging := attack != "ember"
	var stop_f := 0
	var start := Vector3.ZERO
	var push := 0.0
	var lean := 0.0
	var react_f := -1
	var recover_f := -1
	var dmg_first := 0.0
	var events_1s := 0
	var stopped: Array[int] = [] # frames run at time_scale < 1 (the hit-stop slows the swing's animation too)
	for f in range(1, 151):
		await _frame()
		player.iframes = 1.0
		if not is_instance_valid(e):
			break
		if swinging and f <= 60:
			var tip: Vector3 = player.sword.global_transform * Vector3(0, 0, Wickblade.TIP)
			var d := tip.distance_to(chest)
			if player.state == Player.State.ATTACK and d < best:
				best = d
				blade_f = f
		if contact_f < 0 and _events > 0:
			contact_f = f
			dmg_first = _dmg
			start = Vector3(e.global_position.x, 0, e.global_position.z)
		if f <= 60:
			events_1s = _events
		if contact_f < 0:
			continue
		var since := f - contact_f
		if Engine.time_scale < 1.0:
			stop_f += 1
			stopped.append(f)
		if since <= 30:
			push = maxf(push, Vector3(e.global_position.x, 0, e.global_position.z).distance_to(start))
			lean = maxf(lean, _tilt(e))
		if not _at_rest(e):
			react_f = -1
		elif react_f < 0:
			react_f = since
		if recover_f < 0:
			if e is ChalkHare and (e as ChalkHare).state != ChalkHare.RECOVER and since > 0:
				recover_f = since
			elif e is Smudge and e.stagger <= 0.0 and since > 0:
				recover_f = since
		if since >= 90 and react_f >= 0 and (recover_f >= 0 or e is ChoirMoth):
			break
	hits += 1
	var sync := "-" if not swinging or contact_f < 0 or blade_f < 0 else str(contact_f - blade_f)
	print("RIG hit %s %s contact_f %s blade_f %s sync_f %s dmg %s events %d stop_ms %d push_m %.2f lean_deg %.1f react_s %s recover_s %s" % [
		attack, kind, str(contact_f) if contact_f >= 0 else "-", str(blade_f) if swinging and blade_f >= 0 else "-", sync,
		("%.0f" % dmg_first) if contact_f >= 0 else "-", events_1s, roundi(stop_f * 16.7), push, lean,
		("%.2f" % (react_f / 60.0)) if react_f >= 0 else "-",
		"-" if e is ChoirMoth else (("%.2f" % (recover_f / 60.0)) if recover_f >= 0 else "-")])
	if events_1s != 1:
		_finding("%s on %s: %d damage events from one press (want 1)" % [attack, kind, events_1s])
	if sync != "-" and absi(int(sync)) > 3:
		var in_stop := stopped.filter(func(x): return x > contact_f and x <= blade_f).size()
		_finding("%s on %s: sync_f %s (damage %s the blade tip's nearest frame by more than 3 physics frames; %d of those frames are hit-stop)" % [attack, kind, sync, "before" if int(sync) < 0 else "after", in_stop])
	if contact_f >= 0 and not is_equal_approx(dmg_first, TABLE[attack]):
		var why := " (the Cantor's window CAP %s may cut it)" % str(ChoirMoth.CAP) if kind == "cantor" else ""
		_finding("%s on %s: dmg %.0f, table %.0f%s" % [attack, kind, dmg_first, TABLE[attack], why])
	if contact_f < 0:
		_finding("%s on %s: no contact within 150 frames" % [attack, kind])

## A player mashing: light pressed again 0.15 s (9 frames) after each contact, three presses.
func _chain(kind: String) -> void:
	await _reset()
	var e := await _spawn(kind, 1.6)
	_dmg = 0.0
	_events = 0
	player.combo_step = 0
	player.combo_timer = 0.0
	player.press("light")
	var pressed := 1
	var seen := 0
	var next := -1
	var first_f := -1
	var last_f := -1
	for f in range(1, 241):
		await _frame()
		player.iframes = 1.0
		if not is_instance_valid(e):
			break
		if _events > seen:
			seen = _events
			if first_f < 0:
				first_f = f
			last_f = f
			if pressed < 3:
				next = f + 9
		if f == next and pressed < 3:
			player.press("light")
			pressed += 1
			next = -1
		if pressed >= 3 and last_f >= 0 and f > last_f + 60:
			break
	chains += 1
	var landed := mini(_events, 3)
	print("RIG chain %s landed %d/3 total_dmg %.0f first_to_last_ms %d" % [kind, landed, _dmg, roundi(maxi(0, last_f - first_f) * 16.7) if first_f >= 0 else 0])
	if landed < 3:
		_finding("chain on %s landed %d/3 (presses %d)" % [kind, landed, pressed])

func _kill() -> void:
	await _reset()
	var e := await _spawn("hare", 1.6, 10.0)
	_events = 0
	_press("light1")
	var kill_f := -1
	var stop_f := 0
	var gone_f := -1
	for f in range(1, 301):
		await _frame()
		player.iframes = 1.0
		if kill_f < 0 and _events > 0:
			kill_f = f
		if kill_f >= 0 and Engine.time_scale < 1.0:
			stop_f += 1
		if kill_f >= 0 and not is_instance_valid(e):
			gone_f = f
			break
	kills += 1
	print("RIG kill hare light1 stop_ms %d dissolve_s %s" % [roundi(stop_f * 16.7), ("%.2f" % ((gone_f - kill_f) / 60.0)) if gone_f >= 0 else "-"])
	enemy = null

# ---------------------------------------------------------------- part B (M3): enemy moves vs a roll
func _on_teo_damaged(_amount: float, _source: Node) -> void:
	_hurt += 1
	if _iframes_at_hit < 0.0:
		_iframes_at_hit = player.iframes
	if player.iframes > 0.0:
		_hurt_in_iframes += 1

## One run of a move: k < 0 = Teo stands; else he rolls sideways k frames before `reach_ref`.
func _move_run(kind: String, mv: String, k: int, reach_ref: int) -> Dictionary:
	await _reset()
	var e: Enemy
	match kind:
		"hare":
			e = ChalkHare.new()
		"smudge":
			e = Smudge.new()
		_:
			var m := ChoirMoth.new()
			m.center = Vector3(SPOT.x, SaltgrassSet.height(SPOT.x, SPOT.z), SPOT.z)
			m.dive_cd = 99.0
			m.beat = 9.0
			e = m
	e.max_hp = 999.0
	e.ai_hold = true
	main.add_child(e)
	var dist := 2.4 if kind == "hare" else (5.0 if kind == "smudge" else 7.0)
	var p := player.global_position + player._facing() * dist
	var y := SaltgrassSet.height(p.x, p.z)
	e.global_position = Vector3(p.x, y + (3.2 if kind == "cantor" else 0.3), p.z)
	enemy = e
	if kind == "smudge":
		(e as Smudge).cooldown = 99.0
	await _wait(15)
	player.toggle_lock()
	await _wait(10)
	player.iframes = 0.0
	player.health.hp = player.health.max_hp
	_hurt = 0
	_hurt_in_iframes = 0
	_iframes_at_hit = -1.0
	var shots0 := get_tree().get_nodes_in_group("glyph_shots").size()
	var perfect0: int = player.perfect_dodges
	# the move starts on frame 0
	e.ai_hold = false
	match mv:
		"lunge":
			(e as ChalkHare).state = ChalkHare.CHASE
		"fan":
			if e is Smudge:
				(e as Smudge).pattern = 0
				(e as Smudge).cooldown = 0.8
			else:
				(e as ChoirMoth).beat = ChoirMoth.FAN_TELL + 0.3
		"dive":
			(e as ChoirMoth)._start_dive()
	var r := {"tell": -1, "fire": -1, "reach": -1, "events": 0, "hurt": 0, "perfect": 0, "ifl": -1.0, "through": 0, "side": 0.0}
	var roll_f := reach_ref - k if k >= 0 else -1
	var to_e := Vector3.FORWARD
	for f in range(1, 151):
		if f == roll_f:
			to_e = e.global_position - player.global_position
			to_e.y = 0.0
			Input.action_press("move_left")
			player.press("dodge")
		await _frame()
		if f == roll_f + 2:
			Input.action_release("move_left")
			r["side"] = absf(player.dodge_dir.dot(to_e.normalized()))
		if not is_instance_valid(e):
			break
		var told := e.tell_amount() >= 0.5
		if e is ChalkHare:
			told = told or (e as ChalkHare).lane.visible
		elif e is Smudge:
			told = told or (e as Smudge).warn_ring.visible
		if r["tell"] < 0 and told:
			r["tell"] = f
		if r["fire"] < 0:
			if e is ChalkHare and (e as ChalkHare).state == ChalkHare.LUNGE:
				r["fire"] = f
			elif mv == "dive" and (e as ChoirMoth).dive <= 0.9:
				r["fire"] = f
			elif mv == "fan" and get_tree().get_nodes_in_group("glyph_shots").size() > shots0:
				r["fire"] = f
		if r["reach"] < 0 and _hurt > 0:
			r["reach"] = f
		if r["fire"] >= 0 and f > r["fire"] + 90:
			break
		if mv == "fan" and r["fire"] >= 0:
			e.ai_hold = true # one fan only
	Input.action_release("move_left")
	r["events"] = _hurt
	r["hurt"] = 1 if _hurt > 0 else 0
	r["perfect"] = 1 if player.perfect_dodges > perfect0 else 0
	r["through"] = _hurt_in_iframes
	r["ifl"] = _iframes_at_hit
	return r

func _move(kind: String, mv: String) -> void:
	var st := await _move_run(kind, mv, -1, -1)
	var fstr := func(x): return str(x) if x >= 0 else "-"
	print("RIG move %s %s tell_f %s fire_f %s reach_f %s dmg %s events %d" % [kind, mv, fstr.call(st["tell"]), fstr.call(st["fire"]), fstr.call(st["reach"]), "%.0f" % (player.health.max_hp - player.health.hp), st["events"]])
	if st["tell"] < 0 or (st["fire"] >= 0 and st["tell"] >= st["fire"]):
		_finding("%s %s: no tell before fire_f (tell_f %s, fire_f %s)" % [kind, mv, fstr.call(st["tell"]), fstr.call(st["fire"])])
	if mv in ["lunge", "dive"] and st["events"] > 1:
		_finding("%s %s: %d damage events from one single-hit move" % [kind, mv, st["events"]])
	var safe: Array[int] = []
	var through := 0
	if st["reach"] < 0:
		_finding("%s %s: never reached a standing Teo (no roll runs)" % [kind, mv])
		moves += 1
		return
	for k in ROLL_K:
		var r := await _move_run(kind, mv, k, st["reach"])
		print("RIG dodge %s %s k %d hurt %d perfect %d iframes_left %s side_dot %.2f" % [kind, mv, k, r["hurt"], r["perfect"], ("%.2f" % r["ifl"]) if r["hurt"] == 1 else "-", r["side"]])
		through += r["through"]
		if r["hurt"] == 0:
			safe.append(k)
		if r["side"] > 0.5:
			_finding("%s %s k %d: the roll was not sideways (|dodge_dir . to_enemy| %.2f)" % [kind, mv, k, r["side"]])
	var width := 0
	if safe.size() > 0:
		width = roundi((safe.max() - safe.min() + 3) * 16.7)
	print("RIG window %s %s first_k %s last_k %s width_ms %d through_iframes %d" % [kind, mv, str(safe.max()) if safe.size() else "-", str(safe.min()) if safe.size() else "-", width, through])
	if through > 0:
		_finding("%s %s: %d damage events through the roll's i-frames" % [kind, mv, through])
	if width < 100:
		_finding("%s %s: roll window %d ms (< 6 physics frames)" % [kind, mv, width])
	moves += 1
