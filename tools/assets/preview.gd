extends SceneTree
# Quick look at a character file: godot --path game -s ../tools/assets/preview.gd -- res://assets/characters/teo/teo.gltf out.png [anim_lib.glb clip time]
# Run under xvfb (see tools/assets/README.md). Renders front / three-quarter / side / back in one frame.
var frames := 0
var out := "preview.png"

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1] if a.size() > 1 else out
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.27, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	root3.add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 6)
	floor_m.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.3)
	floor_m.material_override = fm
	root3.add_child(floor_m)
	var ps: PackedScene = load(a[0])
	var angles := [0.0, 40.0, 90.0, 180.0]
	for i in angles.size():
		var m: Node3D = ps.instantiate()
		m.position = Vector3((i - 1.5) * 1.15, 0, 0)
		m.rotation_degrees.y = angles[i]
		root3.add_child(m)
		if a.size() > 4:
			var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
			var lib_scene: Node = (load(a[2]) as PackedScene).instantiate()
			var ap: AnimationPlayer = lib_scene.find_child("AnimationPlayer", true, false)
			var anim: Animation = ap.get_animation(a[3])
			var t := float(a[4])
			for tr in anim.get_track_count():
				var path := anim.track_get_path(tr)
				var bone := sk.find_bone(path.get_concatenated_subnames())
				if bone < 0:
					continue
				if anim.track_get_type(tr) == Animation.TYPE_ROTATION_3D:
					sk.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(tr, t))
				elif anim.track_get_type(tr) == Animation.TYPE_POSITION_3D:
					sk.set_bone_pose_position(bone, anim.position_track_interpolate(tr, t))
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.95, 4.3)
	cam.fov = 30
	root3.add_child(cam)
	cam.make_current()

func _process(_d: float) -> bool:
	frames += 1
	if frames == 6:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false
