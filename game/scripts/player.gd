## Phase 0 player: a capsule that runs and jumps relative to a third-person
## orbit camera (mouse or right stick). Combat comes in Phase 1.
extends CharacterBody3D

@export var run_speed := 6.5
@export var accel := 10.0
@export var air_control := 0.35
@export var jump_velocity := 5.2
@export var mouse_sensitivity := 0.0028
@export var stick_sensitivity := 2.6
@export var pitch_min := -1.2
@export var pitch_max := 0.35

@onready var cam_yaw: Node3D = $CamYaw
@onready var cam_pitch: Node3D = $CamYaw/CamPitch
@onready var body: Node3D = $Body

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

func _ready() -> void:
	InputSetup.ensure()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn_camera(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)

func _turn_camera(yaw: float, pitch: float) -> void:
	cam_yaw.rotation.y += yaw
	cam_pitch.rotation.x = clampf(cam_pitch.rotation.x + pitch, pitch_min, pitch_max)

func _physics_process(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		_turn_camera(-look.x * stick_sensitivity * delta, -look.y * stick_sensitivity * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := cam_yaw.global_basis * Vector3(input.x, 0.0, input.y)
	dir.y = 0.0
	dir = dir.normalized() * minf(input.length(), 1.0)

	var target := dir * run_speed
	var k := accel * (1.0 if is_on_floor() else air_control) * delta
	var flat := Vector2(velocity.x, velocity.z).lerp(Vector2(target.x, target.z), clampf(k, 0.0, 1.0))
	velocity.x = flat.x
	velocity.z = flat.y
	move_and_slide()

	if dir.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), clampf(12.0 * delta, 0.0, 1.0))

	if global_position.y < -30.0:
		global_position = Vector3(0, 2, 0)
		velocity = Vector3.ZERO
