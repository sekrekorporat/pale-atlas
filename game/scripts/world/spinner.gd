## Turns a node slowly round its own Y axis (the windmill sails; kit nodes are Z-up, so their Y is the axle).
class_name Spinner
extends Node

var target: Node3D
var speed := 0.35

func _process(delta: float) -> void:
	if is_instance_valid(target):
		target.rotate_object_local(Vector3.UP, speed * delta)
