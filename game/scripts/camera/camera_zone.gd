## P2 camera zone (SPEC K1): an Area3D box that switches the player's camera into a mode while Teo stands in it.
## ORBIT = free third-person (the default outside every zone), SIDE = fixed side-scroll along a lane (movement
## locked to the lane, left/right + jump), TOP = fixed high angle, 8-way movement relative to the screen.
## The player blends between modes over Player.CAM_BLEND_TIME (smoothstep, both ends tracked live, so no pops).
class_name CameraZone
extends Area3D

enum Mode { ORBIT, SIDE, TOP }

@export var mode: Mode = Mode.SIDE
@export var size := Vector3(16, 6, 4)
## SIDE: lane direction in the zone's local space (screen-right while walking it).
@export var side_axis := Vector3.RIGHT
@export var side_distance := 9.0
@export var side_height := 1.6
## TOP: camera height, how far it sits behind (toward screen-bottom), and screen rotation.
@export var top_height := 13.0
@export var top_back := 5.0
@export var top_yaw_deg := 0.0
## art17 P1b (spec 17, msg 37243): a top-down ROOM does not chase the hero. With top_fix_x the focus x is fixed:
## top_x_a while the player's world x <= top_x_edge.x, top_x_b once x >= top_x_edge.y, smoothstep between (Belfry:
## nave centre line 0, vestry 8). With top_clamp_z the focus z follows the player only inside top_z_range (world z).
@export var top_fix_x := false
@export var top_x_a := 0.0
@export var top_x_b := 0.0
@export var top_x_edge := Vector2(1e6, 1e6)
@export var top_clamp_z := false
@export var top_z_range := Vector2(-1e6, 1e6)
## Faint floor tint so the zone is visible in greybox; off for final art.
@export var show_floor := true
## QA shortcut: ?qa=<qa_name> (web) or `-- qa=<qa_name>` starts the player inside this zone.
@export var qa_name := ""

func _ready() -> void:
	add_to_group("camera_zones")
	monitorable = false
	collision_layer = 0
	collision_mask = Layers.bit(Layers.PLAYER_BODY)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position.y = size.y * 0.5
	add_child(cs)
	if show_floor:
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size.x, size.z)
		m.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.55, 0.62, 0.75, 0.18) if mode == Mode.SIDE else Color(0.75, 0.6, 0.5, 0.18)
		m.material_override = mat
		m.position.y = 0.02
		add_child(m)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	if qa_name != "" and Arena._qa_flag(qa_name):
		await get_tree().process_frame
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p:
			p.global_position = global_position + Vector3(0, 1, 0)

func _on_enter(b: Node) -> void:
	if b.has_method("enter_cam_zone"):
		b.enter_cam_zone(self)

func _on_exit(b: Node) -> void:
	if b.has_method("exit_cam_zone"):
		b.exit_cam_zone(self)

## Lane direction in world space, flat.
func lane_axis() -> Vector3:
	var a := global_basis * side_axis
	a.y = 0.0
	return a.normalized() if a.length() > 0.001 else Vector3.RIGHT

## Side the side-scroll camera looks from (lane_axis × up), so lane_axis is screen-right.
func lane_normal() -> Vector3:
	return lane_axis().cross(Vector3.UP).normalized()

func top_basis() -> Basis:
	return Basis(Vector3.UP, deg_to_rad(top_yaw_deg))

## Where the camera of this zone wants to be for a player at p.
func view_transform(p: Vector3) -> Transform3D:
	if mode == Mode.SIDE:
		var focus := p + Vector3.UP * 1.0
		var pos := focus + lane_normal() * side_distance + Vector3.UP * side_height
		return Transform3D(Basis(), pos).looking_at(focus, Vector3.UP)
	var b := top_basis()
	var f := top_focus(p)
	var pos2 := f + b * Vector3(0.0, top_height, top_back)
	return Transform3D(Basis(), pos2).looking_at(f, b * Vector3(0, 0, -1))

## TOP: the point the camera looks at for a player at p (p itself unless the room fixes x / clamps z, see above).
func top_focus(p: Vector3) -> Vector3:
	var f := p
	if top_fix_x:
		f.x = lerpf(top_x_a, top_x_b, smoothstep(top_x_edge.x, top_x_edge.y, p.x))
	if top_clamp_z:
		f.z = clampf(p.z, top_z_range.x, top_z_range.y)
	return f
