## Registers the game's input actions in code, so project.godot stays readable.
## Keyboard + mouse and gamepad (Xbox layout) are bound for every action.
class_name InputSetup
extends RefCounted

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"dodge": [KEY_SHIFT],
	"pause": [KEY_ESCAPE],
}
const PAD_AXES := {
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
}
const PAD_BUTTONS := {
	"jump": JOY_BUTTON_A,
	"dodge": JOY_BUTTON_B,
	"pause": JOY_BUTTON_START,
}

static func ensure() -> void:
	var names := {}
	for n in KEYS: names[n] = true
	for n in PAD_AXES: names[n] = true
	for n in PAD_BUTTONS: names[n] = true
	for action in names:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for k in KEYS.get(action, []):
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		if PAD_AXES.has(action):
			var ax := InputEventJoypadMotion.new()
			ax.axis = PAD_AXES[action][0]
			ax.axis_value = PAD_AXES[action][1]
			InputMap.action_add_event(action, ax)
		if PAD_BUTTONS.has(action):
			var b := InputEventJoypadButton.new()
			b.button_index = PAD_BUTTONS[action]
			InputMap.action_add_event(action, b)
