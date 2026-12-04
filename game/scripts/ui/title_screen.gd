## Title screen (SPEC S5): "PALE ATLAS", New game / Continue / Options / Credits. Music autoload plays the title cue (scene
## name). Continue is greyed out without a save. Options: music volume and a "delete save" button.
## QA: any ?qa=<flag> skips the title (arena/waystone/side/top → field, hub → Thistlecombe, belfry/moth/boss → Drowned Belfry) so old QA URLs keep working.
extends Control

var new_btn: Button
var cont_btn: Button
var opt_btn: Button
var options: VBoxContainer
var vol: HSlider
var credits_btn: Button
var credits: Label
const IDLE_SONG_AFTER := 60.0 # seconds without input before the title sings (MUSIC_BRIEF: "Lantern Hymn")
var _idle := 0.0
var _sang := false

## In-game credits (Parvez, 4 Dec: every asset is credited in CREDITS.md AND in the game). Keep in step with CREDITS.md.
const CREDITS_TEXT := """PALE ATLAS — story, code, level and enemy design, music: original, made for this project.
Engine: Godot Engine 4.7.2 (MIT), godotengine.org

CHARACTERS AND ANIMATION (CC0 1.0)
Universal Base Characters, Universal Animation Library 1 + 2 — Quaternius, quaternius.com

THISTLECOMBE SET (CC0 1.0)
Medieval Village Pack, Ultimate Nature Pack — Quaternius, quaternius.com
Textures from Poly Haven, polyhaven.com:
Worn Plaster Wall, Rustic Stone Wall — Dimitrios Savva
Cobblestone 05, Roof Slates 02, Bark Brown 02 — Rob Tuytel
Thatch Roof Angled — Rob Tuytel, Dimitrios Savva
Dark Wooden Planks — Amal Kumar
Weathered Brown Planks — Dimitrios Savva, Rico Cilliers
Leafy Grass — Charlotte Baglioni · Stony Dirt Path — eye-candy.xyz
Rough Linen — colormass, Rico Cilliers
Sky "Overcast Soil (Pure Sky)" — Jarod Guest, Sergej Majboroda
Saltgrass Downs and Drowned Belfry sets: the same packs and textures;
terrain, ruins, flood water, candles and bells built in code for this game.

MUSIC
Composed in code for this game and played by our own sampler
from real recordings, all CC0:
Orchestra "VSCO 2: Community Edition" — Versilian Studios / Sam Gossner
Choir "Choir Full Octave wExample" — BaDoink (freesound.org)
Men's voices "CRWDSing Uh Vowel Sung Near F 02" — ShangusBurger
(Shane Vincent) (freesound.org)
Solo voice "high note" + "female e reverb loop" — bevibeldesign (freesound.org)

Full list with links: CREDITS.md in the project repository."""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if _qa_redirect():
		return
	var bg := ColorRect.new()
	bg.color = Color(0.9, 0.89, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# A faint "blank map" edge: grey bands fading into white paper on the right.
	for i in 14:
		var band := ColorRect.new()
		band.color = Color(0.62, 0.62, 0.6, 0.05 + 0.012 * (14 - i))
		band.position = Vector2(0, 80 + i * 44)
		band.size = Vector2(1280 - i * 52, 2)
		add_child(band)
	var col := VBoxContainer.new()
	col.position = Vector2(120, 170)
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var title := Label.new()
	title.text = "PALE ATLAS"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.16, 0.16, 0.18))
	col.add_child(title)
	var sub := Label.new()
	sub.text = "Chapter 1 — Kindling"
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.4, 0.38, 0.35))
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	col.add_child(gap)
	new_btn = _button(col, "New game", _on_new)
	cont_btn = _button(col, "Continue", _on_continue)
	opt_btn = _button(col, "Options", _on_options)
	credits_btn = _button(col, "Credits", _on_credits)
	credits = Label.new()
	credits.text = CREDITS_TEXT
	credits.position = Vector2(470, 120)
	credits.size = Vector2(760, 500)
	credits.add_theme_font_size_override("font_size", 15)
	credits.add_theme_color_override("font_color", Color(0.2, 0.2, 0.22))
	credits.visible = false
	add_child(credits)
	cont_btn.disabled = not Save.has_save()
	options = VBoxContainer.new()
	options.visible = false
	col.add_child(options)
	var vl := Label.new()
	vl.text = "Music volume"
	vl.add_theme_color_override("font_color", Color(0.25, 0.25, 0.27))
	options.add_child(vl)
	vol = HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.custom_minimum_size = Vector2(260, 24)
	var bus := AudioServer.get_bus_index("Music")
	vol.value = db_to_linear(AudioServer.get_bus_volume_db(bus)) if bus >= 0 else 1.0
	vol.value_changed.connect(_on_volume)
	options.add_child(vol)
	_button(options, "Delete save", _on_delete)
	var hint := Label.new()
	hint.text = "Move WASD / left stick · Attack J K / mouse · Dodge Shift · Talk F"
	hint.position = Vector2(120, 650)
	hint.add_theme_color_override("font_color", Color(0.45, 0.44, 0.42))
	add_child(hint)
	(cont_btn if not cont_btn.disabled else new_btn).grab_focus.call_deferred()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		_idle = 0.0


## Left alone for a minute, the title plays the Lantern Hymn once over its (ducked) cue.
func _process(delta: float) -> void:
	_idle += delta
	if _idle >= IDLE_SONG_AFTER and not _sang and has_node("/root/Music"):
		_sang = get_node("/root/Music").play_song("lantern", true)
		if not _sang:
			_idle = IDLE_SONG_AFTER - 5.0 # stems not there yet (web pack still loading): try again in 5 s


func _qa_redirect() -> bool:
	for f in ["belfry", "moth", "boss"]:
		if Arena._qa_flag(f):
			get_tree().call_deferred("change_scene_to_file", Save.BELFRY)
			return true
	if Arena._qa_flag("hub"):
		get_tree().call_deferred("change_scene_to_file", Save.HUB)
		return true
	for f in ["arena", "waystone", "side", "top", "field"]:
		if Arena._qa_flag(f):
			get_tree().call_deferred("change_scene_to_file", Save.FIELD)
			return true
	return false

func _on_new() -> void:
	Save.new_game()
	get_tree().call_deferred("change_scene_to_file", Save.HUB)

func _on_continue() -> void:
	Save.continue_game()

func _on_options() -> void:
	options.visible = not options.visible

func _on_credits() -> void:
	credits.visible = not credits.visible

func _on_volume(v: float) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(max(v, 0.0001)))

func _on_delete() -> void:
	Save.delete()
	cont_btn.disabled = true
	new_btn.grab_focus()
