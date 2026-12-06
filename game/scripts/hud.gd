extends CanvasLayer
## HUD (art loop 14 side a: laid out like the real games, owner directive msg 37157 + ref_gameplay/MASTER.md):
## HP + ember bars bottom-left, the lock label for normal enemies, the hurt flash, the pause card (Map / Quests
## buttons), the intro lines, and the Wayfinder layer (minimap bottom-right + the paper map on M). New this round:
## - quest TOASTS top-left at (24, 20): "Quest updated: …" / "Quest complete: …" for 4 s when the quest list changes
##   while playing (never for the state a scene starts with), one at a time, queue <= 3, waiting while someone talks;
##   anyone can call `get_tree().call_group("hud", "toast", "Road saved.")`;
## - one-line PROMPTS at the bottom centre (y 600) the first time a verb is needed, once per save (flags tip_<id>),
##   instead of the old three-line controls card (neither game keeps a controls card on screen: MASTER.md lesson 7);
## - the BOSS BAR (scripts/ui/boss_bar.gd) top centre with the boss's name.
## Gone (round 13 wayfinding, cut by the owner's real-game check): compass strip, world diamond + metres, permanent
## quest box + ember line, "M map" plate, the wave counter and the "walk past the waystone" hint, the boss lock label.

## art17b (spec 17 B1, real game: HP is a small bar in a top corner, Replicant 85x12 top-right, Automata 213x8
## top-left): HP 132x7 + ember 132x3 (4 px under it) TOP-RIGHT, right edge x 1260, top y 22, on a 1 px dark backing
## (reads on white sky); the lock label sits right-aligned under them. Quest toasts keep the top-left, the boss bar
## the top centre, the minimap (132 px) the bottom-right, lines during play the strip bottom-left (dialogue_box.gd).
## Hub rule: in Thistlecombe (no enemies) the bars are hidden while HP is full.
const BAR_W := 132.0
const HP_H := 7.0
const EMBER_H := 3.0
const BAR_GAP := 4.0
const BARS_RIGHT := 1260.0
const BARS_TOP := 22.0
const STATUS_TOP := 44.0 # lock label (right-aligned to BARS_RIGHT)

@onready var info: Label = $Info

var hp_bar: ProgressBar
## art18 P1e: white flash 0.12 s + the lost chunk in HURT for 0.4 s, then a 0.2 s drain (over the ProgressBar)
var hp_chunk: HpChunk
## art16 P4a: 1 = play HUD shown, 0 = hidden under the pause card (0.15 s fade both ways, real time)
var bars_a := 1.0
const BARS_FADE := 0.15
var _bars_box: Control
var ember_bar: ProgressBar
var status: Label
var player: Player
var _t := 0.0
var _last_hp := -1.0
var hurt_flash: ColorRect
## Pause menu (P1 gap): Esc / Start, or the mouse being released, opens it. Resume · Map · Quests · Return to waystone.
var pause_card: PanelContainer
var resume_btn: Button
var map_btn: Button
var quests_btn: Button
var waystone_btn: Button
var _forced := false
var _was_captured := false
var intro: Label
var wayfinder: Wayfinder
var boss_bar: BossBar
## art18 P1b/P1c: numbers beside the target, lock brackets, enemy mini bar (scripts/ui/combat_marks.gd)
var combat_marks: CombatMarks
## Toasts: plate + "›" + text; state machine in _process_toast (in 0.25 s, hold 4.0 s, out 0.6 s).
var toast_plate: PanelContainer
var toast_label: Label
var toast_queue: PackedStringArray = []
var toast_text := ""
var toast_t := -1.0 # < 0 = no toast on screen
var toasts_shown := 0
var _quest_prev = null # PackedStringArray once the scene's start state was taken
var _map_hint_t := -1.0
## Prompts (one line, bottom centre): queue of [id, text]; one at a time, PROMPT_TIME s each.
var prompt: Label
var prompt_queue: Array = []
var prompt_id := ""
var prompt_t := -1.0
var _hub := false # art17b B1 hub rule: Thistlecombe has no enemies, so the bars hide while HP is full
var hub_a := 1.0
var _move_p0 := Vector2.INF # art16 P1e = QA15-15 (QA's tested fix): where Teo stood when the hub started
var _debug := false # ?qa=debug: fps, position, camera yaw and state (the only use left of the old controls label)
const TOAST_IN := 0.25
const TOAST_HOLD := 4.0
const TOAST_OUT := 0.6
const TOAST_MAX := 3
const TOAST_POS := Vector2(24, 20)
const PROMPT_TIME := 6.0
const PROMPT_Y := 560.0 # art18 P3 (QA17-05): the Belfry's own use prompt keeps y 600, so the two never overlap
const QUEST_SNAPSHOT_AT := 1.0 # s into a scene: the quest state then counts as "the state the scene starts with"
const TIPS := {
	"move": "WASD move · mouse look · Space jump",
	"fight": "LMB light · RMB heavy · Shift dodge",
	"glyph": "White glyphs can be cut. Dark glyphs must be dodged.",
	"ember": "E: lantern flare",
	"lock": "Tab: lock on · Q: switch",
}
const CONTROLS := "WASD move · Space jump · Shift dodge · F talk / use\nLMB/J light combo · RMB/K heavy · E lantern flare (ember) · Tab lock-on · Q switch\nWhite glyphs can be cut · dark glyphs must be dodged · M map · Esc menu"
const INTRO := "Beyond the beam of the Lamp, the world is going white.\nRoads, rivers, whole towns — and then the words for them.\n\nThistlecombe still has its colours. For now."

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	_debug = Arena._qa_flag("debug")
	_build_menu()
	hurt_flash = ColorRect.new()
	hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_flash.color = Color(0.55, 0.12, 0.2, 0.0)
	hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hurt_flash)
	add_child(pause_card)
	intro = Label.new()
	intro.text = INTRO
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro.position = Vector2(240, 200)
	intro.size = Vector2(800, 160)
	intro.add_theme_font_size_override("font_size", 22)
	intro.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	intro.add_theme_color_override("font_outline_color", Color(0.12, 0.12, 0.14))
	intro.add_theme_constant_override("outline_size", 6)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(intro)
	var here := get_tree().current_scene
	var in_field := here != null and here.scene_file_path == Save.FIELD
	if not in_field or Arena._qa_flag("arena") or Arena._qa_flag("waystone") or Save.flag("intro_seen"):
		_t = 9.0 # the intro lines belong to the first walk onto the Downs only (not other areas, not QA shots)
	elif get_tree().current_scene == get_parent():
		Save.set_flag("intro_seen")
	var back := PanelContainer.new() # the 1 px dark backing round both bars
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.04, 0.04, 0.05, 0.78)
	bsb.set_content_margin_all(1)
	back.add_theme_stylebox_override("panel", bsb)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = Vector2(BARS_RIGHT - BAR_W - 1.0, BARS_TOP - 1.0)
	_bars_box = back
	add_child(back)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(BAR_GAP))
	back.add_child(box)
	hp_bar = _bar(Color(0.93, 0.9, 0.82), Vector2(BAR_W, HP_H))
	box.add_child(hp_bar)
	hp_chunk = HpChunk.new()
	hp_bar.add_child(hp_chunk)
	ember_bar = _bar(Color(1.0, 0.62, 0.28), Vector2(BAR_W, EMBER_H))
	box.add_child(ember_bar)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.position = Vector2(BARS_RIGHT - 240.0, STATUS_TOP)
	status.size = Vector2(240.0, 22.0)
	status.add_theme_font_size_override("font_size", 15)
	status.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	status.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12))
	status.add_theme_constant_override("outline_size", 4)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status)
	var host := get_parent()
	_hub = (host != null and host.scene_file_path.contains("thistlecombe")) or (here != null and here.scene_file_path.contains("thistlecombe"))
	_place_bars()
	# The old controls card ($Info in the scenes) is only the ?qa=debug read-out now (fps, position, camera).
	info.add_theme_color_override("font_color", Color(0.97, 0.95, 0.9))
	info.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.08))
	info.add_theme_constant_override("outline_size", 5)
	plate(info)
	info.text = CONTROLS # kept as text (demo_test reads it), never shown except as the ?qa=debug read-out
	info.visible = _debug
	_build_toast()
	_build_prompt()
	_build_obtained()
	salt_pips = SaltPips.new()
	salt_pips.name = "SaltPips"
	add_child(salt_pips)
	combat_marks = CombatMarks.new()
	add_child(combat_marks)
	boss_bar = BossBar.new()
	add_child(boss_bar)
	wayfinder = Wayfinder.new()
	wayfinder.name = "Wayfinder"
	wayfinder.hud = self
	add_child(wayfinder)

## art17b B1: the bars' right edge keeps 20 px from the right of the visible rect (x 1260 at 1280 wide; the window
## stretches with aspect "expand"), the lock label right-aligned under them.
func _place_bars() -> void:
	var vw := get_viewport().get_visible_rect().size.x
	var right := vw - (1280.0 - BARS_RIGHT)
	if _bars_box:
		_bars_box.position = Vector2(right - BAR_W - 1.0, BARS_TOP - 1.0)
	status.position = Vector2(right - status.size.x, STATUS_TOP)

## The wayfinder's plate style: rgba(20, 20, 24, 0.62), radius 6.
static func way_plate_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Wayfinder.PLATE
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 6.0
	return sb

func _build_toast() -> void:
	toast_plate = PanelContainer.new()
	toast_plate.name = "Toast"
	toast_plate.add_theme_stylebox_override("panel", way_plate_style())
	toast_plate.position = TOAST_POS
	toast_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_plate.add_child(row)
	var mark := Label.new()
	mark.text = "›"
	mark.add_theme_font_size_override("font_size", 16)
	mark.add_theme_color_override("font_color", Wayfinder.EMBER)
	row.add_child(mark)
	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 16)
	toast_label.add_theme_color_override("font_color", Wayfinder.TEXT)
	row.add_child(toast_label)
	toast_plate.visible = false
	toast_plate.modulate.a = 0.0
	add_child(toast_plate)

func _build_prompt() -> void:
	prompt = Label.new()
	prompt.name = "Prompt"
	prompt.add_theme_font_size_override("font_size", 18)
	prompt.add_theme_color_override("font_color", Wayfinder.TEXT)
	prompt.add_theme_stylebox_override("normal", way_plate_style())
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.visible = false
	add_child(prompt)

## A short line top-left for ~4 s ("Quest updated: …", "Road saved."). Queued (max 3), never on the title.
## art22 P2 (QA21-04): the Cantor's death beat (belfry.gd _death_beat .. _end_beat) shows no HUD text: the tutorial
## prompt on screen goes, a toast on screen goes back to the front of the queue (it shows after the beat), the boss bar
## goes at once, and nothing new shows until the beat ends. Real game: a boss kill cut-in is a clean frame.
var beat_quiet := false

func set_beat_quiet(on: bool) -> void:
	beat_quiet = on
	if boss_bar:
		boss_bar.suppressed = on
	if not on:
		return
	if prompt_t >= 0.0:
		prompt_t = -1.0
		prompt_id = ""
	if prompt:
		prompt.visible = false
	if toast_t >= 0.0 and toast_text != "":
		toast_queue.insert(0, toast_text)
	toast_t = -1.0
	toast_text = ""
	if toast_plate:
		toast_plate.visible = false

func toast(text: String) -> void:
	if text == "" or _on_title():
		return
	if text == toast_text and toast_t >= 0.0:
		return
	if toast_queue.has(text):
		return
	if text.begins_with("Quest complete: "): # art15 P1i (QA14-10): no stale "updated" once "complete" is queued
		var upd := "Quest updated: " + text.trim_prefix("Quest complete: ")
		while toast_queue.has(upd):
			toast_queue.remove_at(toast_queue.find(upd))
	if toast_queue.size() >= TOAST_MAX:
		toast_queue.remove_at(0)
	toast_queue.append(text)

func toast_alpha() -> float:
	if toast_t < 0.0:
		return 0.0
	if toast_t < TOAST_IN:
		return toast_t / TOAST_IN
	if toast_t < TOAST_IN + TOAST_HOLD:
		return 1.0
	return clampf(1.0 - (toast_t - TOAST_IN - TOAST_HOLD) / TOAST_OUT, 0.0, 1.0)

## A one-line prompt at the bottom centre, once per save (flag tip_<id>).
func tip(id: String, text := "") -> bool:
	if Save.flag("tip_" + id) or prompt_id == id:
		return false
	for q in prompt_queue:
		if q[0] == id:
			return false
	prompt_queue.append([id, text if text != "" else str(TIPS.get(id, ""))])
	return true

func _on_title() -> bool:
	return wayfinder == null or wayfinder.scene_key == "title" or wayfinder.scene_key == ""

func _talking() -> bool:
	return wayfinder != null and wayfinder.dialogue_open()

## art19 P1c: a toast waits only while the box HOLDS Teo (a talk with a focus, a choice, a locked beat); a STRIP line
## said during play does not (the Belfry's 'down' lines run over the "Quest updated" toast and the hint, as the real
## games' banter subtitles run over play: automata GUIDE §1 @ 1:21:00). Same test as the minimap's (QA17-03).
func _toast_held() -> bool:
	return wayfinder != null and wayfinder.dialogue_open() and wayfinder.dialogue_holds()

static func _clean(line: String) -> String:
	var s := line.trim_prefix("· ").trim_suffix(" ✓").strip_edges()
	return s

## Quest list changes while playing -> toasts (complete first, then updated). The first snapshot is the scene's
## start state and makes no toast.
func _check_quests() -> void:
	if wayfinder == null or _on_title():
		return
	if wayfinder._age < QUEST_SNAPSHOT_AT:
		return
	var now: PackedStringArray = wayfinder.lines()
	if _quest_prev == null:
		_quest_prev = now
		return
	if now == _quest_prev:
		return
	var done := []
	var upd := []
	for i in range(1, now.size()):
		var l := now[i]
		if (_quest_prev as PackedStringArray).has(l):
			continue
		if l == Wayfinder.BELL_LINE:
			continue # art15 P1c (QA14-04): a later-chapter note, never a quest toast
		if l.ends_with("✓"):
			done.append("Quest complete: " + _clean(l))
		else:
			upd.append("Quest updated: " + _clean(l))
	if done.is_empty(): # an open line that left the list without a ✓ line taking its place was finished (the map shop)
		var prev := _quest_prev as PackedStringArray
		for i in range(1, prev.size()):
			if not prev[i].ends_with("✓") and not now.has(prev[i]):
				if prev[i] == Wayfinder.WAVE_LINE and not Save.flag("downs_cleared"):
					continue # art15 P1b: walking off from the waves is not finishing them
				done.append("Quest complete: " + _clean(prev[i]))
	for t in done + upd:
		toast(t)
	_quest_prev = now

func _process_toast(delta: float) -> void:
	if toast_t < 0.0:
		while toast_queue.size() > 0 and _stale_toast(toast_queue[0]):
			toast_queue.remove_at(0) # art15 P1i (QA14-12): that quest line is no longer open
		if toast_queue.size() > 0 and not _toast_held() and not _on_title() and not get_tree().paused and not beat_quiet:
			toast_text = toast_queue[0]
			toast_queue.remove_at(0)
			toast_label.text = toast_text
			toast_plate.reset_size()
			toast_t = 0.0
			toasts_shown += 1
			DialogueBox.clock("toast " + toast_text)
			if _map_hint_t < 0.0 and toast_text.begins_with("Quest") and not Save.flag("map_hint_seen"):
				_map_hint_t = 0.0
	else:
		toast_t += delta
		if toast_t >= TOAST_IN + TOAST_HOLD + TOAST_OUT:
			toast_t = -1.0
			toast_text = ""
	if _map_hint_t >= 0.0:
		_map_hint_t += delta
		if _map_hint_t >= 5.0 and (wayfinder == null or wayfinder.can_open_map()): # art15 P1i: only while M works
			_map_hint_t = -2.0 # done for this scene
			if not Save.flag("map_hint_seen"):
				Save.set_flag("map_hint_seen")
				toast("M: map")
	toast_plate.modulate.a = toast_alpha() * bars_a
	toast_plate.visible = toast_t >= 0.0 and not _toast_held() and not beat_quiet

## art15 P1i: a queued "Quest updated: X" whose X is no longer an open line of the quest list.
func _stale_toast(t: String) -> bool:
	if not t.begins_with("Quest updated: ") or wayfinder == null:
		return false
	return not wayfinder.lines().has("· " + t.trim_prefix("Quest updated: "))

func _process_prompt(delta: float) -> void:
	var blocked := _talking() or _on_title() or get_tree().paused or (wayfinder != null and wayfinder.map_open) or beat_quiet
	if prompt_t < 0.0:
		if prompt_queue.size() > 0 and not blocked:
			var q: Array = prompt_queue.pop_front()
			if Save.flag("tip_" + str(q[0])):
				return
			prompt_id = q[0]
			prompt.text = q[1]
			prompt.reset_size()
			var vs := get_viewport().get_visible_rect().size
			prompt.position = Vector2((vs.x - prompt.size.x) * 0.5, vs.y - (720.0 - PROMPT_Y) - prompt.size.y * 0.5) # y 560 at 720 high
			prompt_t = 0.0
			Save.set_flag("tip_" + prompt_id)
	elif not blocked:
		prompt_t += delta
		if prompt_t >= PROMPT_TIME:
			prompt_t = -1.0
			prompt_id = ""
	var a := 0.0
	if prompt_t >= 0.0:
		a = clampf(minf(prompt_t / 0.25, (PROMPT_TIME - prompt_t) / 0.5), 0.0, 1.0)
	prompt.modulate.a = a * bars_a
	prompt.visible = prompt_t >= 0.0 and not blocked

## When a verb is first needed (once per save): move on the first hub visit after its area card, fight at the
## first enemy within 12 m, glyph at the first glyph shot within 15 m, ember in the first fight, lock with 2+ enemies.
func _check_tips() -> void:
	if _on_title() or not is_instance_valid(player) or wayfinder == null:
		return
	if has_node("/root/Demo") and get_node("/root/Demo").active:
		return # recorded clips: no prompts
	if wayfinder.scene_key == "hub" and not Save.flag("tip_move") and wayfinder._age > 0.5:
		# QA15-15: a player who already walks off during the area card never needs "WASD move" (MASTER lesson 3)
		var hp := Vector2(player.global_position.x, player.global_position.z)
		if _move_p0 == Vector2.INF:
			_move_p0 = hp
		elif hp.distance_to(_move_p0) > 2.0 and prompt_id != "move":
			Save.set_flag("tip_move")
	if wayfinder.scene_key == "hub" and wayfinder._age > Wayfinder.CARD_TIME + 0.8 and not wayfinder.area_card_showing():
		tip("move")
	var near := 0
	var pp := player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and e.is_inside_tree() and not e.is_in_group("boss"):
			var h = e.get("health")
			if h != null and is_instance_valid(h) and h.is_dead():
				continue
			if (e as Node3D).global_position.distance_to(pp) < 12.0:
				near += 1
	if near > 0:
		tip("fight")
		tip("ember")
	if near >= 2 and player.get("cam_mode") == CameraZone.Mode.ORBIT:
		tip("lock") # art18 P3: lock-on is off in the fixed top/side rooms, so no tip there
	for g in get_tree().get_nodes_in_group("glyph_shots"):
		if g is Node3D and g.is_inside_tree() and (g as Node3D).global_position.distance_to(pp) < 15.0:
			tip("glyph")
			break

## Soft dark backing plate behind a HUD label (drawn by the label itself, so it fades with it).
static func plate(l: Label, alpha: float = 0.74) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, alpha)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 7.0
	l.add_theme_stylebox_override("normal", sb)
	l.set_meta("plate", true)

func _bar(color: Color, size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = size
	b.show_percentage = false
	b.max_value = 1.0
	b.value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.16, 0.18, 0.85) # art17b: the empty part, inside the dark backing
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b

func _build_menu() -> void:
	pause_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.1, 0.82)
	sb.border_color = Color(0.93, 0.9, 0.82, 0.6)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(22)
	pause_card.add_theme_stylebox_override("panel", sb)
	pause_card.position = Vector2(440, 190)
	pause_card.custom_minimum_size = Vector2(400, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pause_card.add_child(v)
	var title := Label.new()
	title.text = "— the lamp is shaded —"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	v.add_child(title)
	resume_btn = Button.new()
	resume_btn.text = "Resume"
	resume_btn.pressed.connect(resume)
	v.add_child(resume_btn)
	# art14 side a (owner directive 3, QA13 audit): the real games open the map and the quest list from the menu
	map_btn = Button.new()
	map_btn.text = "Map"
	map_btn.pressed.connect(open_map_page.bind("map"))
	v.add_child(map_btn)
	quests_btn = Button.new()
	quests_btn.text = "Quests"
	quests_btn.pressed.connect(open_map_page.bind("quests"))
	v.add_child(quests_btn)
	# art15 P5 (QA14-07): Music / Sound mid-game, on an Options page of the card (VolumeRows)
	options_btn = Button.new()
	options_btn.text = "Options"
	options_btn.pressed.connect(open_options)
	v.add_child(options_btn)
	waystone_btn = Button.new()
	waystone_btn.text = "Back to the last rest point"
	waystone_btn.pressed.connect(return_to_waystone)
	v.add_child(waystone_btn)
	var keys := Label.new()
	keys.text = "WASD move · Space jump · Shift dodge · F talk / use\nLMB/J light · RMB/K heavy · E lantern flare\nTab lock-on · Q switch target · M map · Esc menu\nPad: X light · Y heavy · B dodge · RB ember · R3 lock · Back map"
	keys.add_theme_font_size_override("font_size", 14)
	keys.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(keys)
	options_box = VBoxContainer.new()
	options_box.name = "Options"
	options_box.add_theme_constant_override("separation", 10)
	options_box.visible = false
	v.add_child(options_box)
	_menu_main = [resume_btn, map_btn, quests_btn, options_btn, waystone_btn, keys]
	pause_card.visible = false

## art15 P5: the card's body swaps to the two volume rows + "Back" (Esc goes back one level too).
var options_btn: Button
var options_box: VBoxContainer
var _menu_main: Array = []

func open_options() -> void:
	for c in options_box.get_children():
		options_box.remove_child(c)
		c.queue_free()
	VolumeRows.build(options_box)
	var back := Button.new()
	back.name = "Back"
	back.text = "Back"
	back.pressed.connect(close_options)
	options_box.add_child(back)
	for n in _menu_main:
		(n as Control).visible = false
	options_box.visible = true
	pause_card.reset_size()
	var first := options_box.find_child("MusicVolume", true, false) as Control
	if first:
		first.grab_focus.call_deferred()

func options_open() -> bool:
	return options_box != null and options_box.visible

func close_options() -> void:
	if options_box == null:
		return
	options_box.visible = false
	for n in _menu_main:
		(n as Control).visible = true
	pause_card.reset_size()
	if pause_card.visible:
		options_btn.grab_focus.call_deferred()

## art15 P1h (QA14-08): while the pause card is up, the other CanvasLayers of play (the scenes' "[F] talk / rest /
## light" prompts on layer 4, the dialogue box on layer 5, area cards, the TOP vignette) are hidden and come back
## as they were when it closes. Real game: the menu covers the play HUD (automata GUIDE §3, replicant GUIDE §2).
var _cover_on := false
var _covered: Array = []
func _cover_play(on: bool) -> void:
	if on == _cover_on or not is_inside_tree():
		return
	_cover_on = on
	if on:
		_covered.clear()
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			var cl := n as CanvasLayer
			if cl == self or not cl.visible or cl.layer < 0 or cl.is_ancestor_of(self) or is_ancestor_of(cl):
				continue
			cl.visible = false
			_covered.append(cl)
	else:
		for cl in _covered:
			if is_instance_valid(cl):
				cl.visible = true
		_covered.clear()

func is_menu_open() -> bool:
	return pause_card.visible and not (wayfinder != null and wayfinder.map_open)

func open_menu() -> void:
	_forced = true
	_lock_rest_btn()

## The pause card's Map / Quests buttons: the paper map on that page; closing it comes back to the card.
func open_map_page(page: String) -> void:
	if wayfinder:
		wayfinder.open_map(page, true)

func resume() -> void:
	if options_open():
		close_options() # the next pause opens on the card's own rows
	_forced = false
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if get_tree():
		get_tree().paused = false
	pause_card.visible = false

## art15 P1g (QA14-06): "Back to the last rest point" is an unstuck, never a heal: Teo is moved to the spawn point
## with zero velocity, no health reset and no i-frames, and the button is disabled while a fight is on. Resting AT a
## lit waystone stays the heal (prologue.gd). Real game: neither pause menu heals or moves you (automata GUIDE §6).
func return_to_waystone() -> void:
	if is_instance_valid(player) and not player.health.is_dead() and not _fight_on() and not _talking():
		player.global_position = player.spawn_point + Vector3(0, 0.5, 0)
		player.velocity = Vector3.ZERO
	resume()

## art16 P1c (QA15-03 / QA15-04): the rest-point row is off while a fight is on, while someone is talking (a line
## would be cut mid-sentence) and while Teo is dying (the death card owns the respawn).
func _lock_rest_btn() -> void:
	var dead := is_instance_valid(player) and player.health != null and player.health.is_dead()
	waystone_btn.disabled = _fight_on() or _talking() or dead

## A fight is on: a node of group "boss" is alive and let go (not held by the Belfry intro), or a living node of
## group "enemies" is within 20 m of Teo.
func _fight_on() -> bool:
	if not is_instance_valid(player):
		return false
	if boss_bar != null and boss_bar.active:
		return true # the bar stays up through a later hold (phase breaks)
	for b in get_tree().get_nodes_in_group("boss"):
		var h = b.get("health")
		if h != null and is_instance_valid(h) and h.is_dead():
			continue
		if not bool(b.get("hold")):
			return true
	var pp := player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or not e.is_inside_tree() or e.is_in_group("boss"):
			continue
		var h = e.get("health")
		if h != null and is_instance_valid(h) and h.is_dead():
			continue
		if (e as Node3D).global_position.distance_to(pp) < 20.0:
			return true
	return false

## Pause when the mouse is released (Esc, or the browser tab losing pointer lock) after it was captured once,
## or when Esc / Start is pressed (pads never capture the mouse). Esc / Start again resumes.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if options_open() and pause_card.visible:
			close_options() # art15 P5: Esc goes back one level
		elif get_tree().paused:
			resume()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused and event is InputEventMouseButton and event.pressed:
		resume()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_process_obtained(delta)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured:
		_was_captured = true
	var map_up := wayfinder != null and wayfinder.map_open
	var want_pause := _forced or (_was_captured and not captured) or map_up # the map blocks play like the pause card
	if get_tree().paused != want_pause:
		get_tree().paused = want_pause
		if want_pause and not map_up:
			resume_btn.grab_focus.call_deferred() # pads/keyboard can pick an option
	pause_card.visible = want_pause and not map_up
	_cover_play(pause_card.visible)
	bars_a = move_toward(bars_a, 0.0 if pause_card.visible else 1.0, delta / BARS_FADE)
	_place_bars()
	# art17b B1 hub rule: the bars (only they) fade out in Thistlecombe while HP is full
	var hub_full := _hub and player != null and player.health != null and player.health.hp >= player.health.max_hp - 0.01
	hub_a = move_toward(hub_a, 0.0 if hub_full else 1.0, delta / BARS_FADE)
	if _bars_box:
		_bars_box.modulate.a = bars_a * hub_a
		_bars_box.visible = bars_a * hub_a > 0.001
	if salt_pips:
		salt_pips.position = Vector2(_bars_box.position.x + 1.0 if _bars_box else BARS_RIGHT - BAR_W, SaltPips.TOP)
		salt_pips.modulate.a = bars_a * hub_a
		salt_pips.visible = Save.flag("salt_seen") and bars_a * hub_a > 0.001 and not obtained_hidden() and not _on_title()
		salt_pips.count = Save.salt()
	status.modulate.a = bars_a
	if boss_bar:
		boss_bar.self_modulate.a = bars_a
	if pause_card.visible:
		_lock_rest_btn() # art15 P1g: also when the card opens by losing the mouse
	_t += delta
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	if OS.has_feature("web") and player and int(_t) != int(_t - delta): # art16 P1d: where Teo is
		DialogueBox.clock("pos %.1f %.1f %s" % [player.global_position.x, player.global_position.z, str(get_tree().current_scene.name) if get_tree().current_scene else ""])
	if player and player.health:
		hp_bar.value = player.health.hp / player.health.max_hp
		if _last_hp >= 0.0 and player.health.hp < _last_hp - 0.5:
			hurt_flash.color.a = 0.2
			hp_chunk.hit(_last_hp / player.health.max_hp)
		if _last_hp >= 0.0 and player.health.hp > _last_hp + 0.001:
			hp_chunk.grew()
		hp_chunk.frac = float(hp_bar.value)
		_last_hp = player.health.hp
		hurt_flash.color.a = maxf(hurt_flash.color.a - delta * 1.2, 0.0)
		ember_bar.value = 1.0 - player.ember_cd / player.ember_cooldown
		# lock label for normal enemies only: a boss is named on the boss bar (real games: name on the bar)
		var lock := ""
		if is_instance_valid(player.lock_target) and not player.lock_target.is_in_group("boss"):
			lock = "› " + str(player.lock_target.get("display_name") if player.lock_target.get("display_name") else player.lock_target.name)
		if status.text != lock:
			status.text = lock
	if _debug:
		var dbg := ""
		if is_instance_valid(player):
			var cy := rad_to_deg(player.cam_yaw.rotation.y)
			dbg = "pos %.0f,%.0f,%.0f  cam %.0f°  %s" % [player.global_position.x, player.global_position.y, player.global_position.z, cy, Player.State.keys()[player.state]]
		info.text = "%s\n%d fps  ·  %s" % [CONTROLS, Engine.get_frames_per_second(), dbg]
		info.visible = not want_pause
	_check_quests()
	_check_tips()
	_process_toast(delta)
	_process_prompt(delta)
	# Intro lines: fade in over 1 s, hold, fade out by 9 s.
	intro.modulate.a = clampf(minf(_t, 9.0 - _t), 0.0, 1.0)
	intro.visible = intro.modulate.a > 0.0


## art18 P1e: drawn over Teo's ProgressBar: the fill flashes white for 0.12 s on a hit, the lost chunk stays in the
## hurt colour for 0.4 s, then drains in 0.2 s (real game: Automata's bar flashes and shows the lost part briefly).
class HpChunk extends Control:
	const HOLD := 0.4
	const DRAIN := 0.2
	const FLASH := 0.12
	const HURT := Color(0.75, 0.2, 0.25)
	var frac := 1.0
	var lag := 1.0
	var flash := 0.0
	var hold := 0.0
	var speed := 0.0
	## art26 P0: the part a salt bite gives back shows chalk cream on the bar, GAIN_SHOW s after it last grew.
	const GAIN_SHOW := 0.3
	const GAIN := Color(1.0, 0.97, 0.84)
	var gain_lo := -1.0
	var gain_t := 0.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func bite(from: float) -> void:
		if gain_lo < 0.0 or gain_t <= 0.0:
			gain_lo = from
		gain_t = GAIN_SHOW

	func grew() -> void:
		if gain_lo >= 0.0:
			gain_t = GAIN_SHOW

	func hit(before: float) -> void:
		lag = maxf(lag, before)
		hold = HOLD
		speed = 0.0
		flash = FLASH

	func _process(delta: float) -> void:
		flash = maxf(flash - delta, 0.0)
		if gain_t > 0.0:
			gain_t = maxf(gain_t - delta, 0.0)
			if gain_t <= 0.0:
				gain_lo = -1.0
		if hold > 0.0:
			hold = maxf(hold - delta, 0.0)
		elif lag > frac:
			if speed <= 0.0:
				speed = (lag - frac) / DRAIN
			lag = maxf(lag - speed * delta, frac)
		else:
			lag = frac
			speed = 0.0
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		if lag > frac:
			draw_rect(Rect2(w * frac, 0.0, w * (lag - frac), size.y), HURT)
		if flash > 0.0:
			draw_rect(Rect2(0.0, 0.0, w * frac, size.y), Color(1, 1, 1, 0.9))
		if gain_t > 0.0 and gain_lo >= 0.0 and frac > gain_lo:
			var c := GAIN
			c.a = clampf(gain_t / GAIN_SHOW, 0.0, 1.0)
			draw_rect(Rect2(w * gain_lo, 0.0, w * (frac - gain_lo), size.y), c)
			draw_rect(Rect2(w * gain_lo, 0.0, w * (frac - gain_lo), 1.0), Color(1, 1, 1, 0.6 * c.a))


# ---------------------------------------------------------------- art25 P0.3: "Obtained" lines above the minimap
## Spec 25 MAIN P0.3 (real game: Automata prints "Small Recovery obtained." in small text at the lower right above the
## minimap, ~3 s a line, play never stops, LgRIzMbgv38 @ 1:27:00-1:27:20; Replicant's band after the boss, KHq3bFyyPtw @
## 8:31:30). One line per call, right-aligned to the minimap's right edge (x 1260 at 1280x720, 20 px margin), y 532-562:
## an ink plate (0.07, 0.07, 0.09, a 0.8) with a 3 px amber bar at its left, chalk-cream 17 px text. In 0.25 s, hold
## 3.5 s, out 0.6 s; a second call stacks above the first (max 2). Hidden while the minimap is hidden by a held talk, the
## map, a menu or the death beat (the minimap's rules, Wayfinder.hide_reason) and on the title.
const OBTAINED_IN := 0.25
const OBTAINED_HOLD := 3.5
const OBTAINED_OUT := 0.6
const OBTAINED_MAX := 2
const OBTAINED_RIGHT := 20.0      # = Minimap.MARGIN: the plate's right edge is the minimap's
const OBTAINED_BOTTOM := 158.0    # 720 - 562: 6 px above the minimap's top (568)
const OBTAINED_H := 30.0
const OBTAINED_GAP := 6.0
const OBTAINED_INK := Color(0.07, 0.07, 0.09, 0.9) # art26 P0: 0.9 for every use (was 0.8)
const OBTAINED_AMBER := Color(1.0, 0.72, 0.36)
const OBTAINED_CREAM := Color(0.97, 0.95, 0.88)
## art26 P0: stone salt carried, as up to 3 small chalk-cream diamonds under the hp bar's left end (y 44-52 at 720 high);
## empty ones are a faint ink outline. Hidden until the first salt is taken (flag salt_seen) and whenever the bars are.
var salt_pips: SaltPips
class SaltPips extends Control:
	const TOP := 44.0
	const SIZE := 8.0
	const GAP := 6.0
	const SHAKE_PX := 3.0
	const SHAKE_T := 0.15
	const CREAM := Color(0.97, 0.95, 0.88)
	const INK := Color(0.07, 0.07, 0.09)
	var count := 0
	var shake_t := -1.0
	var shakes := 0 # tests

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(3.0 * SIZE + 2.0 * GAP, SIZE)

	func shake() -> void:
		shake_t = 0.0
		shakes += 1

	func _process(delta: float) -> void:
		if shake_t >= 0.0:
			shake_t += delta
			if shake_t >= SHAKE_T:
				shake_t = -1.0
		queue_redraw()

	func _draw() -> void:
		var dx := 0.0
		if shake_t >= 0.0:
			dx = SHAKE_PX * sin(shake_t / SHAKE_T * TAU * 2.0) * (1.0 - shake_t / SHAKE_T)
		for i in 3:
			var c := Vector2(SIZE * 0.5 + float(i) * (SIZE + GAP) + dx, SIZE * 0.5)
			var h := SIZE * 0.5
			var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)])
			if i < count:
				draw_colored_polygon(pts, CREAM)
				var ol := pts.duplicate()
				ol.append(pts[0])
				draw_polyline(ol, Color(INK, 0.85), 1.0)
			else:
				var ol2 := pts.duplicate()
				ol2.append(pts[0])
				draw_polyline(ol2, Color(INK, 0.5), 1.0)

	func screen_rect() -> Rect2:
		return get_global_rect()

## Player.eat_salt: a bite started (`from` = hp fraction before it).
func salt_bitten(from: float) -> void:
	if hp_chunk:
		hp_chunk.bite(from)

## Player.eat_salt refused (full hp or no salt): the pips give a small shake.
func salt_refused() -> void:
	if salt_pips:
		salt_pips.shake()

var _obtained_root: Control
var obtained_rows: Array = [] # [{"plate": PanelContainer, "t": float, "text": String}], oldest first
var obtained_shown := 0       # tests: lines shown so far in this scene

func _build_obtained() -> void:
	_obtained_root = Control.new()
	_obtained_root.name = "Obtained"
	_obtained_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_obtained_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_obtained_root)

func obtained(text: String) -> void:
	if text == "" or _on_title():
		return
	while obtained_rows.size() >= OBTAINED_MAX:
		var old: Dictionary = obtained_rows.pop_front()
		(old["plate"] as Node).queue_free()
	var plate := PanelContainer.new()
	plate.name = "ObtainedLine"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = OBTAINED_INK
	sb.border_width_left = 3
	sb.border_color = OBTAINED_AMBER
	sb.content_margin_left = 11.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	plate.add_theme_stylebox_override("panel", sb)
	var lab := Label.new()
	lab.text = "Obtained   " + text
	lab.add_theme_font_size_override("font_size", 17)
	lab.add_theme_color_override("font_color", OBTAINED_CREAM)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(lab)
	plate.anchor_left = 1.0
	plate.anchor_right = 1.0
	plate.anchor_top = 1.0
	plate.anchor_bottom = 1.0
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.custom_minimum_size = Vector2(0, OBTAINED_H)
	plate.modulate.a = 0.0
	_obtained_root.add_child(plate)
	obtained_rows.append({"plate": plate, "t": 0.0, "text": text})
	obtained_shown += 1
	DialogueBox.clock("obtained " + text)
	_place_obtained()

func _obtained_alpha(t: float) -> float:
	if t < OBTAINED_IN:
		return t / OBTAINED_IN
	if t < OBTAINED_IN + OBTAINED_HOLD:
		return 1.0
	return clampf(1.0 - (t - OBTAINED_IN - OBTAINED_HOLD) / OBTAINED_OUT, 0.0, 1.0)

## Newest at the bottom (y 532-562), the older one stacked above it.
func _place_obtained() -> void:
	var n := obtained_rows.size()
	for i in n:
		var plate: PanelContainer = obtained_rows[i]["plate"]
		var up := float(n - 1 - i) * (OBTAINED_H + OBTAINED_GAP)
		plate.offset_right = -OBTAINED_RIGHT
		plate.offset_bottom = -OBTAINED_BOTTOM - up
		plate.offset_top = plate.offset_bottom - OBTAINED_H
		plate.offset_left = plate.offset_right - plate.get_combined_minimum_size().x

func obtained_hidden() -> bool:
	if beat_quiet or _on_title():
		return true
	if wayfinder != null:
		var why := wayfinder.hide_reason()
		return why in ["dialogue", "map", "menu", "boss intro", "no player"]
	return false

func _process_obtained(delta: float) -> void:
	if obtained_rows.is_empty():
		return
	var hide := obtained_hidden() or (pause_card != null and pause_card.visible)
	for row in obtained_rows.duplicate():
		row["t"] = float(row["t"]) + delta
		if float(row["t"]) >= OBTAINED_IN + OBTAINED_HOLD + OBTAINED_OUT:
			(row["plate"] as Node).queue_free()
			obtained_rows.erase(row)
			continue
		var plate: PanelContainer = row["plate"]
		plate.modulate.a = 0.0 if hide else _obtained_alpha(float(row["t"]))
		plate.visible = plate.modulate.a > 0.001
	_place_obtained()

## Screen rects of the lines on screen now (tests: hud_test checks them against the minimap's).
func obtained_rects() -> Array:
	var out := []
	for row in obtained_rows:
		out.append((row["plate"] as Control).get_global_rect())
	return out
