extends CanvasLayer
## HUD: HP bar, ember cooldown pip, lock-on name, wave counter, controls card (fades after a while).

@onready var info: Label = $Info

var hp_bar: ProgressBar
var ember_bar: ProgressBar
var status: Label
var player: Player
var _t := 0.0
var _last_hp := -1.0
var hurt_flash: ColorRect
## Pause menu (P1 gap): Esc / Start, or the mouse being released, opens it. Resume · Return to waystone · controls.
var pause_card: PanelContainer
var resume_btn: Button
var waystone_btn: Button
var _forced := false
var _was_captured := false
var intro: Label
## Wayfinding (art loop 13, side a): compass + objective marker + paper map (scripts/ui/wayfinder.gd), and the
## quest box on every scene (moved here from thistlecombe.gd) with an ember objective line under it.
var wayfinder: Wayfinder
var quest_box: VBoxContainer
var quest_label: Label
var target_label: Label
var map_hint: Label
var _debug := false # ?qa=debug: fps, position, camera yaw and state on the controls card
const INTRO := "Beyond the beam of the Lamp, the world is going white.\nRoads, rivers, whole towns — and then the words for them.\n\nThistlecombe still has its colours. For now."

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_debug = Arena._qa_flag("debug")
	_build_menu()
	hurt_flash = ColorRect.new()
	hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_flash.color = Color(0.55, 0.12, 0.2, 0.0)
	hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hurt_flash)
	add_child(pause_card)
	intro = Label.new()
	intro.text = INTRO
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro.position = Vector2(240, 200)
	intro.size = Vector2(800, 160)
	intro.add_theme_font_size_override("font_size", 22)
	intro.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	intro.add_theme_color_override("font_outline_color", Color(0.12, 0.12, 0.14))
	intro.add_theme_constant_override("outline_size", 6)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(intro)
	var here := get_tree().current_scene
	var in_field := here != null and here.scene_file_path == Save.FIELD
	if not in_field or Arena._qa_flag("arena") or Arena._qa_flag("waystone") or Save.flag("intro_seen"):
		_t = 9.0 # the intro lines belong to the first walk onto the Downs only (not other areas, not QA shots)
	elif get_tree().current_scene == get_parent():
		Save.set_flag("intro_seen")
	var box := VBoxContainer.new()
	box.position = Vector2(24, 640)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	hp_bar = _bar(Color(0.93, 0.9, 0.82), Vector2(280, 14))
	box.add_child(hp_bar)
	ember_bar = _bar(Color(1.0, 0.62, 0.28), Vector2(120, 6))
	box.add_child(ember_bar)
	status = Label.new()
	status.position = Vector2(24, 574)
	status.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	status.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	status.add_theme_constant_override("outline_size", 4)
	add_child(status)
	# Art loop eval 05 MUST: the controls card must read on the bright hub sky AND on the white Pale, so it is
	# light text with a dark outline on a soft dark plate everywhere (the scenes used to pick a colour per sky).
	info.add_theme_color_override("font_color", Color(0.97, 0.95, 0.9))
	info.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.08))
	info.add_theme_constant_override("outline_size", 5)
	plate(info)
	info.position.y = maxf(info.position.y, 52.0) # art13: the controls card sits under the compass strip (y 10-40), not across it
	_build_wayfinding()

## Quest box (top right, same place and style the hub's quest log had: 930,16 at 1280 wide; anchored to the right
## edge so long lines grow leftwards instead of off screen), the ember objective line, the "M  map" plate, and the
## Wayfinder layer itself.
func _build_wayfinding() -> void:
	quest_box = VBoxContainer.new()
	quest_box.name = "QuestBox"
	quest_box.add_theme_constant_override("separation", 4)
	quest_box.anchor_left = 1.0
	quest_box.anchor_right = 1.0
	quest_box.offset_left = -350.0 # = x 930 at 1280 wide for short text; grows left for long lines
	quest_box.offset_right = -16.0
	quest_box.offset_top = 16.0
	quest_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(quest_box)
	quest_label = _quest_plate(Color(0.97, 0.95, 0.9))
	quest_label.name = "QuestLog"
	plate(quest_label)
	target_label = _quest_plate(Wayfinder.EMBER)
	target_label.name = "QuestTarget"
	_way_plate(target_label)
	target_label.add_theme_font_size_override("font_size", 16)
	map_hint = Label.new()
	map_hint.name = "MapHint"
	map_hint.text = "M   map"
	map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	map_hint.add_theme_font_size_override("font_size", 16)
	map_hint.add_theme_color_override("font_color", Wayfinder.TEXT)
	_way_plate(map_hint)
	map_hint.anchor_left = 1.0
	map_hint.anchor_right = 1.0
	map_hint.anchor_top = 1.0
	map_hint.anchor_bottom = 1.0
	map_hint.offset_left = -130.0 # (1150, 672) at 1280x720
	map_hint.offset_top = -48.0
	map_hint.offset_right = -18.0
	map_hint.offset_bottom = -14.0
	map_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_hint)
	wayfinder = Wayfinder.new()
	wayfinder.name = "Wayfinder"
	wayfinder.hud = self
	add_child(wayfinder)
	_refresh_quests()

func _quest_plate(col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.1))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_box.add_child(l)
	return l

## The wayfinder's plate style: rgba(20, 20, 24, 0.62), radius 6.
static func _way_plate(l: Label) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Wayfinder.PLATE
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 6.0
	l.add_theme_stylebox_override("normal", sb)

func _refresh_quests() -> void:
	if quest_label == null:
		return
	var q := "\n".join(Wayfinder.quest_lines())
	if quest_label.text != q:
		quest_label.text = q
	var line := wayfinder.target_line() if wayfinder else ""
	if target_label.text != line:
		target_label.text = line
	target_label.visible = line != ""
	var on_title := wayfinder == null or wayfinder.scene_key == "title"
	var map_up := wayfinder != null and wayfinder.map_open
	# the boss fight keeps the screen clear (and the boss name card prints at the top right)
	var fight := wayfinder != null and wayfinder.boss_fighting()
	# no quest box while someone talks: the new quest line shows once Mirela has said what a waystone is (hub_notes)
	var talking := wayfinder != null and wayfinder.dialogue_open()
	quest_box.visible = not on_title and not map_up and not fight and not talking
	map_hint.visible = not on_title and not map_up and not fight and wayfinder.can_open_map()

## Soft dark backing plate behind a HUD label (drawn by the label itself, so it fades with it).
static func plate(l: Label, alpha: float = 0.74) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, alpha)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 7.0
	l.add_theme_stylebox_override("normal", sb)
	l.set_meta("plate", true)

func _bar(color: Color, size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = size
	b.show_percentage = false
	b.max_value = 1.0
	b.value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.12, 0.6)
	bg.border_color = Color(0.9, 0.88, 0.8, 0.5)
	bg.set_border_width_all(1)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b

func _build_menu() -> void:
	pause_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.1, 0.82)
	sb.border_color = Color(0.93, 0.9, 0.82, 0.6)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(22)
	pause_card.add_theme_stylebox_override("panel", sb)
	pause_card.position = Vector2(440, 190)
	pause_card.custom_minimum_size = Vector2(400, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pause_card.add_child(v)
	var title := Label.new()
	title.text = "— the lamp is shaded —"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	v.add_child(title)
	resume_btn = Button.new()
	resume_btn.text = "Resume"
	resume_btn.pressed.connect(resume)
	v.add_child(resume_btn)
	waystone_btn = Button.new()
	waystone_btn.text = "Return to the last waystone"
	waystone_btn.pressed.connect(return_to_waystone)
	v.add_child(waystone_btn)
	var keys := Label.new()
	keys.text = "WASD move · Space jump · Shift dodge\nLMB/J light · RMB/K heavy · E ember\nTab lock-on · Q switch target · Esc menu\nPad: X light · Y heavy · B dodge · RB ember · R3 lock"
	keys.add_theme_font_size_override("font_size", 14)
	keys.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(keys)
	pause_card.visible = false

func is_menu_open() -> bool:
	return pause_card.visible and not (wayfinder != null and wayfinder.map_open)

func open_menu() -> void:
	_forced = true

func resume() -> void:
	_forced = false
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if get_tree():
		get_tree().paused = false
	pause_card.visible = false

func return_to_waystone() -> void:
	if is_instance_valid(player) and not player.health.is_dead():
		player.respawn()
	resume()

## Pause when the mouse is released (Esc, or the browser tab losing pointer lock) after it was captured once,
## or when Esc / Start is pressed (pads never capture the mouse). Esc / Start again resumes.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if get_tree().paused:
			resume()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused and event is InputEventMouseButton and event.pressed:
		resume()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured:
		_was_captured = true
	var map_up := wayfinder != null and wayfinder.map_open
	var want_pause := _forced or (_was_captured and not captured) or map_up # the map blocks play like the pause card
	if get_tree().paused != want_pause:
		get_tree().paused = want_pause
		if want_pause and not map_up:
			resume_btn.grab_focus.call_deferred() # pads/keyboard can pick an option
	pause_card.visible = want_pause and not map_up
	info.visible = not want_pause # the menu has its own controls list
	_refresh_quests()
	_t += delta
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	if player and player.health:
		hp_bar.value = player.health.hp / player.health.max_hp
		if _last_hp >= 0.0 and player.health.hp < _last_hp - 0.5:
			hurt_flash.color.a = 0.2
		_last_hp = player.health.hp
		hurt_flash.color.a = maxf(hurt_flash.color.a - delta * 1.2, 0.0)
		ember_bar.value = 1.0 - player.ember_cd / player.ember_cooldown
		var lock := ""
		if is_instance_valid(player.lock_target):
			lock = "› " + str(player.lock_target.get("display_name") if player.lock_target.get("display_name") else player.lock_target.name)
		var arena := get_tree().get_first_node_in_group("arena")
		var wave := ""
		if arena:
			wave = "walk past the waystone to wake the Pale" if arena.wave == 0 else "wave %d · %d left" % [arena.wave, arena.alive_count()]
		status.text = "%s\n%s" % [wave, lock]
	# Controls card: shown for the first seconds of an area, then it fades out completely (Esc lists them again).
	var controls := "WASD move · Space jump · Shift dodge · F talk / use\nLMB/J light combo · RMB/K heavy · E lantern flare (ember) · Tab lock-on · Q switch\nWhite glyphs can be cut · dark glyphs must be dodged · Esc menu"
	if _debug:
		var dbg := ""
		if is_instance_valid(player):
			var cy := rad_to_deg(player.cam_yaw.rotation.y)
			dbg = "  ·  pos %.0f,%.0f,%.0f  cam %.0f°  %s" % [player.global_position.x, player.global_position.y, player.global_position.z, cy, Player.State.keys()[player.state]]
		info.text = "%s\n%d fps%s" % [controls, Engine.get_frames_per_second(), dbg]
		info.modulate.a = 1.0
	else:
		info.text = controls
		info.modulate.a = clampf((28.0 - _t) / 5.0, 0.0, 1.0) # full for 23 s, gone at 28 s
		if has_node("/root/Demo") and get_node("/root/Demo").active:
			info.modulate.a = 0.0 # recorded clips: no controls card
		if wayfinder != null and wayfinder.boss_fighting():
			info.modulate.a = 0.0 # QA12-08: the card covered the Cantor's hood in the boss view
	# Intro lines: fade in over 1 s, hold, fade out by 9 s.
	intro.modulate.a = clampf(minf(_t, 9.0 - _t), 0.0, 1.0)
	intro.visible = intro.modulate.a > 0.0
