class_name AreaCard
extends RefCounted
## art15 P3 (spec 15, hub_notes.png 2–3): the area's name as a small card in the lower right corner on arrival,
## over a soft band, then gone; nothing covers the middle of the screen. Replaces the three big centre cards
## (thistlecombe.gd, prologue.gd, belfry.gd). Real game: a small thin-text title card on first entry
## (automata GUIDE §1 @ 2:17:30; ref_gameplay MASTER lesson 8).
## Look: UPPERCASE, the UI font regular at 24 px, 5 px letter spacing, #e8e4da at 0.92; right edge x 1240, baseline
## y 618 (at 1280x720); a 1 px #f2a04a rule at 0.8 under it (text width, y 632); a band rgba(20,20,24,0.30) 88 px
## tall behind, fading to 0 toward the left over 380 px. In 0.6 s, hold 2.6 s, out 0.8 s. The layer is in group
## "area_card" (the minimap waits for it: it shares the corner).

const SIZE := 24
const SPACING := 5
const COLOR := Color(0xe8 / 255.0, 0xe4 / 255.0, 0xda / 255.0, 0.92)
const RULE := Color(0xf2 / 255.0, 0xa0 / 255.0, 0x4a / 255.0, 0.8)
const BAND := Color(20 / 255.0, 20 / 255.0, 24 / 255.0, 0.30)
const RIGHT := 40.0      # px from the right edge (x 1240 at 1280)
const BASELINE := 102.0  # px from the bottom (y 618 at 720)
const RULE_GAP := 14.0   # rule at baseline + 14 (y 632)
const BAND_H := 88.0
const BAND_FADE := 380.0
const T_IN := 0.6
const T_HOLD := 2.6
const T_OUT := 0.8
const TOTAL := T_IN + T_HOLD + T_OUT

static var _font: FontVariation

static func font() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.spacing_glyph = SPACING
	return _font

## Show the card on `host` (any node in the scene). `delay` s before it comes up (the Downs wait for the intro
## lines). Returns the card's CanvasLayer (name "AreaCard", layer 6, group "area_card" while it shows).
## art16 P4e: the card's chime (SIDE b's "area" sound; silent if it is not there).
static func _chime() -> void:
	if Sfx.has_sound("area"):
		Sfx.play("area")

## art16 P4b: how far (px, <= 0) the card must move up so its band ends 4 px above an open dialogue box.
static func lift_for(host: Node, base: float) -> float:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return 0.0
	var db := host.get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if db == null or not db.visible or db.panel == null or not db.panel.visible:
		return 0.0
	if db.strip and (db.choice_plate == null or not db.choice_plate.visible):
		return 0.0 # art18 P3 (QA17-03): a one-line strip at the bottom never pushes the card up
	var top := db.panel.position.y
	if db.choice_plate != null and db.choice_plate.visible:
		top = minf(top, db.choice_plate.position.y)
	var band_bottom := base - 4.0 + BAND_H * 0.5
	return minf(0.0, top - 4.0 - band_bottom)

static func show(host: Node, text: String, delay := 0.0) -> CanvasLayer:
	var ui := CanvasLayer.new()
	ui.name = "AreaCard"
	DialogueBox.clock("card " + text)
	ui.layer = 6
	host.add_child(ui)
	var vs := host.get_viewport().get_visible_rect().size
	var f := font()
	var up := text.to_upper()
	var tw := f.get_string_size(up, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var right := vs.x - RIGHT
	var base := vs.y - BASELINE
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.modulate.a = 0.0
	ui.add_child(root)
	# band: solid behind the text (+ 40 px each side), fading to 0 toward the left over BAND_FADE px
	var solid_w := tw + 80.0
	var band_w := solid_w + BAND_FADE
	var g := Gradient.new()
	g.set_color(0, Color(BAND.r, BAND.g, BAND.b, 0.0))
	g.set_color(1, BAND)
	g.add_point(BAND_FADE / band_w, BAND)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var band := TextureRect.new()
	band.name = "Band"
	band.texture = gt
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.position = Vector2(right + 40.0 - band_w, base - BAND_H * 0.5 - 4.0)
	band.size = Vector2(band_w, BAND_H)
	root.add_child(band)
	var l := Label.new()
	l.name = "Card"
	l.text = up
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", SIZE)
	l.add_theme_color_override("font_color", COLOR)
	l.position = Vector2(right - tw, base - f.get_ascent(SIZE))
	l.size = Vector2(tw + 4.0, f.get_height(SIZE))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = RULE
	rule.position = Vector2(right - tw, base + RULE_GAP)
	rule.size = Vector2(tw, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)
	# art16 P4b (QA15-07): never under a dialogue box: while one is open the whole card rides up so the band's
	# bottom edge stays 4 px above the box (or its choice list); it slides back when the box closes.
	var lift := func(_v: float) -> void:
		if is_instance_valid(root):
			var goal := AreaCard.lift_for(host, base)
			var dt := host.get_process_delta_time()
			root.position.y = goal if root.modulate.a < 0.02 else move_toward(root.position.y, goal, 400.0 * dt)
	var lt := ui.create_tween()
	lt.tween_method(lift, 0.0, 1.0, TOTAL + delay + 0.1)
	var t := ui.create_tween()
	if delay > 0.0:
		ui.visible = false
		# art26 P3.2 (QA25-05): a delayed card is "pending" from show() on, so the Wayfinder keeps the minimap down
		# until it has come and gone (the first walk onto the Downs: no minimap at 4 s, then the band over it at 9.3 s)
		ui.add_to_group("area_card_pending")
		t.tween_interval(delay)
		var on := func() -> void:
			ui.visible = true
			ui.remove_from_group("area_card_pending")
			ui.add_to_group("area_card")
			AreaCard._chime()
		t.tween_callback(on)
	else:
		ui.add_to_group("area_card")
		AreaCard._chime()
	t.tween_property(root, "modulate:a", 1.0, T_IN)
	t.tween_interval(T_HOLD)
	t.tween_property(root, "modulate:a", 0.0, T_OUT)
	t.tween_callback(ui.queue_free)
	return ui
