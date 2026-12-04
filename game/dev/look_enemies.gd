extends Node3D
# Close-ups of the Pale-born without the web export (art pass iteration 4):
#   tools/assets/look.sh <out_dir> enemies   -> en_*.png
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var hare: ChalkHare
var hare2: ChalkHare
var hare3: ChalkHare
var smudge: Smudge
var moth: ChoirMoth
var dummy: Node3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.64, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.82, 0.86)
	env.ambient_light_energy = 0.7
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.5, 0.5, 0.47)
	ground.material_override = gm
	add_child(ground)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var wb := WorldBoundaryShape3D.new()
	cs.shape = wb
	sb.add_child(cs)
	sb.collision_layer = Layers.bit(Layers.WORLD)
	add_child(sb)
	dummy = Node3D.new()
	dummy.add_to_group("player")
	add_child(dummy)
	dummy.global_position = Vector3(0, 0.9, 60)
	hare = ChalkHare.new()
	add_child(hare)
	hare.global_position = Vector3(0, 0, 0)
	hare2 = ChalkHare.new()
	add_child(hare2)
	hare2.global_position = Vector3(1.6, 0, 0)
	hare3 = ChalkHare.new()
	add_child(hare3)
	hare3.global_position = Vector3(3.2, 0, 0)
	smudge = Smudge.new()
	add_child(smudge)
	smudge.global_position = Vector3(-10, 0, 0)
	moth = ChoirMoth.new()
	add_child(moth)
	moth.global_position = Vector3(-30, 1.5, 0)
	moth.hold = true
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.make_current()

func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/en_%s.png" % [out_dir, n])

func _look(target: Vector3, from: Vector3) -> void:
	cam.global_position = target + from
	cam.look_at(target)

func _freeze(h: ChalkHare, st: int) -> void:
	h.state = st
	h.t = 99.0
	h.lunge_dir = Vector3(0, 0, 1)
	h.velocity = Vector3.ZERO
	if st == ChalkHare.WINDUP:
		h.telegraph(99.0)

func _physics_process(_d: float) -> void:
	f += 1
	# hares stay put: keep them in a wander with no speed unless posed
	if f < 40:
		for h in [hare, hare2, hare3]:
			h.state = ChalkHare.WANDER
			h.t = 5.0
			h.wander_dir = Vector3(0, 0, 0.001)
	match f:
		6: _look(Vector3(0, 0.55, 0), Vector3(1.3, 0.45, 1.9))
		16: _shot("hare_idle")
		17: _look(Vector3(0, 0.5, 0), Vector3(-2.4, 0.3, 0.2))
		24: _shot("hare_side")
		25: _look(Vector3(0, 0.5, 0), Vector3(-1.2, 0.9, -1.8))
		32: _shot("hare_back")
		40:
			_freeze(hare, ChalkHare.WINDUP)
			_freeze(hare2, ChalkHare.LUNGE)
			_freeze(hare3, ChalkHare.RECOVER)
			_look(Vector3(1.6, 0.5, 0), Vector3(1.2, 1.0, 4.2))
		41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54:
			hare2.velocity = Vector3.ZERO
			hare2.global_position = Vector3(1.6, 0, 0)
			hare2.t = 99.0
		55:
			_shot("hare_states")
			# from above: the chalk lane on the ground and the two kinds of glyph shot
			_look(Vector3(0, 0.1, 1.5), Vector3(-1.6, 2.6, -1.7))
			GlyphShot.spawn(self, Vector3(-0.9, 0.5, 1.2), Vector3(0, 0, 1), GlyphShot.WHITE, 0.01)
			GlyphShot.spawn(self, Vector3(0.9, 0.5, 1.2), Vector3(0, 0, 1), GlyphShot.DARK, 0.01)
		56, 57, 58, 59, 60:
			hare.t = 0.05
			if f == 60:
				_shot("hare_lane")
		61:
			_look(Vector3(1.6, 0.5, 0), Vector3(1.2, 1.0, 4.2))
			hare2.state = ChalkHare.RECOVER
			hare3.health.hurt(999.0, null)
		70: _shot("hare_dissolve")
		72:
			dummy.global_position = Vector3(-10, 0.9, 9)
			smudge.cooldown = 9.0
			_look(Vector3(-10, 1.2, 0), Vector3(1.4, 0.5, 2.6))
		84: _shot("smudge")
		85:
			smudge.cooldown = 0.42
			smudge.pattern = 2
		88: _shot("smudge_tell")
		95: _look(Vector3(-30, 2.6, 0), Vector3(2.5, 4.5, 7.5))
		110: _shot("boss_top")
		111: _look(Vector3(-30, 2.6, 0), Vector3(0.0, 0.6, 8.0))
		120:
			_shot("boss_front")
			# art11 (spec 11 P5): one measurable fight frame: 9 m from the Cantor, at the lock-on camera's height (~2.5 m)
			_look(Vector3(-30, 2.6, 0), Vector3(0.0, -0.1, 9.0))
		125:
			_shot("cantor_fight")
			_look(Vector3(-30, 2.8, 0.3), Vector3(-1.6, 1.6, 3.2))
		130: _shot("boss_close")
		131:
			moth.telegraph(5.0)
			_look(Vector3(-30, 2.6, 0), Vector3(-3.5, 3.5, 6.0))
		140: _shot("boss_tell")
		141:
			moth._tell = 0.0
			moth.health.invulnerable = false
			moth.health.hp = moth.health.max_hp * 0.4
			moth._on_damaged(1.0, null)
		150: _shot("boss_hurt")
		151:
			moth.health.hp = 0.0
			moth.set_dissolve(0.45)
		158: _shot("boss_dissolve")
		160:
			_shot("end")
			get_tree().quit()
