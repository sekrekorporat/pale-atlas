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

func _ready() -> void:
	data = _fresh()

func _fresh() -> Dictionary:
	return {"version": VERSION, "scene": HUB, "flags": {}, "saved_at": ""}

func has_save() -> bool:
	return FileAccess.file_exists(path)

func new_game() -> void:
	data = _fresh()
	write()

func write() -> bool:
	data["saved_at"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot write %s" % path)
		return false
	f.store_string(JSON.stringify(data, "  "))
	return true

## Reads the save file into `data`. Returns false (and keeps a fresh game) if it is missing or broken.
func read() -> bool:
	if not has_save():
		return false
	var txt := FileAccess.get_file_as_string(path)
	var j := JSON.new()
	var parsed = j.data if j.parse(txt) == OK else null
	if not (parsed is Dictionary) or not parsed.has("scene"):
		push_warning("save: %s is not a valid save, ignoring it" % path)
		return false
	data = _fresh()
	data.merge(parsed, true)
	if not (data["flags"] is Dictionary):
		data["flags"] = {}
	if not ResourceLoader.exists(String(data["scene"])):
		data["scene"] = HUB
	return true

func delete() -> void:
	if has_save():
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
	read()
	get_tree().call_deferred("change_scene_to_file", String(data["scene"]))
