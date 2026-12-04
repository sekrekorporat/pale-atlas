class_name VolumeRows
extends RefCounted
## art15 P5 (QA14-07): the Music / Sound sliders, built into any container. Used by the pause card's Options page
## (hud.gd); the title screen keeps its own rows this round (round 16 points title_screen.gd here).
## Bound to Save.set_volumes, which applies the buses and saves the settings file at once ("Delete save" keeps them).
## Keyboard / pad: up/down moves between the rows (normal focus), left/right changes by STEP.
## Real game: both keep the volume settings inside the pause menu (automata GUIDE §3 System tab; replicant GUIDE §2).

const STEP := 0.1
const TEXT_COL := Color(0.93, 0.9, 0.82)

static func build(parent: Control) -> void:
	_row(parent, "Music", Save.music_volume, func(v: float) -> void: Save.set_volumes(v, Save.sound_volume))
	_row(parent, "Sound", Save.sound_volume, func(v: float) -> void: Save.set_volumes(Save.music_volume, v))

static func _row(parent: Control, text: String, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.name = text + "Row"
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(80, 0)
	l.add_theme_color_override("font_color", TEXT_COL)
	row.add_child(l)
	var s := HSlider.new()
	s.name = text + "Volume"
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = STEP # keyboard / pad left-right move by one step (Godot 4 sliders have no separate keyboard step)
	s.custom_minimum_size = Vector2(240, 24)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_ALL
	s.value = value
	s.value_changed.connect(cb)
	row.add_child(s)
	return s
