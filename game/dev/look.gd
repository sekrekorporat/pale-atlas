extends Node
# In-game look check without the web export: run the field scene, drive the player a little, save PNGs.
# LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#   --resolution 1280x720 --fixed-fps 30 res://dev/look.tscn -- <out_dir>   (wrapper: tools/assets/look.sh)
var out_dir := "/tmp"
var f := 0
var p: Player
## [physics frame, action to press ("" = none), shot name ("" = none)]
var plan := [[20, "", "idle"], [47, "", "run"], [52, "light", ""], [59, "", "light1_contact"], [70, "light", ""], [77, "", "light2_contact"],
	[90, "light", ""], [101, "", "light3_contact"], [150, "heavy", ""], [162, "", "heavy_windup"], [174, "", "heavy_contact"],
	[230, "dodge", ""], [236, "", "roll_a"], [246, "", "roll_b"], [256, "", "roll_tail"], [290, "", "front_idle"], [300, "jump", ""], [305, "", "jump_start"], [318, "", "jump_top"],
	[366, "", "land"], [400, "magic", ""], [406, "", "cast"],
	[620, "", "front_sheathed"], [650, "", "run_sheathed"], [762, "", "end"]]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Arena").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(main)
	p = main.get_node("Player")

func _physics_process(_d: float) -> void:
	f += 1
	if f == 3:
		p.cam_yaw.rotation.y = PI * 0.8
		p.arm.spring_length = 2.6
	if f == 262:
		p.cam_yaw.rotation.y = p.body.rotation.y + 0.5 # look at his face
		p.cam_pitch.rotation.x = -0.15
	if f == 632:
		p.cam_yaw.rotation.y = p.body.rotation.y + PI * 0.85
	if f == 664:
		p.cam_yaw.rotation.y = p.body.rotation.y + PI # straight from behind: arms and scabbard
	if f == 700:
		p.cam_yaw.rotation.y = p.body.rotation.y + PI * 0.5 # side: the scabbard must stay behind the body
	if f == 690:
		get_viewport().get_texture().get_image().save_png("%s/ig_run_back.png" % out_dir)
	if f == 730:
		get_viewport().get_texture().get_image().save_png("%s/ig_run_side.png" % out_dir)
	if f == 760:
		get_viewport().get_texture().get_image().save_png("%s/ig_idle_back.png" % out_dir)
	if (f > 22 and f < 48) or (f > 626 and f < 735):
		Input.action_press("move_forward")
	else:
		Input.action_release("move_forward")
	for s in plan:
		if f == s[0]:
			if s[1] != "":
				p.press(s[1])
			if s[2] != "":
				get_viewport().get_texture().get_image().save_png("%s/ig_%s.png" % [out_dir, s[2]])
	if f > 764:
		get_tree().quit()
