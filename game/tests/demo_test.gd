## The demo driver (autoload `Demo`, tools/record_clip.sh) must be inert in normal play: no flag -> not active, the
## real save path is untouched, no input is held. Also checks the HUD card no longer carries the prototype title or
## the debug line (that one needs qa=debug).
extends Node

func _ready() -> void:
	var demo := get_node_or_null("/root/Demo")
	var ok := true
	var why := ""
	if demo == null or demo.active or demo.is_processing():
		ok = false; why += " demo-active"
	if Save.path != "user://pale_atlas_save.json":
		ok = false; why += " save-path"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in 30:
		await get_tree().physics_frame
	for a in ["move_left", "move_right", "move_forward", "move_back", "light", "heavy", "dodge", "jump"]:
		if InputMap.has_action(a) and Input.is_action_pressed(a):
			ok = false; why += " held:" + a
	var info := main.get_node("HUD/Info") as Label
	if info.text.contains("prototype") or info.text.contains("fps"):
		ok = false; why += " hud-text"
	if not info.text.contains("lantern flare"):
		ok = false; why += " hud-controls"
	# art loop 6 (eval 05 MUST 1): the controls hint must read on any sky: light text on a dark plate
	var plate := info.get_theme_stylebox("normal") as StyleBoxFlat
	if not info.has_meta("plate") or plate == null or plate.bg_color.a < 0.4 or plate.bg_color.get_luminance() > 0.2:
		ok = false; why += " hud-plate"
	if info.get_theme_color("font_color").get_luminance() < 0.7:
		ok = false; why += " hud-text-dark"
	print("demo inert, hud ok" if ok else "problems:" + why)
	print("PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
