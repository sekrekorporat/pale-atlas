## Small name over a person's head (art04, eval 03 SHOULD 3). It is a hint for finding people from a distance, so
## it fades out when Teo is close (the talk prompt and the dialogue box name them there) and while anyone is
## talking, and it is depth-tested so it never draws over Teo.
class_name NameTag
extends Label3D

const NEAR := 3.4
const FADE := 1.6
var base_alpha := 0.7
var _player: Node3D
## art13 wayfinding: small ember dot (r ~5 px at talk distance) over the tag of the person whose talk is the next step.
var marked := false
var _dot: MeshInstance3D
var _dot_mat: StandardMaterial3D

static func make(text_: String, height: float, color := Color(0.15, 0.15, 0.17)) -> NameTag:
	var t := NameTag.new()
	t.text = text_
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.no_depth_test = false
	t.fixed_size = false
	t.font_size = 26
	t.pixel_size = 0.0075
	t.outline_size = 5
	t.position.y = height
	t.modulate = Color(color.r, color.g, color.b, 0.0)
	t.outline_modulate = Color(1, 1, 1, 0.0)
	return t

func set_marked(on: bool) -> void:
	if on == marked and (_dot != null or not on):
		return
	marked = on
	if on and _dot == null:
		_dot = MeshInstance3D.new()
		_dot.name = "NextStepDot"
		var m := SphereMesh.new()
		m.radius = 0.055
		m.height = 0.11
		m.radial_segments = 12
		m.rings = 6
		_dot.mesh = m
		_dot_mat = StandardMaterial3D.new()
		_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dot_mat.disable_fog = true
		_dot_mat.albedo_color = Color(0.94902, 0.627451, 0.290196, 0.0) # Wayfinder.EMBER
		_dot.material_override = _dot_mat
		_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dot.position = Vector3(0, 0.26, 0)
		add_child(_dot)
	if _dot:
		_dot.visible = on

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var want := base_alpha
	if _player:
		var d := _player.global_position.distance_to(global_position)
		want *= clampf((d - NEAR) / FADE, 0.0, 1.0)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box != null and box.panel.visible:
		want = 0.0
	modulate.a = move_toward(modulate.a, want, delta * 2.5)
	outline_modulate.a = modulate.a * 0.5
	visible = modulate.a > 0.01
	if _dot_mat:
		_dot_mat.albedo_color.a = minf(modulate.a / maxf(base_alpha, 0.01), 1.0)
