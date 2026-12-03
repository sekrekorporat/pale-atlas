## Hit points for anything that can be hurt. Emits signals; owners decide what a hit or death looks like.
class_name Health
extends Node

signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died
## A hit arrived while invulnerable (used for "perfect dodge").
signal evaded(source: Node)

@export var max_hp := 100.0
var hp := 100.0
var invulnerable := false

func _ready() -> void:
	hp = max_hp

func is_dead() -> bool:
	return hp <= 0.0

## Returns true if the hit landed (not invulnerable, not already dead).
func hurt(amount: float, source: Node = null) -> bool:
	if invulnerable and hp > 0.0:
		evaded.emit(source)
		return false
	if hp <= 0.0 or amount <= 0.0:
		return false
	hp = maxf(hp - amount, 0.0)
	damaged.emit(amount, source)
	if hp <= 0.0:
		died.emit()
	return true

func heal(amount: float) -> void:
	if hp <= 0.0:
		return
	var before := hp
	hp = minf(max_hp, hp + amount)
	if hp > before:
		healed.emit(hp - before)

func reset() -> void:
	hp = max_hp
	invulnerable = false
