extends Node3D
# Drowned Belfry look check without the web export (parallel sprint, World B):
#   tools/assets/look.sh <out_dir> belfry   -> bf_*.png
var out_dir := "/tmp"
var f := 0
var cam: Camera3D
var bel: Node
var shots: Array = [
	["top_entrance", Vector3(0, 15, 7.5), Vector3(0, 0, 1.5)],
	["top_nave", Vector3(1, 16, -3), Vector3(1, 0, -10)],
	["top_vestry", Vector3(9, 13, -3), Vector3(9, 0, -9)],
	["nave_eye", Vector3(0, 2.2, 0.5), Vector3(0, 1.4, -14)],
	["outside", Vector3(6, 3.0, 14), Vector3(0, 2.0, 0)],
	["drained_top", Vector3(1, 16, -3), Vector3(1, 0, -10)],
	["drained_eye", Vector3(-5, 2.0, -3), Vector3(-2, 1.0, -17)],
	["chamber", Vector3(0, 3.0, -21.5), Vector3(0, 5.0, -33)],
	["chamber_wide", Vector3(-14, 9.0, -17), Vector3(0, 4.0, -33)],
] + _lit() + [
	["shaft", Vector3(0, -12.0, -22), Vector3(0, -12.5, -33)],
	["end", Vector3(0, -12.0, -22), Vector3(0, -12.5, -33)],
]

## art10: the bell chamber once the Cantor wakes (BelfrySet.boss_light: HorizonGlow, fog_sky_affect, puddles in the
## low sun); the same view 12 times so the 1.5 s tween has finished by the last one, then a boss-cam-like view.
static func _lit() -> Array:
	var a := []
	for k in 12:
		a.append(["chamber_lit", Vector3(-2.0, 4.5, -21.0), Vector3(0.5, 3.0, -38.0)])
	a.append(["chamber_lit_wide", Vector3(-14, 9.0, -17), Vector3(0, 4.0, -33)])
	return a

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		out_dir = a
	var scene: Node = (load("res://scenes/belfry.tscn") as PackedScene).instantiate()
	bel = scene.get_node("Belfry")
	bel.set("spawn_enemies", false)
	bel.set("travel_enabled", false)
	add_child(scene)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)

func _process(_d: float) -> void:
	f += 1
	if f < 12:
		return
	var i := (f - 12) / 3
	var ph := (f - 12) % 3
	if i >= shots.size():
		get_tree().quit()
		return
	if ph == 0 and i == 5:
		bel.call("_drain", true)
	if ph == 0 and shots[i][0] == "chamber_lit" and (i == 0 or shots[i - 1][0] != "chamber_lit"):
		BelfrySet.boss_light(bel)
	if ph == 0:
		cam.global_position = shots[i][1]
		cam.look_at(shots[i][2], Vector3.UP if absf(shots[i][1].x - shots[i][2].x) + absf(shots[i][1].z - shots[i][2].z) > 0.5 else Vector3(0, 0, -1))
		cam.make_current()
	elif ph == 2:
		get_viewport().get_texture().get_image().save_png("%s/bf_%s.png" % [out_dir, shots[i][0]])
