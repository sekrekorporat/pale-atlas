## Autoload "Music": the adaptive score of PALE ATLAS.
##
## Every cue (game/audio/music/<cue>.json) has three sample-aligned stems that are complete mixes:
##   quiet = exploring, full = combat / danger, voice = story beats (choir carries the theme).
## All three stems of the current cue play together from the same sample; only their volumes change.
## Layer changes and cue changes wait for the next bar line of the cue that is playing, then crossfade; the one
## exception (art23a A2, MEVAL 22): a change TO the "full" layer (a fight starts) waits only for the next BEAT line.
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
signal song_started(id: String)
signal song_finished(id: String)

const DIR := "res://audio/music/"
const CUES := ["title", "hub", "field", "dungeon", "boss", "end"]
const LAYERS := ["quiet", "full", "voice"]
## One-shot songs (Music B): audio/music/song_<id>.ogg + .json, played once over the ducked area cue by play_song().
const SONGS := ["lantern", "lament", "kindled"]
const DUCK := 0.05 # the area cue under a song: a different piece in another key, so it is all but silent (-26 dB)
const DUCK_FADE := 1.8
const FADE := 1.6            # seconds for a layer crossfade
const FADE_OUT := 4.0        # art24a A2 (spec 24 A2, MEVAL 23): seconds for full -> quiet/voice (a fight ends slowly; to full keeps FADE)
const CUE_FADE := 2.4        # seconds for a cue crossfade
const COMBAT_RADIUS := 22.0
## art23a A2 (MEVAL 22 sound package, round 23): 4 -> 8 s, so the fight music stays up between the Downs packs
## (gaps 3-8 s: 0 % dips in layersim.py 8 0.625; at 4 s it fell to quiet for a bar between packs).
const HOLD_SECONDS := 8.0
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
## Playback type of stems and songs (art14 P1). DEFAULT = the platform's own: streams natively, SAMPLES on the web
## (no-threads build). QA 13 v3 proved on a local export that web samples follow the volume fades and reach the
## speakers once the buses come from default_bus_layout.tres (title -25 dBFS, hub -18..-23 dBFS), so the spec's
## "stream the long sounds" (Music package step 2) was NOT needed; streams are mixed on the main thread in the
## no-threads web build and crackle when a frame drops (this build is main-thread bound). One-line switch if wanted:
## AudioServer.PLAYBACK_TYPE_STREAM. Web rule: never play(x > 0) a looping sample (it loops [x, end], QA13-09).
const PLAYBACK := AudioServer.PLAYBACK_TYPE_DEFAULT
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
## art17 = QA16-07 (QA 16 v5): on the web the pack comes through the browser's own fetch() in one piece; HTTPRequest
## read the body one network chunk per rendered frame (Godot's library_godot_fetch.js), so at SwiftShader's
## ~0.3 fps it never landed ("pack loaded: False" after 306-425 s). HTTPRequest stays as the fallback.
var _js_fetch := false
var _js_wait := 0.0
var _pack_base := ""
const JS_FETCH_TIMEOUT := 300.0  # a slow fetch is still faster than restarting it through HTTPRequest
var _pack_path := ""
## art21a A2 (spec 21 A2 + ADDENDUM 1, QA20-02): on the web the 27 MB music.pck waits for the 3.4 MB amb.pck, or
## AMB_FIRST_WAIT s, whichever comes first, so the hub's beds are heard before the music arrives. Round 20: both
## fetches started at t 14.6 s (this autoload's _ready runs before Ambience's) and amb.pck landed 0.7 s AFTER
## music.pck, so the hub was silent until then. The title / hub cue is the one that waits; stingers stay in index.pck.
const AMB_FIRST_WAIT := 3.0
var _fetch_deferred := false
var _defer_ms := 0
var fetch_hook := Callable()   # tests: called instead of the browser fetch when the deferred fetch begins
var song := ""               # one-shot song now sounding ("" = none)
var _song_player: AudioStreamPlayer = null
var _song_left := 0.0        # seconds until the song is over (clock of its own: headless has no playback)
var _duck := 1.0
var _song_scene: Node
## Web loop restart (art16b, spec 16 B2, QA13-12). Godot's web sample node restarts a looping sample in its own JS
## `ended` task, one task per stem: a frame between them split the stems (0.09-1.77 s apart live) and at 1 fps the
## restart came 15-25 s after the buffer end. On the web the stems are loaded with loop OFF and restarted here, all in
## ONE frame when the cue clock passes loop_seconds() (as _start_cue starts them). Native keeps its looping streams.
## A var, not a const: a test forces it (then clear _streams so stream() reloads).
var web_loops := OS.has_feature("web")
var loop_restarts := 0       # web restarts of the whole stem set (counted headless too, for tests)
var _t0_us := -1             # Time.get_ticks_usec() when the current stem set (re)started (web, real time)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # keep playing under the pause menu
	_audio_clock = DisplayServer.get_name() != "headless" # also: really play() the stems
	# The buses come from res://default_bus_layout.tres (art14 P1, QA12-15/QA13-01): a bus made at runtime with
	# AudioServer.add_bus() lands in front of Master in the web build and set_bus_send() then loops Master away from
	# the speakers (the browser game was silent). Never add buses here; a missing layout is an error (check.sh fails).
	if AudioServer.get_bus_index(_bus) < 0:
		push_error("bus %s missing from default_bus_layout.tres (QA12-15)" % _bus)
	for c in CUES:
		_load_meta(c)
	_init_pack()


## Short dip of the whole Music bus so a stinger can cut through (art loop 13, side b: the boss bell sat ~4.6 LU under
## the boss cue). Music.duck_for(2.5, -6.0): attack 0.1 s, hold, release 1.5 s, back where it was after `seconds`.
## Relative to the player's saved Music slider (Save.vol_db(Save.music_volume)), read on every step, so it never
## overrides the player's volume, and a slider change made DURING a dip stays when the dip ends (art16b, QA15-09: the
## old base was the bus level found when the dip started, so the release put the old level back). A new call during a
## dip restarts it from the current depth.
var duck_db := 0.0: set = _set_duck_db
var _duck_tw: Tween = null


func duck_for(seconds: float = 2.5, db: float = -6.0) -> void:
	var i := AudioServer.get_bus_index(_bus)
	if i < 0:
		return
	if _duck_tw != null and _duck_tw.is_valid():
		_duck_tw.kill()
	var attack := minf(0.1, seconds * 0.25)
	var release := minf(1.5, maxf(0.0, seconds - attack))
	var hold := maxf(0.0, seconds - attack - release)
	_duck_tw = create_tween()
	_duck_tw.tween_property(self, "duck_db", db, attack)
	if hold > 0.0:
		_duck_tw.tween_interval(hold)
	_duck_tw.tween_property(self, "duck_db", 0.0, release).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_duck_db(v: float) -> void:
	duck_db = v
	var i := AudioServer.get_bus_index(_bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, slider_db() + v)


## The Music bus level the player chose (0 dB without the Save autoload, e.g. a bare test scene).
func slider_db() -> float:
	var sv := get_node_or_null("/root/Save")
	if sv == null or sv.get("music_volume") == null:
		return 0.0
	return float(sv.vol_db(float(sv.music_volume)))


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
	_pack_base = base
	_fetch_deferred = true # art21a A2: _process starts the fetch once amb.pck is in (or after AMB_FIRST_WAIT s)
	_defer_ms = Time.get_ticks_msec()
	print("Music: %s waits for amb.pck (at most %.0f s)" % [PACK, AMB_FIRST_WAIT])


## art21a A2: true when the music fetch may begin: amb.pck is no longer on its way (ready, failed, or local beds), or
## the music has waited AMB_FIRST_WAIT s.
static func amb_first_ready(amb_state: String, waited_s: float) -> bool:
	return amb_state != "loading" or waited_s >= AMB_FIRST_WAIT


func _defer_tick() -> void:
	var amb := get_node_or_null("/root/Ambience")
	var st := str(amb.get("pack_state")) if amb != null and amb.get("pack_state") != null else "local"
	var waited := (Time.get_ticks_msec() - _defer_ms) / 1000.0
	if amb_first_ready(st, waited):
		print("Music: amb.pck %s after %.1f s: fetching %s now" % [st, waited, PACK])
		_begin_fetch()


func _begin_fetch() -> void:
	_fetch_deferred = false
	if fetch_hook.is_valid():
		fetch_hook.call()
		return
	var base := _pack_base
	var js := "(function(){try{window.__pa_pack=null;window.__pa_pack_err=null;window.__pa_pack_t=0;fetch('%s').then(function(r){if(!r.ok){throw new Error('http '+r.status);}return r.arrayBuffer();}).then(function(b){window.__pa_pack_t=performance.now();window.__pa_pack=b;}).catch(function(e){window.__pa_pack_err=String(e);});return 1;}catch(e){return 0;}})()" % (base + PACK)
	if int(JavaScriptBridge.eval(js, true)) == 1:
		_js_fetch = true
		_js_wait = 0.0
		print("Music: fetching %s through the browser (performance.now %s ms)" % [PACK, str(JavaScriptBridge.eval("Math.round(performance.now())", true))])
		return
	_start_http(base)


func _start_http(base: String) -> void:
	_http = HTTPRequest.new()
	_http.name = "PackFetch"
	add_child(_http)
	_http.request_completed.connect(_on_pack)
	# The browser already undoes the host's gzip (GitHub Pages sends Content-Encoding: gzip); with accept_gzip on,
	# Godot tried to unpack the body a second time and failed with RESULT_BODY_DECOMPRESS_FAILED (first art06 deploy).
	_http.accept_gzip = false
	# The body is read at most one chunk per rendered frame. 1 MB/frame still left the ~27 MB pack 27+ frames out, i.e.
	# 7+ min at the 0.06 fps of a SwiftShader ?qa=arena view (art16 P4d: "pack loaded: False" 425 s into both round-15
	# sound runs; it was requested, just slow). 16 MB (the most HTTPRequest takes) = 2 frames.
	_http.download_chunk_size = 16777216
	# No download_file: in the 4.7.2 web build HTTPRequest reports success but the file it was told to write never
	# appears (seen with /tmp and user://, art07), so the pack never mounted and the web build was silent. The body
	# comes back in memory and _on_pack writes it itself.
	if _http.request(base + PACK) == OK:
		return
	pack_state = "failed"
	push_warning("Music: could not start the download of " + PACK)


## art17 = QA16-07: one poll per frame of the browser fetch; the ArrayBuffer comes back as a PackedByteArray (one copy).
func _poll_js_pack(delta: float) -> void:
	_js_wait += delta
	var st := int(JavaScriptBridge.eval("window.__pa_pack!==null?1:(window.__pa_pack_err!==null?2:0)", true))
	if st == 0 and _js_wait < JS_FETCH_TIMEOUT:
		return
	_js_fetch = false
	if st == 1:
		print("Music: fetch of %s resolved at performance.now %s ms" % [PACK, str(JavaScriptBridge.eval("Math.round(window.__pa_pack_t||0)", true))])
		var body = JavaScriptBridge.eval("window.__pa_pack", true)
		JavaScriptBridge.eval("window.__pa_pack=null", true)
		if body is PackedByteArray and (body as PackedByteArray).size() > 0:
			_on_pack(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), body)
			return
		push_warning("Music: browser fetch gave no bytes (%s); trying HTTPRequest" % type_string(typeof(body)))
	else:
		push_warning("Music: browser fetch failed (%s); trying HTTPRequest" % str(JavaScriptBridge.eval("String(window.__pa_pack_err)", true)))
	_start_http(_pack_base)


func _on_pack(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _http != null:
		_http.queue_free()
		_http = null
	var mounted := false
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0:
		for path in ["/tmp/pale_" + PACK, "user://" + PACK]: # memory first: no need to keep 27 MB in IndexedDB
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f == null:
				continue
			f.store_buffer(body)
			f.close()
			if ProjectSettings.load_resource_pack(path, false):
				_pack_path = path
				mounted = true
				break
	if not mounted:
		pack_state = "failed"
		push_warning("Music: %s did not load (result %d, http %d, %d bytes)" % [PACK, result, code, body.size()])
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


## art23a A2: one beat of `c` in seconds (= bar_seconds() / beats_per_bar; 0.625 s for the field cue at 96 bpm).
func beat_seconds(c: String = "") -> float:
	var m := _load_meta(c if c != "" else cue)
	if m.is_empty():
		return 1.0
	return 60.0 / float(m.get("bpm", 60))


## art23a A2: the line a pending change waits for: the next BEAT for a change to the full layer (a fight starts),
## the next BAR for everything else (cue changes, full -> quiet, voice).
func pending_quantum() -> float:
	if _pending.get("kind", "") == "layer" and _pending.get("value", "") == "full":
		return beat_seconds()
	return bar_seconds()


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
		if web_loops:
			s = s.duplicate() # a copy: the cached resource keeps loop on for anything else that loads it
			s.loop = false    # web: _process restarts the whole set in one frame (QA13-12)
		else:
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
	if l == layer and _pending.get("kind", "") == "layer":
		_pending = {} # art23a A2: back to the layer already playing before the line came: nothing to change, no emit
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
		p.playback_type = PLAYBACK # web: Godot's own mixer loops sample-exactly and keeps the stems aligned
		p.volume_linear = 0.0
		add_child(p)
		_set[l] = p
	if _audio_clock: # headless (tests, CI): the dummy driver never mixes, so playbacks would only leak
		for p in _set.values():
			p.play() # same frame -> same mix block -> sample-aligned
	_t0_us = Time.get_ticks_usec()
	if not _set.has(layer):
		layer = "quiet"
	for l in _set:
		_fade(_set[l], _target(l), fade_in, false)
	cue_changed.emit(c)


func _target(l: String) -> float:
	return master_volume * _duck if l == layer else 0.0


func _song_meta(id: String) -> Dictionary:
	return _load_meta("song_" + id)


func has_song(id: String) -> bool:
	return not _song_meta(id).is_empty()


func song_seconds(id: String) -> float:
	return float(_song_meta(id).get("seconds", 0.0))


## Play a one-shot song over the area cue: the cue ducks to DUCK, the song sounds once, the cue comes back.
## Returns false (and changes nothing) when the song does not exist, the stems are not there (web pack still
## loading or failed) or another song is still sounding. The story never waits for a song.
## alone = true takes the cue out completely for the length of the song (the credits song).
func play_song(id: String, alone: bool = false) -> bool:
	if song != "" or not has_song(id) or pack_state == "loading" or pack_state == "failed":
		return false
	var st = load(DIR + str(_song_meta(id).get("file", "")))
	if not (st is AudioStream):
		return false
	if st is AudioStreamOggVorbis:
		st.loop = false
	song = id
	_song_left = maxf(1.0, song_seconds(id))
	_song_player = AudioStreamPlayer.new()
	_song_player.name = "song_" + id
	_song_player.stream = st
	_song_player.bus = _bus
	_song_player.playback_type = PLAYBACK
	_song_player.volume_linear = master_volume
	add_child(_song_player)
	if _audio_clock:
		_song_player.play()
	_duck = 0.0 if alone else DUCK
	_song_scene = get_tree().current_scene
	for l in _set:
		_fade(_set[l], _target(l), DUCK_FADE, false)
	song_started.emit(id)
	return true


## End the song now (fade seconds) and bring the area cue back. Also called by itself when the song is over.
func stop_song(fade: float = 1.5) -> void:
	if song == "":
		return
	var id := song
	song = ""
	_song_left = 0.0
	if is_instance_valid(_song_player):
		_old.append(_song_player)
		_fade(_song_player, 0.0, fade, true)
	_song_player = null
	_duck = 1.0
	for l in _set:
		_fade(_set[l], _target(l), DUCK_FADE + 0.8, false)
	song_finished.emit(id)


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
	if _fetch_deferred:
		_defer_tick()
	if _js_fetch:
		_poll_js_pack(delta)
	if song != "":
		_song_left -= delta
		if _song_left <= 0.0:
			stop_song(0.3)
		elif get_tree().current_scene != _song_scene:
			stop_song(1.2) # a song belongs to the place it started in
	if not _set.is_empty():
		var prev := _clock
		_clock += delta
		var ref: AudioStreamPlayer = _set.values()[0]
		var real_clock := web_loops and _audio_clock and _t0_us >= 0
		if real_clock:
			# web: wall time since the set (re)started. Not `delta` (Engine.time_scale slows it in hit stops and the
			# boss's death beat) and not the playback position (web samples may report 0, and an ended one stops).
			_clock = float(Time.get_ticks_usec() - _t0_us) / 1000000.0
		elif _audio_clock and ref.playing:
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
			if web_loops:
				_restart_set()
		if not _pending.is_empty():
			var q := pending_quantum() # art23a A2: a beat for "-> full", a bar for the rest
			if wrapped or floor(_clock / q) != floor(prev / q) or _clock < prev:
				_apply_pending()
	if auto:
		_poll -= delta
		if _poll <= 0.0:
			_poll = 0.25
			_follow_game(0.25)


## Web: every stem of the current cue from the top in the same frame (one JS task, one currentTime: QA13-12).
func _restart_set() -> void:
	loop_restarts += 1
	if _audio_clock:
		for p in _set.values():
			if is_instance_valid(p):
				p.play()
		_t0_us = Time.get_ticks_usec()
		_clock = 0.0
		_last_raw = -1.0


func _apply_pending() -> void:
	var p := _pending
	_pending = {}
	last_switch_at = _clock
	if p["kind"] == "cue":
		_start_cue(p["value"], CUE_FADE)
	else:
		var prev := layer
		layer = p["value"]
		_xfade(FADE_OUT if prev == "full" and layer != "full" else FADE)
		layer_changed.emit(layer)


## art24a A2 (spec 24 A2, MEVAL 23 xfade.py: the linear-gain crossfade dipped at its midpoint): a layer crossfade
## keeps the power. Each stem goes from its current volume v0 to its target T as v = sqrt(v0^2 + (T^2 - v0^2) * p),
## p eased (sine in-out) over `t`: from silence T * sqrt(p), to silence v0 * sqrt(1 - p). A change that lands mid-fade
## (a pack wakes 2 s into the 4 s fade-out; it still waits for the next beat) starts from where the stems are: no jump.
## One tween for all stems, kept as each player's "tw" so a later _fade (duck, song, cue) replaces it.
func _xfade(t: float) -> void:
	var from := {}
	var to := {}
	var tw := create_tween()
	for l in _set:
		var pl: AudioStreamPlayer = _set[l]
		if pl.has_meta("tw"):
			var old_tw = pl.get_meta("tw")
			if old_tw is Tween and old_tw.is_valid() and old_tw != tw:
				old_tw.kill()
		from[l] = pl.volume_linear
		to[l] = _target(l)
		pl.set_meta("tw", tw)
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_xfade_step.bind(from, to), 0.0, 1.0, t)


func _xfade_step(p: float, from: Dictionary, to: Dictionary) -> void:
	for l in from:
		if _set.has(l) and is_instance_valid(_set[l]):
			var a: float = from[l]
			var b: float = to[l]
			_set[l].volume_linear = sqrt(maxf(a * a + (b * b - a * a) * p, 0.0))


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
	if song != "" and (want_layer == "full" or want_cue == "boss"):
		stop_song(1.2) # a fight starts: the song gives way to the full stem / the boss cue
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
