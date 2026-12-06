## art26 P3.2 band_test (QA 25 probe qa25_band, made a test): the area band vs the minimap on entering the Downs (first visit with the intro lines, and
## a later visit), sampled every 3 frames for 15 s: card alpha (AreaCard root modulate), minimap alpha, hide reason.
extends Node

var fails: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func scene_path() -> String:
	var cs := get_tree().current_scene
	return cs.scene_file_path if cs else "<none>"

func card_alpha() -> float:
	var best := 0.0
	for n in get_tree().root.find_children("AreaCard", "CanvasLayer", true, false):
		if n.visible and n.get_child_count() > 0:
			var r := n.get_child(0) as CanvasItem
			if r:
				best = maxf(best, r.modulate.a)
	return best

func run(label: String, flags: Array) -> void:
	Save.delete()
	Save.data = Save._fresh()
	for f in flags:
		Save.data["flags"][f] = true
	Save.travel(Save.FIELD)
	var w := 0
	while scene_path() != Save.FIELD and w < 600:
		await frames(1)
		w += 1
	var both := 0
	var first_both := -1.0
	var mm_on_before_card := -1.0
	var card_first := -1.0
	var last := ""
	var rises := 0
	var was_on := false
	for i in 300:
		await frames(3)
		var t := (i + 1) * 0.05
		var hud := get_tree().get_first_node_in_group("hud")
		var mm: CanvasItem = null
		var reason := "?"
		if hud and hud.get("wayfinder") != null:
			var wf = hud.wayfinder
			mm = wf.minimap
			reason = wf.hide_reason()
		var ma: float = mm.modulate.a if mm and mm.visible else 0.0
		var ca := card_alpha()
		if ca > 0.02 and card_first < 0.0:
			card_first = t
		if ma > 0.02 and card_first < 0.0 and mm_on_before_card < 0.0:
			mm_on_before_card = t
		if ma > 0.02 and not was_on:
			rises += 1
		was_on = ma > 0.02
		if ca > 0.02 and ma > 0.02:
			both += 1
			if first_both < 0.0:
				first_both = t
		var s := "mm %.2f card %.2f (%s)" % [ma, ca, reason]
		var key := "%d%d%s" % [int(ma > 0.02), int(ca > 0.02), reason]
		if key != last:
			print("BAND %s t %.2f %s" % [label, t, s])
			last = key
	check(both == 0, "%s visit: 0 samples with band and minimap both > 0.02 (%d, first %.2f s)" % [label, both, first_both])
	check(rises == 1, "%s visit: the minimap fades in exactly once (%d)" % [label, rises])
	print("BAND %s summary: card first %.2f s, minimap on before the card at %.2f s, samples with BOTH > 0.02: %d (first %.2f s)" % [label, card_first, mm_on_before_card, both, first_both])

func _ready() -> void:
	var dummy := Node.new()
	get_tree().root.add_child.call_deferred(dummy)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().current_scene = dummy
	Save.path = "user://band_test_save.json"
	await run("first", ["has_lantern", "mirela_joined"])
	await run("later", ["has_lantern", "mirela_joined", "intro_seen", "saltgrass_lit", "downs_cleared", "belfry_reached"])
	Save.delete()
	Save.path = "user://pale_atlas_save.json"
	print("PASS band_test" if fails.is_empty() else "FAIL band_test: %d" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)
