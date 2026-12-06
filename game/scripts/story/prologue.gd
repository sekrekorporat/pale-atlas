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
		# art14 (B2): the HUD's "walk past the waystone to wake the Pale" hint is gone; the companion says it instead
		["Mirela", "Walk on past the stone and they'll wake for you. I'll watch from here."],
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
		# art22 P1 step 6: the field packs (FieldPacks) wait out in the open from now on
		["Mirela", "More of them graze out in the open. Twos and threes. Don't let them get behind you."],
		["Mirela", "I'll ink the hill in. The old belfry stands north of you, courier, and it is drowning. Go and look, or go home and sleep."],
	],
}

var done := {}
var player: Player
var arena: Arena
## The human Mirela at the waystone (null with the greybox fallback).
var mirela: Npc
## art22 P1: the small fights out in the open (scripts/world/field_packs.gd).
var field_packs: FieldPacks

const NORTH_ROAD_ARRIVAL := Vector3(0, 1, -53) # art19 P1h

func _ready() -> void:
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player") as Player
	arena = get_tree().get_first_node_in_group("arena") as Arena
	if player:
		player.died.connect(func(): beat("first_fall"))
	if arena:
		arena.wave_cleared.connect(_on_wave_cleared)
	SaltgrassSet.build(get_parent() as Node3D) # World B set: terrain, walls, ruin, grass, sky (before the wash-out copies the sky)
	field_packs = FieldPacks.new() # art22 P1: after the set (its spots read SaltgrassSet), before the kindle check below
	get_parent().add_child(field_packs)
	_place_mirela()
	_dim_waystone()
	_wash_out()
	_road_home()
	_name_waystone()
	if get_tree().current_scene == get_parent():
		Save.enter_area(Save.FIELD)
	if Save.flag("saltgrass_lit"):
		# Loaded game: the stone is already lit, colour is back, no kindling dialogue again.
		done["waystone"] = true
		_kindle_waystone(true)
	if arena and (Save.flag("downs_cleared") or Save.flag("belfry_reached")):
		# art23 P1.6: the arena's three waves are done; the field packs (FieldPacks) are the Downs' fights now
		# art24 P2.1 (QA23-03): or Teo has been to the Belfry already (he skipped the arena): no wave 1 on the walk home
		arena.autostart = false
		done["wave_1"] = true
		done["wave_3"] = true
	elif arena and int(Save.flag("arena_wave", 0)) > 0:
		# art24 P2.2 (QA23-04): the arena wave survives a scene change: back after wave 2, the next wave is 3 (it wakes
		# as before when Teo comes near), and Mirela's lines for the waves already done do not play again
		var w0 := int(Save.flag("arena_wave", 0))
		arena.resume_at(w0)
		for k in range(1, w0 + 1):
			done["wave_%d" % k] = true
	if Arena._qa_flag("waystone") and player:
		# QA shortcut: ?qa=waystone starts next to the waystone so the first dialogue plays at once.
		var w := get_tree().get_first_node_in_group("waystones") as Node3D
		if w:
			player.global_position = Vector3(w.global_position.x, 1.0, w.global_position.z + 3.0)
	if player and str(Save.flag("arrive_from", "")) == "belfry":
		# art19 P1h: back down the north road from the Belfry, facing south (+z) toward the waystone
		player.global_position = NORTH_ROAD_ARRIVAL
		player.velocity = Vector3.ZERO
		player.body.rotation.y = 0.0
		player.cam_yaw.rotation.y = PI
		Save.set_flag("arrive_from", "")
	_downs_card()
	_build_rest_prompt()

# ---------- art14 (B2d): the lit waystone is a save point you use ----------
## Lit stone, Teo within REST_RANGE, no Pale-born up, no dialogue: "[F]  rest at the waystone" (the hub's talk prompt
## style). F writes the save, mends Teo to full, pulses the lamp and toasts "Road saved." (SIDE a's hud.toast).
## Real game: saving is a place you use (Replicant save points; Automata access points).
const REST_RANGE := 2.6
var rest_prompt: Label
var _box_shut_t := 1.0 # QA12-09 guard, as in the hub: a rest only starts once the box has been shut for 0.25 s
var rests := 0

func _build_rest_prompt() -> void:
	var ui := CanvasLayer.new()
	ui.name = "RestUI"
	ui.layer = 4
	add_child(ui)
	rest_prompt = Label.new()
	rest_prompt.text = "[F]  rest at the waystone"
	rest_prompt.position = Vector2(0, 600)
	rest_prompt.size = Vector2(1280, 40)
	rest_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rest_prompt.add_theme_font_size_override("font_size", 20)
	rest_prompt.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9))
	rest_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	rest_prompt.add_theme_constant_override("outline_size", 6)
	rest_prompt.visible = false
	ui.add_child(rest_prompt)

func _dialogue_busy() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.is_busy()

## art22 P1 (spec 22 step 3): the arena's waves count wherever they are; any other living, woken Pale (a field pack)
## counts within REST_ENEMY_R m of Teo. A pack still waiting in its idle pose is not in group "enemies" and never counts.
const REST_ENEMY_R := 20.0

func _enemies_up() -> bool:
	if arena and arena.alive_count() > 0:
		return true
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not (e as Node).is_queued_for_deletion():
			var h = e.get("health")
			if h == null or not h.is_dead():
				if player == null or not (e is Node3D) or (e as Node3D).global_position.distance_to(player.global_position) <= REST_ENEMY_R:
					return true
	return false

func can_rest() -> bool:
	if player == null or not Save.flag("saltgrass_lit"):
		return false
	var w := get_tree().get_first_node_in_group("waystones") as Node3D
	if w == null or not bool(w.get_meta("lit", false)):
		return false
	var d := Vector2(w.global_position.x - player.global_position.x, w.global_position.z - player.global_position.z)
	return d.length() <= REST_RANGE and not _enemies_up() and not _dialogue_busy() and _box_shut_t >= 0.25

func rest() -> void:
	rests += 1
	if field_packs: # art22 P1: the waystone is the "respawn" point: cleared packs come back where they stood
		field_packs.reset_cleared()
	Save.write()
	if player and player.health:
		player.health.heal(player.health.max_hp)
	if _lamp_mat or _lamp_light:
		var t := create_tween().set_parallel(true)
		if _lamp_mat:
			t.tween_property(_lamp_mat, "emission_energy_multiplier", 2.0 * 1.8, 0.6)
		if _lamp_light:
			t.tween_property(_lamp_light, "light_energy", 1.5 * 1.8, 0.6)
		t.chain()
		if _lamp_mat:
			t.tween_property(_lamp_mat, "emission_energy_multiplier", 2.0, 0.6)
		if _lamp_light:
			t.tween_property(_lamp_light, "light_energy", 1.5, 0.6)
	get_tree().call_group("hud", "toast", "Road saved.")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and can_rest():
		rest()
		get_viewport().set_input_as_handled()

# ---------- wayfinding (art13 side a): area card + the waystone's name until it is lit ----------
var waystone_tag: NameTag

## "Saltgrass Downs" card on arrival (same look as the hub's and the Belfry's). On the very first walk onto the Downs
## the HUD's intro lines hold the middle of the screen for 9 s, so the card waits until they are gone.
func _downs_card() -> void:
	var delay := 0.0
	var hud := get_parent().get_node_or_null("HUD")
	if hud and hud.get("_t") != null and float(hud.get("_t")) < 9.0:
		delay = 9.3 - float(hud.get("_t"))
	AreaCard.show(self, "Saltgrass Downs", delay) # art15 P3: small lower-right corner card

func _name_waystone() -> void:
	if Save.flag("saltgrass_lit"):
		return
	var w := get_tree().get_first_node_in_group("waystones") as Node3D
	if w == null:
		return
	waystone_tag = NameTag.make("Saltgrass waystone", 2.45, Color(0.15, 0.15, 0.17))
	waystone_tag.name = "WaystoneName"
	w.add_child(waystone_tag)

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
	if is_instance_valid(waystone_tag):
		waystone_tag.queue_free()
	_colour_flood(w.global_position, instant)
	if instant:
		if _lamp_mat:
			_lamp_mat.emission_energy_multiplier = 2.0
			_lamp_mat.albedo_color = Color(1, 0.82, 0.5)
		if _lamp_light:
			_lamp_light.light_energy = 1.5
		return
	Fx.puff(get_parent(), w.global_position + Vector3(0, 1.9, 0), Color(1, 0.8, 0.5, 0.9), 2.5, 0.6)
	if has_node("/root/Music"): # Music B: the "Lantern Hymn" sounds once while the colour floods back
		get_node("/root/Music").play_song("lantern")
	var t := create_tween().set_parallel(true)
	if _lamp_mat:
		t.tween_property(_lamp_mat, "emission_energy_multiplier", 2.0, 1.5)
		t.tween_property(_lamp_mat, "albedo_color", Color(1, 0.82, 0.5), 1.5)
	if _lamp_light:
		t.tween_property(_lamp_light, "light_energy", 1.5, 1.5)

## Mirela beside the first waystone, facing the road Teo comes up. A rigged human (scripts/actors/npc.gd) with her
## eye patch and paper satchel; she turns to Teo and talks on her own while her lines are on screen.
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
	if Npc.has("Mirela"):
		mirela = Npc.create("Mirela")
		m.add_child(mirela)
	else: # greybox fallback when the character files are missing
		var coat := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.38
		cm.height = 1.7
		cm.material = Fx.unshaded(Color(0.24, 0.16, 0.11))
		coat.mesh = cm
		coat.position.y = 0.85
		m.add_child(coat)
	m.add_child(NameTag.make("Mirela", 2.0, Color(0.2, 0.16, 0.12)))

func _on_wave_cleared(w: int) -> void:
	if w > int(Save.flag("arena_wave", 0)):
		Save.set_flag("arena_wave", w) # art24 P2.2: kept beside downs_cleared
	beat("wave_%d" % w)

func beat(id: String) -> void:
	if done.has(id) or not LINES.has(id):
		return
	done[id] = true
	if id == "waystone":
		_kindle_waystone()
	if id == "wave_3":
		Save.set_flag("downs_cleared") # the wayfinder points north from now on
	DialogueBox.say(get_tree(), LINES[id])

func _process(_delta: float) -> void:
	if player == null:
		return
	_box_shut_t = 0.0 if _dialogue_busy() else _box_shut_t + _delta
	if rest_prompt:
		rest_prompt.visible = can_rest()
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
## art23 (spec 23 ADDENDUM 1, saturation contract): the lit Downs at 0.85, not 1.0 (QA 22: lit Downs / hub saturation was
## 2.0; Replicant's village -> plains 1.0-1.1, Automata's camp -> City Ruins 1.3-1.6). Side A sets the same 0.85 in
## saltgrass_set.gd _light(); the number is written on both sides on purpose.
const LIT_SAT := 0.85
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
			env.adjustment_saturation = LIT_SAT
		if _ground_mat:
			_ground_mat.albedo_color = GRASS
		return
	var t := create_tween().set_parallel(true)
	if env:
		t.tween_property(env, "adjustment_saturation", LIT_SAT, 3.0).set_delay(0.4)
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
	# art05 (eval 03/04 SHOULD 3): worn cart tracks and wooden finger posts instead of flat white road wedges and
	# floating text. The Downs have no Pale edge of their own, so the kit's west fade is switched off here.
	WorldKit.pale_x = -100000.0
	var set_root := Node3D.new()
	set_root.name = "Roads"
	get_parent().add_child.call_deferred(set_root)
	WorldKit.track(set_root, Vector3(0, 0.03, 34), Vector2(4.2, 50))
	WorldKit.track(set_root, Vector3(0, 0.03, -44), Vector2(4.2, 30))
	WorldKit.signpost(set_root, Vector3(2.6, 0, 44), 0.0, "Thistlecombe")
	WorldKit.signpost(set_root, Vector3(2.6, 0, -32), 0.0, "Drowned Belfry")
