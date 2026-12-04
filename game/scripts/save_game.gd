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

func _fresh() -> Dictionary:
	return {"version": VERSION, "scene": HUB, "flags": {}, "saved_at": ""}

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
