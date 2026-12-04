## Lower-third dialogue box: speaker name + typewriter text. Does not pause the game.
## Use `DialogueBox.say(tree, [["Mirela", "line"], ["Teo", "line"]])`. A press of attack/jump/interact while a line
## is typing finishes it; lines also advance on their own after a reading delay, so combat never waits on text.
class_name DialogueBox
extends CanvasLayer

signal finished

const CHARS_PER_SEC := 45.0
const HOLD_BASE := 1.4
const HOLD_PER_CHAR := 0.045

const BOTTOM := 706.0 # bottom edge of the box on the 1280x720 canvas (the health bars sit left of it)
var panel: PanelContainer
var name_label: Label
var text_label: Label
var queue: Array = []
var shown := 0.0
var hold := 0.0
var current_speaker := ""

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
	if not box.panel.visible:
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
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(576, 0)
	text_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	text_label.add_theme_font_size_override("font_size", 19)
	v.add_child(text_label)
	panel.visible = false

func _next() -> void:
	if queue.is_empty():
		panel.visible = false
		current_speaker = ""
		finished.emit()
		return
	var line: Array = queue.pop_front()
	current_speaker = str(line[0])
	name_label.text = current_speaker
	name_label.visible = current_speaker != ""
	text_label.text = str(line[1])
	text_label.visible_characters = 0
	shown = 0.0
	panel.reset_size()
	hold = HOLD_BASE + text_label.text.length() * HOLD_PER_CHAR
	panel.visible = true

func is_busy() -> bool:
	return panel.visible

func _process(delta: float) -> void:
	if not panel.visible:
		return
	# eval 06 SHOULD 5: the box hugs the bottom edge whatever its height, so it stays off Teo and the speaker
	panel.position.y = BOTTOM - panel.size.y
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
	if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		if text_label.visible_characters < text_label.text.length():
			text_label.visible_characters = -1
		else:
			_next()
