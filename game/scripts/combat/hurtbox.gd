## An Area3D that receives hits and forwards them to a Health node.
## team: 1 = player, 2 = enemies. Attacks never hurt their own team.
class_name Hurtbox
extends Area3D

signal hit_taken(amount: float, knockback: Vector3, source: Node)

var health: Health
var team := 0

func setup(p_health: Health, p_team: int, shape: Shape3D, offset := Vector3.ZERO) -> void:
	health = p_health
	team = p_team
	monitoring = false
	monitorable = true
	collision_layer = Layers.bit(Layers.PLAYER_HURT if team == 1 else Layers.ENEMY_HURT)
	collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = offset
	add_child(cs)
	add_to_group("hurtbox")

## Returns true if the hit landed.
func take_hit(amount: float, knockback: Vector3, source: Node, source_team: int) -> bool:
	if source_team == team or health == null:
		return false
	if health.hurt(amount, source):
		hit_taken.emit(amount, knockback, source)
		return true
	return false
