## Thistlecombe hub (SPEC S1, docs/STORY.md "Village"): timber houses around a dry well on a chalk hill, washing
## lines, Mirela's map shop, a fence on the west road that fades into white (the Pale). The set itself is built by
## scripts/world/thistlecombe_set.gd (art05); this script owns the people, the talk and the quests.
## NPCs (group "npcs"): Mirela (hands over the lantern, starts the main quest), Oona the well-keeper (boat-bell side
## quest), two children playing "Pale tag" (one can't remember the word "river"). Talk with F / pad A within 2.6 m.
## Quest log (top right) reads Save flags. The west road (x < -30) leads to Saltgrass Downs (main.tscn) once Teo has
## the lantern; before that Teo turns back with a line.
extends Node3D

signal talked(npc: String)
signal exit_requested(target: String)

const TALK_RANGE := 2.6
const EXIT_X := -30.0
## Tests set this false so reaching the west road only emits exit_requested.
var travel_enabled := true

const NPCS := {
	"Mirela": {"pos": Vector3(6, 0, -7), "color": Color(0.45, 0.32, 0.22)},
	"Oona": {"pos": Vector3(2.2, 0, 2.2), "color": Color(0.35, 0.4, 0.5)},
	# art20 P2 (own call): from (-6, 0, 5), seen only from the south view, to the open square between the well and
	# Mirela's shop, so the north view has its third person now that the walker is cut (spec 20 cut order).
	"Children": {"pos": Vector3(1.0, 0, -6.0), "color": Color(0.6, 0.5, 0.35)},
}

## Who stands at each talk spot: [cast name (Npc.CAST), offset from the spot, facing in degrees (0 = +Z, south)].
## Mirela waits in front of her shop looking down the square; Oona by the well; the children face each other.
const PEOPLE := {
	"Mirela": [["Mirela", Vector3.ZERO, -40.0]],
	"Oona": [["Oona", Vector3.ZERO, 45.0]],
	"Children": [["Pip", Vector3(0, 0, 0), 80.0], ["Wren", Vector3(1.0, 0, 0.15), -95.0]],
}

## art20 P2 (spec 20 "Thistlecombe by day"): townsfolk, each with ONE job and one bark line. Not in group "npcs"
## (that is the quest cast: minimap dots, slice count); they are in npcs/people/tags so F-talk and name tags work.
## [cast name, position, facing in degrees (0 = +Z, south), name tag height]. The walker was cut (spec cut order).
const FOLK := {
	"Hobb": ["Hobb", Vector3(11.76, 0, 5.92), -155.0, 2.0],      # keeper behind stand 1, hands on hips (art24a), head to Teo
	"Sefa": ["Sefa", Vector3(-5.46, 0, -2.3), 20.0, 1.45],        # sitter on the bench under the village tree
	"Ilse": ["Ilse", Vector3(7.6, 0, 12.2), -155.0, 1.95],        # washer at the south washing line, street side of it (art26a A0.2: from z 13.4 the sheets hid her head from the street)
	"Dunn": ["Dunn", Vector3(-13.8, 0, 5.93), -170.0, 2.05],      # second keeper, behind stand 3, facing the west road
	# art26a A0.2: Garrow stepped 1.5 m out from the south fence onto the road's trodden edge (z 2.4 -> 0.9): from the
	# street and from his own front the fence and the verge grass hid him below the chest (QA / LEAD 25 pp_folk_garrow).
	"Garrow": ["Garrow", Vector3(-19.5, 0, 0.9), -90.0, 2.1],     # gate watcher by the west gate, facing the road
}
## The gate watcher's own line when Teo comes back from the Belfry (once, Save flag "garrow_hello").
const GATE_LINE := ["Garrow", "Back through the gate, then. The road missed your boots."]
var gate_lines := 0

## Lines are ours (STORY.md voice): Mirela dry and rude, gentle only with paper; Oona tired and kind; kids playful.
const TALK := {
	"Mirela": [
		["Mirela", "Courier. Wipe your boots, this floor is older than your family."],
		["Mirela", "Here. Your mother's lantern. It's been in my drawer for eight years. It's sulking."],
		["Mirela", "A waystone holds its piece of the map. When its lamp dies, the hill around it goes white."],
		["Teo", "It's cold."],
		["Mirela", "So is the Saltgrass waystone, and the Downs are going white with it. West gate, past the fence. Light it and come back with your eyebrows."],
		["Mirela", "And Teo. If the map goes white where you're standing, keep walking. Don't wait for it to finish."],
	],
	"Mirela_again": [
		["Mirela", "West gate. The waystone won't walk to you."],
	],
	"Oona": [
		["Oona", "Out past the west gate, are you? If your road ever runs down to the marsh, keep an ear open for me."],
		["Oona", "Tamsin's boat bell. Brass, green at the lip, a crack shaped like a heron. The marsh took it with him."],
		["Oona", "I don't need it back. I'd just like to know it's still ringing somewhere."],
	],
	"Oona_again": [
		["Oona", "A heron-shaped crack. You'll know it."],
	],
	"Children": [
		["Pip", "You're blank! You're blank, you can't talk!"],
		["Wren", "...I'm not blank. I'm thinking. What's the word. The long water. The one that goes."],
		["Teo", "A river?"],
		["Wren", "No. That's not it. That's a funny word."],
	],
	"Children_again": [
		["Pip", "Wren's blank again. She's rubbish at this game."],
	],
	# art20 P2: townsfolk barks (one line each, said every time)
	"Hobb": [["Hobb", "Onions, string, candle ends. Nothing worth carrying over a hill."]],
	"Sefa": [["Sefa", "Sit if you like. The tree doesn't charge, and neither do I."]],
	"Ilse": [["Ilse", "If it rains on these sheets, I'm blaming that tower."]],
	"Dunn": [["Dunn", "Rope by the arm, oil by the cup. Mind the barrel, it bites."]],
	"Garrow": [["Garrow", "I watch the road. The road mostly watches back."]],
	# art19 P1h (spec 19): after the Belfry
	"Oona_again_done": [
		["Oona", "The tower's been quiet since you came back through the gate. First night I've heard the frogs over it."],
	],
	"Children_again_done": [
		["Pip", "You went in the tower in the water! Wren says the bell fell down. Did it fall down?"],
	],
	# art14 (B2c): Mirela's "_again" follows the quest (she kept sending Teo to the west gate after the stone was lit)
	"Mirela_again_lit": [
		["Mirela", "The hill's back on my map. Now the Belfry. Try not to drown in it."],
	],
	"Mirela_again_done": [
		["Mirela", "Quiet, I'm inking. You did well. Don't make me say it twice."],
	],
}

## art14 (B2c, owner directive 4-5): on the second and later talk people say where to go, in words with landmarks
## (Automata's help NPC: "Where should I go now?"; Replicant's companion repeats the goal). Keyed by the objective id
## from Wayfinder.target_for("hub", flags); "done" = no objective left. Each in their own voice (STORY.md).
const ASK_WHERE := "Where should I go?"
const ASK_WAYSTONE := "What is a waystone?"
const ASK_BYE := "Never mind."
const WHERE := {
	"Mirela": {
		"mirela": [["Mirela", "You're in it. This is the shop. The door under the map sign, up the square from the well."]],
		"west_gate": [
			["Mirela", "Out the west gate, past the washing lines. Follow the cart track over the Downs."],
			["Mirela", "Stone pillar, dead lamp on top. That's the waystone. You can't miss it unless you try."],
		],
		"belfry_gate": [
			["Mirela", "West gate again, then the north road past your waystone."],
			["Mirela", "The Belfry is the tower standing in the water. Mind the stairs. They're older than I am."],
		],
		"done": [["Mirela", "Nowhere, for once. Sit down before you fall down."]],
	},
	"Oona": {
		"mirela": [["Oona", "Mirela's first, love. Up the square from the well, the door under the map sign."]],
		"west_gate": [
			["Oona", "Out the west gate, past my washing. Keep to the cart track over the Downs."],
			["Oona", "There's a stone pillar with a dead lamp on top. That's the waystone."],
		],
		"belfry_gate": [
			["Oona", "West gate, then the north road, past the stone you lit."],
			["Oona", "The Belfry's the tower standing in the water. Come back dry if you can."],
		],
		"done": [["Oona", "Home, love. You've walked enough for one week."]],
	},
	"Children": {
		"mirela": [
			["Pip", "The map lady! Up from the well. The door with the map sign."],
			["Wren", "She's grumpy. Wipe your boots."],
		],
		"west_gate": [
			["Pip", "West gate! Past the washing lines, then aaall the way along the cart track."],
			["Wren", "To the stone with the dead lamp on top. We're not allowed past the fence."],
		],
		"belfry_gate": [
			["Wren", "West gate, then north. Past the stone, to the tower in the water."],
			["Pip", "Bring us back a bell rope!"],
		],
		"done": [["Pip", "You're it! ...No, you look tired. You're not it."]],
	},
}
const WAYSTONE_ANSWER := [
	["Mirela", "It holds its piece of the map. While its lamp burns, the hill around it stays drawn."],
	["Mirela", "Rest at a lit one and it remembers your road. Mends you, too. Better than I would."],
]

var player: Player
var npcs := {}
## npc spot name -> its NameTag (the next person to talk to gets the ember dot, NameTag.set_marked)
var tags := {}
## npc spot name -> Array[Npc] (empty when the greybox fallback is used)
var people := {}
var prompt: Label
var quest_log: Label
var _box_ref: DialogueBox
var _exit_warned := false

func _ready() -> void:
	set_meta("music_cue", "hub")
	_perf_on = Arena._qa_flag("hub") or Arena._qa_flag("perf")
	_build_world()
	for n in NPCS:
		_make_npc(n, NPCS[n]["pos"], NPCS[n]["color"])
	for n in FOLK:
		_make_folk(n)
	_build_ui()
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player") as Player
	if is_inside_tree() and get_tree().current_scene == get_parent():
		Save.enter_area(Save.HUB)
	if player and str(Save.flag("arrive_from", "")) == "belfry":
		# art19 P1h: back from the Belfry = in at the west gate (the gate he left by), facing into the village (+x),
		# the camera behind him. Real game: home is entered at the gate you left by (replicant GUIDE §1 @ 1:36:30).
		player.global_position = WEST_GATE_ARRIVAL
		player.velocity = Vector3.ZERO
		player.body.rotation.y = PI * 0.5
		player.cam_yaw.rotation.y = -PI * 0.5
		Save.set_flag("arrive_from", "")
		if Arena._qa_flag("wayout"):
			print("QA wayout: hub")
		if not Save.flag("garrow_hello") and people.has("Garrow"):
			Save.set_flag("garrow_hello")
			gate_lines += 1
			DialogueBox.say(get_tree(), [GATE_LINE])
	_area_card("Thistlecombe")

# ---------- world ----------
func _mat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = 1.0
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _build_world() -> void:
	# Art pass iteration 5 ("World A"): the whole set (ground, houses, well, stalls, fences, trees, grass, sky and
	# light) is built by scripts/world/thistlecombe_set.gd from the CC0 kit. Same footprint as the old greybox.
	ThistlecombeSet.build(self)
	var info := get_node_or_null("../HUD/Info") as Label
	if info: # dark text was for the old white sky
		info.add_theme_color_override("font_color", Color(0.97, 0.95, 0.9))
		info.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.1))
		info.add_theme_constant_override("outline_size", 5)

func _make_npc(npc_name: String, pos: Vector3, c: Color) -> void:
	var n := Node3D.new()
	n.name = npc_name
	n.position = pos
	n.add_to_group("npcs")
	n.set_meta("npc", npc_name)
	add_child(n)
	# People (art pass, iteration 3): rigged humans from scripts/actors/npc.gd. `people[name]` = the Npc nodes.
	var cast: Array = PEOPLE.get(npc_name, [])
	var built: Array[Npc] = []
	for entry in cast:
		if Npc.has(entry[0]):
			var h := Npc.create(entry[0])
			n.add_child(h)
			h.place(entry[1], deg_to_rad(entry[2]))
			built.append(h)
	people[npc_name] = built
	if built.is_empty(): # greybox fallback when the character files are missing
		var count := 2 if npc_name == "Children" else 1
		for k in count:
			var body := CSGCylinder3D.new()
			body.radius = 0.32 if count == 1 else 0.24
			body.height = 1.7 if count == 1 else 1.1
			body.position = Vector3(k * 0.9, body.height / 2.0, 0)
			body.use_collision = true
			body.material = _mat(c.lightened(k * 0.15))
			n.add_child(body)
	var tag := NameTag.make(npc_name, 2.05 if npc_name != "Children" else 1.6)
	tag.position.x = 0.45 if npc_name == "Children" else 0.0
	n.add_child(tag)
	tags[npc_name] = tag
	npcs[npc_name] = n

## art20 P2: one townsperson at their job (see FOLK).
func _make_folk(folk_name: String) -> void:
	var e: Array = FOLK[folk_name]
	if not Npc.has(e[0]):
		return
	var n := Node3D.new()
	n.name = folk_name
	n.position = e[1]
	n.add_to_group("townsfolk")
	n.set_meta("npc", folk_name)
	add_child(n)
	var h := Npc.create(e[0])
	n.add_child(h)
	h.place(Vector3.ZERO, deg_to_rad(e[2]))
	var built: Array[Npc] = [h]
	people[folk_name] = built
	var tag := NameTag.make(folk_name, e[3])
	n.add_child(tag)
	tags[folk_name] = tag
	npcs[folk_name] = n

# ---------- UI ----------
func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 4
	add_child(ui)
	prompt = Label.new()
	# Bottom centre, same place as in the Belfry: it used to sit across Teo's legs.
	prompt.position = Vector2(0, 600)
	prompt.size = Vector2(1280, 40)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9))
	prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	prompt.add_theme_constant_override("outline_size", 6)
	prompt.visible = false
	ui.add_child(prompt)
	# art13 (wayfinding): the visible quest box moved into hud.gd so the Downs and the Belfry show it too; this label
	# stays as a hidden mirror of the same lines (tests read hub.quest_log).
	quest_log = Label.new()
	quest_log.name = "QuestLogMirror"
	quest_log.visible = false
	ui.add_child(quest_log)
	_refresh_log()

## art15 P3: small lower-right corner card (AreaCard), same as the Downs and the Belfry.
func _area_card(text: String) -> void:
	AreaCard.show(self, text)

## Quest log lines: they live in Wayfinder.quest_lines() since art13 (the HUD shows them on every scene); kept here
## as a wrapper for older callers (belfry_test).
static func quest_lines() -> PackedStringArray:
	return Wayfinder.quest_lines()

func _refresh_log() -> void:
	if quest_log:
		quest_log.text = "\n".join(quest_lines())

# ---------- talking ----------
func nearest_npc() -> String:
	if player == null:
		return ""
	var best := ""
	var bd := TALK_RANGE
	for n in npcs:
		var d: float = (npcs[n] as Node3D).global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = n
	return best

func talk(npc_name: String) -> void:
	var key := npc_name
	var seen := "talked_" + npc_name.to_lower()
	var again: bool = bool(Save.flag(seen)) and TALK.has(npc_name + "_again")
	if again:
		key = again_key(npc_name)
	var lines := talk_lines(npc_name, key)
	if baton_line_due(npc_name):
		Save.set_flag("baton_seen") # art25a A1.3: told once
	var box := DialogueBox.say(get_tree(), lines)
	if again and WHERE.has(npc_name):
		var opts := PackedStringArray([ASK_WHERE])
		if npc_name == "Mirela":
			opts.append(ASK_WAYSTONE)
		opts.append(ASK_BYE)
		var speaker: String = lines[lines.size() - 1][0]
		DialogueBox.ask(get_tree(), speaker, opts)
		box.chosen.connect(func(i: int): _answer(npc_name, opts[i]), CONNECT_ONE_SHOT)
	_turn_teo_to(npc_name)
	Save.set_flag(seen)
	match npc_name:
		"Mirela":
			Save.set_flag("has_lantern")
		"Oona":
			Save.set_flag("bell_quest")
	_refresh_log()
	talked.emit(npc_name)

## art25a A1.3 (spec 25, shared contract with MAIN's P0): after the chapter, if Teo carried the Cantor's baton out of
## the Belfry (flag "cantor_baton", set by belfry.gd when he picks it up), Mirela says ONE line about it before her
## usual ones, once (flag "baton_seen"). Never set (baton left in the shaft, or an old save): nothing changes.
const BATON_LINE := ["Mirela", "You carried his baton out. ...Keep it off my maps."]

static func baton_line_due(npc_name: String) -> bool:
	return npc_name == "Mirela" and bool(Save.flag("chapter1_done")) and bool(Save.flag("cantor_baton")) \
		and not bool(Save.flag("baton_seen"))

## The lines a talk opens with: TALK[key], with Mirela's baton line in front when it is due.
static func talk_lines(npc_name: String, key: String) -> Array:
	var lines: Array = TALK[key]
	if baton_line_due(npc_name):
		return [BATON_LINE] + lines
	return lines

## The "_again" lines for the quest state (art14 B2c).
static func again_key(npc_name: String) -> String:
	if npc_name == "Mirela" and Save.flag("saltgrass_lit"):
		return "Mirela_again_done" if Save.flag("chapter1_done") else "Mirela_again_lit"
	if (npc_name == "Oona" or npc_name == "Children") and Save.flag("chapter1_done"):
		return npc_name + "_again_done" # art19 P1h: one closing line each after the Belfry
	return npc_name + "_again"

const WEST_GATE_ARRIVAL := Vector3(-27, 1, 0)

## The objective id people talk about: Wayfinder.target_for("hub", …)["id"], or "done" when nothing is left.
static func where_id() -> String:
	var t := Wayfinder.target_for("hub", {
		"has_lantern": bool(Save.flag("has_lantern")),
		"saltgrass_lit": bool(Save.flag("saltgrass_lit")),
		"chapter1_done": bool(Save.flag("chapter1_done")),
	})
	var id: String = t.get("id", "done")
	if id == "north_road":
		id = "belfry_gate"
	return id

## The lines a person answers a choice with ([] = "Never mind.": nothing is said).
static func answer_lines(npc_name: String, choice: String) -> Array:
	if choice == ASK_WAYSTONE:
		return WAYSTONE_ANSWER
	if choice == ASK_WHERE and WHERE.has(npc_name):
		var by: Dictionary = WHERE[npc_name]
		return by.get(where_id(), by["done"])
	return []

func _answer(npc_name: String, choice: String) -> void:
	var lines := answer_lines(npc_name, choice)
	if not lines.is_empty() and is_inside_tree():
		DialogueBox.say(get_tree(), lines)

## Teo turns to whoever he is talking to (they turn to him on their own, see Npc).
func _turn_teo_to(npc_name: String) -> void:
	if player == null or player.state != Player.State.MOVE:
		return
	var at: Vector3 = (npcs[npc_name] as Node3D).global_position
	var folk: Array = people.get(npc_name, [])
	if folk.size() > 1:
		at = ((folk[0] as Node3D).global_position + (folk[1] as Node3D).global_position) * 0.5
	var d := at - player.global_position
	if Vector2(d.x, d.z).length() < 0.2:
		return
	var cur: float = player.body.rotation.y
	create_tween().tween_property(player.body, "rotation:y", cur + angle_difference(cur, atan2(d.x, d.z)), 0.25)

func _dialogue_busy() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.panel.visible

## QA12-09: the dialogue box sees F first and closes on it, so the same press reached talk() with the box already shut
## and Mirela started her "_again" line at once (the box never closed while F was pressed). A talk only starts once the
## box has been shut for 0.25 s.
var _box_shut_t := 1.0 # seconds (game time) since the dialogue box was last open

func _talk_blocked() -> bool:
	return _dialogue_busy() or _box_shut_t < 0.25

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _talk_blocked():
		var n := nearest_npc()
		if n != "":
			talk(n)
			get_viewport().set_input_as_handled()

var _perf_t := 0.0
var _perf_on := false

func _process(_delta: float) -> void:
	if _perf_on: # ?qa=hub: frame cost in the console every 4 s (read by tools/shot_web.py: lines with "Godot")
		_perf_t += _delta
		if _perf_t > 4.0:
			_perf_t = 0.0
			print("Godot perf hub: %d fps, %d draw calls, %d k tris" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
	if player == null:
		return
	_box_shut_t = 0.0 if _dialogue_busy() else _box_shut_t + _delta
	if tags.has("Mirela"): # ember dot over the person whose talk is the next step (only Mirela in chapter 1)
		(tags["Mirela"] as NameTag).set_marked(not Save.flag("has_lantern"))
	var n := nearest_npc()
	prompt.visible = n != "" and not _dialogue_busy()
	prompt.text = "[F]  talk to %s" % n
	if player.global_position.x < EXIT_X:
		if Save.flag("has_lantern"):
			exit_requested.emit(Save.FIELD)
			if travel_enabled:
				set_process(false)
				Save.travel(Save.FIELD)
		else:
			player.global_position.x = EXIT_X + 1.5
			if not _exit_warned:
				_exit_warned = true
				DialogueBox.say(get_tree(), [["Teo", "Not without a light. Mirela's shop first."]])
