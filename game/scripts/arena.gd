## Phase 1 test arena: spawns waves of Pale-born around a centre point, next wave when cleared.
## Wave n: hares = 2 + n, smudges = 1 + n / 2 (capped). Spawns are kept away from the player.
class_name Arena
extends Node3D

@export var radius := 14.0
@export var first_wave_delay := 2.0
@export var autostart := true
## The first wave wakes when the player comes this close to the arena centre.
@export var wake_distance := 13.0

signal wave_cleared(wave: int)

var wave := 0
var _enemies: Array[Node] = []
var _pending := false
var _cleared := 0

func _ready() -> void:
	add_to_group("arena")
	if _qa_flag("arena"):
		# QA shortcut for screenshots: index.html?qa=arena (web) or `-- qa=arena` (desktop) starts in the fight.
		await get_tree().process_frame
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p:
			p.global_position = global_position + Vector3(0, 1, 7)

static func _qa_flag(name: String) -> bool:
	var args := " ".join(OS.get_cmdline_user_args())
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if q is String:
			args += " " + q
	return args.contains("qa=" + name)

func alive_count() -> int:
	var n := 0
	for e in _enemies:
		if is_instance_valid(e) and not e.health.is_dead():
			n += 1
	return n

func _process(_delta: float) -> void:
	if wave == 0 and autostart and not _pending:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and p.global_position.distance_to(global_position) < wake_distance:
			_next_wave_later(first_wave_delay)
		return
	if wave > 0 and not _pending and alive_count() == 0:
		if _cleared != wave:
			_cleared = wave
			wave_cleared.emit(wave)
		# QA14: the next wave only wakes while Teo is near the arena (the lit waystone 18 m away stays a safe rest spot)
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p == null or p.global_position.distance_to(global_position) < wake_distance:
			_next_wave_later(4.0)

func _next_wave_later(t: float) -> void:
	_pending = true
	await get_tree().create_timer(t).timeout
	spawn_wave()
	_pending = false

func spawn_wave() -> void:
	wave += 1
	_enemies = _enemies.filter(func(e): return is_instance_valid(e))
	var hares := mini(2 + wave, 6)
	var smudges := mini(1 + wave / 2, 3)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for i in hares + smudges:
		var e: Enemy = ChalkHare.new() if i < hares else Smudge.new()
		var pos := Vector3.ZERO
		for tries in 12:
			var a := randf() * TAU
			pos = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(radius * 0.5, radius)
			if player == null or pos.distance_to(player.global_position) > 7.0:
				break
		get_parent().add_child(e)
		e.global_position = pos + Vector3(0, 0.3, 0)
		Fx.puff(get_parent(), pos + Vector3(0, 0.8, 0), Color(0.95, 0.95, 0.9), 1.2, 0.4)
		_enemies.append(e)
