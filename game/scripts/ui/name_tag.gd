## Small name over a person's head (art04, eval 03 SHOULD 3). It is a hint for finding people from a distance, so
## it fades out when Teo is close (the talk prompt and the dialogue box name them there) and while anyone is
## talking, and it is depth-tested so it never draws over Teo.
class_name NameTag
extends Label3D

const NEAR := 3.4
const FADE := 1.6
var base_alpha := 0.7
var _player: Node3D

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
