## check-frames: 9000
## QA 20 (shipped by MAIN 21 with the QA20-05 fix: arm hit length >= 2.5 m, off-axis <= 0.35 rad): the hub as a player. From the spawn, walk (0.35 m Teo, 0.5 m grid) to talk range of
## every person (quest cast + townsfolk), check that F there picks THAT person, talk, and see whether the talk camera
## finds a two-shot and can see the speaker's face. Then the west gate.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func _hits(space: PhysicsDirectSpaceState3D, pos: Vector3, radius: float) -> Array:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis(), Vector3(pos.x, 1.0, pos.z))
	q.collision_mask = Layers.bit(Layers.WORLD)
	q.collide_with_areas = false
	var out := []
	for r in space.intersect_shape(q, 32):
		out.append(r["collider"])
	return out

func _ready() -> void:
	Save.path = "user://qa20_hub_walk_save.json"
	Save.delete()
	Save.data = Save._fresh()
	var hs: Node = load("res://scenes/thistlecombe.tscn").instantiate()
	add_child(hs)
	var hub = hs.get_node("Hub")
	hub.travel_enabled = false
	await _wait(6)
	var pl: Player = hub.player
	var space := (hub as Node3D).get_world_3d().direct_space_state
	var step := 0.5
	var x0 := -30.0
	var z0 := -14.0
	var nx := 94
	var nz := 62
	var free := PackedByteArray()
	free.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			free[iz * nx + ix] = 1 if _hits(space, Vector3(x0 + ix * step, 0, z0 + iz * step), 0.35).is_empty() else 0
	var start := Vector2i(roundi((pl.global_position.x - x0) / step), roundi((pl.global_position.z - z0) / step))
	print("     spawn ", pl.global_position, " cell free ", free[start.y * nx + start.x])
	# BFS distances from the spawn
	var dist := {start: 0}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n2: Vector2i = c + dd
			if n2.x < 0 or n2.y < 0 or n2.x >= nx or n2.y >= nz or dist.has(n2) or free[n2.y * nx + n2.x] == 0:
				continue
			dist[n2] = dist[c] + 1
			q.append(n2)
	var names: Array = hub.npcs.keys()
	print("     talk spots: ", names)
	for nm in names:
		var at: Vector3 = (hub.npcs[nm] as Node3D).global_position
		# all reachable cells within 2.3 m (TALK_RANGE 2.6 minus a margin), sorted by how close to the person
		var cand: Array = []
		for c in dist:
			var p := Vector3(x0 + c.x * step, 0, z0 + c.y * step)
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d < 2.3:
				cand.append([d, c])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		check("%s: reachable within talk range from the spawn (%d cells)" % [nm, cand.size()], not cand.is_empty())
		if cand.is_empty():
			continue
		# stand at the reachable cell about 1.6 m away (a natural talk distance), else the closest
		var pick = cand[0]
		for e in cand:
			if e[0] >= 1.4:
				pick = e
				break
		var cell: Vector2i = pick[1]
		var p2 := Vector3(x0 + cell.x * step, pl.global_position.y, z0 + cell.y * step)
		pl.global_position = p2
		pl.velocity = Vector3.ZERO
		# face the person, the camera behind Teo
		var to := at - p2
		pl.cam_yaw.rotation.y = atan2(-to.x, -to.z)
		await _wait(10)
		var picked: String = hub.nearest_npc()
		check("%s: F at %.1f m (walk %.0f m) picks %s" % [nm, pick[0], dist[cell] * step, picked], picked == nm)
		hub.talk(nm)
		await _wait(100)
		var focus := pl.talk_focus
		var two_shot: bool = pl._talk_side != 0.0
		var sees := false
		var off := -1.0
		if is_instance_valid(focus):
			sees = pl._sees_talker(pl.camera.global_position)
			off = pl.talk_off_axis()
		print("     %s: focus %s two-shot %s sees-face %s off-axis %.2f cam %s" % [nm, focus.name if focus else "none", two_shot, sees, off, pl.camera.global_position])
		print("       teo %s arm len %.2f hit %.2f" % [pl.global_position, pl.arm.spring_length, pl.arm.get_hit_length()])
		if pl.arm.get_hit_length() < pl.arm.spring_length - 0.3:
			var dir: Vector3 = (pl.camera.global_position - pl.arm.global_position).normalized()
			var rq := PhysicsRayQueryParameters3D.create(pl.arm.global_position, pl.arm.global_position + dir * 3.0, pl.arm.collision_mask)
			rq.exclude = [pl.get_rid()]
			var rh := space.intersect_ray(rq)
			print("       ARM BLOCKED shape %s margin %.2f yaw %.2f base %.2f ray-hit %s" % [pl.arm.shape, pl.arm.margin, pl.cam_yaw.rotation.y, atan2(-to.x, -to.z), (rh["collider"] as Node).get_path() if not rh.is_empty() else "none"])
			if pl.arm.shape:
				var sq := PhysicsShapeQueryParameters3D.new()
				sq.shape = pl.arm.shape
				sq.collision_mask = pl.arm.collision_mask
				sq.exclude = [pl.get_rid()]
				for k in 12:
					sq.transform = Transform3D(Basis(), pl.arm.global_position + dir * (0.25 * k))
					for hh in space.intersect_shape(sq, 4):
						print("         shape at %.2f m hits %s" % [0.25 * k, (hh["collider"] as Node).get_path()])
		if is_instance_valid(focus):
			var base: float = atan2(-to.x, -to.z)
			print("       side+ ", pl.talk_spot_report(base + pl.TALK_ANGLE))
			print("       side- ", pl.talk_spot_report(base - pl.TALK_ANGLE))
		check("%s: talk camera focus set" % nm, is_instance_valid(focus))
		check("%s: camera sees the speaker's face" % nm, sees)
		check("%s: two-shot found (else fallback framing)" % nm, two_shot)
		# art21 QA20-05: the arm is not squashed by a cart / awning and the speaker sits near the view centre
		check("%s: arm hit length %.2f >= 2.5 m" % [nm, pl.arm.get_hit_length()], pl.arm.get_hit_length() >= 2.5)
		check("%s: speaker off-axis %.2f <= 0.35 rad" % [nm, off], off >= 0.0 and off <= 0.35)
		var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		var guard := 0
		while box and box.panel.visible and guard < 30:
			box._next()
			guard += 1
			await _wait(3)
		await _wait(60)
	# west gate from the spawn
	var gate := false
	for c in dist:
		if x0 + c.x * step <= -27.0 and absf(z0 + c.y * step) < 3.0:
			gate = true
			break
	check("spawn -> west gate", gate)
	Save.delete()
	if fails.is_empty():
		print("PASS qa20_hub_walk_test")
	else:
		print("FAILED qa20_hub_walk_test: ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
