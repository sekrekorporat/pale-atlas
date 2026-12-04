## Physics layer numbers used by the game (1-based, as in the editor).
class_name Layers
extends RefCounted

const WORLD := 1
const PLAYER_BODY := 2
const ENEMY_BODY := 3
const PLAYER_HURT := 4
const ENEMY_HURT := 5
const SHOTS := 6
const CAMERA_WALL := 7 # art12: collision-only slabs the boss-fight camera arm sees (no body masks this layer)

static func bit(layer: int) -> int:
	return 1 << (layer - 1)

static func mask(layers: Array) -> int:
	var m := 0
	for l in layers:
		m |= bit(l)
	return m
