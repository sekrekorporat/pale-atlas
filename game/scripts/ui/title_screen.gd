## Title screen (SPEC S5): "PALE ATLAS", New game / Continue / Options / Credits. Music autoload plays the title cue (scene
## name). Continue is greyed out without a save. Options: Music + Sound volume rows (Save settings) and "Delete save".
## QA: any ?qa=<flag> skips the title (arena/waystone/side/top → field, hub → Thistlecombe, belfry/moth/boss → Drowned Belfry) so old QA URLs keep working.
extends Control

var new_btn: Button
var cont_btn: Button
var opt_btn: Button
var options: VBoxContainer
var vol: HSlider
var vol_sound: HSlider
var credits_btn: Button
var credits: Label
var credits_scroll: ScrollContainer
var credits_plate: ColorRect
var hint: Label
var _roll_t := -1.0 # s since Credits opened (the slow credits roll); < 0 = the reader took over the scroll
var title_lbl: Label
var ember: Panel
var veil: ColorRect
var _fade_t0 := 0
var backdrop: Node3D
var _marked: Button
## Test hook (tests/title_test): behave as if a ?qa= flag were set, but stay on the title.
var qa_test := false
## art11: the live 3D backdrop behind the title (TitleBackdrop). false = the plain paper page (fallback if it ever
## breaks the load budget on the web).
const BACKDROP := true
const PAPER := Color("#e6e3d9")
const CREDITS_RECT := Rect2(470, 302, 760, 388) # QA11-09: below the wordmark, above the bottom edge
const ROLL_SPEED := 22.0 # px/s, after ROLL_WAIT s
const ROLL_WAIT := 1.5
const TITLE_SIZE := 76 # art12 (art11: 72)
const TITLE_EMBOLDEN := 0.8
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

AMBIENCE, STINGERS AND SOUND EFFECTS
Generated with Stable Audio Open Small by Stability AI
Stability AI Community License — Powered by Stability AI
Sound effects: Gravity Sound (CC BY 4.0)
Water steps and landings: Yo Frankie! (Blender Foundation, CC BY 3.0)
Thistlecombe crowd: "Restaurant ambience" — stephan (PDSounds, public domain)
Thistlecombe hammer: "Hammer and nails" — Antti Luode (CC BY 3.0)
(both from commons.wikimedia.org)
Sword swings, the dodge roll, the burn-away and the stage sounds: synthesised for this game
Shot sounds and the enemies' wind-up sounds: synthesised for this game · swish layer of the swings: Gravity Sound

Full list with links: CREDITS.md in the project repository."""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if _qa_redirect():
		return
	# art11 (spec 11 P2): a live backdrop instead of the beige page: the lit waystone on the Downs, the ground west of
	# it drained to white (WorldKit.pale_x), melting into blank map paper that carries the title and the menu.
	if BACKDROP:
		backdrop = TitleBackdrop.build(self)
	var paper := TextureRect.new()
	paper.name = "Paper"
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.32, 0.58, 1.0]) # art12: the dusk sky is darker; the title's surround stays paper
	grad.colors = PackedColorArray([Color(PAPER, 0.94), Color(PAPER, 0.94), Color(PAPER, 0.0), Color(PAPER, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 512
	gt.height = 4
	paper.texture = gt
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not BACKDROP:
		paper.texture = null
		var flat := ColorRect.new()
		flat.color = PAPER
		flat.set_anchors_preset(Control.PRESET_FULL_RECT)
		flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(flat)
	add_child(paper)
	var col := VBoxContainer.new()
	col.position = Vector2(120, 170)
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	title_lbl = Label.new()
	title_lbl.name = "TitleLabel"
	title_lbl.text = "PALE ATLAS"
	# art12 (spec 12 A6): a heavier wordmark: emboldened, wider spaced, 72 -> 76 px. The rule and the subtitle stay
	# the same distance under it; the menu below keeps its place (the gap shrinks by the line's extra height).
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = TITLE_EMBOLDEN
	fv.spacing_glyph = 10
	title_lbl.add_theme_font_override("font", fv)
	title_lbl.add_theme_font_size_override("font_size", TITLE_SIZE)
	title_lbl.add_theme_color_override("font_color", Color("#29292e"))
	col.add_child(title_lbl)
	var rule_box := Control.new()
	rule_box.custom_minimum_size = Vector2(220, 13)
	var rule := ColorRect.new()
	rule.color = Color(Color("#29292e"), 0.5)
	rule.position = Vector2(0, 0)
	rule.size = Vector2(220, 1)
	rule_box.add_child(rule)
	col.add_child(rule_box)
	var sub := Label.new()
	sub.text = "Chapter 1 — Kindling"
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color("#66615a"))
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40 - (fv.get_height(TITLE_SIZE) - fv.get_height(72)))
	col.add_child(gap)
	new_btn = _button(col, "New game", _on_new)
	cont_btn = _button(col, "Continue", _on_continue)
	opt_btn = _button(col, "Options", _on_options)
	credits_btn = _button(col, "Credits", _on_credits)
	# QA11-09 (art12): the credits are longer than any plate that fits beside the logo, so they sit in a scroll box on
	# a plate BELOW the wordmark (y 286-706, clear of "PALE ATLAS"), roll up slowly by themselves (the wheel or a drag
	# takes over), and the controls hint hides while they are open (it ran under the plate).
	credits_plate = _plate(CREDITS_RECT.grow(16))
	credits_scroll = ScrollContainer.new()
	credits_scroll.name = "CreditsScroll"
	credits_scroll.position = CREDITS_RECT.position
	credits_scroll.size = CREDITS_RECT.size
	credits_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	credits_scroll.visible = false
	credits_scroll.gui_input.connect(_on_credits_input)
	add_child(credits_scroll)
	credits = Label.new()
	credits.name = "Credits"
	credits.text = CREDITS_TEXT
	credits.custom_minimum_size = Vector2(CREDITS_RECT.size.x - 14, 0)
	credits.add_theme_font_size_override("font_size", 14)
	credits.add_theme_color_override("font_color", Color(0.2, 0.2, 0.22))
	credits_scroll.add_child(credits)
	cont_btn.disabled = not Save.has_save()
	options = VBoxContainer.new()
	options.visible = false
	col.add_child(options)
	# art14 B3 (QA12-06): two volume rows, saved in Save's settings file. Real game: Automata's Settings → Sound page
	# has separate volume rows (automata_full/sheets/04h50m.jpg @ 4:56:00).
	vol = _volume_row("Music", Save.music_volume, func(v: float): Save.set_volumes(v, Save.sound_volume))
	vol_sound = _volume_row("Sound", Save.sound_volume, func(v: float): Save.set_volumes(Save.music_volume, v))
	_button(options, "Delete save", _on_delete)
	# art14 B4 (QA 13 audit): no controls line under the title menu; the real games' title menus are plain lists and
	# the pause card keeps the full key list. `hint` stays null (the panel code still guards it).
	# One ember dot, moved to whichever button has focus / the mouse.
	ember = Panel.new()
	ember.name = "Ember"
	var es := StyleBoxFlat.new()
	es.bg_color = Color("#ff9a3c")
	es.set_corner_radius_all(3)
	ember.add_theme_stylebox_override("panel", es)
	ember.size = Vector2(6, 6)
	ember.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ember.visible = false
	add_child(ember)
	_fade_in(col)
	(cont_btn if not cont_btn.disabled else new_btn).grab_focus.call_deferred()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## A paper plate behind text that sits over the world side (credits, options): stays readable on any frame.
func _plate(r: Rect2) -> ColorRect:
	var p := ColorRect.new()
	p.color = Color(PAPER, 0.92)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	add_child(p)
	return p

## Fade-in (spec 11 P2.6): paper over everything 1 -> 0 in 1.2 s, the title 0.3 -> 1.1 s, buttons 0.12 s apart from
## 1.0 s. Never blocks input; any key or click jumps to the end. Driven by the wall clock, not frame deltas: on a slow
## renderer (software WebGL, ~2 fps) a delta-driven tween was still half-way 6 s after start (web shot, art11).
func _fade_in(_col: Control) -> void:
	veil = ColorRect.new()
	veil.name = "Veil"
	veil.color = PAPER
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_fade_t0 = Time.get_ticks_msec()
	_fade_step()

const FADE_END := 1.7 # s: the last button (1.0 + 3 x 0.12 + 0.3) is in

func _fade_step() -> void:
	if veil == null:
		return
	var t := FADE_END if _fade_t0 < 0 else (Time.get_ticks_msec() - _fade_t0) / 1000.0
	veil.color.a = 1.0 - clampf(t / 1.2, 0.0, 1.0)
	title_lbl.modulate.a = clampf((t - 0.3) / 0.8, 0.0, 1.0)
	var i := 0
	for b in [new_btn, cont_btn, opt_btn, credits_btn]:
		b.modulate.a = clampf((t - 1.0 - 0.12 * i) / 0.3, 0.0, 1.0)
		i += 1
	if t >= FADE_END:
		veil.visible = false
		veil = null

func _skip_fade() -> void:
	_fade_t0 = -1
	_fade_step()

func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 38)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("#55524c"))
	b.add_theme_color_override("font_hover_color", Color("#1a1a1e"))
	b.add_theme_color_override("font_focus_color", Color("#1a1a1e"))
	b.add_theme_color_override("font_pressed_color", Color("#1a1a1e"))
	b.add_theme_color_override("font_hover_pressed_color", Color("#1a1a1e"))
	b.add_theme_color_override("font_disabled_color", Color("#a9a69e"))
	b.pressed.connect(cb)
	b.focus_entered.connect(_mark.bind(b))
	b.mouse_entered.connect(_hover.bind(b))
	parent.add_child(b)
	return b

## QA11-08 (art12): the mouse moves the focus, not only the dot (Enter used to press the focused button elsewhere).
func _hover(b: Button) -> void:
	if not b.disabled:
		b.grab_focus()

func _mark(b: Button) -> void:
	if b.disabled:
		return
	_marked = b

## The ember sits 14 px left of the marked button's text, vertically centred (placed every frame: layout settles late).
func _place_ember() -> void:
	if ember == null or _marked == null or not is_instance_valid(_marked) or not _marked.is_visible_in_tree():
		if ember:
			ember.visible = false
		return
	ember.visible = true
	ember.modulate.a = _marked.modulate.a
	var r := _marked.get_global_rect()
	ember.global_position = Vector2(r.position.x - 14 - 3, r.position.y + r.size.y * 0.5 - 3)

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		_idle = 0.0
		if event.is_pressed():
			_skip_fade()
	# QA11-09: Esc / B closes the open panel
	if event.is_action_pressed("ui_cancel") and (_credits_open() or (options and options.visible)):
		_close_panels()
		get_viewport().set_input_as_handled()


## Left alone for a minute, the title plays the Lantern Hymn once over its (ducked) cue.
func _process(delta: float) -> void:
	_fade_step()
	_place_ember()
	_roll_credits(delta)
	_idle += delta
	if _idle >= IDLE_SONG_AFTER and not _sang and has_node("/root/Music"):
		_sang = get_node("/root/Music").play_song("lantern", true)
		if not _sang:
			_idle = IDLE_SONG_AFTER - 5.0 # stems not there yet (web pack still loading): try again in 5 s


func _qa_redirect() -> bool:
	if qa_test:
		return true
	for f in ["belfry", "moth", "boss", "wayout"]: # art19 P1j: ?qa=wayout (MAIN, one word)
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
	WorldKit.pale_x = -100000.0 # static: never carry the title's Pale into the game
	Save.new_game()
	get_tree().call_deferred("change_scene_to_file", Save.HUB)

func _on_continue() -> void:
	WorldKit.pale_x = -100000.0
	Save.continue_game()

func _exit_tree() -> void:
	WorldKit.pale_x = -100000.0

func _on_options() -> void:
	var show := not options.visible
	_close_panels() # QA11-09: one panel at a time
	options.visible = show

func _on_credits() -> void:
	var show := not _credits_open()
	_close_panels()
	if show:
		credits_scroll.visible = true
		credits_plate.visible = true
		credits_scroll.scroll_vertical = 0
		_roll_t = 0.0
		if hint:
			hint.visible = false

func _credits_open() -> bool:
	return credits_scroll != null and credits_scroll.visible

func _close_panels() -> void:
	if options:
		options.visible = false
	if credits_scroll:
		credits_scroll.visible = false
		credits_plate.visible = false
	if hint:
		hint.visible = true

## The credits roll up slowly once open; any wheel, drag or key on the box hands the scroll to the reader.
func _roll_credits(delta: float) -> void:
	if not _credits_open() or _roll_t < 0.0:
		return
	_roll_t += delta
	if _roll_t > ROLL_WAIT:
		var bar := credits_scroll.get_v_scroll_bar()
		var top := maxf(bar.max_value - bar.page, 0.0)
		credits_scroll.scroll_vertical = int(minf((_roll_t - ROLL_WAIT) * ROLL_SPEED, top))

func _on_credits_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenDrag or event is InputEventPanGesture:
		_roll_t = -1.0

func _volume_row(text: String, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.name = text + "Row"
	options.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(70, 0)
	l.add_theme_color_override("font_color", Color(0.25, 0.25, 0.27))
	row.add_child(l)
	var s := HSlider.new()
	s.name = text + "Volume"
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(220, 24)
	s.value = value
	s.value_changed.connect(cb)
	row.add_child(s)
	return s

## Older callers (the music row before art14).
func _on_volume(v: float) -> void:
	Save.set_volumes(v, Save.sound_volume)

func _on_delete() -> void:
	Save.delete()
	cont_btn.disabled = true
	new_btn.grab_focus()
