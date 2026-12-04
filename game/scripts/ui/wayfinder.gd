## Wayfinding (art loop 13, side a; owner playtest 5 Dec 01:51: "what is the Saltgrass waystone", "where is the map",
## "where is the arrow"). Created by hud.gd in every playable scene (no autoload). Draws:
##  - a compass strip (400x30, top centre, 140 degrees of heading) with an ember diamond at the objective's bearing;
##  - a world marker: an ember diamond over the place to go, its name and the distance on XZ from Teo, clamped to an
##    ellipse 48 px inside the screen edges (with an outward arrowhead) when the place is off screen or behind;
##  - and owns the paper map (map_screen.gd) on the "map" action (M / pad Back; M or Esc closes it).
## Hidden on the title, while a DialogueBox is open, while the pause card shows, in the boss fight and while an area
## card shows (group "area_card", or the first 3.2 s of a scene). Objectives come from Save flags x scene, see
## target_for(). North = world -Z, East = +X (the west road is x < -30, the north road z < -56).
class_name Wayfinder
extends CanvasLayer

const PLATE := Color(0.08, 0.08, 0.094, 0.62)
const TEXT := Color(0.909804, 0.894118, 0.854902) # #e8e4da
const EMBER := Color(0.94902, 0.627451, 0.290196) # #f2a04a
const NAME_COL := Color(1.0, 0.952941, 0.878431) # #fff3e0
const STRIP := Vector2(400, 30)
const STRIP_Y := 10.0
const STRIP_DEG := 140.0
const PX_PER_DEG := STRIP.x / STRIP_DEG # 2.857
const EDGE := 48.0
const MARKER_UP := 2.6
const CARD_TIME := 3.2
const LETTERS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

## Current objective {id, label, pos} (empty = none) and the compass heading (degrees, 0 = north, 90 = east).
var target := {}
var heading := 0.0
var player: Player
var hud: Node
var map: MapScreen
var map_open := false
## true while the strip and marker are drawn (tests read it)
var shown := false
## Last drawn positions, for tests and the look frames: strip diamond x (canvas px) and marker screen position.
var strip_x := 0.0
var strip_clamped := false
var marker_pos := Vector2.ZERO
var marker_clamped := false
var marker_alpha := 0.0
var distance_m := 0
var scene_key := ""
var _age := 0.0
var _canvas: Control
var _font: Font
var _bold: FontVariation
var _map_layer: CanvasLayer

# ---------- pure maths (static, tested headless) ----------

## Scene key from a scene file path: "hub", "downs", "belfry", "title" or "".
static func key_for_path(path: String) -> String:
	match path:
		Save.HUB: return "hub"
		Save.FIELD: return "downs"
		Save.BELFRY: return "belfry"
		Save.TITLE: return "title"
	return ""

## The objective for a scene and a set of flags (has_lantern, saltgrass_lit, chapter1_done, waves_over).
## Positions are the places themselves (marker = pos + 2.6 m up); "group" names a node whose position wins at runtime.
static func target_for(key: String, flags: Dictionary) -> Dictionary:
	var lantern: bool = flags.get("has_lantern", false)
	var lit: bool = flags.get("saltgrass_lit", false)
	var done: bool = flags.get("chapter1_done", false)
	match key:
		"hub":
			if not lantern:
				return {"id": "mirela", "label": "Mirela's map shop", "short": "Mirela's map shop", "pos": Vector3(6, 0, -7), "up": 3.1}
			if not lit:
				return {"id": "west_gate", "label": "West gate · Saltgrass Downs", "short": "West gate", "pos": Vector3(-30, 0, 0)}
			if not done:
				return {"id": "belfry_gate", "label": "West gate · to the Belfry", "short": "West gate", "pos": Vector3(-30, 0, 0)}
		"downs":
			if not lit:
				return {"id": "waystone", "label": "Saltgrass waystone", "short": "Saltgrass waystone", "pos": Vector3(0, 0, -8), "group": "waystones", "up": 4.8}
			if not done and flags.get("waves_over", false):
				return {"id": "north_road", "label": "North road · Drowned Belfry", "short": "North road", "pos": Vector3(0, 0, -56)}
	return {}

## Compass bearing (degrees, 0 = north = -Z, 90 = east = +X, -90 = west) of a world direction on XZ.
## Quest log lines from Save flags (moved here from thistlecombe.gd, art13 A4): the HUD's quest box on every scene.
static func quest_lines() -> PackedStringArray:
	var out := PackedStringArray(["QUESTS"])
	if not Save.flag("has_lantern"):
		out.append("· Visit Mirela's map shop")
	elif not Save.flag("saltgrass_lit"):
		out.append("· Light the Saltgrass waystone (west gate)")
	else:
		out.append("· Saltgrass waystone lit ✓")
		if Save.flag("chapter1_done"):
			out.append("· Drowned Belfry cleared ✓")
		else:
			out.append("· Climb the Drowned Belfry (north road, past the waystone)")
	if Save.flag("bell_quest"):
		out.append("· Find Tamsin's boat bell (the marsh: a later chapter)")
	return out

static func bearing_of(d: Vector3) -> float:
	return rad_to_deg(atan2(d.x, -d.z))

## Heading of a camera: its forward on XZ as a bearing.
static func heading_of(cam: Node3D) -> float:
	var f := -cam.global_transform.basis.z
	return bearing_of(f)

## Signed strip offset (px from the strip centre) of a bearing seen with a heading, unclamped.
static func strip_offset(head: float, bearing: float) -> float:
	return wrapf(bearing - head, -180.0, 180.0) * PX_PER_DEG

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
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.9
	_canvas = Control.new()
	_canvas.name = "WayCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)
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

func flags() -> Dictionary:
	var f := {
		"has_lantern": bool(Save.flag("has_lantern")),
		"saltgrass_lit": bool(Save.flag("saltgrass_lit")),
		"chapter1_done": bool(Save.flag("chapter1_done")),
		"waves_over": false,
	}
	if scene_key == "downs":
		var arena := get_tree().get_first_node_in_group("arena")
		# "Waves over": Mirela's third-wave line has played, or no Pale-born is up right now (the Downs' waves never end).
		f["waves_over"] = bool(Save.flag("downs_cleared")) or arena == null or arena.alive_count() == 0
	return f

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

func boss_fighting() -> bool:
	for b in get_tree().get_nodes_in_group("boss"):
		var h = b.get("health")
		if h != null and is_instance_valid(h) and not h.is_dead():
			return true
	return false

func menu_open() -> bool:
	return hud != null and hud.has_method("is_menu_open") and hud.is_menu_open()

func area_card_showing() -> bool:
	return _age < CARD_TIME or get_tree().get_first_node_in_group("area_card") != null

## Why the overlay is hidden right now ("" = shown).
func hide_reason() -> String:
	if scene_key == "title" or scene_key == "":
		return "title"
	if not is_instance_valid(player):
		return "no player"
	if map_open:
		return "map"
	if dialogue_open():
		return "dialogue"
	if menu_open():
		return "menu"
	if boss_fighting():
		return "boss"
	if area_card_showing():
		return "area card"
	return ""

func can_open_map() -> bool:
	if scene_key == "title" or scene_key == "" or not is_instance_valid(player):
		return false
	return not dialogue_open() and not boss_fighting() and not menu_open()

func open_map() -> bool:
	if map_open or not can_open_map():
		return false
	map_open = true
	map.open()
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
	_canvas.visible = shown
	if shown:
		_layout(c)
		_canvas.queue_redraw()

func _size() -> Vector2:
	return get_viewport().get_visible_rect().size

## Work out the strip diamond and the marker position (also used by the tests without drawing).
func _layout(c: Camera3D) -> void:
	if target.is_empty() or not is_instance_valid(player):
		return
	var tp: Vector3 = target["pos"]
	distance_m = xz_metres(player.global_position, tp)
	var off := strip_offset(heading, bearing_of(tp - player.global_position))
	strip_clamped = absf(off) > STRIP.x * 0.5 - 12.0
	strip_x = _size().x * 0.5 + clampf(off, -STRIP.x * 0.5 + 12.0, STRIP.x * 0.5 - 12.0)
	var d := Vector2(player.global_position.x - tp.x, player.global_position.z - tp.z).length()
	marker_alpha = 0.0 if d < 2.5 else (0.35 if d < 6.0 else 1.0)
	if c == null:
		return
	var size := _size()
	var centre := size * 0.5
	var wp := tp + Vector3(0, float(target.get("up", MARKER_UP)), 0) # 2.6 m; higher over a person or the stone so it clears their name tag
	var behind := c.is_position_behind(wp)
	var sp := Vector2.ZERO
	var dir := Vector2.ZERO
	if behind:
		var local := c.global_transform.affine_inverse() * wp
		dir = Vector2(local.x, -local.y)
		if dir.length() < 0.001:
			dir = Vector2(-1, 0)
	else:
		sp = c.unproject_position(wp)
		dir = sp - centre
	var inside := not behind and Rect2(Vector2(24, 24), size - Vector2(48, 48)).has_point(sp)
	marker_clamped = not inside
	if inside:
		marker_pos = sp
		return
	# clamp onto the ellipse EDGE px inside the screen edges along the ray from the centre
	var a := size.x * 0.5 - EDGE
	var b := size.y * 0.5 - EDGE
	var n := dir.normalized()
	var k := 1.0 / sqrt((n.x * n.x) / (a * a) + (n.y * n.y) / (b * b))
	marker_pos = centre + n * k

# ---------- drawing ----------

func _plate(r: Rect2, col := PLATE) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(6)
	_canvas.draw_style_box(sb, r)

static func diamond_points(c: Vector2, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -h * 0.5), c + Vector2(w * 0.5, 0), c + Vector2(0, h * 0.5), c + Vector2(-w * 0.5, 0)])

func _text_w(t: String, f: Font, sz: int) -> float:
	return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x

func _draw_canvas() -> void:
	var size := _size()
	var cx := size.x * 0.5
	# compass strip
	var r := Rect2(Vector2(cx - STRIP.x * 0.5, STRIP_Y), STRIP)
	_plate(r)
	var step := 22.5
	var first := ceilf((heading - STRIP_DEG * 0.5) / step) * step
	var a := first
	while a <= heading + STRIP_DEG * 0.5 + 0.001:
		var x := cx + strip_offset(heading, a)
		var k := int(round(wrapf(a, 0.0, 360.0) / step)) % 16
		var on_letter := k % 2 == 0
		var idx := k >> 1
		var cardinal := on_letter and idx % 2 == 0
		var tick := 12.0 if cardinal else 8.0
		if absf(x - cx) < STRIP.x * 0.5 - 4.0:
			_canvas.draw_line(Vector2(x, STRIP_Y + STRIP.y - 3.0 - tick), Vector2(x, STRIP_Y + STRIP.y - 3.0), Color(TEXT, 0.85), 2.0)
			if on_letter:
				var s: String = LETTERS[idx]
				var w := _text_w(s, _bold, 15)
				if absf(x - cx) < STRIP.x * 0.5 - w * 0.5 - 4.0:
					_canvas.draw_string(_bold, Vector2(x - w * 0.5, STRIP_Y + 15.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
		a += step
	if not target.is_empty():
		var dc := Vector2(strip_x, STRIP_Y + STRIP.y * 0.5)
		_canvas.draw_colored_polygon(diamond_points(dc, 20, 22), EMBER)
		if strip_clamped:
			var s := -1.0 if strip_x < cx else 1.0
			var tip := dc + Vector2(s * 17.0, 0)
			_canvas.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 6, -6), tip + Vector2(-s * 6, 6)]), EMBER)
	# world marker
	if target.is_empty() or marker_alpha <= 0.0:
		return
	var al := marker_alpha
	var col := Color(EMBER, al)
	var p := marker_pos
	var outline := diamond_points(p, 32, 40)
	outline.append(outline[0])
	_canvas.draw_polyline(outline, Color(0.08, 0.08, 0.094, 0.45 * al), 6.0) # soft dark rim so it reads on white
	_canvas.draw_polyline(outline, col, 3.0)
	_canvas.draw_colored_polygon(diamond_points(p, 16, 20), col)
	if marker_clamped:
		var n := (p - size * 0.5).normalized()
		var tip := p + n * 30.0
		var side := Vector2(-n.y, n.x)
		_canvas.draw_colored_polygon(PackedVector2Array([tip, tip - n * 10.0 + side * 7.0, tip - n * 10.0 - side * 7.0]), col)
	var label: String = target.get("short", target.get("label", ""))
	var dist := "%d m" % distance_m
	var lw := _text_w(label, _bold, 15)
	var dw := _text_w(dist, _font, 14)
	var pw := maxf(lw, dw) + 20.0
	var pr := Rect2(Vector2(p.x - pw * 0.5, p.y + 26.0), Vector2(pw, 42.0))
	pr.position.x = clampf(pr.position.x, 8.0, size.x - pw - 8.0)
	pr.position.y = clampf(pr.position.y, 8.0, size.y - 50.0)
	_plate(pr, Color(PLATE, PLATE.a * al))
	_canvas.draw_string(_bold, Vector2(pr.position.x + (pw - lw) * 0.5, pr.position.y + 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(NAME_COL, al))
	_canvas.draw_string(_font, Vector2(pr.position.x + (pw - dw) * 0.5, pr.position.y + 36.0), dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

## The ember line under the quest box ("› <label> · <n> m"), "" when there is no target.
func target_line() -> String:
	if target.is_empty() or not is_instance_valid(player):
		return ""
	return "› %s · %d m" % [target["label"], xz_metres(player.global_position, target["pos"])]
