## Headless combat test (Phase 1 acceptance): loads the real main scene with the arena off, then checks
## light hit damages, 3-hit combo chains, heavy knocks back, dodge i-frames ignore a shot,
## a white glyph-shot is cut by the sword, a normal shot hurts, lock-on picks the enemy, ember shot damages.
extends Node

var fails := 0
var main: Node
var player: Player

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").autostart = false
	add_child(main)
	player = main.get_node("Player") as Player
	print("combat test start, player=", player)
	await wait(0.5)
	await run()
	print("PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func wait(sec: float) -> void:
	var t := 0.0
	var frames := 0
	while t < sec and frames < 2000:
		await get_tree().physics_frame
		frames += 1
		t += (1.0 / Engine.physics_ticks_per_second) * Engine.time_scale

func check(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func dummy(kind: String, dist := 1.6) -> Enemy:
	var e: Enemy = ChalkHare.new() if kind == "hare" else Smudge.new()
	e.max_hp = 400.0
	main.add_child(e)
	var p := player.global_position
	e.global_position = Vector3(p.x, 0.2, p.z) + player._facing() * dist
	e.set_physics_process(false) # stand still: we test the player, not the AI
	return e

func run() -> void:
	var hare := dummy("hare")
	await wait(0.1)
	player.press("light")
	await wait(0.45)
	check(hare.health.hp < 400.0, "light attack damages enemy (hp %.0f)" % hare.health.hp)
	check(player.combo_step == 1, "first light = combo step 1")

	# 3-hit combo through the input buffer
	await wait(0.6)
	var before := hare.health.hp
	player.press("light")
	await wait(0.25)
	player.press("light")
	await wait(0.3)
	player.press("light")
	var max_step := 0
	for i in 60:
		await get_tree().physics_frame
		max_step = maxi(max_step, player.combo_step)
	check(max_step == 3, "buffered presses chain a 3-hit combo (reached step %d)" % max_step)
	check(before - hare.health.hp >= 40.0, "combo dealt >= 40 (%.0f)" % (before - hare.health.hp))
	await wait(0.8)

	# heavy
	hare.global_position = Vector3(player.global_position.x, 0.2, player.global_position.z) + player._facing() * 1.6
	before = hare.health.hp
	player.press("heavy")
	await wait(0.65)
	check(before - hare.health.hp >= 30.0, "heavy deals >= 30 (%.0f)" % (before - hare.health.hp))
	await wait(0.6)
	hare.queue_free()
	await wait(0.1)

	# dodge i-frames: a dark shot spawned on the player during the dodge does nothing
	var hp0 := player.health.hp
	player.press("dodge")
	await wait(0.05)
	check(player.state == Player.State.DODGE, "dodge state entered")
	GlyphShot.spawn(main, player.global_position, Vector3(1, 0, 0), GlyphShot.WHITE if false else GlyphShot.DARK, 0.5)
	await wait(0.15)
	check(player.health.hp == hp0, "dodge i-frames ignore a dark shot")
	check(player.perfect_dodges == 1, "shot at dodge start counts as a perfect evade")
	await wait(1.4)

	# cutting a white shot
	var shot := GlyphShot.spawn(main, player.global_position + player._facing() * 1.5, -player._facing(), GlyphShot.WHITE, 0.05)
	await wait(0.05)
	player.press("light")
	await wait(0.4)
	check(not is_instance_valid(shot), "sword cuts a white glyph-shot")
	check(player.health.hp == hp0, "no damage while cutting")
	await wait(0.8)

	# a dark shot cannot be cut and hurts when not dodging
	player.iframes = 0.0
	var dark := GlyphShot.spawn(main, player.global_position + player._facing() * 3.0, -player._facing(), GlyphShot.DARK, 6.0)
	await wait(0.8)
	check(player.health.hp < hp0, "dark shot hurts (hp %.0f)" % player.health.hp)
	if is_instance_valid(dark):
		dark.queue_free()
	await wait(1.0)

	# lock-on + ember shot
	var smudge := dummy("smudge", 6.0)
	await wait(0.1)
	player.toggle_lock()
	check(player.lock_target == smudge, "lock-on picks the enemy")
	before = smudge.health.hp
	player.press("magic")
	await wait(1.0)
	check(smudge.health.hp < before, "ember shot damages locked enemy (%.0f)" % (before - smudge.health.hp))
	player.press("magic")
	check(player.ember_cd > 0.0, "ember shot has a cooldown")

	# waystone: becomes the respawn point and heals
	smudge.queue_free()
	player.lock_target = null
	var ws := get_tree().get_first_node_in_group("waystones") as Node3D
	player.global_position = ws.global_position + Vector3(0, -0.5, 2.0)
	var hp_before := player.health.hp
	await wait(1.0)
	check(player.health.hp > hp_before, "waystone heals (%.0f -> %.0f)" % [hp_before, player.health.hp])
	check(player.spawn_point.distance_to(ws.global_position) < 3.0, "waystone sets respawn point")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	check(box != null and box.is_busy() and box.current_speaker == "Mirela", "Mirela speaks at the waystone")
	check(main.get_node_or_null("Mirela") != null, "Mirela greybox placed")
