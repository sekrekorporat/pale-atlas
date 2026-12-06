## Save/load (SPEC S5), autoload `Save`. One slot, a JSON file in user:// (IndexedDB on the web build).
## Data: {"version", "scene" (res:// path of the area Teo is in), "flags" {name: value}, "saved_at"}.
## Areas call `Save.enter_area(scene_path)` when they start; story beats call `Save.set_flag()`, which writes at once.
## Teo always restarts an area at its entrance (or its lit waystone), so positions are not stored.
extends Node

const VERSION := 1
const HUB := "res://scenes/thistlecombe.tscn"
const FIELD := "res://scenes/main.tscn"
const BELFRY := "res://scenes/belfry.tscn"
const TITLE := "res://scenes/title.tscn"

var path := "user://pale_atlas_save.json"
var data := {}
var _checked_path := ""

func _ready() -> void:
	data = _fresh()
	load_settings()
	apply_volumes.call_deferred() # after the audio autoloads made / found their buses

# ---------- settings (art14 B3, QA12-06): two volume rows, kept apart from the save slot ----------
## "Music" = the Music bus; "Sound" = Ambience + SFX. Linear 0..1, stored in their own file so "Delete save" keeps them.
## The SFX bus keeps its own base level (SFX_BASE_DB, as in the bus layout) under the Sound row.
const SFX_BASE_DB := 0.0 # art15b: 0 dB since round 15 (spec 15 B2; was -4), same value as the bus layout
var settings_path := "user://pale_atlas_settings.cfg"
var music_volume := 1.0
var sound_volume := 1.0

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		music_volume = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
		sound_volume = clampf(float(cfg.get_value("audio", "sound", 1.0)), 0.0, 1.0)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sound", sound_volume)
	cfg.save(settings_path)

func set_volumes(music: float, sound: float, persist := true) -> void:
	music_volume = clampf(music, 0.0, 1.0)
	sound_volume = clampf(sound, 0.0, 1.0)
	apply_volumes()
	if persist:
		save_settings()

static func vol_db(v: float) -> float:
	return 0.0 if v >= 0.999 else linear_to_db(maxf(v, 0.0001))

func apply_volumes() -> void:
	_bus_db("Music", vol_db(music_volume))
	_bus_db("Ambience", vol_db(sound_volume))
	_bus_db("SFX", SFX_BASE_DB + vol_db(sound_volume))

func _bus_db(bus: String, db: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, db)

func _fresh() -> Dictionary:
	return {"version": VERSION, "scene": HUB, "flags": {}, "saved_at": "", "salt": 0}

## True only for a save that Continue can really load (QA11-04: an empty, broken or non-object file used to count).
## A file that is there but cannot be loaded is moved aside to `<path>.bad` here, so nothing writes over it.
func has_save() -> bool:
	if _load_valid().is_empty():
		_quarantine()
		return false
	return true

func new_game() -> void:
	data = _fresh()
	write()

func write() -> bool:
	# The first write of a session never lands on a broken save: it is kept as .bad first (QA11-04, ?qa= starts too).
	if _checked_path != path:
		_checked_path = path
		if FileAccess.file_exists(path) and _load_valid().is_empty():
			_quarantine()
	data["saved_at"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot write %s" % path)
		return false
	f.store_string(JSON.stringify(data, "  "))
	return true

## Reads the save file into `data`. Returns false (and keeps a fresh game) if it is missing or broken.
func read() -> bool:
	var d := _load_valid()
	if d.is_empty():
		_quarantine()
		return false
	data = d
	return true

## art12 (QA11-03/04): the one check behind has_save() and read(). Returns the save merged over a fresh one, or {}
## when the file is missing, not JSON, not an object, has no "scene", or has "flags" that are not an object.
## A "scene" that is not a String or no longer exists falls back to the hub (QA11-03: String(null) threw).
func _load_valid() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var parsed = j.data
	if not (parsed is Dictionary) or not parsed.has("scene") or not (parsed.get("flags", {}) is Dictionary):
		return {}
	var d := _fresh()
	d.merge(parsed, true)
	var sc = d["scene"]
	# art13 (QA12-04): only the three play areas are places to continue in; anything else (the title: Continue
	# reloaded the title forever; a missing or odd scene) falls back to the hub.
	if not (sc is String) or not (sc in [HUB, FIELD, BELFRY]) or not ResourceLoader.exists(sc):
		d["scene"] = HUB
	# art22 P2 (QA20-06): a round-19 save written on the chapter card (chapter1_done, still in the Belfry, never back
	# at the hub since) Continues at the hub's west gate with a goal, as a card save of round 20+ does (QA19-02).
	# A Belfry revisit after chapter 1 went through the hub first (its gate line sets garrow_hello), so it is kept.
	var fl: Dictionary = d["flags"]
	if d["scene"] == BELFRY and fl.get("chapter1_done", false) == true and not fl.get("garrow_hello", false):
		d["scene"] = HUB
		fl["arrive_from"] = "belfry"
	return d

func _quarantine() -> void:
	if not FileAccess.file_exists(path):
		return
	var from := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path + ".bad"):
		DirAccess.remove_absolute(from + ".bad")
	var err := DirAccess.rename_absolute(from, from + ".bad")
	push_warning("save: %s is not a valid save, kept as %s.bad (%s)" % [path, path, error_string(err)])

func delete() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	data = _fresh()

func flag(name: String, default = false):
	return data["flags"].get(name, default)

func set_flag(name: String, value = true) -> void:
	if data["flags"].get(name) == value:
		return
	data["flags"][name] = value
	write()

## art26 P0: stone salt carried (0..SALT_MAX), written on every take and bite; an old save without it has none.
const SALT_MAX := 3
func salt() -> int:
	var v = data.get("salt", 0)
	if not (v is int or v is float):
		return 0
	return clampi(int(v), 0, SALT_MAX)

func set_salt(n: int) -> void:
	n = clampi(n, 0, SALT_MAX)
	var cur = data.get("salt", -1)
	if (cur is int or cur is float) and int(cur) == n:
		return
	data["salt"] = n
	write()

func enter_area(scene_path: String) -> void:
	data["scene"] = scene_path
	write()

## Change area (hub → field and back) and remember it.
func travel(scene_path: String) -> void:
	enter_area(scene_path)
	get_tree().call_deferred("change_scene_to_file", scene_path)

func continue_game() -> void:
	if not read():
		data = _fresh()
	get_tree().call_deferred("change_scene_to_file", String(data["scene"]))
