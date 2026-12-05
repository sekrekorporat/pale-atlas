## Autoload "Sfx": sound effects v1 (art loop 13, side b).
##
## The sounds are generated with Stable Audio Open Small by Stability AI (Stability AI Community License,
## "Powered by Stability AI"; prompts, seeds, picks and build steps in music/gen/README.md).
##
## It only LISTENS. It never changes the player, enemy, dialogue or story scripts:
##   - Health.damaged on an Enemy's Health   -> "hit_pale"      (sword or ember on a Pale-born)
##   - Health.damaged on the Player's Health  -> "hurt_teo"
##   - Enemy.defeated                         -> "burn_away"     (the Pale-born burns out like paper)
##   - Enemy.telegraphed (the pink tell rises) -> "tell"         (art21a: the wind-up you can hear; see TELL)
##   - the Player (group "player") is polled every physics frame:
##       a swing entering its active window    -> "swing_light" (light 1-2; light 3 a little lower) / "swing_heavy"
##       state DODGE begins                     -> "roll_cloth"
##       ember_cd jumps up (lantern flare, E)   -> "flare"
##       on the floor above STEP_MIN_SPEED      -> a footstep, at most one per STEP_MIN_GAP s
##                                                 ("step_grass" on the Downs, "step_stone" elsewhere)
##   Sfx.play(id, pitch, db)   by hand; false when the id is unknown or none of its files is there.
## Bus "SFX" -> Master at BUS_DB. A pool of POOL AudioStreamPlayers (the oldest voice is reused). Random pitch +-PITCH_VAR.
## Silent headless (the dummy driver never mixes: requests are counted for tests, play() is never called) and silent,
## without errors, when the files are missing. Ids whose files did not ship this round simply stay silent.
extends Node

signal requested(id: String)

const BUS := "SFX"
const BUS_DB := 0.0          # art15b (spec 15 B2): -4 -> 0, combat sounds sat under the music (MEVAL 14 2c)
const POOL := 8
const PITCH_VAR := 0.06
## Random level per footstep, +-dB (art15b, MEVAL 14 2b: real walking varies ~3 dB step to step, ours alternated
## loud/soft). Steps only: the one-shots carry their level variants in their files and stay under their true peak.
const LEVEL_VAR := 1.5
const STEP_MIN_SPEED := 1.5   # m/s on the floor
const STEP_MIN_GAP := 0.30    # s between footsteps at a full run
## id -> variant files (a different variant than last time when there are several)
const SOUNDS := {
	"swing_light": ["swing_light_1.ogg", "swing_light_2.ogg", "swing_light_3.ogg"], # art18b: Sword 10 swish layer (whoosh.py layer), 3rd take
	"swing_heavy": ["swing_heavy.ogg"],
	"hit_pale": ["hit_pale_1.ogg", "hit_pale_2.ogg", "hit_pale_3.ogg"],   # art15b: thump + Gravity Sound hits (CC BY 4.0)
	"hurt_teo": ["hurt_teo_1.ogg", "hurt_teo_2.ogg", "hurt_teo_3.ogg"],   # art15b: Punch Flesh + Hit 2 (CC BY 4.0)
	"roll_cloth": ["roll_cloth.ogg"],
	"flare": ["flare.ogg"],
	"burn_away": ["burn_away.ogg"],
	# art16b (spec 16 B1 step 2): four single hard-floor steps ("Walking in sandals", Gravity Sound, CC BY 4.0) over the
	# round-15 Step Indoors body at -9 dB (music/gen/build_steps.py stone); round 15's three were one thud cut three ways
	"step_stone": ["step_stone_1.ogg", "step_stone_2.ogg", "step_stone_3.ogg", "step_stone_4.ogg"],
	"step_grass": ["step_grass_1.ogg", "step_grass_2.ogg", "step_grass_3.ogg", "step_grass_4.ogg"],
	# art17b (spec 17 B3.1): wading in the flooded Belfry nave = four cuts of "Water Step Splashes (Yo Frankie!)",
	# Blender Foundation, CC BY 3.0 (music/gen/build_steps.py wade; round 16's low-passed grass steps were a muffled
	# thud); step_id picks them while wading()
	"step_wade": ["step_wade_1.ogg", "step_wade_2.ogg", "step_wade_3.ogg", "step_wade_4.ogg"],
	# art19b (spec 19 B2.2 = MEVAL 18 §5.2): Teo lands. Two takes per surface from the step files above (take A + take B
	# 22 ms later -3 dB + take A at varispeed 0.8 -6 dB), the surface's step momentary max +4 dB, <= -3 dBTP
	# (music/gen/build_steps.py land); played from this script's own poll of Player.landed_frame
	"land_stone": ["land_stone_1.ogg", "land_stone_2.ogg"],
	"land_grass": ["land_grass_1.ogg", "land_grass_2.ogg"],
	"land_wade": ["land_wade_1.ogg", "land_wade_2.ogg"],
	# art16b (spec 16 B4): stage sounds, synthesised for this game (music/gen/stage_sfx.py); MAIN calls them guarded
	# with has_sound: the area-card chime (peak -10 dBFS), the deck collapse, the Cantor's end (2.5 s, rising)
	"area": ["area.ogg"],
	"rumble": ["rumble.ogg"],
	"unravel": ["unravel.ogg"],
	# art17b (spec 17 B3.4): shot sounds, synthesised (stage_sfx.py): orb_fire once per volley (-30 LUFS momentary
	# max, heard not loud), orb_pop when the sword cuts a shot (-22); glyph_shot.gd calls them guarded with has_sound
	"orb_fire": ["orb_fire_1.ogg", "orb_fire_2.ogg", "orb_fire_3.ogg"],
	"orb_pop": ["orb_pop_1.ogg", "orb_pop_2.ogg", "orb_pop_3.ogg", "orb_pop_4.ogg"], # art18b: 3-4 crack 2.5-7 kHz, ping 1.5 / 2.1 kHz
	# art21a (spec 21 A1 = MEVAL 20 §5): an enemy's wind-up, a soft rising chalk-and-glass inhale 0.32-0.39 s, band
	# 1.5-6 kHz, 85-110 ms rise (music/gen/build_tell.py, our own synthesis; -15.5 LUFS momentary max, <= -4.5 dBTP)
	"tell": ["tell_1.ogg", "tell_2.ogg", "tell_3.ogg"],
}
## Per-id trim in dB on top of the file's own level (files are mastered: swings -26, steps -30 (art15b), hits/hurt/
## flare/burn -20 LUFS short-term max; art15b hits/hurt -12 LUFS momentary max at <= -2 dBTP; art16b stone steps
## -35 LUFS short-term max at -3.5 dBFS peak). Safe since Master sits at -6 dB (art16b, default_bus_layout.tres).
const SOUND_DB := {
	"step_stone": 3.0,    # art16b (MEVAL 15 2c): the hard-floor clicks are short; +3 puts them level with the grass steps
	"land_stone": 3.0,    # art19b: the same trim as its steps, so a landing stays +4 dB over the step as heard
	"swing_heavy": 3.0,   # art16b (QA14-16): the heavy swing was the quietest swing
}
## A refused hit (Health.evaded: the Cantor's guard, i-frames) makes a thin tick, never closer than this to the last
## tick or real hit (QA14-14).
const TICK_GAP := 0.12

var dir := "res://audio/sfx/"   # var, not const: the test points it at a missing folder
var enabled := true
var requests := 0               # play() requests that found a file (headless too)
var play_calls := 0             # real AudioStreamPlayer.play() calls (always 0 headless)
var last_id := ""

var _streams := {}              # file -> AudioStream or null
var _last_variant := {}         # id -> index
var _pool: Array[AudioStreamPlayer] = []
var _busy_until: Array[float] = []
var _audio := true
var _clock := 0.0
var _player: Node = null
var _wet_scene: Node = null    # the Belfry script node, found once per scene (wading)
var _p := {}                    # last polled player state
var _step_t := 0.0
var _hooked := {}               # instance ids already connected
var _last_tick := -1.0          # _clock of the last hit_pale (real hit or guard tick)
var _land_frame := -2            # art19b: last Player.landed_frame seen (-2 = not read yet: no sound for the old one)
const LAND_SOFT := 4.0          # m/s: a landing slower than this plays 3 dB down
var _last_hit_real := -1.0      # art19b B2.1: _clock of the last REAL hit sound (one blow = one hit sound)
const HIT_GAP := 0.04           # a second enemy damaged by the same blow (< 0.04 s later) stays silent
## art21a A1: the wind-up ("tell") sound. Enemy.telegraphed fires only when the pink tell rises from 0 (a telegraph()
## while it is lit, e.g. smudge.gd refreshing it every frame of its last 0.45 s, stays silent). Pitch + trim by class
## (class -> [pitch, dB]); at most one tell per enemy per TELL_GAP s and at most TELL_VOICES tells sounding at once
## (a pack of hares winding up in one frame is two voices, not a stack). Unknown Enemy classes: pitch 1, 0 dB.
const TELL := {"hare": [1.12, 0.0], "smudge": [0.92, 0.0], "cantor": [0.80, 2.0]}
const TELL_GAP := 0.6
const TELL_VOICES := 2
var _tell_last := {}            # enemy instance id -> _clock of its last tell sound
var _tell_until: Array[float] = []  # _clock when each sounding tell ends
var last_tell := {}             # {"cls", "pitch", "db"} of the last tell played (tests)
## art22a A2.1 (spec 22 A2 = MEVAL 21 §5.1): threat cues get mix priority over Teo's own confirm sounds. While a tell
## voice is still sounding (the end times in _tell_until), every NEW hit_pale / swing_* request plays DUCK_DB lower
## (a volume offset at play time only: no bus effect, no per-frame work). Nothing else is ducked (hurt_teo, steps,
## orb, flare, roll stay as they are).
const DUCK_DB := -3.0
const DUCK_IDS := ["hit_pale", "swing_light", "swing_heavy"]
var last_duck_db := 0.0         # the duck applied to the last play() request (tests)


func _ready() -> void:
	_audio = DisplayServer.get_name() != "headless"
	# Buses come from res://default_bus_layout.tres (art14 P1, QA12-15; BUS_DB is set there): never add_bus() at
	# runtime, it leaves the web build silent.
	if AudioServer.get_bus_index(BUS) < 0:
		push_error("bus %s missing from default_bus_layout.tres (QA12-15)" % BUS)
	for k in POOL:
		var p := AudioStreamPlayer.new()
		p.name = "voice%d" % k
		p.bus = BUS
		add_child(p)
		_pool.append(p)
		_busy_until.append(0.0)
	get_tree().node_added.connect(_on_node_added)
	_scan.call_deferred()


func voices() -> int:
	return _pool.size()


func stream(file: String) -> AudioStream:
	if _streams.has(file):
		return _streams[file]
	var path := dir + file
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	var ogg := s as AudioStreamOggVorbis
	if ogg != null:
		ogg.loop = false
	_streams[file] = s
	return s


## Files of an id that are really there.
func available(id: String) -> Array:
	var out := []
	for f in SOUNDS.get(id, []):
		if stream(f) != null:
			out.append(f)
	return out


func has_sound(id: String) -> bool:
	return not available(id).is_empty()


func play(id: String, pitch: float = 1.0, db: float = 0.0) -> bool:
	if not enabled or not SOUNDS.has(id):
		return false
	var files := available(id)
	if files.is_empty():
		return false # a build without this sound: silent
	var k := 0
	if files.size() > 1:
		k = randi() % files.size()
		if k == int(_last_variant.get(id, -1)):
			k = (k + 1) % files.size()
	_last_variant[id] = k
	var s: AudioStream = stream(files[k])
	# voice: a free one, else the one that frees up first (the oldest sound)
	var v := 0
	for i in _pool.size():
		if _busy_until[i] <= _clock:
			v = i
			break
		if _busy_until[i] < _busy_until[v]:
			v = i
	var p := _pool[v]
	var ps := pitch * (1.0 + randf_range(-PITCH_VAR, PITCH_VAR))
	var duck := DUCK_DB if (id in DUCK_IDS and tell_sounding()) else 0.0
	last_duck_db = duck
	_busy_until[v] = _clock + s.get_length() / maxf(0.1, ps)
	requests += 1
	last_id = id
	requested.emit(id)
	if _audio:
		p.stop()
		p.stream = s
		p.pitch_scale = ps
		var lv := randf_range(-LEVEL_VAR, LEVEL_VAR) if id.begins_with("step_") else 0.0
		p.volume_db = float(SOUND_DB.get(id, 0.0)) + db + lv + duck
		p.play()
		play_calls += 1
	return true


## art22a A2.1: true while any tell voice started by _on_enemy_telegraphed is still sounding.
func tell_sounding() -> bool:
	for u in _tell_until:
		if u > _clock:
			return true
	return false


# --- listening -------------------------------------------------------------------------------------------------------

func _scan() -> void:
	for n in get_tree().root.find_children("*", "Health", true, false):
		_on_node_added(n)
	for n in get_tree().root.find_children("*", "Enemy", true, false):
		_on_node_added(n)


func _on_node_added(n: Node) -> void:
	if n is Health:
		_hook_health.call_deferred(n) # the parent is set, but the owner may still be in its own _ready
	elif n is Enemy:
		_hook_enemy(n)


func _hook_health(h) -> void:
	if not is_instance_valid(h) or _hooked.has(h.get_instance_id()):
		return
	var owner_node: Node = h.get_parent()
	if owner_node is Enemy:
		_hooked[h.get_instance_id()] = true
		h.damaged.connect(_on_enemy_damaged)
		h.evaded.connect(_on_enemy_evaded) # art16b, QA14-14: a hit on the guard still makes contact
	elif owner_node is Player:
		_hooked[h.get_instance_id()] = true
		h.damaged.connect(_on_player_damaged)


func _hook_enemy(e: Enemy) -> void:
	if _hooked.has(e.get_instance_id()):
		return
	_hooked[e.get_instance_id()] = true
	e.defeated.connect(_on_enemy_defeated)
	e.telegraphed.connect(_on_enemy_telegraphed.bind(e))


func _on_enemy_damaged(amount: float, _source: Node) -> void:
	# a big blow (heavy, light 3, ember) lands lower and a little louder
	_last_tick = _clock
	if _last_hit_real >= 0.0 and _clock - _last_hit_real < HIT_GAP:
		return # MEVAL 18 §5.1: the blow already sounds; two enemies hit at once stacked to +6 dB
	_last_hit_real = _clock
	play("hit_pale", 0.9 if amount >= 20.0 else 1.0, 1.5 if amount >= 20.0 else 0.0)


## A hit the target refused (guard window, invulnerable): a thin, high, quiet tick (QA14-14's tested patch).
func _on_enemy_evaded(source: Node) -> void:
	if source == null or (_last_tick >= 0.0 and _clock - _last_tick < TICK_GAP):
		return
	_last_tick = _clock
	play("hit_pale", 1.6, -10.0)


func _on_player_damaged(_amount: float, _source: Node) -> void:
	play("hurt_teo")


func _on_enemy_defeated(e: Enemy) -> void:
	play("burn_away")
	if is_instance_valid(e):
		_tell_last.erase(e.get_instance_id())


func tell_class(e: Node) -> String:
	if e is ChalkHare:
		return "hare"
	if e is Smudge:
		return "smudge"
	if e is ChoirMoth:
		return "cantor"
	return ""


## art21a A1: the rising edge of an enemy's tell (Enemy.telegraphed, bound to the enemy in _hook_enemy).
func _on_enemy_telegraphed(_seconds: float, e: Enemy) -> void:
	if not is_instance_valid(e):
		return
	var iid := e.get_instance_id()
	if _tell_last.has(iid) and _clock - float(_tell_last[iid]) < TELL_GAP:
		return
	var live: Array[float] = []
	for u in _tell_until:
		if u > _clock:
			live.append(u)
	_tell_until = live
	if _tell_until.size() >= TELL_VOICES:
		return
	var cls := tell_class(e)
	var pd: Array = TELL.get(cls, [1.0, 0.0])
	if not play("tell", float(pd[0]), float(pd[1])):
		return
	_tell_last[iid] = _clock
	var files := available("tell")
	var s: AudioStream = stream(files[int(_last_variant.get("tell", 0)) % files.size()])
	_tell_until.append(_clock + (s.get_length() if s != null else 0.4) / maxf(0.1, float(pd[0])))
	last_tell = {"cls": cls, "pitch": float(pd[0]), "db": float(pd[1])}


func _physics_process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		_p = {}
		_land_frame = -2
		if _player == null:
			return
	_poll_player(_player, delta)


## Reads the player's own state (never writes it). Public so a test can drive it with a stand-in.
func _poll_player(pl: Node, delta: float) -> void:
	var st: int = int(pl.get("state")) if pl.get("state") != null else -1
	var ph: int = int(pl.get("phase")) if pl.get("phase") != null else -1
	var combo: int = int(pl.get("combo_step")) if pl.get("combo_step") != null else 0
	var kind := str(pl.get("attack_kind")) if pl.get("attack_kind") != null else ""
	var ember: float = float(pl.get("ember_cd")) if pl.get("ember_cd") != null else 0.0
	if not _p.is_empty():
		# swing: the blade enters its active window (a new attack, or the next hit of the combo)
		if st == Player.State.ATTACK and ph == 1 and (int(_p.st) != st or int(_p.ph) != 1 or int(_p.combo) != combo or str(_p.kind) != kind):
			if kind == "heavy":
				play("swing_heavy")
			elif combo >= 3:
				play("swing_light", 0.88, 1.5)
			else:
				play("swing_light")
		if st == Player.State.DODGE and int(_p.st) != st:
			play("roll_cloth")
		if ember > float(_p.ember) + 0.05:
			play("flare")
	_p = {"st": st, "ph": ph, "combo": combo, "kind": kind, "ember": ember}
	# art19b B2.2: a landing (Player.landed_frame changes on the frame Teo touches down); same surface as the steps,
	# -3 dB for a small hop (land_speed < LAND_SOFT m/s). Read only, never called from player.gd.
	var lf = pl.get("landed_frame")
	if lf != null:
		if _land_frame != -2 and int(lf) != _land_frame and int(lf) >= 0:
			var ls = pl.get("land_speed")
			play(step_id().replace("step_", "land_"), 1.0, -3.0 if ls == null or float(ls) < LAND_SOFT else 0.0)
		_land_frame = int(lf)
	# footsteps
	var body := pl as CharacterBody3D
	if body == null:
		return
	var v := body.velocity
	var speed := Vector2(v.x, v.z).length()
	var gap := clampf(0.62 - 0.045 * speed, STEP_MIN_GAP, 0.55)
	if st == Player.State.MOVE and body.is_on_floor() and speed > STEP_MIN_SPEED:
		_step_t += delta
		if _step_t >= gap:
			_step_t = 0.0
			play(step_id(), 1.0, -1.5 if speed < 3.0 else 0.0)
	else:
		_step_t = gap * 0.6 # the first step lands soon after he starts moving


## Footstep surface: grass on the Downs, stone in the village and the Belfry, wading in the flooded nave (art16b).
func step_id() -> String:
	var amb = get_node_or_null("/root/Ambience")
	var area := str(amb.area) if amb != null else ""
	if area == "downs":
		return "step_grass"
	if wading() and has_sound("step_wade"):
		return "step_wade"
	return "step_stone"


## art16b (QA15-11): true while Teo walks the flooded nave: the Belfry script (on the scene root or one of its
## children: belfry.tscn keeps it on the child "Belfry") is not drained yet and he stands inside its WET_RECT at floor
## height. Read through guards (has_method / the script's constants), no edit in belfry.gd.
func wading() -> bool:
	if not (is_instance_valid(_player) and _player is Node3D):
		return false
	var root := get_tree().current_scene
	if root == null:
		return false
	if not is_instance_valid(_wet_scene) or not root.is_ancestor_of(_wet_scene):
		_wet_scene = null
		for n in [root] + root.get_children():
			if n.has_method("is_drained"):
				_wet_scene = n
				break
	return wading_at(_wet_scene, (_player as Node3D).global_position)


func wading_at(sc: Node, p: Vector3) -> bool:
	if sc == null or not sc.has_method("is_drained") or bool(sc.is_drained()) or sc.get_script() == null:
		return false
	var r = (sc.get_script() as Script).get_script_constant_map().get("WET_RECT")
	if not (r is Rect2):
		return false
	return (r as Rect2).has_point(Vector2(p.x, p.z)) and p.y > -1.0 and p.y < 1.5
