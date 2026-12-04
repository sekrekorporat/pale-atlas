extends Node3D
# Hub frame cost without the web export (par-hub): loads the hub, lets it settle, prints draw calls / primitives
# for a few fixed views and a per-kind count of mesh surfaces.   tools/assets/look.sh <out> perf
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var hub: Node
const VIEWS := [
	["start", Vector3(0, 3.2, 9.0), Vector3(0, 1.2, 0)],
	["north", Vector3(-3, 2.2, 3), Vector3(4, 2.4, -14)],
	["west", Vector3(-6, 2.2, 0.5), Vector3(-30, 1.5, 0)],
	["over", Vector3(18, 26, 30), Vector3(0, 0, -2)],
	["line", Vector3(5.5, 1.9, 8.5), Vector3(7.8, 1.7, 12.8)],
	["mill", Vector3(3, 2.2, -7), Vector3(14, 9, -64)],
	["east", Vector3(-4, 2.4, 1), Vector3(16, 2.0, 2)],
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	hub = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub)
	cam = Camera3D.new()
	cam.fov = 65
	add_child(cam)

func _census(n: Node, acc: Dictionary, kind: String) -> void:
	var k := kind
	if n.has_meta("kit"):
		k = str(n.get_meta("kit"))
	elif n.name.begins_with("LanternPost") or n.name.begins_with("WashingLine") or n.name.begins_with("StoneWall") or n.name.begins_with("ShopSign") or n.name.begins_with("Batch"):
		k = str(n.name).rstrip("0123456789")
	elif n is Npc or n is Player:
		k = "people"
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as Node3D).is_visible_in_tree():
		var mi := n as MeshInstance3D
		var e: Array = acc.get(k, [0, 0, 0])
		e[0] += 1
		e[1] += mi.mesh.get_surface_count()
		for s in mi.mesh.get_surface_count():
			var va: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			e[2] += va.size()
		acc[k] = e
	elif n is MultiMeshInstance3D:
		acc["mm:" + n.name] = [1, 1, (n as MultiMeshInstance3D).multimesh.instance_count]
	for c in n.get_children():
		_census(c, acc, k)

func _process(_d: float) -> void:
	f += 1
	var vi := (f - 30) / 12
	if f < 30:
		return
	if vi >= VIEWS.size():
		var acc := {}
		_census(hub, acc, "other")
		var keys := acc.keys()
		keys.sort_custom(func(a, b): return acc[a][1] > acc[b][1])
		var tot := 0
		for k in keys:
			tot += acc[k][1]
			print("PERF kind %-16s meshes %4d surfaces %4d verts %7d" % [k, acc[k][0], acc[k][1], acc[k][2]])
		print("PERF surfaces total %d" % tot)
		get_viewport().get_texture().get_image().save_png(out_dir + "/pf_end.png")
		get_tree().quit()
		return
	var v: Array = VIEWS[vi]
	if (f - 30) % 12 == 0:
		cam.look_at_from_position(v[1], v[2])
		cam.make_current()
	if (f - 30) % 12 == 10:
		print("PERF view %-6s draw calls %d, tris %d k, objects %d" % [v[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		get_viewport().get_texture().get_image().save_png(out_dir + "/pf_" + v[0] + ".png")
