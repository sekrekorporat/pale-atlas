extends Node
## art21 P2.4 (headless, no render): the Downs' triangle totals by node, to compare two trees before a render lands.
## Sums every visible MeshInstance3D (mesh triangles) and MultiMeshInstance3D (mesh triangles x visible instance count)
## in scenes/main.tscn after 3 frames. Prints "TRICOUNT <name> <tris>" per multimesh and a total.
## Run: godot --headless --path game res://dev/tri_count.tscn --fixed-fps 60 --quit-after 600

func _tris(m: Mesh) -> int:
	if m == null:
		return 0
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			n += idx.size() / 3
		else:
			n += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n

func _ready() -> void:
	Save.path = "user://tri_count_save.json"
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(scene)
	for i in 4:
		await get_tree().process_frame
	var total := 0
	var mm_total := 0
	for n in scene.find_children("*", "", true, false):
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).is_visible_in_tree():
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm:
				var c := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				var t := _tris(mm.mesh) * c
				print("TRICOUNT %s instances %d tris/inst %d tris %d" % [n.name, c, _tris(mm.mesh), t])
				mm_total += t
				total += t
		elif n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
			total += _tris((n as MeshInstance3D).mesh)
	print("TRICOUNT total %d (multimeshes %d)" % [total, mm_total])
	get_tree().quit()
