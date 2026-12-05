extends Node3D
# art18a (spec 18 PARALLEL A1) look check for the bell deck's pool of light: the same pose as dev/look_beat.gd's
# `lb_deck_fill.png` (Teo at (1.5, 1, -27) locked on the held Cantor, camera-side fill on), rendered once per variant
# of BelfrySet.DECK_* -> lsd_<tag>.png (tag "before" = pool off, full shadows = round 17). Ruler:
#   python3 /work/pale-atlas-ops/loop/iter_18/visual/deck_measure.py <out_dir>/lsd_<tag>.png
# Run (llvmpipe, through heavyq):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#     --resolution 1280x720 --fixed-fps 30 res://dev/look_stage_deck.tscn -- <out_dir>
var out_dir := "/tmp"
# tag, pool_hi, pool_lo, r_in, r_out, shadow_opacity[, stretch toward the sun DECK_POOL_ST (art19a)] (pool_hi < 0 = pool off)
var variants := [
	["before", -1.0, 1.0, 3.5, 8.0, 1.0],
	["v140_068_s100", 1.40, 0.68, 3.5, 8.0, 1.0],
	["v140_068_s045", 1.40, 0.68, 3.5, 8.0, 0.45],
	["v140_060_s045", 1.40, 0.60, 3.5, 8.0, 0.45],
	["v150_060_s045", 1.50, 0.60, 3.0, 7.5, 0.45],
	["v130_062_s060", 1.30, 0.62, 3.5, 8.0, 0.6],
	["v160_055_s045", 1.60, 0.55, 3.5, 8.0, 0.45],
	["v140_068_s030", 1.40, 0.68, 3.5, 8.0, 0.3],
]

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out_dir = args[0]
	if args.size() >= 2: # optional: a JSON list of variants in the same layout
		var v = JSON.parse_string(args[1])
		if v is Array:
			variants = v
	Save.path = "user://look_stage_deck_save.json"
	Save.delete()
	Save.data = Save._fresh()
	var scene: Node = load("res://scenes/belfry.tscn").instantiate()
	var bel = scene.get_node("Belfry")
	bel.spawn_enemies = false
	bel.travel_enabled = false
	add_child(scene)
	var player := scene.get_node("Player") as Player
	await _wait(3)
	bel._drain(true)
	bel.say("enter")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box:
		box.queue.clear()
		box._next()
	await _wait(20)
	player.global_position = Vector3(0, 1, -26)
	await _wait(3)
	var moth: ChoirMoth = bel.moth
	var w := 0
	while is_instance_valid(moth) and moth.hold and w < 300:
		await _wait(1)
		w += 1
	await _wait(20)
	player.global_position = Vector3(1.5, 1, -27.0)
	moth.hold = true
	await _wait(45)
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	var m := BelfrySet.deck_floor_mat
	for v in variants:
		BelfrySet.DECK_POOL_HI = float(v[1])
		BelfrySet.DECK_POOL_LO = float(v[2])
		BelfrySet.DECK_R_IN = float(v[3])
		BelfrySet.DECK_R_OUT = float(v[4])
		BelfrySet.DECK_POOL_ST = float(v[6]) if v.size() > 6 else 1.0 # art19a A1: stretch toward the sun (optional 7th value)
		BelfrySet.deck_pool_apply()
		if m and float(v[1]) < 0.0:
			m.set_shader_parameter("pool_k", 0.0)
		if sun:
			sun.shadow_opacity = float(v[5])
		await _wait(4)
		var im := get_viewport().get_texture().get_image()
		if im:
			im.save_png("%s/lsd_%s.png" % [out_dir, v[0]])
		print("LOOKDECK %s hi %.2f lo %.2f r %.1f-%.1f shadow %.2f st %.2f sun_opacity_now %.2f mat %s puddles %s" % [v[0], v[1], v[2], v[3], v[4], v[5], BelfrySet.DECK_POOL_ST, sun.shadow_opacity if sun else -1.0, m != null, BelfrySet.deck_puddle_mat != null])
	get_tree().quit()
