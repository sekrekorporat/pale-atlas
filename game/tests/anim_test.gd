## Art iteration 1: Teo is a rigged model and his animation follows the Player state.
extends Node

var fails: Array[String] = []

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok:
		fails.append(name)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	var p := main.get_node("Player") as Player
	await frames(2)
	p.global_position = Vector3(30, 1, 30)
	await frames(30)
	check("player has a Humanoid model", p.model != null and p.model.skeleton != null)
	if p.model == null:
		print("FAIL no model")
		get_tree().quit(1)
		return
	check("65-bone rig", p.model.skeleton.get_bone_count() == 65)
	check("greybox capsule hidden", not (p.get_node("Body/Mesh") as Node3D).visible and not (p.get_node("Body/Nose") as Node3D).visible)
	check("old box blade hidden", not p.sword_pivot.visible)
	check("wickblade slung on the back at rest", p.sword != null and p.sword.get_parent() is BoneAttachment3D
		and (p.sword.get_parent() as BoneAttachment3D).bone_name == "spine_03" and not p.sword_in_hand())
	for clip in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Roll", "Hit_Chest", "Death01",
			"Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Attack", "Idle_Talking", "Sitting_Idle"]:
		check("clip " + clip, p.model.has_clip(clip))
	check("idle when standing", p.state == Player.State.MOVE and p.anim_name() == "Idle")
	# the pose really changes: the right hand moves between two moments of the idle
	var hand := p.model.skeleton.find_bone("hand_r")
	var a := p.model.skeleton.get_bone_global_pose(hand).origin
	await frames(40)
	var b := p.model.skeleton.get_bone_global_pose(hand).origin
	check("skeleton is animated", a.distance_to(b) > 0.0005)
	check("feet near the ground", absf(p.model.global_position.y - (p.global_position.y - 0.9)) < 0.05)
	# run
	Input.action_press("move_forward")
	await frames(50)
	check("run clip when moving fast", p.anim_name() == "Sprint" or p.anim_name() == "Jog_Fwd")
	Input.action_release("move_forward")
	await frames(40)
	check("back to idle", p.anim_name() == "Idle")
	# air
	p.press("jump")
	await frames(6)
	check("air clip when jumping", p.state == Player.State.AIR and p.anim_name() == "Jump")
	# The jump loop is rebuilt with running arms (hands 0.9 m apart; the library pose spreads them to 1.35 m).
	# This fails if Godot still serves a stale import of the clips (it once did: only the .bin had changed).
	await frames(14)
	var sk := p.model.skeleton
	var span := sk.get_bone_global_pose(sk.find_bone("hand_l")).origin.distance_to(sk.get_bone_global_pose(hand).origin)
	check("jump keeps the arms in (span %.2f m)" % span, p.state == Player.State.AIR and span < 1.1)
	await frames(56)
	# light combo
	p.press("light")
	await frames(3)
	check("light 1 clip", p.state == Player.State.ATTACK and p.anim_name() == "Sword_Regular_A")
	check("wickblade drawn into the right hand", p.sword_in_hand() and (p.sword.get_parent() as BoneAttachment3D).bone_name == "hand_r")
	await frames(14)
	p.press("light")
	await frames(14)
	check("light 2 clip", p.anim_name() == "Sword_Regular_B")
	await frames(60)
	p.press("heavy")
	await frames(3)
	check("heavy clip", p.anim_name() == "Sword_Attack")
	await frames(80)
	check("sword idle after the swing", p.state == Player.State.MOVE and p.anim_name() == "Sword_Idle")
	p.sword_out_t = 0.05
	await frames(20)
	check("sheathed again after a quiet moment", not p.sword_in_hand() and p.anim_name() == "Idle")
	# dodge
	p.press("dodge")
	await frames(3)
	check("roll clip when dodging", p.state == Player.State.DODGE and p.anim_name() == "Roll")
	await frames(60)
	# hurt
	p.iframes = 0.0
	p.health.invulnerable = false
	p.hurtbox.take_hit(5.0, Vector3(2, 0, 0), self, 2)
	await frames(2)
	check("hit clip when hurt", p.state == Player.State.HURT and p.anim_name() == "Hit_Chest")
	await frames(60)
	# death
	p.iframes = 0.0
	p.health.invulnerable = false
	p.hurtbox.take_hit(9999.0, Vector3.ZERO, self, 2)
	await frames(3)
	check("death clip when dead", p.state == Player.State.DEAD and p.anim_name() == "Death01" and absf(p.body.rotation.x) < 0.01)
	print("PASS" if fails.is_empty() else "FAIL %s" % [fails])
	get_tree().quit(0 if fails.is_empty() else 1)
