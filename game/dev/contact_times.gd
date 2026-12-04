extends SceneTree
# Dev tool: where in each clip does the blade move fastest (the contact moment)? Also arm angles and the Roll's
# pelvis height. godot --headless --path game -s dev/contact_times.gd
# The numbers go into Player.ATTACK_CLIPS; tests/anim_test.gd re-measures them on the playing model.
func _init() -> void:
	var h := Humanoid.create("res://assets/characters/teo/teo.gltf", 1.0)
	root.add_child(h)
	await process_frame
	await process_frame
	var sk := h.skeleton
	var hand := sk.find_bone("hand_r")
	var grip := Wickblade.hand_xf(h)
	for clip in ["Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Attack", "Sword_Dash", "Spell_Simple_Shoot"]:
		var r := Humanoid.blade_contact(h, clip, grip)
		print("%s len %.2f contact %.3f peak %.1f m/s  swing %.3f..%.3f" % [clip, h.clip_length(clip), r[0], r[1], r[2], r[3]])
	for clip in ["Idle", "Jog_Fwd", "Sprint", "Walk", "Sword_Idle"]:
		h.anim.play("h/" + clip, 0.0)
		var worst := 0.0
		var mean := 0.0
		var n := 0
		var t := 0.0
		while t < h.clip_length(clip):
			h.anim.seek(t, true)
			for side in ["l", "r"]:
				var a := sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin
				var b := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side)).origin
				var d := (b - a).normalized()
				var out := rad_to_deg(asin(clampf(absf(d.x), 0, 1))) # sideways angle of the upper arm away from the body
				worst = maxf(worst, out)
				mean += out
				n += 1
			t += 0.05
		print("%s upper arm abduction mean %.1f max %.1f deg" % [clip, mean / n, worst])
	for clip in ["Roll", "Jump_Start", "Jump_Land", "Hit_Knockback"]:
		h.anim.play("h/" + clip, 0.0)
		var s: String = clip + " pelvis y/z:"
		var t := 0.0
		while t < h.clip_length(clip):
			h.anim.seek(t, true)
			var o := sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
			var hd: Vector3 = sk.get_bone_global_pose(sk.find_bone("Head")).origin if sk.find_bone("Head") >= 0 else Vector3.ZERO
			s += " %.2f:%.2f/%.2f/h%.2f" % [t, o.y, o.z, hd.y]
			t += 0.1
		print(s)
	var names := ""
	for i in sk.get_bone_count():
		names += sk.get_bone_name(i) + " "
	print(names)
	quit()
