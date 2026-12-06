## Wayfinding (art loop 13 side a, converted in art loop 14 side a to what the real games do: owner William msg 37157,
## loop/iter_14/owner_directive.md, ref_gameplay/MASTER.md "Overall" 1-2). Created by hud.gd in every playable scene
## (no autoload). It owns:
##  - the objective table (target_for) and the quest lines/details (quest_lines, quest_details) from Save flags x scene;
##  - the MINIMAP (scripts/ui/minimap.gd): small square map bottom-right, heading-up, goal as an ember blob (or an
##    ember triangle on its frame when the goal is off the map). No compass strip, no metres, no world marker: neither
##    NieR game has them (round 13's strip + diamond are gone);
##  - the paper map (map_screen.gd, pages MAP and QUESTS) on the "map" action (M / pad Back; M or Esc closes it).
## The minimap hides on the title, while a DialogueBox is open, under the pause card or the map, while an area card
## shows (group "area_card", or the first 3.2 s of a scene) and during a boss intro (boss alive and still on `hold`
## before he was ever released). In the boss fight it stays, framed in red (a closed arena).
## North = world -Z, East = +X (the west road is x < -30, the north road z < -56).
class_name Wayfinder
extends CanvasLayer

const PLATE := Color(0.08, 0.08, 0.094, 0.62)
const TEXT := Color(0.909804, 0.894118, 0.854902) # #e8e4da
const EMBER := Color(0.94902, 0.627451, 0.290196) # #f2a04a
const NAME_COL := Color(1.0, 0.952941, 0.878431) # #fff3e0
const CARD_TIME := 4.0 # art15 P3: AreaCard.TOTAL (0.6 in + 2.6 hold + 0.8 out)

## Current objective {id, label, pos} (empty = none) and the camera heading (degrees, 0 = north, 90 = east).
var target := {}
var heading := 0.0
var player: Player
var hud: Node
var map: MapScreen
var minimap: Minimap
var map_open := false
## true while the minimap is wanted on screen (tests read it).
var shown := false
var scene_key := ""
var _age := 0.0
var _boss_freed := false
var _map_layer: CanvasLayer

# ---------- pure maths / tables (static, tested headless) ----------

## Scene key from a scene file path: "hub", "downs", "belfry", "title" or "".
static func key_for_path(path: String) -> String:
	match path:
		Save.HUB: return "hub"
		Save.FIELD: return "downs"
		Save.BELFRY: return "belfry"
		Save.TITLE: return "title"
	return ""

## The objective for a scene and a set of flags (has_lantern, saltgrass_lit, chapter1_done, waves_over, boss).
## Positions are the places themselves; "group" names a node whose position wins at runtime.
## SIDE b's "Where should I go?" answers read ["id"]: mirela, west_gate, belfry_gate, waystone, north_road, bell_stair.
static func target_for(key: String, flags: Dictionary) -> Dictionary:
	var lantern: bool = flags.get("has_lantern", false)
	var lit: bool = flags.get("saltgrass_lit", false)
	var done: bool = flags.get("chapter1_done", false)
	match key:
		"hub":
			if not lantern:
				return {"id": "mirela", "label": "Mirela's map shop", "short": "Mirela's map shop", "pos": Vector3(6, 0, -7)}
			if not lit:
				return {"id": "west_gate", "label": "West gate · Saltgrass Downs", "short": "West gate", "pos": Vector3(-30, 0, 0)}
			if not done:
				return {"id": "belfry_gate", "label": "West gate · to the Belfry", "short": "West gate", "pos": Vector3(-30, 0, 0)}
		"downs":
			if not lit:
				return {"id": "waystone", "label": "Saltgrass waystone", "short": "Saltgrass waystone", "pos": Vector3(0, 0, -8), "group": "waystones"}
			if not done: # QA14 (QA13-07): the road is open once the stone is lit; no blink at every wave
				return {"id": "north_road", "label": "North road · Drowned Belfry", "short": "North road", "pos": Vector3(0, 0, -56)}
		"belfry":
			# QA13-04: until the boss starts, the stair to the bell chamber; the braziers' order is on the minimap
			# (numerals I, II, III) so the goal blob does not solve the puzzle by sitting on "the next one".
			# art19 P1c: after the Cantor (moth_down = the Belfry's way is open) the lit doorway in the shaft, then
			# (way_out, after the white cut) the south door.
			if not done and flags.get("moth_down", false):
				if flags.get("way_out", false):
					return {"id": "south_door", "label": "South door · out of the Belfry", "short": "South door", "pos": Vector3(0, 0, 2.3)}
				return {"id": "shaft_door", "label": "Lit doorway · the way out", "short": "Way out", "pos": Vector3(6, -12.8, -35)}
			if not done and not flags.get("boss", false):
				return {"id": "bell_stair", "label": "Stair to the bell chamber", "short": "Bell chamber stair", "pos": Vector3(0, 0, -22)}
	return {}

## Quest lines from Save flags (+ the Belfry's own state when Teo is inside it): the Quests page and the toasts.
## state: {"belfry": bool, "drained": bool, "boss": bool} (empty outside the Belfry).
static func quest_lines(state: Dictionary = {}) -> PackedStringArray:
	var out := PackedStringArray(["QUESTS"])
	if not Save.flag("has_lantern"):
		out.append("· Visit Mirela's map shop")
	elif not Save.flag("saltgrass_lit"):
		out.append("· Light the Saltgrass waystone (west gate)")
	else:
		if state.get("wave_up", false):
			# art15 P1b (QA13-07): while the Downs waves are on Teo the fight is the first line, the road under it
			out.append(WAVE_LINE)
		out.append("· Saltgrass waystone lit ✓")
		if Save.flag("chapter1_done"):
			out.append("· Drowned Belfry cleared ✓")
		elif state.get("belfry", false):
			if not state.get("drained", false):
				out.append("· Light the three braziers in order (I, II, III)")
			elif state.get("way_open", false):
				# art19 P1c: only once the beat is over (way_open), so the toast does not pop in the locked beat
				out.append("· Braziers lit, the water is down ✓")
				out.append(LEAVE_LINE)
			elif not state.get("boss", false):
				out.append("· Braziers lit, the water is down ✓")
				out.append("· Climb to the bell chamber")
			else:
				out.append("· Braziers lit, the water is down ✓")
		else:
			out.append("· Climb the Drowned Belfry (north road, past the waystone)")
	if Save.flag("bell_quest"):
		out.append(BELL_LINE)
	return out

## art19 P1c: the Belfry after the Cantor.
const LEAVE_LINE := "· Leave the Belfry (south door)"
## art15 P1b: the Downs fight line (shown only while a wave is up near Teo and the waves aren't cleared).
const WAVE_LINE := "· Drive the Pale-born off the waystone"
## art15 P1c (QA14-04): Tamsin's bell is a later-chapter note, never a first quest: no "Quest updated" toast, never
## the minimap goal, listed last under "LATER" on the Quests page. Real game: side quests stay apart from the main line.
const BELL_LINE := "· Tamsin's boat bell (noted for later)"

## The Quests page: one entry per quest {name, detail, done}; detail = ONE sentence saying where to go in words with
## landmarks (the real games say it in words: ref_gameplay/MASTER.md "Overall" 2).
static func quest_details(state: Dictionary = {}) -> Array:
	var out := []
	var lantern := bool(Save.flag("has_lantern"))
	var lit := bool(Save.flag("saltgrass_lit"))
	var done := bool(Save.flag("chapter1_done"))
	out.append({"name": "Visit Mirela's map shop", "done": lantern,
		"detail": "Her door is under the map sign, up the square from the well."})
	if lantern:
		out.append({"name": "Light the Saltgrass waystone", "done": lit,
			"detail": "Its lamp keeps the Downs drawn on Mirela's map; while it's cold the hill goes white. Out the west gate past the washing lines, then the cart track to the stone pillar with the dead lamp."})
	if lit and state.get("wave_up", false):
		out.append({"name": "Drive the Pale-born off the waystone", "done": false,
			"detail": "They came for the new light; stay by the stone until the last of them is chalk."})
	if lit:
		if state.get("belfry", false) and not done:
			var drained: bool = state.get("drained", false)
			out.append({"name": "Light the three braziers in order", "done": drained,
				"detail": "The marks I, II and III are cut into their plinths; light them one, two, three and the water drains."})
			if drained:
				out.append({"name": "Climb to the bell chamber", "done": state.get("boss", false),
					"detail": "The stair rises from the far end of the nave, between the two narrow walls."})
		out.append({"name": "Climb the Drowned Belfry", "done": done,
			"detail": "West gate again, then the north road past the waystone; the Belfry is the tower standing in the water."})
	# open quests first, done ones after (stable order otherwise); later-chapter notes last (art15 P1c)
	var open := out.filter(func(q): return not q["done"])
	var shut := out.filter(func(q): return q["done"])
	var later := []
	if Save.flag("bell_quest"):
		later.append({"name": "Tamsin's boat bell", "done": false, "later": true,
			"detail": "Oona's brother's bell went down with his boat; that road opens in a later chapter."})
	return open + shut + later

static func bearing_of(d: Vector3) -> float:
	return rad_to_deg(atan2(d.x, -d.z))

## Heading of a camera: its forward on XZ as a bearing.
static func heading_of(cam: Node3D) -> float:
	var f := -cam.global_transform.basis.z
	return bearing_of(f)

## Whole metres on XZ.
static func xz_metres(a: Vector3, b: Vector3) -> int:
	return int(round(Vector2(a.x - b.x, a.z - b.z).length()))

## Map action (added at runtime: no project.godot edit): M + pad Back.
static func ensure_action() -> void:
	if not InputMap.has_action("map"):
		InputMap.add_action("map")
		var k := InputEventKey.new()
		k.physical_keycode = KEY_M
		InputMap.action_add_event("map", k)
		var j := InputEventJoypadButton.new()
		j.button_index = JOY_BUTTON_BACK
		InputMap.action_add_event("map", j)

# ---------- node ----------

func _ready() -> void:
	layer = 1 # with the HUD; the HUD's pause card and the dialogue box (layer 5) sit above, and we hide under both
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_action()
	minimap = Minimap.new()
	minimap.wayfinder = self
	add_child(minimap)
	_map_layer = CanvasLayer.new()
	_map_layer.name = "MapLayer"
	_map_layer.layer = 7 # above the HUD and the dialogue box
	add_child(_map_layer)
	map = MapScreen.new()
	map.name = "Map"
	map.wayfinder = self
	map.visible = false
	_map_layer.add_child(map)
	var scene := _scene_root()
	scene_key = key_for_path(scene.scene_file_path) if scene else ""

func _scene_root() -> Node:
	# The HUD is a direct child of its scene's root (thistlecombe/main/belfry.tscn); tests instance those scenes under
	# their own root, so the HUD's parent is the reliable "which area is this".
	var p := get_parent()
	if p and p.get_parent():
		return p.get_parent()
	return get_tree().current_scene

## The Belfry's story node (belfry.gd on "Belfry" under the scene root), read only; null elsewhere.
func belfry_node() -> Node:
	if scene_key != "belfry":
		return null
	var root := _scene_root()
	if root == null:
		return null
	var n := root.get_node_or_null("Belfry")
	if n and n.has_method("is_drained"):
		return n
	for c in root.get_children():
		if c.has_method("is_drained"):
			return c
	return null

## Lit state of the three braziers (order I, II, III), from belfry.gd's `braziers` list.
func brazier_lit() -> Array:
	var out := [false, false, false]
	var b := belfry_node()
	if b == null:
		return out
	var list = b.get("braziers")
	if list is Array:
		for i in mini(list.size(), 3):
			out[i] = bool(list[i].get("lit", false))
	return out

## The scene state the quest lines and the Belfry target need ({} outside the Belfry).
func scene_state() -> Dictionary:
	if scene_key == "downs":
		return {"wave_up": downs_wave_up()}
	if scene_key != "belfry":
		return {}
	var b := belfry_node()
	return {
		"belfry": true,
		"drained": bool(Save.flag("belfry_water_low")) or (b != null and b.is_drained()),
		"boss": b != null and bool(b.get("boss_started")),
		"way_open": b != null and bool(b.get("way_open")), # art19 P1c: set by belfry.gd at _end_beat / on reload
	}

func flags() -> Dictionary:
	var f := {
		"has_lantern": bool(Save.flag("has_lantern")),
		"saltgrass_lit": bool(Save.flag("saltgrass_lit")),
		"chapter1_done": bool(Save.flag("chapter1_done")),
		"waves_over": false,
		"boss": false,
	}
	if scene_key == "downs":
		var arena := get_tree().get_first_node_in_group("arena")
		# "Waves over": Mirela's third-wave line has played, or no Pale-born is up right now (the Downs' waves never end).
		f["waves_over"] = bool(Save.flag("downs_cleared")) or arena == null or arena.alive_count() == 0
	elif scene_key == "belfry":
		var st := scene_state()
		f["boss"] = st.get("boss", false)
		# art19 P1c: moth_down = Save belfry_moth_down once the way is open (not in the locked beat); way_out = the cut
		f["moth_down"] = bool(Save.flag("belfry_moth_down")) and bool(st.get("way_open", false))
		f["way_out"] = bool(Save.flag("belfry_way_out"))
	return f

func lines() -> PackedStringArray:
	return quest_lines(scene_state())

func details() -> Array:
	return quest_details(scene_state())

## Refresh the objective (cheap: called every frame).
func refresh_target() -> void:
	var t := target_for(scene_key, flags())
	if t.has("group"):
		var n := get_tree().get_first_node_in_group(t["group"]) as Node3D
		if n:
			var p := n.global_position
			t["pos"] = Vector3(p.x, 0.0, p.z)
	target = t

func dialogue_open() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.panel != null and box.panel.visible

## art15 P1d (boss_notes.png 2): the box holds the player (a talk with a focus, or a choice list locking input).
## A line said in a fight (`say()` while the boss is alive, nobody holding Teo) keeps the minimap and the bar on,
## like the real games' banter as subtitles over play (automata GUIDE §1 @ 1:21:00).
func dialogue_holds() -> bool:
	if not is_instance_valid(player):
		return false
	return bool(player.get("input_locked")) or is_instance_valid(player.get("talk_focus"))

## The living boss (group "boss" with a Health that is not dead), or null.
func boss() -> Node:
	for b in get_tree().get_nodes_in_group("boss"):
		var h = b.get("health")
		if h != null and is_instance_valid(h) and not h.is_dead():
			return b
	return null

func boss_fighting() -> bool:
	return boss() != null

## Boss intro: he is alive and has not been let go yet (the Belfry holds him while his first line plays).
func boss_intro() -> bool:
	var b := boss()
	if b == null:
		return false
	if not bool(b.get("hold")):
		_boss_freed = true
	return not _boss_freed

func menu_open() -> bool:
	return hud != null and hud.has_method("is_menu_open") and hud.is_menu_open()

func area_card_showing() -> bool:
	var on := _age < CARD_TIME or get_tree().get_first_node_in_group("area_card") != null \
			or get_tree().get_first_node_in_group("area_card_pending") != null
	if not on:
		var b := belfry_node() # the Belfry makes its own card layer (belfry.gd `_card_ui`, not in the group)
		on = b != null and is_instance_valid(b.get("_card_ui"))
	# art26 P3.2: the minimap comes back CARD_AFTER s after the band has left (one fade-in, never under the band)
	if on:
		_card_off_at = _age
		return true
	return _card_off_at >= 0.0 and _age - _card_off_at < CARD_AFTER
const CARD_AFTER := 0.4
var _card_off_at := -1.0

## art16 P4g: a living, non-boss enemy within `r` m of Teo (a fight is on around him).
func _enemy_within(r: float) -> bool:
	if not is_instance_valid(player):
		return false
	var pp: Vector3 = player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or not e.is_inside_tree() or e.is_in_group("boss"):
			continue
		var h = e.get("health")
		if h != null and is_instance_valid(h) and h.is_dead():
			continue
		if (e as Node3D).global_position.distance_to(pp) < r:
			return true
	return false

## Why the minimap is hidden right now ("" = shown).
func hide_reason() -> String:
	if scene_key == "title" or scene_key == "":
		return "title"
	if not is_instance_valid(player):
		return "no player"
	if map_open:
		return "map"
	# art16 P4g (QA15-10): a narration line in a fight (boss, or a living enemy within 20 m) keeps the minimap
	if dialogue_open() and dialogue_holds(): # QA17-03 probe: a STRIP line never hides the minimap
		return "dialogue"
	if menu_open():
		return "menu"
	if boss_intro():
		return "boss intro"
	if area_card_showing():
		return "area card"
	return ""

func can_open_map() -> bool:
	if scene_key == "title" or scene_key == "" or not is_instance_valid(player):
		return false
	return not dialogue_open() and not boss_fighting() and not menu_open()

## Open the paper map on a page ("map" or "quests"). from_menu: the pause card's Map / Quests buttons.
func open_map(page := "map", from_menu := false) -> bool:
	if map_open:
		map.set_page(page)
		return true
	if from_menu:
		if scene_key == "title" or scene_key == "" or dialogue_open() or boss_fighting():
			return false
	elif not can_open_map():
		return false
	map_open = true
	map.open(page)
	return true

func close_map() -> void:
	if not map_open:
		return
	map_open = false
	map.close()

func toggle_map() -> bool:
	if map_open:
		close_map()
		return true
	return open_map()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		toggle_map()
		get_viewport().set_input_as_handled()
	elif map_open and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close_map()
		get_viewport().set_input_as_handled()

func cam() -> Camera3D:
	if is_instance_valid(player) and player.view_cam and player.view_cam.is_inside_tree():
		return player.view_cam
	return get_viewport().get_camera_3d()

func _process(delta: float) -> void:
	_age += delta
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	refresh_target()
	if map_open and (dialogue_open() or boss_fighting()):
		close_map()
	var c := cam()
	if c:
		heading = heading_of(c)
	shown = hide_reason() == ""
	minimap.want = shown
	minimap.heading = heading
	minimap.locked = boss_fighting()

## art15 P1b: a Downs wave is "up" from the first wave until Mirela's third-wave line (downs_cleared), while Teo is
## within 20 m of the arena; steady between waves (no flip at every clear), gone when he walks off up the road.
func downs_wave_up() -> bool:
	if not Save.flag("saltgrass_lit") or Save.flag("downs_cleared"):
		return false
	var arena := get_tree().get_first_node_in_group("arena") as Node3D
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if arena == null or p == null or int(arena.get("wave")) <= 0:
		return false
	return p.global_position.distance_to(arena.global_position) < 20.0
