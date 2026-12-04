extends Node3D
# Fly-through of the hub for a clip (art05): godot ... res://dev/clip_world.tscn -- <out_dir>  -> f_0000.png ...
# then ffmpeg -framerate 20 -i f_%04d.png clip.mp4 (tools/assets/look.sh <out> clip does both).
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
const FRAMES := 120
const KEYS := [
	[Vector3(-24, 1.9, 0.6), Vector3(-6, 2.0, 0)],
	[Vector3(-13, 2.0, 0.8), Vector3(0, 2.2, -2)],
	[Vector3(-5, 2.3, 4.5), Vector3(4, 2.0, -6)],
	[Vector3(2, 2.6, 8.5), Vector3(6, 2.2, -8)],
	[Vector3(9, 3.2, 6.5), Vector3(0, 1.5, -1)],
	[Vector3(13, 5.5, -2), Vector3(-4, 1.0, 0)],
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	add_child(load("res://scenes/thistlecombe.tscn").instantiate())
	cam = Camera3D.new()
	cam.fov = 62
	add_child(cam)

func _at(col: int, t: float) -> Vector3:
	var n := KEYS.size() - 1
	var x := clampf(t, 0.0, 0.9999) * n
	var i := int(x)
	var u := x - i
	var p0: Vector3 = KEYS[maxi(i - 1, 0)][col]
	var p1: Vector3 = KEYS[i][col]
	var p2: Vector3 = KEYS[i + 1][col]
	var p3: Vector3 = KEYS[mini(i + 2, n)][col]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)

func _process(_d: float) -> void:
	f += 1
	if f == 3: # no HUD, quest log or name tags in the clip
		for c in find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	var k := f - 20
	if k < 0:
		k = -1
	if k >= FRAMES:
		get_tree().quit()
		return
	var t := maxf(k, 0) / float(FRAMES)
	t = t * t * (3.0 - 2.0 * t)
	cam.global_position = _at(0, t)
	cam.look_at(_at(1, t))
	cam.make_current()
	if k >= 1:
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, k - 1])
