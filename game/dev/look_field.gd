extends Node3D
# Saltgrass Downs look check without the web export (art05): the roads and finger posts.
#   godot ... res://dev/look_field.tscn -- <out_dir>   -> fd_*.png
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var shots: Array = [
	["waystone", Vector3(1.5, 2.6, -1.5), Vector3(0, 1.6, -8)],
	["waystone_wide", Vector3(-7, 4.0, 2), Vector3(2, 1.2, -10)],
	["ruin", Vector3(2, 3.0, 12), Vector3(12, 1.5, 6)],
	["chapel", Vector3(24, 5.0, 16), Vector3(42, 0.5, 6)],
	["downs_west", Vector3(0, 6.0, -10), Vector3(-40, 2.0, -14)],
	["high", Vector3(-10, 30.0, 40), Vector3(10, 0, -12)],
	["lane_south", Vector3(0.5, 2.0, 34), Vector3(0, 1.4, 60)],
	["road_north", Vector3(0.5, 3.0, -18), Vector3(0, 1.0, -40)],
	["sign_north", Vector3(-1.0, 1.8, -26), Vector3(2.8, 1.9, -32)],
	["road_south", Vector3(0.5, 3.0, 26), Vector3(0, 1.0, 46)],
	["arena_view", Vector3(0, 4.5, 9), Vector3(0, 1.0, -20)],
	["end", Vector3(0, 4.5, 9), Vector3(0, 1.0, -20)],
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	add_child(load("res://scenes/main.tscn").instantiate())
	cam = Camera3D.new()
	cam.fov = 65
	add_child(cam)

func _process(_d: float) -> void:
	f += 1
	if f < 12:
		return
	var i := (f - 12) / 3
	var ph := (f - 12) % 3
	if i >= shots.size():
		get_tree().quit()
		return
	if ph == 0 and i == 2:
		var pro := get_child(0).get_node_or_null("Prologue")
		if pro:
			pro.call("_kindle_waystone", true) # the rest of the shots in colour (the stone lit)
	if ph == 0:
		cam.global_position = shots[i][1]
		cam.look_at(shots[i][2])
		cam.make_current()
	elif ph == 2:
		get_viewport().get_texture().get_image().save_png("%s/fd_%s.png" % [out_dir, shots[i][0]])
		# art21 P2.4: the draw-call / triangle budget per view (the frame just drawn with this camera)
		print("LOOKFIELD perf %s draw_calls %d primitives %d" % [shots[i][0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
