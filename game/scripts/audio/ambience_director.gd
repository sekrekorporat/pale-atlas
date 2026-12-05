## Autoload "Ambience": area ambience beds and one-shot stingers (art loop 12, side b).
##
## The audio is generated with Stable Audio Open Small by Stability AI (Stability AI Community License,
## "Powered by Stability AI"; prompts and build steps in music/gen/). It is NOT music: the score stays with "Music".
##
## Every area has a bed of two looping layers of different lengths (a ~41 s main layer and a quieter ~23 s one), so the
## texture does not audibly repeat. Both play on their own bus "Ambience" (-> Master, 0 dB).
##   Ambience.set_area("downs")        crossfade (FADE s) to another bed; "" = silence
##   Ambience.play_stinger("bell")     one-shot: "bell" (low bronze bell, boss phase change), "shimmer" (waystone)
##   Ambience.auto = false             stop following scenes (tests, cutscenes that drive it by hand)
## Scene hook: a scene may set meta "ambience_area" on its root; otherwise the area comes from the scene file name.
## Ducks DUCK_DB while a Music song plays (Music.song_started / song_finished).
## Hooks without touching other scripts: nodes in group "boss" that have a "phase_changed" signal sound the bell on
## every phase change; a node in group "waystones" whose meta "lit" turns from false to true sounds the shimmer.
## Missing files (e.g. a build without audio/amb) leave it silent, without errors.
extends Node

signal bed_changed(area: String)
signal stinger_played(id: String)

const BUS := "Ambience"
const FADE := 2.0             # seconds for a bed crossfade on area change
const DUCK_DB := -6.0         # under a song
const DUCK_FADE := 1.2
const BEDS := {
	"downs": {"a": "amb_downs_a.ogg", "b": "amb_downs_b.ogg"},
	"hub": {"a": "amb_hub_a.ogg", "b": "amb_hub_b.ogg"},
	"belfry": {"a": "amb_belfry_a.ogg", "b": "amb_belfry_b.ogg"},
}
# "belfry" bed (art15b, MEVAL 14 package 4): no generated take ever passed (art12b: every belfry take rang the bell;
# art14b: drip / wind takes knocked or clicked), so the bed is the Downs bed processed for the interior (stone-room
# reflections, darker, quieter; music/gen/make_belfry.py), -30 LUFS-I. Fixed bed gate: gate_amb13.py belfry.
## Layer levels inside a bed (each file is mastered to the same loudness; layer b is the quieter second layer).
const LAYER_DB := {"a": 0.0, "b": -6.0}
## Playback type of the beds (art14 P1): DEFAULT = streams natively, SAMPLES on the web (see Music.PLAYBACK: QA 13 v3
## proved web samples follow the fades once the bus layout is a file; streams crackle on a busy main thread).
## Stingers are samples on the web too.
const BED_PLAYBACK := AudioServer.PLAYBACK_TYPE_DEFAULT
const STINGERS := {"bell": "sting_bell.ogg", "shimmer": "sting_shimmer.ogg"}
## Per-stinger trim (the files are mastered to -20 LUFS short-term max). Bell +4 dB (art13b): with the -6 dB Music dip
## alone the bell still lost to boss_full in 9 of 12 strike points (median -0.4 LU over the 3 s after the strike);
## +4 dB puts it over the ducked score at every point (min +0.2, median +3.6 LU; bell_bounce.py in side_b.md).
const STINGER_DB := {"bell": 4.0, "shimmer": -2.0}
## Stingers that must cut through the score dip the Music bus: id -> [seconds, dB] (Music.duck_for; round 13: the bell
## sat ~4.6 LU under the boss cue at the phase change).
const STINGER_DUCK := {"bell": [2.5, -6.0]}
const SCENE_AREAS := {
	"main": "downs", "field": "downs", "saltgrass": "downs",
	"thistlecombe": "hub", "hub": "hub",
	"belfry": "belfry",
}

var dir := "res://audio/amb/"  # var, not const: the test points it at a missing folder
var auto := true
var area := ""                 # bed now audible (or fading in); "" = none
var duck := 1.0                # linear, 1 or db_to_linear(DUCK_DB)

var _streams := {}             # file -> AudioStream (or null when missing)
var _set := {}                 # current bed: layer -> AudioStreamPlayer
var _old: Array = []           # fading-out players of the previous bed
var _stingers: Array = []      # sounding one-shots
var _scene: Node = null
var _poll := 0.0
var _audio := true             # false headless: the dummy driver never mixes, playbacks would only leak
var _lit := {}                 # waystone instance id -> last seen "lit"
var _bosses := {}              # instance ids already connected
## Web loop restart (art16b, spec 16 B2, QA13-12): Godot's web sample node restarts a looping bed in its own JS `ended`
## task, which came 13-23 s late at 1 fps (hub bed gaps). On the web the beds load with loop OFF and _process restarts
## each layer itself as soon as its own length has passed (wall time: the layers have different lengths on purpose,
## so each keeps its own cycle). Native keeps its looping streams. A var: a test forces it (then clear _streams).
var web_loops := OS.has_feature("web")
var loop_restarts := 0         # web bed-layer restarts (counted headless too, for tests)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # keep breathing under the pause menu
	_audio = DisplayServer.get_name() != "headless"
	# Buses come from res://default_bus_layout.tres (art14 P1, QA12-15): never add_bus() at runtime (silent on web).
	if AudioServer.get_bus_index(BUS) < 0:
		push_error("bus %s missing from default_bus_layout.tres (QA12-15)" % BUS)
	_hook_music.call_deferred()


func _hook_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if m.has_signal("song_started") and not m.song_started.is_connected(_on_song_started):
		m.song_started.connect(_on_song_started)
	if m.has_signal("song_finished") and not m.song_finished.is_connected(_on_song_finished):
		m.song_finished.connect(_on_song_finished)


## Area id the scene wants (meta "ambience_area", else by file name), "" if none (title, tests).
func area_for(s: Node) -> String:
	if s == null:
		return ""
	if s.has_meta("ambience_area"):
		return str(s.get_meta("ambience_area"))
	return area_for_path(s.scene_file_path)


func area_for_path(path: String) -> String:
	var f := path.get_file().get_basename().to_lower()
	if f == "":
		return ""
	for k in SCENE_AREAS:
		if f.begins_with(k) or f.ends_with(k):
			return SCENE_AREAS[k]
	return ""


func stream(file: String) -> AudioStream:
	if _streams.has(file):
		return _streams[file]
	var path := dir + file
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	var ogg := s as AudioStreamOggVorbis
	if ogg != null:
		var bed := not file.begins_with("sting_")
		if bed and web_loops:
			ogg = ogg.duplicate() # web: loop off, restarted by _restart_beds (QA13-12)
			s = ogg
			ogg.loop = false
		else:
			ogg.loop = bed
		ogg.loop_offset = 0.0
	_streams[file] = s
	return s


func is_playing() -> bool:
	return not _set.is_empty()


func players() -> Dictionary:
	return _set.duplicate()


func fading_out() -> int:
	return _old.size()


func set_area(a: String) -> void:
	if a == area and (not _set.is_empty() or a == ""):
		return
	for p in _set.values():
		_old.append(p)
		_fade(p, 0.0, FADE, true)
	_set = {}
	area = a
	if BEDS.has(a):
		var first := true
		for l in BEDS[a]:
			var s := stream(BEDS[a][l])
			if s == null:
				continue # a build without the files: stay silent
			var p := AudioStreamPlayer.new()
			p.name = "%s_%s" % [a, l]
			p.stream = s
			p.bus = BUS
			p.playback_type = BED_PLAYBACK
			p.volume_linear = 0.0
			add_child(p)
			_set[l] = p
			if _audio:
				# layer a from the top of its loop, layer b from a random point: the pair never lines up the same way.
				# Only when it plays as a stream: a web SAMPLE started at x loops [x, end] forever (QA13-09: hub b
				# repeated a 3.4 s tail), so on the web both start at 0 (their lengths differ, they still drift apart).
				var streamed := BED_PLAYBACK == AudioServer.PLAYBACK_TYPE_STREAM \
					or (BED_PLAYBACK == AudioServer.PLAYBACK_TYPE_DEFAULT and not OS.has_feature("web"))
				var rnd := streamed and not first
				p.play(randf() * maxf(0.0, s.get_length() - 1.0) if rnd else 0.0)
			p.set_meta("t0_us", Time.get_ticks_usec())
			first = false
			_fade(p, _target(l), FADE, false)
	# one line per area change, so a web shot's log proves a bed really started (MEVAL 12 SHOULD 4)
	var files := PackedStringArray()
	for l in _set:
		files.append(str(BEDS[a][l]).get_file()) # the file name from the table (a web loop-off copy has no path)
	print("Ambience: %s (%s)" % [a if a != "" else "none", ", ".join(files) if files.size() > 0 else "no bed"])
	bed_changed.emit(a)


func stop(fade: float = FADE) -> void:
	for p in _set.values():
		_old.append(p)
	_set = {}
	area = ""
	for p in _old.duplicate():
		_fade(p, 0.0, fade, true) # replaces any running fade, so no stale tween calls back into a freed player
	bed_changed.emit("")


func _target(l: String) -> float:
	return db_to_linear(float(LAYER_DB.get(l, 0.0))) * duck


## One-shot over the bed (not ducked). Returns false when the id is unknown or its file is missing.
func play_stinger(id: String) -> bool:
	if not STINGERS.has(id):
		return false
	var s := stream(STINGERS[id])
	if s == null:
		return false
	var p := AudioStreamPlayer.new()
	p.name = "sting_" + id
	p.stream = s
	p.bus = BUS
	p.volume_db = float(STINGER_DB.get(id, 0.0))
	add_child(p)
	_stingers.append(p)
	if _audio:
		p.finished.connect(_drop_stinger.bind(p))
		p.play()
	else: # headless: no mixing, free it after its length so tests see the same life cycle
		get_tree().create_timer(maxf(0.1, s.get_length())).timeout.connect(_drop_stinger.bind(p))
	if STINGER_DUCK.has(id):
		var m = get_node_or_null("/root/Music")
		if m != null and m.has_method("duck_for"):
			m.duck_for(float(STINGER_DUCK[id][0]), float(STINGER_DUCK[id][1]))
	stinger_played.emit(id)
	return true


func _drop_stinger(p: AudioStreamPlayer) -> void:
	_stingers.erase(p)
	if is_instance_valid(p):
		p.queue_free()


func stingers_sounding() -> int:
	return _stingers.size()


func _on_song_started(_id: String) -> void:
	duck = db_to_linear(DUCK_DB)
	for l in _set:
		_fade(_set[l], _target(l), DUCK_FADE, false)


func _on_song_finished(_id: String) -> void:
	duck = 1.0
	for l in _set:
		_fade(_set[l], _target(l), DUCK_FADE + 0.8, false)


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


func _drop(p) -> void:
	_old.erase(p)
	if is_instance_valid(p):
		if p.has_meta("tw"):
			var tw = p.get_meta("tw")
			if tw is Tween and tw.is_valid():
				tw.kill()
		p.stop()
		p.queue_free()


func _process(delta: float) -> void:
	if web_loops:
		_restart_beds()
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.25
	var tree := get_tree()
	if auto:
		var s := tree.current_scene
		if s != _scene:
			_scene = s
			_lit.clear()
			set_area(area_for(s))
	_watch_bosses(tree)
	_watch_waystones(tree)


## Web: a bed layer whose length has passed (wall time since its start) plays again from the top, in this frame.
func _restart_beds() -> void:
	var now := Time.get_ticks_usec()
	for l in _set:
		var p: AudioStreamPlayer = _set[l]
		if not is_instance_valid(p) or p.stream == null or not p.has_meta("t0_us"):
			continue
		var length := p.stream.get_length()
		if length > 0.5 and float(now - int(p.get_meta("t0_us"))) / 1000000.0 >= length:
			loop_restarts += 1
			if _audio:
				p.play(0.0)
			p.set_meta("t0_us", now)


func _watch_bosses(tree: SceneTree) -> void:
	for b in tree.get_nodes_in_group("boss"):
		var id := b.get_instance_id()
		if _bosses.has(id) or not b.has_signal("phase_changed"):
			continue
		_bosses[id] = true
		b.connect("phase_changed", _on_boss_phase)


func _on_boss_phase(_phase: int = 0) -> void:
	play_stinger("bell")


func _watch_waystones(tree: SceneTree) -> void:
	for w in tree.get_nodes_in_group("waystones"):
		var id := w.get_instance_id()
		var lit := bool(w.get_meta("lit", false))
		if _lit.has(id) and lit and not _lit[id]:
			play_stinger("shimmer") # kindled while we watched (a lit save on load stays quiet)
		_lit[id] = lit


func _exit_tree() -> void:
	for p in _set.values() + _old + _stingers:
		if is_instance_valid(p):
			p.stop()
