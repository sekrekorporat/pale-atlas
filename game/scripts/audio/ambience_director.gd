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
## Lazy pack (art20a, spec 20 A2, QA19-03): the web build's main pack has NO beds (export_presets.cfg excludes
## audio/amb/amb_*.ogg; the sting_*.ogg one-shots stay in it). They ship as amb.pck beside index.pck (~3.4 MB, built by
## tools/deploy_web.sh with dev/pack_music.gd) and the browser fetches it at start, on its own, so the beds do not wait
## for the 27 MB music.pck. Until it has landed the director keeps the wanted area and stays silent (one "waiting" line
## per area change, no "no bed" line, no errors); when it lands the current area's bed starts ("Ambience: hub (...)").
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
## Life layer (art20a, spec 20 A1.3): a third loop under a bed, kept apart from BEDS so a bed stays two layers
## (players() / the web tests count 2). Hub: far-off crowd murmur band-passed until no word survives (0.7 % of the
## energy above 1 kHz) and a distant hammer knocking three times per 36 s loop (music/gen/build_hub_life.py; public-domain
## and CC BY 3.0 field recordings, CREDITS.md). As played (mono on both sides) -27.1 LUFS-I; at LIFE_DB it sits
## 12.1 LU under the hub bed (a + b at -6: -27.0 LUFS-I); the hub cue's p99 headroom moves +0.07 / -0.02 dB
## (iter_20/side_a_work/hub_life_check.py). Ducks with the bed; ships in amb.pck with the beds.
const LIFE := {"hub": "amb_hub_life_1.ogg"}
const LIFE_DB := -12.0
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
var _life: AudioStreamPlayer = null  # the current bed's life layer (LIFE), or null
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
## Lazy bed pack (art20a A2). "local" = beds are in res:// (editor, tests, native exports) · "loading" · "ready" · "failed"
const PACK := "amb.pck"
const JS_FETCH_TIMEOUT := 300.0  # same as Music: a slow browser fetch beats restarting it through HTTPRequest
var pack_state := "local"
var _js_fetch := false
var _js_wait := 0.0
var _pack_base := ""
var _http: HTTPRequest = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # keep breathing under the pause menu
	_audio = DisplayServer.get_name() != "headless"
	# Buses come from res://default_bus_layout.tres (art14 P1, QA12-15): never add_bus() at runtime (silent on web).
	if AudioServer.get_bus_index(BUS) < 0:
		push_error("bus %s missing from default_bus_layout.tres (QA12-15)" % BUS)
	_init_pack()
	_hook_music.call_deferred()


## art20a A2: are the beds here, or do they come as amb.pck? (Music._init_pack's twin, own globals.)
func _init_pack() -> void:
	if ResourceLoader.exists(dir + str(BEDS["hub"]["a"])):
		pack_state = "local"
		return
	if not OS.has_feature("web"):
		var beside := OS.get_executable_path().get_base_dir().path_join(PACK)
		if not (FileAccess.file_exists(beside) and mount_pack(beside)):
			pack_state = "failed" # a build without the beds: silent, as before
		return
	pack_state = "loading"
	var base := str(JavaScriptBridge.eval("window.location.href.split('?')[0].split('#')[0]", true))
	base = base.substr(0, base.rfind("/") + 1)
	_pack_base = base
	var js := "(function(){try{window.__pa_amb=null;window.__pa_amb_err=null;window.__pa_amb_t=0;fetch('%s').then(function(r){if(!r.ok){throw new Error('http '+r.status);}return r.arrayBuffer();}).then(function(b){window.__pa_amb_t=performance.now();window.__pa_amb=b;}).catch(function(e){window.__pa_amb_err=String(e);});return 1;}catch(e){return 0;}})()" % (base + PACK)
	if int(JavaScriptBridge.eval(js, true)) == 1:
		_js_fetch = true
		_js_wait = 0.0
		print("Ambience: fetching %s through the browser (performance.now %s ms)" % [PACK, str(JavaScriptBridge.eval("Math.round(performance.now())", true))])
		return
	_start_http(base)


func _start_http(base: String) -> void:
	_http = HTTPRequest.new()
	_http.name = "AmbPackFetch"
	add_child(_http)
	_http.request_completed.connect(_on_pack)
	_http.accept_gzip = false              # the browser already undid the host's gzip (see Music._start_http)
	_http.download_chunk_size = 16777216   # whole pack in one chunk (one chunk per rendered frame)
	if _http.request(base + PACK) == OK:
		return
	pack_state = "failed"
	push_warning("Ambience: could not start the download of " + PACK)


func _poll_js_pack(delta: float) -> void:
	_js_wait += delta
	var st := int(JavaScriptBridge.eval("window.__pa_amb!==null?1:(window.__pa_amb_err!==null?2:0)", true))
	if st == 0 and _js_wait < JS_FETCH_TIMEOUT:
		return
	_js_fetch = false
	if st == 1:
		print("Ambience: fetch of %s resolved at performance.now %s ms" % [PACK, str(JavaScriptBridge.eval("Math.round(window.__pa_amb_t||0)", true))]) # art21a A2
		var body = JavaScriptBridge.eval("window.__pa_amb", true)
		JavaScriptBridge.eval("window.__pa_amb=null", true)
		if body is PackedByteArray and (body as PackedByteArray).size() > 0:
			_on_pack(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), body)
			return
		push_warning("Ambience: browser fetch gave no bytes (%s); trying HTTPRequest" % type_string(typeof(body)))
	else:
		push_warning("Ambience: browser fetch failed (%s); trying HTTPRequest" % str(JavaScriptBridge.eval("String(window.__pa_amb_err)", true)))
	_start_http(_pack_base)


## The body comes back in memory and is written here (HTTPRequest.download_file never writes on web: skill Music A).
func _on_pack(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _http != null:
		_http.queue_free()
		_http = null
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0:
		for path in ["/tmp/pale_" + PACK, "user://" + PACK]:
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f == null:
				continue
			f.store_buffer(body)
			f.close()
			if mount_pack(path):
				return
	pack_state = "failed"
	push_warning("Ambience: %s did not load (result %d, http %d, %d bytes)" % [PACK, result, code, body.size()])


## Mounts a bed pack and starts the bed of the area that is waiting for it. Returns false if the pack does not load.
func mount_pack(path: String) -> bool:
	if not ProjectSettings.load_resource_pack(path, false):
		return false
	pack_state = "ready"
	_streams.clear()
	print("Ambience: pack loaded (%s)" % PACK)
	if area != "" and _set.is_empty():
		set_area(area) # same area, no layers yet: set_area starts it now
	return true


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
	if s == null and pack_state == "loading" and not file.begins_with("sting_"):
		return null # not cached: amb.pck is still on its way (art20a A2)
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
	_end_life(FADE)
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
	if _set.is_empty() and pack_state == "loading" and BEDS.has(a):
		# art20a A2: never "Ambience: hub (no bed)" while amb.pck is on its way (a log grep for "Ambience: hub" must
		# only match a bed that really started); the bed starts in mount_pack.
		print("Ambience: waiting for %s (area %s)" % [PACK, a])
		bed_changed.emit(a)
		return
	var files := PackedStringArray()
	for l in _set:
		files.append(str(BEDS[a][l]).get_file()) # the file name from the table (a web loop-off copy has no path)
	print("Ambience: %s (%s)" % [a if a != "" else "none", ", ".join(files) if files.size() > 0 else "no bed"])
	_start_life(a)
	bed_changed.emit(a)


## art20a A1.3: the area's life layer, only over a bed that really started (no bed, no life).
func _start_life(a: String) -> void:
	if _set.is_empty() or not LIFE.has(a):
		return
	var s := stream(LIFE[a])
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.name = "%s_life" % a
	p.stream = s
	p.bus = BUS
	p.playback_type = BED_PLAYBACK
	p.volume_linear = 0.0
	add_child(p)
	if _audio:
		p.play(0.0)
	p.set_meta("t0_us", Time.get_ticks_usec())
	_life = p
	_fade(p, _life_target(), FADE, false)
	print("Ambience: %s life layer (%s, %+.0f dB)" % [a, str(LIFE[a]), LIFE_DB])


func _end_life(t: float) -> void:
	if _life != null and is_instance_valid(_life):
		_fade(_life, 0.0, t, true)
	_life = null


func _life_target() -> float:
	return db_to_linear(LIFE_DB) * duck


func life_player() -> AudioStreamPlayer:
	return _life if _life != null and is_instance_valid(_life) else null


func stop(fade: float = FADE) -> void:
	for p in _set.values():
		_old.append(p)
	_set = {}
	area = ""
	_end_life(fade)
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
	if life_player() != null:
		_fade(_life, _life_target(), DUCK_FADE, false)


func _on_song_finished(_id: String) -> void:
	duck = 1.0
	for l in _set:
		_fade(_set[l], _target(l), DUCK_FADE + 0.8, false)
	if life_player() != null:
		_fade(_life, _life_target(), DUCK_FADE + 0.8, false)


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
	if _js_fetch:
		_poll_js_pack(delta)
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
	var layers: Array = _set.values()
	if life_player() != null:
		layers.append(_life)
	for p0 in layers:
		var p: AudioStreamPlayer = p0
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
	for p in _set.values() + _old + _stingers + ([_life] if _life != null else []):
		if is_instance_valid(p):
			p.stop()
