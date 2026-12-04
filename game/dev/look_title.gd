extends Node
# Title look check without the web export (art12 side a): one native frame of the title scene (backdrop + menu).
#   godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 res://dev/look_title.tscn -- <out_dir> [name]
#   -> <out_dir>/<name>.png (default title_native.png), after the fade-in has finished and the scene has run ~2 s.
var out_dir := "/tmp"
var out_name := "title_native"
var f := 0
var title: Control

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		out_name = args[1]
	title = load("res://scenes/title.tscn").instantiate()
	add_child(title)

func _process(_d: float) -> void:
	f += 1
	if f == 2 and title.has_method("_skip_fade"):
		title.call("_skip_fade") # the menu at its end state (the fade is wall-clock driven)
	if f == 60:
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, out_name])
		print("look_title: saved %s/%s.png %dx%d" % [out_dir, out_name, img.get_width(), img.get_height()])
	if f >= 62:
		get_tree().quit()
