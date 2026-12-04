## Autoload "Music": the adaptive score of PALE ATLAS.
##
## Every cue (game/audio/music/<cue>.json) has three sample-aligned stems that are complete mixes:
##   quiet = exploring, full = combat / danger, voice = story beats (choir carries the theme).
## All three stems of the current cue play together from the same sample; only their volumes change.
## Layer changes and cue changes wait for the next bar line of the cue that is playing, then crossfade.
##
## API (scenes may call it; it also follows the game on its own while `auto` is true):
##   Music.play("field")          start / switch cue (bar-synced crossfade; first cue starts at once)
##   Music.set_layer("full")      quiet | full | voice (bar-synced crossfade)
##   Music.stop(fade)             fade everything out
##   Music.auto = false           stop following scenes/combat (cutscenes that drive the music by hand)
## Scene hook: a scene may set meta "music_cue" (and optionally "music_layer") on its root; otherwise the cue comes
## from the scene file name (title / hub, thistlecombe / main, field, saltgrass / belfry, dungeon / boss / end).
## Combat: living nodes in group "enemies" within COMBAT_RADIUS of the player (group "player") -> "full";
## back to the scene's base layer HOLD_SECONDS after the last one is gone or out of range.
## Nodes in group "boss" switch to the "boss" cue while they live (unless the scene asked for its own cue).
extends Node

signal cue_changed(cue: String)
signal layer_changed(layer: String)

const DIR := "res://audio/music/"
const CUES := ["title", "hub", "field", "dungeon", "boss", "end"]
const LAYERS := ["quiet", "full", "voice"]
const FADE := 1.6            # seconds for a layer crossfade
const CUE_FADE := 2.4        # seconds for a cue crossfade
const COMBAT_RADIUS := 22.0
const HOLD_SECONDS := 4.0
## The stems are NOT in the main pack of exported builds (first-load budget): they ship as their own resource pack
## next to it and are fetched after the engine has started (art loop iteration 6). The cue .json files stay in the
## main pack, so bar lengths are known at once; the music simply starts when the pack has arrived.
const PACK := "music.pck"
const SCENE_CUES := {
	"title": "title", "hub": "hub", "thistlecombe": "hub", "main": "field", "field": "field",
	"saltgrass": "field", "belfry": "dungeon", "dungeon": "dungeon", "boss": "boss", "end": "end",
}

var auto := true
var cue := ""                # cue now audible (or fading in)
var layer := "quiet"
var base_layer := "quiet"    # layer to return to when combat ends
var master_volume := 1.0     # linear, applied on top of the stem mix

var _meta := {}              # cue -> parsed json
var _streams := {}           # "cue/layer" -> AudioStreamOggVorbis
var _set: Dictionary = {}    # current cue: layer -> AudioStreamPlayer
var _old: Array = []         # fading-out players of the previous cue
var _clock := 0.0            # seconds into the current cue's loop
var _pending := {}           # {"kind": "layer"|"cue", "value": String}
var _bus := "Music"
var _scene: Node = null
var _scene_cue := ""
var _combat_t := -1.0        # time since the last enemy was in range (<0 = no combat)
var _poll := 0.0
var _audio_clock := true
var _last_raw := -1.0
## Seconds into the loop at which the last bar-synced change was applied (for tests / debugging).
var last_switch_at := -1.0
## "local" = stems are in res:// already (editor, tests) · "loading" · "ready" · "failed"
var pack_state := "local"
var _wanted := ""            # cue asked for while the pack was still on its way
var _http: HTTPRequest = null
var _pack_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # keep playing under the pause menu
	_audio_clock = DisplayServer.get_name() != "headless" # also: really play() the stems
	if AudioServer.get_bus_index(_bus) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, _bus)
		AudioServer.set_bus_send(i, "Master")
	for c in CUES:
		_load_meta(c)
	_init_pack()


func _init_pack() -> void:
	if ResourceLoader.exists(DIR + "title_quiet.ogg"):
		pack_state = "local"
		return
	if not OS.has_feature("web"):
		var beside := OS.get_executable_path().get_base_dir().path_join(PACK)
		pack_state = "ready" if FileAccess.file_exists(beside) and ProjectSettings.load_resource_pack(beside, false) else "failed"
		return
	pack_state = "loading"
	var base := str(JavaScriptBridge.eval("window.location.href.split('?')[0].split('#')[0]", true))
	base = base.substr(0, base.rfind("/") + 1)
	_http = HTTPRequest.new()
	_http.name = "PackFetch"
	add_child(_http)
	_http.request_completed.connect(_on_pack)
	# The browser already undoes the host's gzip (GitHub Pages sends Content-Encoding: gzip); with accept_gzip on,
	# Godot tried to unpack the body a second time and failed with RESULT_BODY_DECOMPRESS_FAILED (first art06 deploy).
	_http.accept_gzip = false
	for path in ["/tmp/pale_" + PACK, "user://" + PACK]: # memory first: no need to keep 20 MB in IndexedDB
		_pack_path = path
		_http.download_file = path
		if _http.request(base + PACK) == OK:
			return
	pack_state = "failed"
	push_warning("Music: could not start the download of " + PACK)


func _on_pack(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not ProjectSettings.load_resource_pack(_pack_path, false):
		pack_state = "failed"
		push_warning("Music: %s did not load (result %d, http %d)" % [PACK, result, code])
		return
	pack_state = "ready"
	_streams.clear()
	print("Music: pack loaded (%s)" % PACK)
	if _wanted != "":
		var c := _wanted
		_wanted = ""
		play(c)


func _load_meta(c: String) -> Dictionary:
	if _meta.has(c):
		return _meta[c]
	var path := DIR + c + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		push_warning("Music: bad json " + path)
		return {}
	_meta[c] = d
	return d


func has_cue(c: String) -> bool:
	return not _load_meta(c).is_empty()


## Length of one bar of `c` in seconds (beats_per_bar counts quarter beats, so 7/8 is 3.5).
func bar_seconds(c: String = "") -> float:
	var m := _load_meta(c if c != "" else cue)
	if m.is_empty():
		return 1.0
	return 60.0 / float(m.get("bpm", 60)) * float(m.get("beats_per_bar", 4))


func loop_seconds(c: String = "") -> float:
	var m := _load_meta(c if c != "" else cue)
	return float(m.get("loop_seconds", 0.0)) if not m.is_empty() else 0.0


func stream(c: String, l: String) -> AudioStream:
	var key := c + "/" + l
	if _streams.has(key):
		return _streams[key]
	var m := _load_meta(c)
	if m.is_empty() or not m.get("stems", {}).has(l):
		return null
	var s = load(DIR + str(m["stems"][l]["file"]))
	if s is AudioStreamOggVorbis:
		s.loop = true
		s.loop_offset = 0.0
	_streams[key] = s
	return s


## Seconds into the current loop.
func position() -> float:
	return _clock


func is_playing() -> bool:
	return not _set.is_empty()


func pending() -> Dictionary:
	return _pending.duplicate()


func play(c: String, l: String = "") -> void:
	if not has_cue(c):
		push_warning("Music: unknown cue " + c)
		return
	if l != "":
		base_layer = l
		layer = l
	if pack_state == "failed":
		return # no stems to play: stay silent instead of logging a loader error per stem
	if pack_state == "loading": # start it when the stems have arrived (the last request wins)
		_wanted = c
		return
	if c == cue and not _set.is_empty():
		if l != "":
			set_layer(l)
		return
	if _set.is_empty():
		_start_cue(c, 0.0)
	else:
		_pending = {"kind": "cue", "value": c}


func set_layer(l: String) -> void:
	if not l in LAYERS:
		push_warning("Music: unknown layer " + l)
		return
	if _set.is_empty():
		layer = l
		return
	if _pending.get("kind", "") == "cue":
		layer = l # applied when the new cue starts
		return
	if l == layer and _pending.is_empty():
		return
	_pending = {"kind": "layer", "value": l}


func stop(fade: float = CUE_FADE) -> void:
	_pending = {}
	for p in _set.values():
		_old.append(p)
		_fade(p, 0.0, fade, true)
	_set = {}
	cue = ""


func _start_cue(c: String, fade_in: float) -> void:
	for p in _set.values():
		_old.append(p)
		_fade(p, 0.0, CUE_FADE, true)
	_set = {}
	cue = c
	_clock = 0.0
	_last_raw = -1.0
	for l in LAYERS:
		var s := stream(c, l)
		if s == null:
			continue
		var p := AudioStreamPlayer.new()
		p.name = "%s_%s" % [c, l]
		p.stream = s
		p.bus = _bus
		p.volume_linear = 0.0
		add_child(p)
		_set[l] = p
	if _audio_clock: # headless (tests, CI): the dummy driver never mixes, so playbacks would only leak
		for p in _set.values():
			p.play() # same frame -> same mix block -> sample-aligned
	if not _set.has(layer):
		layer = "quiet"
	for l in _set:
		_fade(_set[l], _target(l), fade_in, false)
	cue_changed.emit(c)


func _target(l: String) -> float:
	return master_volume if l == layer else 0.0


func _fade(p: AudioStreamPlayer, to: float, t: float, free_after: bool) -> void:
	if p.has_meta("tw"):
		var old_tw = p.get_meta("tw")
		if old_tw is Tween and old_tw.is_valid():
			old_tw.kill()
	if t <= 0.0:
		p.volume_linear = to
		if free_after:
			_drop(p)
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(p, "volume_linear", to, t)
	if free_after:
		tw.tween_callback(_drop.bind(p))
	p.set_meta("tw", tw)


func _drop(p: AudioStreamPlayer) -> void:
	_old.erase(p)
	if is_instance_valid(p):
		p.stop()
		p.queue_free()


func _process(delta: float) -> void:
	if not _set.is_empty():
		var prev := _clock
		_clock += delta
		var ref: AudioStreamPlayer = _set.values()[0]
		if _audio_clock and ref.playing:
			# Follow the real stream position, but only while it moves: web "sample" playback may report 0.
			var raw := ref.get_playback_position()
			if raw != _last_raw and raw > 0.0:
				_clock = raw + AudioServer.get_time_since_last_mix()
			_last_raw = raw
		var loop := loop_seconds()
		var wrapped := false
		if loop > 0.0 and _clock >= loop:
			_clock = fmod(_clock, loop)
			wrapped = true
		if not _pending.is_empty():
			var bar := bar_seconds()
			if wrapped or floor(_clock / bar) != floor(prev / bar) or _clock < prev:
				_apply_pending()
	if auto:
		_poll -= delta
		if _poll <= 0.0:
			_poll = 0.25
			_follow_game(0.25)


func _apply_pending() -> void:
	var p := _pending
	_pending = {}
	last_switch_at = _clock
	if p["kind"] == "cue":
		_start_cue(p["value"], CUE_FADE)
	else:
		layer = p["value"]
		for l in _set:
			_fade(_set[l], _target(l), FADE, false)
		layer_changed.emit(layer)


## Cue the current scene wants (meta "music_cue" or by file name), "" if none.
func scene_cue(s: Node) -> String:
	if s == null:
		return ""
	if s.has_meta("music_cue"):
		return str(s.get_meta("music_cue"))
	var f := s.scene_file_path.get_file().get_basename().to_lower()
	for k in SCENE_CUES:
		if f.begins_with(k) or f.ends_with(k):
			return SCENE_CUES[k]
	return ""


func _follow_game(dt: float) -> void:
	var tree := get_tree()
	var s := tree.current_scene
	if s != _scene:
		_scene = s
		_combat_t = -1.0
		_scene_cue = scene_cue(s)
		base_layer = str(s.get_meta("music_layer")) if s != null and s.has_meta("music_layer") else "quiet"
		if _scene_cue != "":
			play(_scene_cue, base_layer)
	if _scene_cue == "":
		return # scenes without music (tests, menus that call play() themselves)
	var want_cue := _scene_cue
	if _scene_cue != "boss" and _any_alive(tree.get_nodes_in_group("boss")):
		want_cue = "boss"
	if want_cue != cue and _pending.get("value", "") != want_cue:
		play(want_cue)
	# combat layer
	var player := tree.get_first_node_in_group("player") as Node3D
	var near := false
	if player != null and not _player_dead(player):
		for e in tree.get_nodes_in_group("enemies"):
			if e is Node3D and _alive(e) and (e as Node3D).global_position.distance_to(player.global_position) < COMBAT_RADIUS:
				near = true
				break
	if near:
		_combat_t = 0.0
	elif _combat_t >= 0.0:
		_combat_t += dt
		if _combat_t > HOLD_SECONDS:
			_combat_t = -1.0
	var want_layer := "full" if _combat_t >= 0.0 else base_layer
	if base_layer == "voice" and want_layer == "full":
		want_layer = "voice"
	var target := String(_pending.get("value", layer)) if _pending.get("kind", "") == "layer" else layer
	if want_layer != target:
		set_layer(want_layer)


func _alive(n: Node) -> bool:
	if not is_instance_valid(n) or n.is_queued_for_deletion():
		return false
	if "dead" in n and n.dead:
		return false
	var h = n.get("health") if "health" in n else n.get_node_or_null("Health")
	if h != null and is_instance_valid(h) and "hp" in h and float(h.hp) <= 0.0:
		return false
	return true


func _any_alive(list: Array) -> bool:
	for n in list:
		if _alive(n):
			return true
	return false


func _player_dead(p: Node) -> bool:
	return "state" in p and int(p.get("state")) == 5 # Player.State.DEAD
