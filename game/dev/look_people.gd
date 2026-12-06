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

## art26a A0: LOOK_PEOPLE_ONLY=street renders only the play-camera street shots (street_start, street_square,
## street_stalls) + garrow_hobb + folk_garrow + folk_ilse (+ end), for one heavyq hold.
var street_mode := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	street_mode = OS.get_environment("LOOK_PEOPLE_ONLY") == "street"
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
	var img := get_viewport().get_texture().get_image()
	if img == null: # headless dry run: no frame to save, the printed lines still count
		print("LOOKPEOPLE noimage %s" % n)
		return
	img.save_png("%s/pp_%s.png" % [out_dir, n])

## Camera in front of a person (their own facing), `dist` away, aimed at `aim_h` above their feet.
func _front(h: Node3D, dist: float, aim_h: float, side := 0.0, up := 0.0) -> void:
	var yaw := h.global_rotation.y + side
	cam.make_current()
	cam.global_position = h.global_position + Vector3(sin(yaw), 0, cos(yaw)) * dist + Vector3(0, aim_h + up, 0)
	cam.look_at(h.global_position + Vector3(0, aim_h, 0))

var _hobb_home := []

## art25a A1.2: a two-shot must see both heads. Ray from the camera to each head against the world's colliders (the
## people's own bodies and Teo excluded); a hit more than 0.35 m short of the head = blocked (QA 23: Garrow seen through
## a fence). If blocked, the camera swings 30 degrees round the pair's midpoint (same distance and height) and tries
## again, up to 11 times. Prints "LOOKPEOPLE clear <shot> true|false <swings>" for the frame that is shot.
func _people_rids() -> Array[RID]:
	var ex: Array[RID] = []
	for n in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		var c := n as CollisionObject3D
		var q: Node = c
		while q != null and not (q is Npc) and not (q is Player):
			q = q.get_parent()
		if q != null:
			ex.append(c.get_rid())
	return ex

## art25a A1.2 (after the r2 render, 12:20): colliders alone miss what hid Garrow on that frame (the hub's tall grass
## tufts and fence boards have none). So a line is also blocked by a grass tuft taller than 0.35 m within 0.25 m of it
## (MultiMesh instances, tuft top from the mesh AABB) and by any mesh that is not a person (box under 80 m) it passes
## through (its triangles, where the line crosses its box). Each person is tested at the head and the chest.
var _tufts: Array = [] # [Vector3 base, float top_y]
var _props: Array = [] # [MeshInstance3D, global AABB]
var _faces := {} # mesh -> PackedVector3Array

func _occluders() -> void:
	_tufts.clear()
	_props.clear()
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree() or mmi.multimesh.instance_count > 60000:
			continue
		var top := mmi.multimesh.mesh.get_aabb().end.y
		for i in mmi.multimesh.instance_count:
			var xf := mmi.global_transform * mmi.multimesh.get_instance_transform(i)
			var tall := top * xf.basis.y.length()
			if tall >= 0.35: # crossed cards 1 m wide at scale 1 (thistlecombe_set._tuft_mesh): radius 0.4 x scale
				_tufts.append([xf.origin, xf.origin.y + tall, 0.4 * xf.basis.x.length()])
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var q: Node = mi
		while q != null and not (q is Npc) and not (q is Player):
			q = q.get_parent()
		if q != null:
			continue
		var bb := mi.global_transform * mi.get_aabb()
		if bb.size.length() > 0.05 and bb.size.length() < 80.0:
			_props.append([mi, bb])

var _hit_mesh := "tuft"

func _line_blocked(from: Vector3, to: Vector3, skip := 0.5) -> bool:
	_hit_mesh = "tuft"
	var seg := Vector2(to.x - from.x, to.z - from.z)
	var ll := seg.length_squared()
	for t in _tufts:
		var o: Vector3 = t[0]
		if o.distance_to(to) < skip:
			continue
		var u := clampf((Vector2(o.x - from.x, o.z - from.z)).dot(seg) / maxf(ll, 0.0001), 0.0, 1.0)
		var c := from.lerp(to, u)
		if Vector2(c.x - o.x, c.z - o.z).length() < float(t[2]) and c.y < float(t[1]) and u > 0.02:
			return true
	# meshes (fence boards, walls, stalls): the segment's own triangles test, only where it crosses the mesh's box
	var stop := to + (from - to).normalized() * 0.35 # a hit within 0.35 m of the head is the person's own surroundings
	for pr in _props:
		var bb: AABB = pr[1]
		if not bb.intersects_segment(from, stop):
			continue
		var mi: MeshInstance3D = pr[0]
		if not _faces.has(mi.mesh):
			var fc := mi.mesh.get_faces()
			_faces[mi.mesh] = fc if fc.size() <= 60000 else PackedVector3Array()
		var faces: PackedVector3Array = _faces[mi.mesh]
		var inv := mi.global_transform.affine_inverse()
		var a := inv * from
		var b := inv * stop
		for i in range(0, faces.size() - 2, 3):
			if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
				_hit_mesh = String(mi.get_parent().name) + "/" + String(mi.name)
				return true
	return false

func _sees(heads: Array) -> bool:
	var space := cam.get_world_3d().direct_space_state
	var ex := _people_rids()
	for hd: Vector3 in heads:
		var from := cam.global_position
		var rq := PhysicsRayQueryParameters3D.create(from, hd)
		rq.exclude = ex
		var hit := space.intersect_ray(rq)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(hd) > 0.35:
			return false
		if _line_blocked(from, hd):
			return false
	return true

func _clear_two(shot: String, heads: Array, aim: Vector3) -> void:
	_occluders()
	if OS.get_environment("LOOKPEOPLE_DEBUG") != "":
		var mms := []
		for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := n as MultiMeshInstance3D
			if mmi.multimesh and mmi.multimesh.mesh:
				mms.append("%s:%d:%.2f" % [mmi.name, mmi.multimesh.instance_count, mmi.multimesh.mesh.get_aabb().end.y])
		print("LOOKPEOPLE debug %s cam %s heads %s tufts %d props %d mm %s" % [shot, cam.global_position, heads, _tufts.size(), _props.size(), mms])
	var pts := []
	for hd: Vector3 in heads: # head, chest (0.45 m lower) and belt (0.75 m lower: the r2 frames showed Garrow's belt
		pts.append(hd)       # behind the fence boards and the tall grass while his head was clear)
		pts.append(hd - Vector3(0, 0.45, 0))
		pts.append(hd - Vector3(0, 0.75, 0))
	heads = pts
	var swings := 0
	var ok := _sees(heads)
	var base := cam.global_position
	while not ok and swings < 11:
		swings += 1
		var off := base - aim
		cam.global_position = aim + Basis(Vector3.UP, deg_to_rad(30.0 * swings)) * off
		cam.look_at(aim)
		ok = _sees(heads)
	if not ok: # nothing clear all round: keep the planned camera, say so
		cam.global_position = base
		cam.look_at(aim)
	print("LOOKPEOPLE clear %s %s %d" % [shot, ok, swings])

func _head(n: Node3D) -> Vector3:
	if n is Npc:
		return n.global_position + Vector3(0, (n as Npc).eye_height() + 0.05, 0)
	return n.global_position + Vector3(0, 0.65, 0) # Teo: the body origin sits ~0.95 m up

## art24a A1: each person's torso (pelvis to neck, 0.32 m wide, 0.24 m deep, in their own frame) as a screen box:
## "LOOKPEOPLE box <name> x0 y0 x1 y1 <shot>" (px, clipped to the frame; people behind the camera or off it skipped).
func _boxes(shot: String, only: Array, c: Camera3D = null) -> void:
	if c == null:
		c = cam
	var vs := get_viewport().get_visible_rect().size
	# art26a A0 1(d): box lines only from a 1280x720 viewport (the rendered run); the manual 1280x720 projection
	# ("mbox") is printed beside it in every run, so a headless dry run and the render can be compared.
	var vp_ok := absf(vs.x - SHOT_W) < 0.5 and absf(vs.y - SHOT_H) < 0.5
	for n in hub.find_children("*", "Npc", true, false):
		var h := n as Npc
		if not only.is_empty() and not only.has(h.who):
			continue
		var sk := h.human.skeleton
		var a: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
		var b: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("neck_01")).origin
		var bs := Basis(Vector3.UP, h.global_rotation.y)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var ok := true
		var mlo := Vector2(INF, INF)
		var mhi := Vector2(-INF, -INF)
		for cc in [a, b]:
			for sx in [-0.16, 0.16]:
				for sz in [-0.12, 0.12]:
					var w: Vector3 = cc + bs * Vector3(sx, 0, sz)
					if c.is_position_behind(w):
						ok = false
					var q := c.unproject_position(w)
					lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
					hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
					var m := _proj(c, w)
					mlo = Vector2(minf(mlo.x, m.x), minf(mlo.y, m.y))
					mhi = Vector2(maxf(mhi.x, m.x), maxf(mhi.y, m.y))
		lo = lo.clamp(Vector2.ZERO, vs)
		hi = hi.clamp(Vector2.ZERO, vs)
		mlo = mlo.clamp(Vector2.ZERO, Vector2(SHOT_W, SHOT_H))
		mhi = mhi.clamp(Vector2.ZERO, Vector2(SHOT_W, SHOT_H))
		if ok and mhi.x - mlo.x >= 2.0 and mhi.y - mlo.y >= 2.0:
			print("LOOKPEOPLE mbox %s %d %d %d %d %s" % [h.who, mlo.x, mlo.y, mhi.x, mhi.y, shot])
		if not vp_ok:
			continue
		if ok and hi.x - lo.x >= 2.0 and hi.y - lo.y >= 2.0:
			print("LOOKPEOPLE box %s %d %d %d %d %s" % [h.who, lo.x, lo.y, hi.x, hi.y, shot])

func _physics_process(_d: float) -> void:
	f += 1
	if street_mode:
		_street_step()
		return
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
				_clear_two("children", [_head(pip), _head(wren)], (pip.global_position + wren.global_position) * 0.5 + Vector3(0, 0.62, 0))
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
				_clear_two("mirela_teo_two_shot", [_head(mirela), _head(p)], (mirela.global_position + p.global_position) * 0.5 + Vector3(0, 0.95, 0))
			200: _shot("mirela_teo_two_shot")
			201: # the village from above the square: everyone in one frame
				_dialogue_visible(false) # art26a A0 1(b)
				cam.fov = 55
				cam.global_position = Vector3(-4, 7.5, 13)
				cam.look_at(Vector3(1, 0.8, -1))
			150: # art24a A1: Garrow and Hobb side by side at 8 m (look frame only: Hobb is moved for it, then put back)
				_dialogue_visible(false) # art26a A0 1(b): no dialogue panel on a pp_ frame
				_garrow_hobb_setup()
			160:
				_shot("garrow_hobb")
				_boxes("garrow_hobb", ["Garrow", "Hobb"])
			161:
				var hobb2: Npc = hub.people["Hobb"][0]
				hobb2.global_position = _hobb_home[0]
				hobb2.global_rotation.y = _hobb_home[1]
				_dialogue_visible(true)
			210:
				_shot("square")
				_boxes("square", [])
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
				_folk_cam(h)
				_clear_two("folk_" + folk[i].to_lower(), [_head(h)], h.global_position + Vector3(0, 0.85, 0))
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
		var mh: Node3D = m2.get_node_or_null("Mirela") if m2.get_node_or_null("Mirela") else m2
		_clear_two("waystone_mirela_teo", [_head(mh) if mh is Npc else m2.global_position + Vector3(0, 1.5, 0), _head(p)], (m2.global_position + p.global_position) * 0.5 + Vector3(0, 1.0, 0))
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


# ---------------------------------------------------------------- art26a A0: the street as the player sees it
const SHOT_W := 1280.0
const SHOT_H := 720.0

## Screen position at 1280x720 (x, y px; z = depth in front, < 0 = behind), from the camera's own transform and fov
## (KEEP_HEIGHT: fov is vertical). Independent of the viewport the run happens to have (headless or rendered).
func _proj(c: Camera3D, w: Vector3) -> Vector3:
	var l := c.global_transform.affine_inverse() * w
	var depth := -l.z
	if depth <= 0.01:
		return Vector3(-1, -1, -1)
	var t := tan(deg_to_rad(c.fov) * 0.5)
	return Vector3((l.x / (depth * t * SHOT_W / SHOT_H) + 1.0) * 0.5 * SHOT_W, (1.0 - l.y / (depth * t)) * 0.5 * SHOT_H, depth)

func _on_frame(q: Vector3) -> bool:
	return q.z > 0.0 and q.x >= 0.0 and q.x <= SHOT_W and q.y >= 0.0 and q.y <= SHOT_H

const PT_NAMES := ["head", "chest", "belt", "hand_l", "hand_r", "knee_l", "knee_r", "foot_l", "foot_r"]
const PT_BONES := [["head", "Head"], ["spine_03", "spine_02", "spine_01"], ["pelvis"], ["hand_l"], ["hand_r"], ["calf_l"], ["calf_r"], ["foot_l"], ["foot_r"]]

## Nine body points of a person (A0 1e): head, chest, belt, both hands, both knees, both feet, from the posed skeleton
## (a missing bone falls back to a fixed height in the person's own frame).
func _body_points(h: Npc) -> Array:
	var sk := h.human.skeleton if h.human else null
	var eh := h.eye_height()
	var bs := Basis(Vector3.UP, h.global_rotation.y)
	var fall := [Vector3(0, eh, 0), Vector3(0, eh - 0.45, 0), Vector3(0, eh - 0.75, 0), Vector3(0.25, 0.85, 0), Vector3(-0.25, 0.85, 0),
		Vector3(0.1, 0.5, 0), Vector3(-0.1, 0.5, 0), Vector3(0.1, 0.09, 0), Vector3(-0.1, 0.09, 0)]
	var out := []
	for i in PT_BONES.size():
		var w: Vector3 = h.global_position + bs * fall[i]
		if sk:
			for bn: String in PT_BONES[i]:
				var bi := sk.find_bone(bn)
				if bi >= 0:
					w = sk.global_transform * sk.get_bone_global_pose(bi).origin
					break
		out.append(w)
	return out

func _pt_clear(c: Camera3D, to: Vector3, ex: Array[RID]) -> bool:
	if not _on_frame(_proj(c, to)):
		return false
	var from := c.global_position
	# What the eye sees: the drawn meshes, tufts and Teo. Not the colliders: the stall bodies are solid boxes bigger than
	# the stall that is drawn (Marketstand4Body hid Hobb 0/9 from every street angle, head and all, art26a dry run).
	if _teo_blocks(from, to):
		_why = "teo"
		return false
	if _line_blocked(from, to, 0.2):
		_why = _hit_mesh
		return false
	return true

var _why := ""

## Teo stands between the PLAY camera and the street: a 0.32 m-wide body up to 1.8 m blocks a sight line through it.
var _teo_at = null # planning: where Teo would stand (null = where he is)

func _teo_blocks(from: Vector3, to: Vector3) -> bool:
	var o: Vector3 = p.global_position if _teo_at == null else _teo_at
	o.y = 0.0
	var seg := Vector2(to.x - from.x, to.z - from.z)
	var u := clampf(Vector2(o.x - from.x, o.z - from.z).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
	if u <= 0.02 or u >= 0.98:
		return false
	var q := from.lerp(to, u)
	return Vector2(q.x - o.x, q.z - o.z).length() < 0.32 and q.y < o.y + 1.8 and q.y > o.y

## "LOOKPEOPLE cover <shot> <name> <clear>/9 dist <m> [blocked points]" for one person seen by camera c.
func _cover(shot: String, nm: String, h: Npc, c: Camera3D, ex: Array[RID]) -> int:
	var pts := _body_points(h)
	var n := 0
	var bad := []
	for i in pts.size():
		_why = "off"
		if _pt_clear(c, pts[i], ex):
			n += 1
		else:
			bad.append("%s(%s)" % [PT_NAMES[i], _why])
	var d := Vector2(h.global_position.x - c.global_position.x, h.global_position.z - c.global_position.z).length()
	print("LOOKPEOPLE cover %s %s %d/9 dist %.1f at %.2f %.2f blocked %s" % [shot, nm, n, d, h.global_position.x, h.global_position.z, ",".join(bad)])
	return n

func _adults() -> Array: # [[name, Npc], ...] every grown-up in the hub (the children are not counted)
	var out := []
	for k in hub.people:
		if k == "Children":
			continue
		for h: Npc in hub.people[k]:
			out.append([String(k), h])
	return out

## Adults whole on the 1280x720 frame (head and both feet inside it) at 5-15 m from the camera.
func _street_adults(c: Camera3D) -> Array:
	var out := []
	for e in _adults():
		var h: Npc = e[1]
		var d := Vector2(h.global_position.x - c.global_position.x, h.global_position.z - c.global_position.z).length()
		if d < 5.0 or d > 15.0:
			continue
		var pts := _body_points(h)
		if _on_frame(_proj(c, pts[0])) and _on_frame(_proj(c, pts[7])) and _on_frame(_proj(c, pts[8])):
			out.append(e[0])
	return out

func _dialogue_visible(on: bool) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as CanvasItem
	if box:
		box.visible = on

func _clean_frame() -> void: # no dialogue, no area band (HUD stays on)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box and box.visible:
		box.queue.clear()
		box._next()
	for n in get_tree().get_nodes_in_group("area_card"):
		(n as Node).queue_free()

func _folk_cam(h: Npc) -> void:
	# art26a A0 1(c): the folk_ camera stands 1.5 m above the paving (was 0.85 m: inside the grass), aimed at 0.85 m
	_front(h, 3.2, 0.85, 0.45, 1.5 - 0.85)

func _garrow_hobb_setup() -> void:
	var gar: Npc = hub.people["Garrow"][0]
	var hobb: Npc = hub.people["Hobb"][0]
	_hobb_home = [hobb.global_position, hobb.global_rotation.y]
	var fwd := Vector3(sin(gar.global_rotation.y), 0, cos(gar.global_rotation.y))
	var right := Vector3(fwd.z, 0, -fwd.x)
	# art26a A0: Hobb stands on Garrow's road side (was the fence side, in the verge grass) for the look frame
	var side := -right
	hobb.global_position = gar.global_position + side * 1.7
	hobb.global_rotation.y = gar.global_rotation.y
	cam.fov = 38
	cam.make_current()
	var mid := gar.global_position + side * 0.85
	cam.global_position = mid + fwd * 8.0 + Vector3(0, 1.3, 0)
	cam.look_at(mid + Vector3(0, 1.0, 0))
	_clear_two("garrow_hobb", [_head(gar), gar.global_position + side * 1.7 + Vector3(0, hobb.eye_height() + 0.05, 0)], mid + Vector3(0, 1.0, 0))

## The three street shots from the PLAY camera: [name, Teo's spot, the way he and the camera look].
var _st_shots := [
	["street_start", Vector3(0, 1, 4), Vector3(0, 0, -1)],
	["street_square", Vector3(0, 1, 8), Vector3(0, 0, -1)],
	["street_stalls", Vector3(3.76, 1, 5.92), Vector3(1, 0, 0), ["Hobb"]], # the stalls shot keeps Hobb in it
]
## Tried in order while a shot holds fewer than 3 adults at 5-15 m: [turn the look by deg, step Teo back by m].
const ST_TRIES := [[0.0, 0.0], [20.0, 0.0], [-20.0, 0.0], [0.0, 2.0], [30.0, 2.0], [-30.0, 2.0], [0.0, -2.0], [45.0, 0.0], [-45.0, 0.0]]
const ST_SETTLE := 18
var _st_i := 0
var _st_try := 0
var _st_k := 0
var _st_phase := 0
var _st_dir := Vector3.ZERO

func _street_place() -> void:
	var sh: Array = _st_shots[_st_i]
	var tr: Array = ST_TRIES[_st_try]
	var base: Vector3 = sh[1]
	var bdir: Vector3 = sh[2]
	if (_st_plan.get(_st_i, []) as Array).size() == 2: # the planned spot first, then the old tries round it
		base = _st_plan[_st_i][0]
		bdir = _st_plan[_st_i][1]
	_st_dir = bdir.rotated(Vector3.UP, deg_to_rad(float(tr[0])))
	p.global_position = base - _st_dir * float(tr[1])
	p.velocity = Vector3.ZERO
	_street_hold()
	if p.view_cam:
		p.view_cam.make_current()
	_clean_frame()

func _street_hold() -> void: # the game's own orbit camera at its default distance and pitch, behind Teo
	p.body.rotation.y = atan2(_st_dir.x, _st_dir.z)
	p.cam_yaw.rotation.y = atan2(-_st_dir.x, -_st_dir.z)
	p.velocity = Vector3(0, p.velocity.y, 0)

func _street_step() -> void:
	if hub == null or f < 6:
		return
	if f == 6:
		var vs := get_viewport().get_visible_rect().size
		print("LOOKPEOPLE viewport %dx%d" % [vs.x, vs.y])
		_occluders()
		return
	var ex := _people_rids()
	if _st_phase == 0:
		if _st_k == 0 and _st_try == 0 and not _st_plan.has(_st_i):
			_plan_street(_st_i) # with the people as they stand at this moment
			return
		if _st_k == 0:
			_street_place()
		elif _st_k < ST_SETTLE:
			_street_hold()
			if _st_k % 6 == 0:
				_clean_frame()
		elif _st_k == ST_SETTLE:
			_street_hold()
			var c := p.view_cam
			var ad := _street_adults(c)
			var nm := String(_st_shots[_st_i][0])
			if ad.size() < 3 and _st_try < ST_TRIES.size() - 1:
				print("LOOKPEOPLE street %s try %d adults %d %s: next spot" % [nm, _st_try, ad.size(), ad])
				_st_try += 1
				_st_k = 0
				return
			print("LOOKPEOPLE street %s spot %.2f %.2f look %.0f try %d cam %.2f %.2f %.2f fov %.0f adults %d %s" % [nm, p.global_position.x, p.global_position.z, rad_to_deg(atan2(_st_dir.x, _st_dir.z)), _st_try, c.global_position.x, c.global_position.y, c.global_position.z, c.fov, ad.size(), ad])
			for e in _adults():
				var h: Npc = e[1]
				var q := _proj(c, h.global_position + Vector3(0, 1.0, 0))
				var d := c.global_position.distance_to(h.global_position)
				if q.z > 0.0 and q.x > -40.0 and q.x < SHOT_W + 40.0 and d < 30.0:
					_cover(nm, e[0], h, c, ex)
			_boxes(nm, [], c)
		elif _st_k == ST_SETTLE + 1:
			_shot(String(_st_shots[_st_i][0]))
			_st_i += 1
			_st_try = 0
			_st_k = 0
			if _st_i >= _st_shots.size():
				_st_phase = 1
				p.global_position = Vector3(30, 1, 30)
			return
		_st_k += 1
		return
	_st_k += 1
	if _st_phase == 1: # garrow_hobb
		if _st_k == 2:
			_clean_frame()
			_garrow_hobb_setup()
		elif _st_k == 10:
			_occluders()
			_cover("garrow_hobb", "Garrow", hub.people["Garrow"][0], cam, ex)
			_cover("garrow_hobb", "Hobb", hub.people["Hobb"][0], cam, ex)
			_boxes("garrow_hobb", ["Garrow", "Hobb"])
		elif _st_k == 11:
			_shot("garrow_hobb")
			var hobb2: Npc = hub.people["Hobb"][0]
			hobb2.global_position = _hobb_home[0]
			hobb2.global_rotation.y = _hobb_home[1]
			_st_phase = 2
			_st_k = 0
	elif _st_phase == 2 or _st_phase == 3: # folk_garrow, folk_ilse
		var who := "Garrow" if _st_phase == 2 else "Ilse"
		var h: Npc = hub.people[who][0]
		if _st_k == 2:
			cam.fov = 38
			_folk_cam(h)
			_clear_two("folk_" + who.to_lower(), [_head(h)], h.global_position + Vector3(0, 0.85, 0))
		elif _st_k == 8:
			_cover("folk_" + who.to_lower(), who, h, cam, ex)
		elif _st_k == 9:
			_shot("folk_" + who.to_lower())
			_st_phase += 1
			_st_k = 0
	elif _st_phase == 4:
		if _st_k == 2:
			_shot("end")
		elif _st_k > 4:
			Save.delete()
			get_tree().quit()

## A0.1: move Teo's spot until the shot holds 3 adults. Before any frame is taken, every spot within 3 m of the nominal
## one (1 m grid, Teo must fit there) and every facing (15 degree steps) is tried with a stand-in for the PLAY camera
## (CamYaw 0.7 m up, pitch -18, arm 5.0, fov 65): adults whole on the 1280x720 frame at 5-15 m with cover >= 7/9 are
## counted. Best = most such adults (3 or more), then the least walk from the nominal spot and the least turn.
var _st_plan := {}
const PLAN_R := 3
const PLAN_YAW := 15
const TEO_Y := 0.905 # Teo's origin above the paving when he stands (PLAY camera at y 3.15 in the art26a dry runs)

func _plan_cam(spot: Vector3, d: Vector3) -> Camera3D:
	var c := Camera3D.new()
	c.fov = p.view_cam.fov
	c.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(c)
	c.top_level = true
	var b := Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis(Vector3.RIGHT, deg_to_rad(-18.0))
	c.global_transform = Transform3D(b, Vector3(spot.x, TEO_Y + 0.7, spot.z) + b.z * 5.0)
	return c

func _fits(spot: Vector3) -> bool:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.34
	sh.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), spot + Vector3(0, 0.95, 0))
	q.exclude = _people_rids()
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _plan_street(i: int) -> void:
	var sh: Array = _st_shots[i]
	var nom: Vector3 = sh[1]
	nom.y = 0.0
	var ndir: Vector3 = sh[2]
	var ex := _people_rids()
	var best := []
	var best_key := -INF
	var tried := 0
	for gx in range(-PLAN_R, PLAN_R + 1):
		for gz in range(-PLAN_R, PLAN_R + 1):
			var spot := nom + Vector3(gx, 0, gz)
			var walk := Vector2(gx, gz).length()
			if walk > PLAN_R + 0.01 or not _fits(spot):
				continue
			for k in range(0, 360, PLAN_YAW):
				var d := ndir.rotated(Vector3.UP, deg_to_rad(float(k)))
				var turn := absf(wrapf(float(k), -180.0, 180.0))
				var c := _plan_cam(spot, d)
				var framed := _street_adults(c)
				var names := []
				var sum := 0
				if framed.size() >= 3:
					tried += 1
					_teo_at = spot
					for e in _adults():
						if e[0] in framed:
							var pts := _body_points(e[1])
							var n := 0
							for pt in pts:
								if _pt_clear(c, pt, ex):
									n += 1
							if n >= 7:
								names.append(e[0])
								sum += n
					_teo_at = null
				c.queue_free()
				var key := names.size() * 100.0 + sum * 3.0 - walk * 4.0 - turn / 15.0
				var need: Array = sh[3] if sh.size() > 3 else []
				var has_need := need.all(func(x): return x in names)
				if names.size() >= 3 and has_need and key > best_key:
					best_key = key
					best = [spot + Vector3(0, 1, 0), d, names, walk, turn]
	if best.is_empty():
		print("LOOKPEOPLE plan %s none (%d framings with 3 framed adults)" % [sh[0], tried])
		_st_plan[i] = []
		return
	_st_plan[i] = [best[0], best[1]]
	print("LOOKPEOPLE plan %s spot %.2f %.2f look %.0f walk %.1f turn %.0f adults %d %s" % [sh[0], best[0].x, best[0].z, rad_to_deg(atan2(best[1].x, best[1].z)), best[3], best[4], best[2].size(), best[2]])
