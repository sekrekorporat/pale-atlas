## Prologue beats for the combat test field: Mirela waits at the old waystone and comments on what happens.
## Lines are original (see docs/STORY.md: Mirela is dry, rude to everyone, gentle only with paper).
## Beats fire once each. This is greybox narrative, the dialogue system itself is reused by P3 (S1).
extends Node

const LINES := {
	"waystone": [
		["Mirela", "Took your time. That stone's been cold since Tuesday."],
		["Mirela", "Hold the ember to it. Let it take."],
		["Mirela", "...Good. That hill's back on my map. Past the stone it's all blank paper."],
		["Mirela", "Things live out there now. Chalk things. Don't pet them."],
	],
	"wave_1": [
		["Mirela", "They come apart like wet paper. Doesn't mean they hurt less."],
		["Teo", "Were they always out there?"],
		["Mirela", "Ask me something I can draw."],
	],
	"first_fall": [
		["Mirela", "Up. The Lamp doesn't care how tired you are. Neither do I."],
	],
	"wave_3": [
		["Mirela", "That's three. Even the blank gets bored eventually."],
		["Mirela", "Go home and sleep, courier. I'll ink the hill in."],
	],
}

var done := {}
var player: Player
var arena: Arena

func _ready() -> void:
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player") as Player
	arena = get_tree().get_first_node_in_group("arena") as Arena
	if player:
		player.died.connect(func(): beat("first_fall"))
	if arena:
		arena.wave_cleared.connect(func(w: int): beat("wave_%d" % w))
	_place_mirela()
	_dim_waystone()
	_wash_out()
	_road_home()
	if get_tree().current_scene == get_parent():
		Save.enter_area(Save.FIELD)
	if Save.flag("saltgrass_lit"):
		# Loaded game: the stone is already lit, colour is back, no kindling dialogue again.
		done["waystone"] = true
		_kindle_waystone(true)
	if Arena._qa_flag("waystone") and player:
		# QA shortcut: ?qa=waystone starts next to the waystone so the first dialogue plays at once.
		var w := get_tree().get_first_node_in_group("waystones") as Node3D
		if w:
			player.global_position = Vector3(w.global_position.x, 1.0, w.global_position.z + 3.0)

var _lamp_mat: StandardMaterial3D
var _lamp_light: OmniLight3D

## The test waystone starts cold: grey lamp, no light, no healing (player checks the "lit" meta).
func _dim_waystone() -> void:
	var w := get_tree().get_first_node_in_group("waystones") as Node3D
	if w == null:
		return
	w.set_meta("lit", false)
	var lamp := w.get_parent().get_node_or_null("WaystoneLamp") as CSGShape3D
	_lamp_light = w.get_parent().get_node_or_null("LampLight") as OmniLight3D
	if lamp and lamp.material:
		_lamp_mat = lamp.material.duplicate() # the lamp material is shared with the player's ember
		lamp.material = _lamp_mat
		_lamp_mat.emission_energy_multiplier = 0.0
		_lamp_mat.albedo_color = Color(0.5, 0.48, 0.45)
	if _lamp_light:
		_lamp_light.light_energy = 0.0

func _kindle_waystone(instant := false) -> void:
	var w := get_tree().get_first_node_in_group("waystones") as Node3D
	if w == null:
		return
	w.set_meta("lit", true)
	Save.set_flag("saltgrass_lit")
	_colour_flood(w.global_position, instant)
	if instant:
		if _lamp_mat:
			_lamp_mat.emission_energy_multiplier = 2.0
			_lamp_mat.albedo_color = Color(1, 0.82, 0.5)
		if _lamp_light:
			_lamp_light.light_energy = 1.5
		return
	Fx.puff(get_parent(), w.global_position + Vector3(0, 1.9, 0), Color(1, 0.8, 0.5, 0.9), 2.5, 0.6)
	var t := create_tween().set_parallel(true)
	if _lamp_mat:
		t.tween_property(_lamp_mat, "emission_energy_multiplier", 2.0, 1.5)
		t.tween_property(_lamp_mat, "albedo_color", Color(1, 0.82, 0.5), 1.5)
	if _lamp_light:
		t.tween_property(_lamp_light, "light_energy", 1.5, 1.5)

## Greybox Mirela beside the first waystone: a warm-brown capsule with a satchel and an eye patch.
func _place_mirela() -> void:
	var w := get_tree().get_first_node_in_group("waystones") as Node3D
	if w == null:
		return
	var m := Node3D.new()
	m.name = "Mirela"
	get_parent().add_child.call_deferred(m)
	await get_tree().process_frame
	m.global_position = Vector3(w.global_position.x + 2.0, 0.0, w.global_position.z + 1.2)
	m.rotation.y = deg_to_rad(20)
	var coat := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.38
	cm.height = 1.7
	cm.material = Fx.unshaded(Color(0.24, 0.16, 0.11))
	coat.mesh = cm
	coat.position.y = 0.85
	m.add_child(coat)
	var patch := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.14, 0.1, 0.06)
	pm.material = Fx.unshaded(Color(0.08, 0.08, 0.09))
	patch.mesh = pm
	patch.position = Vector3(0.12, 1.4, 0.35)
	m.add_child(patch)
	var satchel := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.3, 0.35, 0.14)
	sm.material = Fx.unshaded(Color(0.62, 0.55, 0.4))
	satchel.mesh = sm
	satchel.position = Vector3(-0.42, 0.75, 0.05)
	m.add_child(satchel)
	var tag := Label3D.new()
	tag.text = "Mirela"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 32
	tag.pixel_size = 0.01
	tag.outline_size = 6
	tag.position.y = 2.0
	tag.modulate = Color(1, 0.85, 0.65)
	m.add_child(tag)

func beat(id: String) -> void:
	if done.has(id) or not LINES.has(id):
		return
	done[id] = true
	if id == "waystone":
		_kindle_waystone()
	DialogueBox.say(get_tree(), LINES[id])

func _process(_delta: float) -> void:
	if player == null:
		return
	if player.global_position.z > HOME_Z and travel_home and get_tree().current_scene == get_parent():
		travel_home = false
		Save.travel(Save.HUB)
	# North road to the Drowned Belfry (G4), open once the waystone is lit.
	if player.global_position.z < BELFRY_Z and travel_home and get_tree().current_scene == get_parent():
		if Save.flag("saltgrass_lit"):
			travel_home = false
			Save.travel(Save.BELFRY)
		else:
			player.global_position.z = BELFRY_Z + 1.5
	if not done.has("waystone"):
		for w in get_tree().get_nodes_in_group("waystones"):
			if (w as Node3D).global_position.distance_to(player.global_position) < 4.0:
				beat("waystone")

# ---------- waystone lighting (SPEC S2): the Downs start washed out; kindling floods colour back in a ring ----------
const WASHED_SAT := 0.3
const GRASS := Color(0.34, 0.42, 0.2)
var env: Environment
var _ground_mat: StandardMaterial3D
var _grey_ground := Color(0.3, 0.32, 0.27)

func _wash_out() -> void:
	var we := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		env = (we.environment as Environment).duplicate()
		env.adjustment_enabled = true
		env.adjustment_saturation = WASHED_SAT
		we.environment = env
	var g := get_parent().get_node_or_null("Level/Ground") as CSGBox3D
	if g and g.material:
		_ground_mat = g.material.duplicate()
		_grey_ground = _ground_mat.albedo_color
		g.material = _ground_mat

func saturation() -> float:
	return env.adjustment_saturation if env else 1.0

func _colour_flood(at: Vector3, instant: bool) -> void:
	if instant:
		if env:
			env.adjustment_saturation = 1.0
		if _ground_mat:
			_ground_mat.albedo_color = GRASS
		return
	var t := create_tween().set_parallel(true)
	if env:
		t.tween_property(env, "adjustment_saturation", 1.0, 3.0).set_delay(0.4)
	if _ground_mat:
		t.tween_property(_ground_mat, "albedo_color", GRASS, 3.0).set_delay(0.4)
	# A gold ring of colour rolling outward over the grass.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.85, 0.45, 0.8)
	ring.material_override = m
	get_parent().add_child(ring)
	ring.global_position = Vector3(at.x, 0.05, at.z)
	ring.scale = Vector3(1, 0.05, 1)
	var r := create_tween().set_parallel(true)
	r.tween_property(ring, "scale", Vector3(45, 0.05, 45), 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	r.tween_property(m, "albedo_color:a", 0.0, 3.4)
	r.chain().tween_callback(ring.queue_free)

# ---------- the road back to Thistlecombe (south edge of the Downs) ----------
const HOME_Z := 52.0
const BELFRY_Z := -56.0
var travel_home := true

func _road_home() -> void:
	var road := CSGBox3D.new()
	road.size = Vector3(3, 0.02, 50)
	road.position = Vector3(0, 0.01, 34)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.7, 0.64)
	road.material = m
	get_parent().add_child.call_deferred(road)
	var sign := Label3D.new()
	sign.text = "Thistlecombe ↓"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 56
	sign.modulate = Color(0.15, 0.15, 0.17, 0.85)
	sign.position = Vector3(2.2, 1.6, 46)
	get_parent().add_child.call_deferred(sign)
	var north := CSGBox3D.new()
	north.size = Vector3(3, 0.02, 30)
	north.position = Vector3(0, 0.011, -44)
	north.material = m
	get_parent().add_child.call_deferred(north)
	var sign2 := Label3D.new()
	sign2.text = "Drowned Belfry ↑"
	sign2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign2.font_size = 56
	sign2.modulate = Color(0.15, 0.15, 0.17, 0.85)
	sign2.position = Vector3(2.2, 1.6, -34)
	get_parent().add_child.call_deferred(sign2)
