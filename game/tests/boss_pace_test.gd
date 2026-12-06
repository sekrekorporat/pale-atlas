## check-frames: 54000
## art13 (spec 13 P1 = QA12-02 / QA11-05 / QA12-03): the Cantor fight lasts 60–120 s and every phase is seen.
## Two bots fight him in the real Belfry with the player's own inputs (`Player.press`, the Demo autoload's stick helpers),
## no cheats, no extra damage, no keep-alive:
## - HONEST: ember to stun, then light, light, heavy; jumps the bell rings; rolls out of telegraphed dives.
## - LIGHT-ONLY: the same but only the light attack.
## Each fight is timed from start_boss() to his death. Checks: honest 60–130 s (spec 14 P3b: was 120) with >= 3 stuns, >= 4 rings,
## >= 3 phase-3 dive landings, each phase >= 15 s; light-only 60–150 s; no damage to Teo while the intro line is open.
## art19b (QA18-03, spec 19 B1): one start position was noise (a 0.2 m shift moved Teo's end hp by up to 14), so the
## honest bot fights from three start offsets (x 0, -0.3, +0.3 m) and the MEDIAN of Teo's end hp (a death counts as 0)
## must be >= 20; the light-only run prints its deaths and allows at most 1.
## (check.sh reads the "check-frames" line above: this test runs longer than the default 4000 frames.)
extends Node

var fails: Array[String] = []
const DT := 1.0 / 60.0

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Fx.frame_clock = true # art24 P-1: game-time gates on physics frames (repeatable lines)
	Save.path = "user://boss_pace_test_save.json"
	var hps: Array[float] = []
	for dx in [0.0, -0.3, 0.3]:
		var honest: Dictionary = await fight("honest", dx)
		var tag := "honest dx %+.1f" % dx
		_report(tag, honest)
		check("%s: boss dead" % tag, honest["dead"])
		check("%s: fight lasts 60–130 s (%.1f s)" % [tag, honest["secs"]], honest["secs"] >= 60.0 and honest["secs"] <= 130.0)
		check("%s: >= 3 stuns (%d), >= 4 rings (%d), >= 3 dive landings (%d)" % [tag, honest["stuns"], honest["rings"], honest["dives"]], honest["stuns"] >= 3 and honest["rings"] >= 4 and honest["dives"] >= 3)
		check("%s: each phase >= 15 s (%.1f / %.1f / %.1f)" % [tag, honest["p1"], honest["p2"], honest["p3"]], honest["p1"] >= 15.0 and honest["p2"] >= 15.0 and honest["p3"] >= 15.0)
		check("%s: the phase-2 beat played once (%d)" % [tag, honest["beats"]], honest["beats"] == 1)
		check("%s: no damage to Teo while the intro line is open (%.0f)" % [tag, honest["intro_dmg"]], honest["intro_dmg"] == 0.0)
		check("%s: refused hits seen ('guarded')" % tag, honest["guarded"] > 0)
		hps.append(0.0 if honest["deaths"] > 0 else float(honest["teo_hp"]))
	var sorted_hp := hps.duplicate()
	sorted_hp.sort()
	check("honest: median end hp >= 20 over 3 starts (%.0f / %.0f / %.0f, a death = 0)" % [hps[0], hps[1], hps[2]], sorted_hp[1] >= 20.0)
	var light: Dictionary = await fight("light", 0.0)
	_report("light-only", light)
	check("light-only: boss dead", light["dead"])
	check("light-only: fight lasts 60–150 s (%.1f s)" % light["secs"], light["secs"] >= 60.0 and light["secs"] <= 150.0)
	check("light-only: at most 1 death (%d)" % light["deaths"], light["deaths"] <= 1)
	Save.delete()
	if fails.is_empty():
		print("PASS boss_pace_test")
	else:
		print("FAILED: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)

func _report(name: String, r: Dictionary) -> void:
	print("BOSSPACE %s: %.1f s (phase 1 %.1f, phase 2 %.1f, phase 3 %.1f) stuns %d rings %d dives %d guarded %d | Teo %.0f hp, %d deaths, intro dmg %.0f" % [name, r["secs"], r["p1"], r["p2"], r["p3"], r["stuns"], r["rings"], r["dives"], r["guarded"], r["teo_hp"], r["deaths"], r["intro_dmg"]])

func fight(mode: String, dx := 0.0) -> Dictionary:
	Save.delete()
	Save.data = Save._fresh()
	Save.data["flags"] = {"has_lantern": true, "intro_seen": true, "saltgrass_lit": true}
	seed(13)
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	var bel := scene.get_node("Belfry")
	bel.spawn_enemies = false
	bel.travel_enabled = false
	add_child(scene)
	var player := scene.get_node("Player") as Player
	Demo.player = player
	await frames(3)
	bel._drain(true)
	await frames(2)
	var deaths := [0]
	player.died.connect(func(): deaths[0] += 1)
	# the entrance + drain lines play out first, like in real play (the boss line comes on its own)
	var wq := 0.0
	while bel._dialogue_busy() and wq < 30.0:
		await get_tree().physics_frame
		wq += DT
	# walk up the stairs into the chamber: the boss wakes
	player.global_position = Vector3(dx, 1, -24)
	await frames(2)
	var w := 0.0
	while not bel.boss_started and w < 8.0:
		Demo.steer(Vector3(0, 0, -1))
		await get_tree().physics_frame
		w += DT
	Demo.stop()
	var moth: ChoirMoth = bel.moth
	var r := {"dead": false, "secs": 0.0, "p1": 0.0, "p2": 0.0, "p3": 0.0, "stuns": 0, "rings": 0, "dives": 0, "guarded": 0, "teo_hp": 0.0, "deaths": 0, "intro_dmg": 0.0}
	if not is_instance_valid(moth):
		print("BOSSPACE %s: the boss never woke" % mode)
		scene.queue_free()
		await frames(2)
		return r
	var hp_start: float = player.health.hp
	var t := 0.0
	var ph_start := [0.0, 0.0, -1.0, -1.0]
	var atk := 0.0
	var n := 0
	var ember_cd := 0.0
	var dodged_dive := false
	var jump_cd := 0.0
	var dodge_cd := 0.0
	var was_open := false
	var dead_t := -1.0
	var next_log := 0.0
	var max_t := 200.0
	while t < max_t:
		if t >= next_log:
			next_log += 5.0
			print("[%s %5.1f] ph %d boss %.0f stun %.1f win %s | Teo %.0f st %d cam %s dlg %s ts %.2f lock %s" % [mode, t, moth.phase, moth.health.hp, moth.stunned, str(moth.is_window_open()), player.health.hp, player.state, player.camera_mode_name(), str(bel._dialogue_busy()), Engine.time_scale, str(player.get("input_locked"))])
		var dlg: bool = bel._dialogue_busy()
		if dlg and t < 6.0:
			r["intro_dmg"] = hp_start - player.health.hp
		if moth.phase >= 2 and ph_start[2] < 0.0:
			ph_start[2] = t
		if moth.phase >= 3 and ph_start[3] < 0.0:
			ph_start[3] = t
		if moth.health.is_dead():
			dead_t = t
			break
		# the intro line reads itself out (a player reading it); Teo stands still while the Cantor holds too.
		# art14 P3b: his phase-2 line is spoken DURING the fight (real games: lines over the fight, not a pause), so
		# once he moves again Teo fights on with the box still open.
		if dlg and moth.hold:
			Demo.stop()
			await get_tree().physics_frame
			t += DT
			continue
		var wo: bool = moth.is_window_open()
		if wo != was_open:
			was_open = wo
			var tt := moth.global_position - player.global_position
			print("  [%s %5.1f] window %s ph %d boss %.0f d(%.1f, %.1f, %.1f) Teo st %d hp %.0f" % [mode, t, "OPEN" if wo else "shut", moth.phase, moth.health.hp, tt.x, tt.y, tt.z, player.state, player.health.hp])
		atk -= DT
		ember_cd -= DT
		dodge_cd -= DT
		jump_cd -= DT
		var to := moth.global_position - player.global_position
		var flat := Vector3(to.x, 0, to.z)
		if moth.dive <= 0.0:
			dodged_dive = false
		# honest defence: roll through a dark glyph about to land, cut a white one
		var threat := _glyph_threat(player)
		if threat == GlyphShot.DARK and dodge_cd <= 0.0:
			dodge_cd = 0.9
			var side := flat.cross(Vector3.UP)
			Demo.steer(side if side.length() > 0.1 else Vector3.RIGHT)
			player.press("dodge")
			await get_tree().physics_frame
			t += DT
			continue
		elif threat == GlyphShot.WHITE and atk <= 0.0:
			player.press("light")
			atk = 0.3
		match moth.phase:
			1:
				if not is_instance_valid(player.lock_target):
					player.toggle_lock()
				if moth.is_stunned():
					if flat.length() > 1.9:
						Demo.steer(flat)
					else:
						Demo.steer(flat, 0.3)
						if atk <= 0.0:
							n += 1
							player.press("light" if mode == "light" else ("heavy" if n % 3 == 0 else "light"))
							atk = 0.34
				else:
					# keep a few metres off, flare the lantern, roll out of a dive once it swoops
					if moth.dive > 0.0 and moth.dive < 0.95 and not dodged_dive and flat.length() < 6.0:
						dodged_dive = true
						Demo.steer(flat.cross(Vector3.UP))
						player.press("dodge")
					elif flat.length() > 6.0:
						Demo.steer(flat)
					elif flat.length() < 3.5:
						Demo.steer(-flat)
					else:
						Demo.stop()
					if ember_cd <= 0.0:
						ember_cd = 0.7
						player.press("magic")
			2:
				var fl := player.global_position - moth.center
				fl.y = 0.0
				var d := fl.length()
				var wave_near := false
				for wv in moth.waves:
					var gap: float = d - float(wv["r"])
					if gap > -0.2 and gap < 1.5:
						wave_near = true
						if gap > 0.3 and player.is_on_floor():
							player.press("jump")
				if flat.length() > 1.7:
					Demo.steer(flat)
				else:
					Demo.steer(flat, 0.2)
					if atk <= 0.0 and not wave_near:
						n += 1
						player.press("light" if mode == "light" else ("heavy" if n % 3 == 0 else "light"))
						atk = 0.3
			_:
				# art16: the dive's 0.6 s telegraph is the cue (as for a player watching it). He swoops from where he
				# hangs to where Teo stood (`_dive_target`) and hits within 1.8 m, so Teo steps 2.2 m past that point,
				# away from him, and waits; pinned by the rubble or a wall, he rolls through under him just before the
				# swoop instead (one contact check per dive, refused during the roll's i-frames).
				if moth.dive > 0.0 and absf(to.x) < 5.0 and not dodged_dive:
					var tx: float = moth._dive_target.x
					var hx: float = moth.global_position.x - tx
					var away := -signf(hx) if absf(hx) > 0.1 else (-signf(to.x) if absf(to.x) > 0.1 else 1.0)
					var gap: float = (player.global_position.x - tx) * away
					if _lane_room(player.global_position.x - bel.LANE.x, away) + maxf(gap, 0.0) < 2.4:
						if player.state == Player.State.DODGE:
							dodged_dive = true
						elif moth.dive < 1.0:
							Demo.steer(Vector3(-away, 0, 0))
							player.press("dodge")
						else:
							Demo.stop()
					elif gap < 2.2:
						Demo.steer(Vector3(away, 0, 0))
					else:
						Demo.stop()
				elif moth.dive > 0.0:
					# rolled through: come back toward the landing point, but stay out of his reach until he is down
					var back: float = moth._dive_target.x - player.global_position.x
					if dodged_dive and player.state != Player.State.DODGE and absf(back) > 2.2:
						Demo.steer(Vector3(signf(back), 0, 0))
					else:
						Demo.stop()
				elif absf(to.x) > 1.9:
					# art16: 1.9, not 1.4: landed on the lane he is a 1.2 m sphere at Teo's height, so Teo stops ~1.6 m
					# from his centre and a 1.4 m bot never swung (light reach 2.1 m, +0.4 in the hit test)
					Demo.steer(Vector3(to.x, 0, 0))
				else:
					Demo.stop()
					if to.y < 2.2 and atk <= 0.0:
						n += 1
						player.press("light" if mode == "light" else ("heavy" if n % 3 == 0 else "light"))
						atk = 0.3
				if ember_cd <= 0.0:
					ember_cd = 1.2
					player.press("magic")
				if jump_cd <= 0.0 and moth.waves.size() > 0:
					jump_cd = 1.0
					player.press("jump")
		await get_tree().physics_frame
		t += DT
	Demo.stop()
	r["dead"] = dead_t >= 0.0
	r["secs"] = dead_t if dead_t >= 0.0 else t
	r["p1"] = (ph_start[2] if ph_start[2] >= 0.0 else r["secs"])
	r["p2"] = ((ph_start[3] if ph_start[3] >= 0.0 else r["secs"]) - ph_start[2]) if ph_start[2] >= 0.0 else 0.0
	r["p3"] = (r["secs"] - ph_start[3]) if ph_start[3] >= 0.0 else 0.0
	r["stuns"] = moth.stuns
	r["rings"] = moth.rings
	r["dives"] = moth.dives_landed
	r["guarded"] = moth.guarded
	r["teo_hp"] = player.health.hp
	r["deaths"] = deaths[0]
	r["beats"] = bel.phase_beats
	scene.queue_free()
	await frames(3)
	return r

## The nearest glyph shot that will reach Teo within ~0.35 s: its kind, or -1.
func _glyph_threat(player: Player) -> int:
	var best := -1
	var best_t := 0.35
	for g in get_tree().get_nodes_in_group("glyph_shots"):
		var gs := g as Node3D
		if gs == null or not is_instance_valid(gs):
			continue
		var v: Vector3 = gs.get("velocity") if gs.get("velocity") != null else Vector3.ZERO
		var rel := player.global_position + Vector3(0, 0.3, 0) - gs.global_position
		var sp := v.length()
		if sp < 0.1:
			continue
		var along := rel.dot(v / sp)
		if along <= 0.0:
			continue
		var miss := (rel - v / sp * along).length()
		var tt := along / sp
		if miss < 0.9 and tt < best_t:
			best_t = tt
			best = int(gs.get("kind"))
	return best

## art16: free lane in front of Teo (x along the shaft lane, dir +-1) up to the rubble steps (x +-4.75..7.25, belfry.gd
## LANE boxes) or the end walls (+-15), minus his half-width.
func _lane_room(x: float, dir: float) -> float:
	var best := 99.0
	for e in [-15.0, -7.25, -4.75, 4.75, 7.25, 15.0]:
		var d: float = (float(e) - x) * dir
		if d > 0.05:
			best = minf(best, d)
	return best - 0.4
