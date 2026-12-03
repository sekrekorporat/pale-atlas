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
var pause_card: Label
var _was_captured := false
var intro: Label
const INTRO := "Beyond the beam of the Lamp, the world is going white.\nRoads, rivers, whole towns — and then the words for them.\n\nTeo carries an ember to the old waystone."

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_card = Label.new()
	pause_card.text = "— paused —\nclick to return"
	pause_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_card.set_anchors_preset(Control.PRESET_CENTER)
	pause_card.position = Vector2(560, 330)
	pause_card.size = Vector2(160, 60)
	pause_card.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	pause_card.add_theme_constant_override("outline_size", 6)
	pause_card.add_theme_font_size_override("font_size", 22)
	pause_card.visible = false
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
	if Arena._qa_flag("arena") or Arena._qa_flag("waystone"):
		_t = 9.0 # QA screenshots skip the intro lines
	var box := VBoxContainer.new()
	box.position = Vector2(24, 640)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	hp_bar = _bar(Color(0.93, 0.9, 0.82), Vector2(280, 14))
	box.add_child(hp_bar)
	ember_bar = _bar(Color(1.0, 0.62, 0.28), Vector2(120, 6))
	box.add_child(ember_bar)
	status = Label.new()
	status.position = Vector2(24, 600)
	status.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	status.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	status.add_theme_constant_override("outline_size", 4)
	add_child(status)
	info.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	info.add_theme_constant_override("outline_size", 4)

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

## Pause when the mouse is released (Esc, or the browser tab losing pointer lock) after it was captured once.
func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused and event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured:
		_was_captured = true
	var want_pause := _was_captured and not captured
	if get_tree().paused != want_pause:
		get_tree().paused = want_pause
	pause_card.visible = want_pause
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
			lock = "◇ " + str(player.lock_target.get("display_name") if player.lock_target.get("display_name") else player.lock_target.name)
		var arena := get_tree().get_first_node_in_group("arena")
		var wave := ""
		if arena:
			wave = "walk past the waystone to wake the Pale" if arena.wave == 0 else "wave %d · %d left" % [arena.wave, arena.alive_count()]
		status.text = "%s\n%s" % [wave, lock]
	var controls := "PALE ATLAS — combat prototype (phase 1)\nWASD move · Space jump · Shift dodge (i-frames)\nLMB/J light combo · RMB/K heavy · E ember shot · Tab/MMB lock-on · Q switch\nClick to capture mouse · Esc releases\nWhite glyphs can be cut · dark glyphs must be dodged"
	var dbg := ""
	if is_instance_valid(player):
		var cy := rad_to_deg(player.cam_yaw.rotation.y)
		dbg = "  ·  pos %.0f,%.0f,%.0f  cam %.0f°  %s" % [player.global_position.x, player.global_position.y, player.global_position.z, cy, Player.State.keys()[player.state]]
	info.text = "%s\n%d fps%s" % [controls, Engine.get_frames_per_second(), dbg]
	info.modulate.a = clampf(1.6 - _t / 20.0, 0.35, 1.0)
	# Intro lines: fade in over 1 s, hold, fade out by 9 s.
	intro.modulate.a = clampf(minf(_t, 9.0 - _t), 0.0, 1.0)
	intro.visible = intro.modulate.a > 0.0
