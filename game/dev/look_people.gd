extends Node
# Close-ups of the cast without the web export (art pass iteration 3). Same recipe as dev/look.gd:
# LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#   --resolution 1280x720 --fixed-fps 30 res://dev/look_people.tscn -- <out_dir>     (tools/assets/look.sh <out> people)
const EXTRA := 40 # frames of eye close-ups before the older shots
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var hub_scene: Node
var hub: Node
var p: Player
var field: Node

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	Save.path = "user://look_people_save.json"
	Save.delete()
	Save.data = Save._fresh()
	hub_scene = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hub_scene)
	hub = hub_scene.get_node("Hub")
	hub.travel_enabled = false
	p = hub_scene.get_node("Player")
	cam = Camera3D.new()
	cam.fov = 38
	add_child(cam)

func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/pp_%s.png" % [out_dir, n])

## Camera in front of a person (their own facing), `dist` away, aimed at `aim_h` above their feet.
func _front(h: Node3D, dist: float, aim_h: float, side := 0.0, up := 0.0) -> void:
	var yaw := h.global_rotation.y + side
	cam.make_current()
	cam.global_position = h.global_position + Vector3(sin(yaw), 0, cos(yaw)) * dist + Vector3(0, aim_h + up, 0)
	cam.look_at(h.global_position + Vector3(0, aim_h, 0))

func _physics_process(_d: float) -> void:
	f += 1
	if hub and hub.people.has("Mirela") and f - EXTRA < 213:
		var mirela: Npc = hub.people["Mirela"][0]
		var oona: Npc = hub.people["Oona"][0]
		var pip: Npc = hub.people["Children"][0]
		var wren: Npc = hub.people["Children"][1]
		match f: # eye close-ups first (pchr): open, shut, turned; then the children's eyes
			4:
				p.global_position = Vector3(30, 1, 30)
				cam.fov = 16
				_front(mirela, 0.9, mirela.eye_height() + 0.02, 0.25)
			12: _shot("eyes_open")
			13:
				mirela.set_process(false)
				mirela.human.face.shut = true
			16:
				_shot("eyes_shut")
				mirela.human.face.shut = false
				mirela.human.face.frozen = true
				mirela.human.face.look_at_angles(0.45, 0.0)
			22:
				_shot("eyes_left")
				mirela.human.face.frozen = false
				mirela.set_process(true)
				_front(pip, 0.9, pip.eye_height() - 0.05, -0.3)
			30:
				_shot("pip_eyes")
				_front(wren, 0.9, wren.eye_height() - 0.05, -0.3)
			38:
				_shot("wren_eyes")
				cam.fov = 38
		match f - EXTRA:
			4:
				p.global_position = Vector3(30, 1, 30) # Teo far away: nobody looks at him
				_front(mirela, 1.25, 1.5)
			14: _shot("mirela_face")
			15: _front(mirela, 3.6, 0.9, 0.5)
			22: _shot("mirela_full")
			23: _front(mirela, 3.6, 0.9, 2.6)
			30: _shot("mirela_back")
			31: _front(oona, 1.25, 1.47)
			38: _shot("oona_face")
			39: _front(oona, 3.6, 0.9, 0.5)
			46: _shot("oona_full")
			47: _front(oona, 3.6, 0.9, 2.5)
			54: _shot("oona_back")
			55:
				cam.global_position = (pip.global_position + wren.global_position) * 0.5 + Vector3(0.3, 0.9, 2.6)
				cam.look_at((pip.global_position + wren.global_position) * 0.5 + Vector3(0, 0.62, 0))
			62: _shot("children")
			63: _front(wren, 0.85, 1.0, 1.0)
			70: _shot("wren_face")
			71: _front(pip, 0.85, 1.07, -1.0)
			78: _shot("pip_face")
			79: # Teo walks up on Mirela's left: head look only
				var yaw := mirela.global_rotation.y
				p.global_position = mirela.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 1.7 + Vector3(cos(yaw), 0, -sin(yaw)) * 1.5 + Vector3(0, 0.95, 0)
				_front(mirela, 3.4, 1.15, -0.25)
			120: _shot("mirela_headlook")
			121:
				hub.talk("Mirela")
			175: # over Teo's shoulder while she talks
				var d := (mirela.global_position - p.global_position).normalized()
				cam.global_position = p.global_position - d * 1.5 + Vector3(-d.z, 0, d.x) * 0.7 + Vector3(0, 0.75, 0)
				cam.look_at(mirela.global_position + Vector3(0, 1.35, 0))
			190: _shot("mirela_talk")
			191:
				var d2 := (mirela.global_position - p.global_position).normalized()
				cam.global_position = (mirela.global_position + p.global_position) * 0.5 + Vector3(-d2.z, 0, d2.x) * 4.2 + Vector3(0, 1.3, 0)
				cam.look_at((mirela.global_position + p.global_position) * 0.5 + Vector3(0, 0.95, 0))
			200: _shot("mirela_teo_two_shot")
			201: # the village from above the square: everyone in one frame
				cam.fov = 55
				cam.global_position = Vector3(-4, 7.5, 13)
				cam.look_at(Vector3(1, 0.8, -1))
			210: _shot("square")
			212:
				var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
				if box:
					box.queue.clear()
					box._next()
				p.global_position = Vector3(30, 1, 30)
	# art20 P2: the townsfolk, full length from their front-left, and the sitter from the side (hips on the seat)
	if hub and f - EXTRA >= 213 and f - EXTRA < 262:
		var folk := ["Hobb", "Sefa", "Ilse", "Dunn", "Garrow"]
		var k := f - EXTRA - 213
		var i := k / 8
		if i < folk.size() and hub.people.has(folk[i]):
			var h: Npc = hub.people[folk[i]][0]
			if k % 8 == 0:
				cam.fov = 38
				_front(h, 3.2, 0.85, 0.45)
			elif k % 8 == 7:
				_shot("folk_" + folk[i].to_lower())
		elif i == folk.size() and hub.people.has("Sefa"):
			var sefa: Npc = hub.people["Sefa"][0]
			if k % 8 == 0:
				_front(sefa, 2.4, 0.55, 1.5)
			elif k % 8 == 7:
				_shot("folk_sefa_side")
	if hub and f - EXTRA == 262:
		hub_scene.queue_free()
		hub = null
	if f - EXTRA == 266:
		field = load("res://scenes/main.tscn").instantiate()
		field.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
		add_child(field)
		p = field.get_node("Player")
	if f - EXTRA == 272:
		var m: Node3D = field.get_node("Mirela")
		p.global_position = m.global_position + Vector3(1.2, 0.95, 2.4)
	if f - EXTRA == 340:
		var m2: Node3D = field.get_node("Mirela")
		cam.fov = 45
		cam.make_current()
		cam.global_position = (m2.global_position + p.global_position) * 0.5 + Vector3(-3.6, 1.5, 3.4)
		cam.look_at((m2.global_position + p.global_position) * 0.5 + Vector3(0, 1.0, 0))
	if f - EXTRA == 350:
		_shot("waystone_mirela_teo")
	if f - EXTRA == 351: # Teo's face, for the "does he read 17" question
		cam.fov = 30
		var yaw2: float = p.body.global_rotation.y + 0.45
		cam.global_position = p.global_position + Vector3(sin(yaw2), 0, cos(yaw2)) * 1.25 + Vector3(0, 0.62, 0)
		cam.look_at(p.global_position + Vector3(0, 0.6, 0))
	if f - EXTRA == 360:
		_shot("teo_face")
	if f - EXTRA == 361:
		var yaw3: float = p.body.global_rotation.y + 1.5
		cam.global_position = p.global_position + Vector3(sin(yaw3), 0, cos(yaw3)) * 1.25 + Vector3(0, 0.62, 0)
		cam.look_at(p.global_position + Vector3(0, 0.6, 0))
	if f - EXTRA == 370:
		_shot("teo_face_side")
		_shot("end")
	if f - EXTRA > 372:
		Save.delete()
		get_tree().quit()
