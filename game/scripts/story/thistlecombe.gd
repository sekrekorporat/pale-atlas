## Thistlecombe hub (SPEC S1, docs/STORY.md "Village"). Greybox built in code: a ring of flint cottages around a dry
## well on a chalk hill, washing lines, Mirela's map shop, a fence on the west edge that fades into white (the Pale).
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
	"Children": {"pos": Vector3(-6, 0, 5), "color": Color(0.6, 0.5, 0.35)},
}

## Who stands at each talk spot: [cast name (Npc.CAST), offset from the spot, facing in degrees (0 = +Z, south)].
## Mirela waits in front of her shop looking down the square; Oona by the well; the children face each other.
const PEOPLE := {
	"Mirela": [["Mirela", Vector3.ZERO, -40.0]],
	"Oona": [["Oona", Vector3.ZERO, 45.0]],
	"Children": [["Pip", Vector3(0, 0, 0), 80.0], ["Wren", Vector3(1.0, 0, 0.15), -95.0]],
}

## Lines are ours (STORY.md voice): Mirela dry and rude, gentle only with paper; Oona tired and kind; kids playful.
const TALK := {
	"Mirela": [
		["Mirela", "Courier. Wipe your boots, this floor is older than your family."],
		["Mirela", "Here. Your mother's lantern. It's been in my drawer for eight years. It's sulking."],
		["Teo", "It's cold."],
		["Mirela", "So is the Saltgrass stone. West road, past the fence. Light it and come back with your eyebrows."],
		["Mirela", "And Teo. If the map goes white where you're standing, keep walking. Don't wait for it to finish."],
	],
	"Mirela_again": [
		["Mirela", "West road. The stone won't walk to you."],
	],
	"Oona": [
		["Oona", "You're going down to the marsh? Then keep an ear open for me."],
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
}

var player: Player
var npcs := {}
## npc spot name -> Array[Npc] (empty when the greybox fallback is used)
var people := {}
var prompt: Label
var quest_log: Label
var _box_ref: DialogueBox
var _exit_warned := false

func _ready() -> void:
	set_meta("music_cue", "hub")
	_build_world()
	for n in NPCS:
		_make_npc(n, NPCS[n]["pos"], NPCS[n]["color"])
	_build_ui()
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player") as Player
	if is_inside_tree() and get_tree().current_scene == get_parent():
		Save.enter_area(Save.HUB)
	_area_card("Thistlecombe")

# ---------- world ----------
func _mat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = 1.0
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _box(pos: Vector3, size: Vector3, c: Color, collide := true, alpha := 1.0) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = size
	b.position = pos
	b.use_collision = collide
	b.material = _mat(c, alpha)
	add_child(b)
	return b

func _build_world() -> void:
	var village := Node3D.new()
	village.name = "Village"
	add_child(village)
	_box(Vector3(0, -0.5, 0), Vector3(90, 1, 70), Color(0.36, 0.4, 0.3)) # grass over chalk
	_box(Vector3(-20, 0.01, 0), Vector3(30, 0.02, 3), Color(0.6, 0.58, 0.52), false) # west road
	# Ring of cottages around the well (radius 11), doors facing in; the map shop is the NE one.
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var p := Vector3(cos(a) * 12.5, 0, sin(a) * 12.5)
		if p.x < -8 and abs(p.z) < 5:
			continue # leave the west road open
		var h := _box(p + Vector3(0, 1.6, 0), Vector3(5, 3.2, 4.2), Color(0.38, 0.37, 0.36))
		h.rotation.y = -a + PI / 2
		var roof := _box(p + Vector3(0, 3.6, 0), Vector3(5.6, 0.8, 4.8), Color(0.3, 0.26, 0.24), false)
		roof.rotation.y = h.rotation.y
	# Mirela's map shop sign + bench (the bench matters later).
	_box(Vector3(6, 2.6, -9.6), Vector3(1.6, 0.6, 0.1), Color(0.85, 0.82, 0.72), false)
	_box(Vector3(8.5, 0.25, -7.5), Vector3(1.8, 0.5, 0.5), Color(0.38, 0.3, 0.22))
	# Dry well.
	var well := CSGCylinder3D.new()
	well.radius = 1.3
	well.height = 1.0
	well.sides = 10
	well.position = Vector3(0, 0.5, 0)
	well.use_collision = true
	well.material = _mat(Color(0.47, 0.45, 0.42))
	add_child(well)
	_box(Vector3(0, 1.8, 0), Vector3(2.8, 0.15, 0.15), Color(0.3, 0.25, 0.2), false)
	# Washing lines with pale sheets.
	for z in [-3.5, -7.5]: # behind the well, not between Teo and the camera at the start
		_box(Vector3(-2, 2.2, z), Vector3(7, 0.03, 0.03), Color(0.2, 0.2, 0.2), false)
		for k in 4:
			_box(Vector3(-4.5 + k * 1.7, 1.75, z), Vector3(1.1, 0.85, 0.04), Color(0.92, 0.9, 0.84), false)
	# West fence fading into the Pale: posts lose colour and alpha towards the edge.
	for k in 14:
		var t := k / 13.0
		var c := Color(0.32, 0.27, 0.22).lerp(Color(1, 1, 1), t)
		_box(Vector3(-16 - k * 1.1, 0.6, 2.4), Vector3(0.15, 1.2, 0.15), c, false, 1.0 - t * 0.85)
		_box(Vector3(-16 - k * 1.1, 0.6, -2.4), Vector3(0.15, 1.2, 0.15), c, false, 1.0 - t * 0.85)
	_box(Vector3(-40, 1.5, 0), Vector3(18, 3, 60), Color(1, 1, 1), false, 0.55) # the blank beyond
	# Low walls so Teo stays on the hill (north, south, east).
	_box(Vector3(0, 0.5, -34), Vector3(90, 1, 1), Color(0.5, 0.49, 0.46))
	_box(Vector3(0, 0.5, 34), Vector3(90, 1, 1), Color(0.5, 0.49, 0.46))
	_box(Vector3(44, 0.5, 0), Vector3(1, 1, 70), Color(0.5, 0.49, 0.46))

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
	npcs[npc_name] = n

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
	quest_log = Label.new()
	quest_log.position = Vector2(930, 16)
	quest_log.add_theme_font_size_override("font_size", 15)
	quest_log.add_theme_color_override("font_color", Color(0.15, 0.15, 0.17))
	ui.add_child(quest_log)
	_refresh_log()

func _area_card(text: String) -> void:
	var ui := CanvasLayer.new()
	ui.layer = 6
	add_child(ui)
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, 420)
	l.size = Vector2(1280, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(0.15, 0.15, 0.17))
	ui.add_child(l)
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_property(l, "modulate:a", 0.0, 1.2)
	t.tween_callback(ui.queue_free)

## Quest log lines from Save flags (shared with the field, which sets saltgrass_lit).
static func quest_lines() -> PackedStringArray:
	var out := PackedStringArray(["QUESTS"])
	if not Save.flag("has_lantern"):
		out.append("· Visit Mirela's map shop")
	elif not Save.flag("saltgrass_lit"):
		out.append("· Light the Saltgrass waystone (west road)")
	else:
		out.append("· Saltgrass waystone lit ✓")
		if Save.flag("chapter1_done"):
			out.append("· Drowned Belfry cleared ✓")
		else:
			out.append("· Clear the Drowned Belfry (north road from the waystone)")
	if Save.flag("bell_quest"):
		out.append("· Find Tamsin's boat bell (marsh)")
	return out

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
	if Save.flag(seen) and TALK.has(npc_name + "_again"):
		key = npc_name + "_again"
	DialogueBox.say(get_tree(), TALK[key])
	_turn_teo_to(npc_name)
	Save.set_flag(seen)
	match npc_name:
		"Mirela":
			Save.set_flag("has_lantern")
		"Oona":
			Save.set_flag("bell_quest")
	_refresh_log()
	talked.emit(npc_name)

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

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _dialogue_busy():
		var n := nearest_npc()
		if n != "":
			talk(n)
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if player == null:
		return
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
