## Mirela's paper map of chapter 1 (art loop 13, side a; "M" / pad Back opens it, M or Esc closes it). Everything is
## drawn in _draw() (no image files): paper #e9e4d6 with a darker edge, ink #3a3833. Thistlecombe (house glyphs) ->
## dashed west road -> Saltgrass Downs (grass ticks + the waystone: hollow flame unlit, ember lit) -> dashed north road
## -> the Drowned Belfry (tower + bell). A place is inked once Teo has been there or holds its quest (hub always; Downs
## once he has the lantern; Belfry once the waystone is lit), else it is a 35 % pencil outline with no label.
## You-are-here = ember dot with a pulsing ring (world XZ mapped into the area's patch); current goal = ember ✕
## (art14 side a: Replicant's map legend has a "Current Goal" cross, replicant_full/GUIDE §3; the shapes are ours).
## Two pages (art14 side a, owner directive 3): MAP and QUESTS, tabs top-right at (1010, 62); A/D, ←/→, Q/E, pad LB/RB
## or a click switch; M / Esc close (wayfinder.gd). QUESTS = open quests first (ember "›", name, one sentence of
## where to go in words), done ones at 45 % ink with "✓" (Wayfinder.quest_details()).
## Layout at 1280x720 (canvas_items stretch keeps it there).
class_name MapScreen
extends Control

const PAPER := Color(0.913725, 0.894118, 0.839216) # #e9e4d6
const INK := Color(0.227451, 0.219608, 0.2) # #3a3833
const EMBER := Wayfinder.EMBER
const HUB_C := Vector2(930, 380)
const DOWNS_C := Vector2(430, 400)
const STONE := Vector2(430, 380)
const BELFRY_C := Vector2(430, 150)
const ROSE := Vector2(1130, 590)

var wayfinder: Wayfinder
var _font: Font
var _bold: FontVariation
var _title_font: FontVariation
var opened_at := 0
## "map" or "quests"
var page := "map"
const PAGES := ["map", "quests"]
const TAB_POS := Vector2(1010, 62)
var _tab_rects := {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.9
	_title_font = FontVariation.new()
	_title_font.base_font = _font
	_title_font.variation_embolden = 1.0
	_title_font.spacing_glyph = 6

func open(p := "map") -> void:
	opened_at = Time.get_ticks_msec()
	visible = true
	set_page(p)

func set_page(p: String) -> void:
	page = p if p in PAGES else "map"
	DialogueBox.clock("map page " + page)
	queue_redraw()

func next_page(step: int) -> void:
	set_page(PAGES[posmod(PAGES.find(page) + step, PAGES.size())])

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_A, KEY_LEFT, KEY_Q: step = -1
			KEY_D, KEY_RIGHT, KEY_E: step = 1
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	if step != 0:
		next_page(step)
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for k in _tab_rects:
			if (_tab_rects[k] as Rect2).has_point(event.position):
				set_page(k)
				accept_event()

func close() -> void:
	visible = false

func _process(_d: float) -> void:
	if visible:
		queue_redraw() # the you-are-here ring pulses

# ---------- state helpers (static: tested headless) ----------

## Which places are inked for a set of flags.
static func inked(flags: Dictionary) -> Dictionary:
	return {
		"hub": true,
		"downs": bool(flags.get("has_lantern", false)) or bool(flags.get("saltgrass_lit", false)),
		"belfry": bool(flags.get("saltgrass_lit", false)),
	}

## The waystone glyph's flame: "ember" (filled) once the Saltgrass waystone is lit, else "hollow".
static func waystone_glyph(flags: Dictionary) -> String:
	return "ember" if bool(flags.get("saltgrass_lit", false)) else "hollow"

## Map position of a world point in a scene.
static func map_point(key: String, p: Vector3) -> Vector2:
	match key:
		"hub": # x -30..44, z -34..34 -> the house cluster +-70 px (x -30 = the west road's start)
			return HUB_C + Vector2((p.x - 7.0) / 37.0 * 70.0, p.z / 34.0 * 70.0)
		"downs": # x -40..40, z -56..44 -> +-60 x +-80 px round the waystone, north up
			return STONE + Vector2(clampf(p.x / 40.0, -1.0, 1.0) * 60.0, clampf((p.z + 8.0) / 50.0, -1.0, 1.0) * 80.0)
		"belfry": # inside the tower glyph's box (24 x 56 px from BELFRY_C + (-12, -22)): x -11..14.5, z -43..2
			return BELFRY_C + Vector2(lerpf(-10.0, 10.0, clampf((p.x + 11.0) / 25.5, 0.0, 1.0)), lerpf(-18.0, 30.0, clampf((p.z + 43.0) / 45.0, 0.0, 1.0)))
	return HUB_C

## Where the objective diamond goes for a target id.
static func objective_point(id: String) -> Vector2:
	match id:
		"mirela": return map_point("hub", Vector3(6, 0, -7)) + Vector2(0, -16)
		"west_gate", "belfry_gate": return Vector2(HUB_C.x - 70.0, HUB_C.y)
		"waystone": return STONE + Vector2(0, -46) # clear of the flame (tip at -33)
		"north_road": return BELFRY_C + Vector2(0, 46)
		"bell_stair": return map_point("belfry", Vector3(0, 0, -22))
	return Vector2(-100, -100)

func _flags() -> Dictionary:
	if wayfinder:
		return wayfinder.flags()
	return {"has_lantern": Save.flag("has_lantern"), "saltgrass_lit": Save.flag("saltgrass_lit"), "chapter1_done": Save.flag("chapter1_done")}

# ---------- drawing ----------

func _ink(on: bool) -> Color:
	return INK if on else Color(INK, 0.35)

func _dashed(a: Vector2, b: Vector2, col: Color, w := 3.0) -> void:
	var len := a.distance_to(b)
	var n := int(len / 14.0)
	for i in n:
		var t0 := float(i) / n
		var t1 := t0 + 0.55 / n
		draw_line(a.lerp(b, t0), a.lerp(b, t1), col, w)

func _label(text: String, centre: Vector2, size: int, col: Color, f: Font = null) -> void:
	var font := f if f else _bold
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(centre.x - w * 0.5, centre.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _house(c: Vector2, s: float, col: Color) -> void:
	var body := PackedVector2Array([c + Vector2(-s, 0), c + Vector2(s, 0), c + Vector2(s, s * 1.2), c + Vector2(-s, s * 1.2), c + Vector2(-s, 0)])
	draw_polyline(body, col, 2.0)
	draw_polyline(PackedVector2Array([c + Vector2(-s * 1.3, 0.0), c + Vector2(0, -s * 1.1), c + Vector2(s * 1.3, 0.0)]), col, 2.0)
	draw_rect(Rect2(c + Vector2(-s * 0.25, s * 0.55), Vector2(s * 0.5, s * 0.65)), col, false, 1.5)

## The current goal as an ember cross (two 3 px strokes, 16 px).
func _cross(c: Vector2, s := 16.0, w := 3.0) -> void:
	var h := s * 0.5
	draw_line(c + Vector2(-h, -h), c + Vector2(h, h), EMBER, w, true)
	draw_line(c + Vector2(-h, h), c + Vector2(h, -h), EMBER, w, true)

func _draw_tabs() -> void:
	var x := TAB_POS.x
	_tab_rects.clear()
	for k in PAGES:
		var label: String = k.to_upper()
		var w := _tab_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var on: bool = k == page
		draw_string(_tab_font(), Vector2(x, TAB_POS.y + 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK if on else Color(INK, 0.5))
		if on:
			draw_line(Vector2(x, TAB_POS.y + 24), Vector2(x + w, TAB_POS.y + 24), EMBER, 2.0)
		_tab_rects[k] = Rect2(Vector2(x - 6, TAB_POS.y - 6), Vector2(w + 12, 36))
		x += w + 34.0

var _tabf: FontVariation
func _tab_font() -> FontVariation:
	if _tabf == null:
		_tabf = FontVariation.new()
		_tabf.base_font = ThemeDB.fallback_font
		_tabf.variation_embolden = 0.9
		_tabf.spacing_glyph = 3
	return _tabf

func _draw() -> void:
	var size := get_viewport_rect().size
	# paper + an 8 % darker edge
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for i in 16:
		var t := 1.0 - float(i) / 16.0
		var inset := i * 5.0
		draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0), PAPER.darkened(0.08 * t * t), false, 5.0)
	_draw_tabs()
	if page == "quests":
		_draw_quests()
	else:
		_draw_map()

func _draw_quests() -> void:
	draw_string(_title_font, Vector2(90, 70 + 34), "QUESTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
	var list: Array = wayfinder.details() if wayfinder else Wayfinder.quest_details()
	var y := 150.0
	var later_head := false
	for q in list:
		var done: bool = q["done"]
		var col := Color(INK, 0.45) if done else INK
		if q.get("later", false):
			# art15 P1c: later-chapter notes under a last heading "LATER", ink at 55 %, no ember mark
			if not later_head:
				later_head = true
				y += 8.0
				draw_string(_bold, Vector2(90, y + 20), "LATER", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, 0.55))
				y += 34.0
			draw_string(_bold, Vector2(118, y + 20), q["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(INK, 0.55))
			draw_string(_font, Vector2(118, y + 42), q["detail"], HORIZONTAL_ALIGNMENT_LEFT, 1080, 16, Color(INK, 0.55))
			y += 62.0
			continue
		if done:
			draw_string(_bold, Vector2(90, y + 20), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
		else:
			draw_string(_bold, Vector2(92, y + 20), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, EMBER)
		draw_string(_bold, Vector2(118, y + 20), q["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
		if not done:
			draw_string(_font, Vector2(118, y + 42), q["detail"], HORIZONTAL_ALIGNMENT_LEFT, 1080, 16, Color(INK, 0.7))
		y += 66.0 if not done else 40.0 # an open quest: name + its one-line detail, then a clear gap
	draw_string(_bold, Vector2(90, 640), "A / D  page    M / Esc  close", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)

func _draw_map() -> void:
	var f := _flags()
	var ink := inked(f)
	draw_string(_title_font, Vector2(90, 70 + 34), "CHAPTER 1 — KINDLING", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
	# Thistlecombe: five houses round (930, 380)
	var hc := _ink(true)
	for o in [Vector2(-34, -30), Vector2(18, -40), Vector2(44, 4), Vector2(-6, 34), Vector2(-46, 20)]:
		_house(HUB_C + o, 11.0, hc)
	draw_arc(HUB_C + Vector2(0, -2), 6.0, 0, TAU, 16, hc, 2.0) # the well
	_label("Thistlecombe", HUB_C + Vector2(0, 92), 18, hc)
	# west road -> Downs
	_dashed(Vector2(HUB_C.x - 70, HUB_C.y), Vector2(520, 380), _ink(ink["downs"]))
	# Saltgrass Downs: grass ticks round (430, 400) + the waystone glyph at (430, 380)
	var dc := _ink(ink["downs"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var gp := DOWNS_C + Vector2(cos(a) * r * 70.0, sin(a) * r * 44.0)
		if gp.distance_to(STONE + Vector2(0, 6)) < 18.0:
			continue
		draw_line(gp, gp + Vector2(-3, -8), dc, 1.5)
		draw_line(gp, gp + Vector2(3, -7), dc, 1.5)
	draw_rect(Rect2(STONE + Vector2(-5, -13), Vector2(10, 26)), dc, false, 2.0) # pillar 10x26
	# a teardrop flame (round foot, pointed tip): it must not read as a second objective diamond
	var flame := PackedVector2Array([STONE + Vector2(0, -33)])
	for i in 16:
		var a := deg_to_rad(-60.0 + 20.0 * i)
		flame.append(STONE + Vector2(0, -20) + Vector2(cos(a), sin(a)) * 5.0)
	if waystone_glyph(f) == "ember":
		draw_colored_polygon(flame, EMBER)
	else:
		var fo := flame.duplicate()
		fo.append(flame[0])
		draw_polyline(fo, dc, 2.0)
	if ink["downs"]:
		_label("Saltgrass Downs", DOWNS_C + Vector2(0, 74), 18, dc)
	# north road -> Belfry
	_dashed(Vector2(430, 350), Vector2(430, 190), _ink(ink["belfry"]))
	var bc := _ink(ink["belfry"])
	draw_rect(Rect2(BELFRY_C + Vector2(-12, -22), Vector2(24, 56)), bc, false, 2.0) # tower (kept below the title)
	draw_polyline(PackedVector2Array([BELFRY_C + Vector2(-16, -22), BELFRY_C + Vector2(0, -36), BELFRY_C + Vector2(16, -22)]), bc, 2.0)
	draw_arc(BELFRY_C + Vector2(0, -12), 7.0, PI, TAU, 10, bc, 2.0) # bell
	draw_line(BELFRY_C + Vector2(-8, -12), BELFRY_C + Vector2(8, -12), bc, 2.0)
	for k in 4: # water at its feet
		var y := BELFRY_C.y + 40.0
		draw_line(Vector2(BELFRY_C.x - 30 + k * 16, y), Vector2(BELFRY_C.x - 22 + k * 16, y), bc, 1.5)
	if ink["belfry"]:
		_label("Drowned Belfry", BELFRY_C + Vector2(96, 4), 18, bc)
	# compass rose r 46 at (1130, 590)
	draw_arc(ROSE, 46.0, 0, TAU, 40, INK, 1.5)
	draw_colored_polygon(PackedVector2Array([ROSE + Vector2(0, -46), ROSE + Vector2(7, 0), ROSE + Vector2(0, 46), ROSE + Vector2(-7, 0)]), Color(INK, 0.85))
	draw_colored_polygon(PackedVector2Array([ROSE + Vector2(-46, 0), ROSE + Vector2(0, 6), ROSE + Vector2(46, 0), ROSE + Vector2(0, -6)]), Color(INK, 0.45))
	_label("N", ROSE + Vector2(0, -54), 16, INK)
	_label("W", ROSE + Vector2(-60, 6), 14, INK)
	_label("E", ROSE + Vector2(60, 6), 14, INK)
	_label("S", ROSE + Vector2(0, 68), 14, INK)
	# objective + you-are-here
	var tgt: Dictionary = wayfinder.target if wayfinder else {}
	if not tgt.is_empty():
		_cross(objective_point(tgt["id"]))
	var key := wayfinder.scene_key if wayfinder else ""
	var pl: Node3D = wayfinder.player if wayfinder and is_instance_valid(wayfinder.player) else null
	if pl:
		var you := map_point(key, pl.global_position)
		var ph := fmod((Time.get_ticks_msec() - opened_at) / 1000.0, 1.2) / 1.2
		draw_arc(you, lerpf(8.0, 16.0, ph), 0, TAU, 24, Color(EMBER, 1.0 - ph), 2.0)
		draw_circle(you, 6.0, EMBER)
	# the first open quest + legend: "● you   ✕ current goal   M / Esc close"
	var q := ""
	var list: Array = wayfinder.details() if wayfinder else Wayfinder.quest_details()
	for d in list:
		if not d["done"] and not d.get("later", false):
			q = "› " + d["name"]
			break
	draw_string(_font, Vector2(90, 600), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	draw_circle(Vector2(96, 635), 6.0, EMBER)
	draw_string(_font, Vector2(110, 640), "you", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	_cross(Vector2(166, 635), 12.0, 3.0)
	draw_string(_font, Vector2(180, 640), "current goal", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	draw_string(_bold, Vector2(290, 640), "M / Esc  close", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
