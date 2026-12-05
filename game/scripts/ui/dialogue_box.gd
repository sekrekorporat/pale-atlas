## Lower-third dialogue box: speaker name + typewriter text. Does not pause the game.
## Use `DialogueBox.say(tree, [["Mirela", "line"], ["Teo", "line"]])`. A press of attack/jump/interact while a line
## is typing finishes it; lines also advance on their own after a reading delay, so combat never waits on text.
## art14 (B2b): `DialogueBox.ask(tree, speaker, options)` puts a short choice list right above the box (after any lines
## already queued) and emits `chosen(index)`; the listener may `say()` the answer. While the list is open the box is
## busy, nothing auto-advances and Teo stands still (`player.input_locked`). Cancel (Esc / pad B) picks the LAST option.
## art14 (B2a, QA12-09): a press the box uses is marked handled, and a press that closes the box keeps it "busy" for a
## short grace (contents already hidden), so the same F/Space never both closes a line and starts a talk or a jump.
## art17b (spec 17 B1, real game: Replicant shows lines said during play as ONE 27 px strip, Automata as one subtitle
## line; only real talks get a big band): two layouts. STRIP (default) = a line said while Teo is free (no NPC talk
## focus, no choice list): one line of 17 px text with the speaker as an amber prefix, on a plate <= 620x30 at
## (24, 668) bottom-left, wrapping to two lines at most (<= 620x52, growing upward). BOX (the old 620x110 lower third,
## bottom centre) only while the player has a talk focus or a choice list is open. Typing, holds and advance unchanged.
class_name DialogueBox
extends CanvasLayer

signal finished
signal chosen(index: int)

const ASK := "\u0001ask" # queue marker for a choice list: [ASK, speaker, options]
const CLOSE_GRACE := 0.15 # s the box stays busy (invisible) after a press closed it
const EMBER := Color(0.949, 0.627, 0.290) # #f2a04a
const ASH := Color(0.910, 0.894, 0.855) # #e8e4da
const PLATE := Color(20.0 / 255.0, 20.0 / 255.0, 24.0 / 255.0, 0.62)
const CHOICE_LINE := 30.0

const CHARS_PER_SEC := 45.0
const HOLD_BASE := 1.4
const HOLD_PER_CHAR := 0.045

const BOTTOM := 706.0 # bottom edge of the BOX on the 1280x720 canvas
## STRIP layout (art17b B1)
const STRIP_POS := Vector2(24, 668) # top-left of a one-line strip
const STRIP_W := 620.0 # max plate width
const STRIP_FONT := 17
const STRIP_PAD := Vector4(10, 12, 3, 3) # left, right, top, bottom content margins
var strip := true # current layout: true = STRIP, false = BOX
var strip_name: Label # the amber "Teo" prefix of a strip line
var _row: HBoxContainer
var _box_style: StyleBoxFlat
var _strip_style: StyleBoxFlat
var _too_long := false # this line needs more than 2 strip lines: it takes the BOX instead
var panel: PanelContainer
var name_label: Label
var text_label: Label
var queue: Array = []
var shown := 0.0
var hold := 0.0
var current_speaker := ""
## choice list (art14 B2b)
var choosing := false
var options := PackedStringArray()
var selected := 0
var choice_plate: PanelContainer
var _rows: Array = [] # [HBoxContainer, chevron Label, text Label] per option
var _grace := 0.0

static func get_or_make(tree: SceneTree) -> DialogueBox:
	var box := tree.get_first_node_in_group("dialogue_box") as DialogueBox
	if box == null:
		box = DialogueBox.new()
		var host: Node = tree.current_scene if tree.current_scene else tree.root
		host.add_child(box)
	return box

static func say(tree: SceneTree, lines: Array) -> DialogueBox:
	var box := get_or_make(tree)
	box.queue.append_array(lines)
	if not box.panel.visible or box._grace > 0.0:
		box._grace = 0.0
		box.panel.modulate.a = 1.0
		box._next()
	return box

## A choice list (≤ 4 lines) after whatever is queued. Returns the box; connect `chosen` (CONNECT_ONE_SHOT) for the answer.
static func ask(tree: SceneTree, speaker: String, opts: PackedStringArray) -> DialogueBox:
	var box := get_or_make(tree)
	var o := PackedStringArray()
	for k in mini(opts.size(), 4):
		o.append(opts[k])
	box.queue.append([ASK, speaker, o])
	if not box.panel.visible or box._grace > 0.0:
		box._grace = 0.0
		box.panel.modulate.a = 1.0
		box._next()
	return box

func _ready() -> void:
	add_to_group("dialogue_box")
	layer = 5
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.1, 0.72)
	sb.border_color = Color(0.92, 0.9, 0.82, 0.5)
	sb.border_width_top = 1
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	_box_style = sb
	var ss := StyleBoxFlat.new()
	ss.bg_color = Color(0.08, 0.08, 0.1, 0.72)
	ss.set_corner_radius_all(4)
	ss.content_margin_left = STRIP_PAD.x
	ss.content_margin_right = STRIP_PAD.y
	ss.content_margin_top = STRIP_PAD.z
	ss.content_margin_bottom = STRIP_PAD.w
	_strip_style = ss
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(330, BOTTOM - 96)
	panel.custom_minimum_size = Vector2(620, 96)
	panel.size = Vector2(620, 96)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	name_label = Label.new()
	name_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.5))
	name_label.add_theme_font_size_override("font_size", 15)
	v.add_child(name_label)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	v.add_child(_row)
	strip_name = Label.new()
	strip_name.add_theme_color_override("font_color", EMBER)
	strip_name.add_theme_font_size_override("font_size", STRIP_FONT)
	strip_name.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	strip_name.visible = false
	_row.add_child(strip_name)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(576, 0)
	text_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	text_label.add_theme_font_size_override("font_size", 19)
	# art17b: shape the WHOLE line up front, so the plate has its final size while the line types in
	text_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_row.add_child(text_label)
	panel.visible = false
	_build_choice_plate()

## Bottom edge of the strip plate: 22 px above the bottom of the visible rect (y 698 at 720 high; top of a one-line
## plate = STRIP_POS.y 668).
func _strip_bottom() -> float:
	var h := get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	return h - (720.0 - STRIP_POS.y - 30.0)

## STRIP while Teo is free; BOX while he talks to someone (player.talk_focus) or a choice list is open.
func _want_strip() -> bool:
	if choosing or _too_long:
		return false
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p != null and is_instance_valid(p.get("talk_focus")):
		return false
	return true

## Lay the panel out for the current line in STRIP or BOX form (sizes, fonts, position).
func _layout(want_strip: bool) -> void:
	strip = want_strip
	if strip:
		panel.add_theme_stylebox_override("panel", _strip_style)
		panel.custom_minimum_size = Vector2.ZERO
		name_label.visible = false
		strip_name.text = current_speaker
		strip_name.visible = current_speaker != ""
		text_label.add_theme_font_size_override("font_size", STRIP_FONT)
		text_label.add_theme_constant_override("line_spacing", -2)
		var room := STRIP_W - STRIP_PAD.x - STRIP_PAD.y
		if strip_name.visible:
			room -= strip_name.get_combined_minimum_size().x + 8.0
		var font := text_label.get_theme_font("font")
		var w := font.get_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, STRIP_FONT).x + 2.0
		text_label.custom_minimum_size = Vector2(minf(w, room), 0)
		if w > room * 2.0 - 40.0: # more than two strip lines (word wrap loses up to ~a word per line): use the BOX
			_too_long = true
			_layout(false)
			return
		panel.size = Vector2.ZERO
		panel.reset_size()
		panel.position = Vector2(STRIP_POS.x, _strip_bottom() - panel.size.y)
	else:
		panel.add_theme_stylebox_override("panel", _box_style)
		panel.custom_minimum_size = Vector2(620, 96)
		strip_name.visible = false
		name_label.text = current_speaker
		name_label.visible = current_speaker != ""
		text_label.add_theme_font_size_override("font_size", 19)
		text_label.remove_theme_constant_override("line_spacing")
		text_label.custom_minimum_size = Vector2(576, 0)
		panel.size = Vector2.ZERO
		panel.reset_size()
		panel.position = Vector2(330, BOTTOM - panel.size.y)

func _build_choice_plate() -> void:
	choice_plate = PanelContainer.new()
	choice_plate.name = "Choices"
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLATE
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	choice_plate.add_theme_stylebox_override("panel", sb)
	choice_plate.mouse_filter = Control.MOUSE_FILTER_PASS
	choice_plate.visible = false
	add_child(choice_plate)
	var col := VBoxContainer.new()
	col.name = "Rows"
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	choice_plate.add_child(col)

func _open_choice(speaker: String, opts: PackedStringArray) -> void:
	choosing = true
	options = opts
	selected = 0
	current_speaker = speaker
	name_label.text = speaker
	name_label.visible = speaker != ""
	# the line before the list stays on screen in full (the question it answers); alone, the box shows the name only
	text_label.visible_characters = -1
	text_label.visible = text_label.text != ""
	_layout(false)
	panel.visible = true
	panel.modulate.a = 1.0
	var col := choice_plate.get_node("Rows") as VBoxContainer
	for c in col.get_children():
		c.queue_free()
	_rows.clear()
	for k in opts.size():
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, CHOICE_LINE)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var chev := Label.new()
		chev.text = "›"
		chev.custom_minimum_size = Vector2(18, 0)
		chev.add_theme_font_size_override("font_size", 18)
		chev.add_theme_color_override("font_color", EMBER)
		chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := Label.new()
		t.text = opts[k]
		t.add_theme_font_size_override("font_size", 18)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chev)
		row.add_child(t)
		col.add_child(row)
		var idx := k
		row.mouse_entered.connect(func(): _select(idx))
		row.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				_pick(idx))
		_rows.append([row, chev, t])
	choice_plate.reset_size()
	choice_plate.visible = true
	_select(0)
	_place_choices()
	_lock_player(true)

func _place_choices() -> void:
	var h := CHOICE_LINE * options.size() + 12.0
	choice_plate.size = Vector2(maxf(choice_plate.size.x, 300.0), h)
	choice_plate.position = Vector2(panel.position.x, BOTTOM - panel.size.y - 8.0 - h)

func _select(i: int) -> void:
	if options.is_empty():
		return
	selected = posmod(i, options.size())
	for k in _rows.size():
		var on := k == selected
		(_rows[k][1] as Label).modulate.a = 1.0 if on else 0.0
		(_rows[k][2] as Label).add_theme_color_override("font_color", Color(1, 1, 1) if on else Color(ASH.r, ASH.g, ASH.b, 0.75))

## Confirm option i: the list closes, `chosen(i)` fires; if nobody said anything in answer, the box closes.
func _pick(i: int) -> void:
	if not choosing:
		return
	choosing = false
	choice_plate.visible = false
	_lock_player(false)
	var idx := clampi(i, 0, maxi(options.size() - 1, 0))
	chosen.emit(idx)
	if not choosing: # the answer may open another list
		if queue.is_empty():
			_close_soft()
		else:
			_next()

func _lock_player(on: bool) -> void:
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p:
		p.set("input_locked", on) # no-op until player.gd has the field (MAIN 14's first commit)

## Close after a press: contents gone at once, the box stays busy for CLOSE_GRACE so the same press can't start
## anything else this frame (Teo's jump reads the key by polling, not as an event).
func _close_soft() -> void:
	queue.clear()
	panel.modulate.a = 0.0
	_grace = CLOSE_GRACE

func _next() -> void:
	if choosing: # tests and skips step past a list: that is a cancel (the last option)
		_pick(options.size() - 1)
		return
	_grace = 0.0
	panel.modulate.a = 1.0
	if queue.is_empty():
		panel.visible = false
		current_speaker = ""
		finished.emit()
		return
	var line: Array = queue.pop_front()
	if str(line[0]) == ASK:
		_open_choice(str(line[1]), line[2])
		return
	text_label.visible = true
	current_speaker = str(line[0])
	name_label.text = current_speaker
	name_label.visible = current_speaker != ""
	text_label.text = str(line[1])
	text_label.visible_characters = 0
	shown = 0.0
	_too_long = false
	_layout(_want_strip())
	hold = HOLD_BASE + text_label.text.length() * HOLD_PER_CHAR
	panel.visible = true
	DialogueBox.clock("line %s: %s" % [current_speaker, text_label.text.left(60)])

## art16 P1d: a console line with the game clock (physics frames / 60), read by tools/fresh_web.py on the live web
## build, where SwiftShader makes wall time useless.
static func clock(msg: String) -> void:
	print("Clock %.1f %s" % [Engine.get_physics_frames() / 60.0, msg])

func is_busy() -> bool:
	return panel.visible

func _process(delta: float) -> void:
	if not panel.visible:
		return
	if _grace > 0.0:
		_grace -= delta
		if _grace <= 0.0:
			_grace = 0.0
			_next()
		return
	# a talk focus can arrive a frame after the line (Npc sets it as it speaks): switch layout then
	if not choosing and _want_strip() != strip:
		_layout(not strip)
	# eval 06 SHOULD 5: the box hugs the bottom edge whatever its height, so it stays off Teo and the speaker
	if strip:
		panel.position = Vector2(STRIP_POS.x, _strip_bottom() - panel.size.y)
	else:
		panel.position.y = BOTTOM - panel.size.y
	if choosing: # no auto-advance while a choice is open
		_place_choices()
		return
	var total := text_label.text.length()
	if text_label.visible_characters < total and text_label.visible_characters != -1:
		shown += delta * CHARS_PER_SEC
		text_label.visible_characters = mini(int(shown), total)
	else:
		hold -= delta
		if hold <= 0.0:
			_next()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if _grace > 0.0:
		if _is_advance(event):
			get_viewport().set_input_as_handled()
		return
	if choosing:
		_choice_input(event)
		return
	if _is_advance(event):
		if text_label.visible_characters != -1 and text_label.visible_characters < text_label.text.length():
			text_label.visible_characters = -1
		elif queue.is_empty():
			_close_soft()
		else:
			_next()
		get_viewport().set_input_as_handled()

func _is_advance(event: InputEvent) -> bool:
	return event.is_action_pressed("interact") or event.is_action_pressed("jump")

static func _act(event: InputEvent, action: String) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)

func _choice_input(event: InputEvent) -> void:
	var used := true
	if _act(event, "ui_up") or _act(event, "move_forward"):
		_select(selected - 1)
	elif _act(event, "ui_down") or _act(event, "move_back"):
		_select(selected + 1)
	elif _act(event, "interact") or _act(event, "ui_accept") or _act(event, "jump"):
		_pick(selected)
	elif _act(event, "pause") or _act(event, "ui_cancel"):
		_pick(options.size() - 1)
	elif _act(event, "attack_light") and not (event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
		_pick(selected) # with the pointer captured a click can't hover a line: it confirms the selected one
	elif event is InputEventMouseButton or _act(event, "attack_heavy") or _act(event, "dodge") or _act(event, "magic"):
		pass # swallowed: no swing while choosing
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()
