## Boss bar (art loop 14 side a; QA13-03 + REAL-GAME REFERENCE: one long bar with the boss's name, Automata top-centre
## (automata_full/GUIDE §3, boss 1 @ 15:30), Replicant bottom-centre; we take the top edge because our dialogue box
## lives at the bottom and the Cantor speaks during the fight). Group "boss_bar" (belfry.gd drops its corner name card
## when this exists). Made by hud.gd.
## - Shown while a node of group "boss" is alive and has been let go once (not during his intro `hold`); stays through
##   later holds (phase beats, the phase-3 collapse); fades out 1.2 s after his death.
## - 520 x 8 px centred at y 46 (x 380-900 at 1280 wide): back plate rgba(20,20,24,0.62) + 1 px ash border at 50 %;
##   fill ash #e8e4da; an ember lag fill behind it catches up over 0.5 s after a hit; dark 2 px notches at 1/3 and 2/3
##   (his phase changes). Name above the left end at (380, 20): boss_title, else "The " + display_name, size 18 bold,
##   spacing 2, ash with a 4 px dark outline. While he refuses damage (health.invulnerable) the fill is at 55 % alpha.
class_name BossBar
extends Control

const BAR := Vector2(520, 8)
const BAR_Y := 46.0
const NAME_Y := 20.0
const PLATE := Color(0.078, 0.078, 0.094, 0.62)
const ASH := Color(0.909804, 0.894118, 0.854902) # #e8e4da
const EMBER := Color(0.94902, 0.627451, 0.290196) # #f2a04a
const NOTCH := Color(0.06, 0.06, 0.07, 0.95)
const LAG_TIME := 0.2 # art18 P1e: the lost chunk holds HURT for LAG_HOLD, then drains in 0.2 s
const LAG_HOLD := 0.4
const FLASH_TIME := 0.12
const HURT := Color(0.75, 0.2, 0.25)
const FADE_IN := 0.3
const FADE_OUT := 1.2

var boss: Node
var title := ""
## hp fraction shown by the fill, and the lagging ember fraction behind it
var frac := 1.0
var lag := 1.0
var guarded := false
## true while the bar is wanted (tests read it)
var active := false
var _freed := false
## art22 P2 (QA21-04): set by the HUD during the death beat: the bar is not drawn at all (no fade).
var suppressed := false
var _dead_t := -1.0
var _lag_hold := 0.0
var _flash := 0.0 # art18 P1e: the fill flashes white for FLASH_TIME on a hit
var _lag_speed := 0.0 # bar fractions per second while the ember lag drains (the whole chunk in LAG_TIME)
var _font: Font
var _bold: FontVariation

func _ready() -> void:
	name = "BossBar"
	add_to_group("boss_bar")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	modulate.a = 0.0
	visible = false
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 1.0
	_bold.spacing_glyph = 2

static func title_for(b: Node) -> String:
	if b == null:
		return ""
	var t = b.get("boss_title")
	if t is String and t != "":
		return t
	var d = b.get("display_name")
	return "The " + str(d) if d != null and str(d) != "" else "The " + b.name

## The bar's left x on a canvas of width w.
static func left_x(w: float) -> float:
	return (w - BAR.x) * 0.5

func _find_boss() -> Node:
	for b in get_tree().get_nodes_in_group("boss"):
		var h = b.get("health")
		if h != null and is_instance_valid(h) and not h.is_dead():
			return b
	return null

func _process(delta: float) -> void:
	if not is_instance_valid(boss) or _dead_t >= FADE_OUT:
		var nb := _find_boss()
		if nb != null and nb != boss:
			boss = nb
			_freed = false
			_dead_t = -1.0
			title = title_for(nb)
			frac = 1.0
			lag = 1.0
	var h = boss.get("health") if is_instance_valid(boss) else null
	var alive: bool = h != null and is_instance_valid(h) and not h.is_dead()
	if alive:
		if boss.get("hold") != true or boss.get("show_bar") == true:
			_freed = true # art16 P2a: the reveal lets the bar in 0.8 s before he moves
		var f := clampf(h.hp / maxf(h.max_hp, 0.001), 0.0, 1.0)
		if f < frac - 0.0001:
			_lag_hold = LAG_HOLD
			_lag_speed = 0.0
			_flash = FLASH_TIME
		frac = f
		guarded = bool(h.invulnerable)
	elif h != null and _freed and _dead_t < 0.0:
		_dead_t = 0.0
		frac = 0.0
	if _dead_t >= 0.0:
		_dead_t += delta
	# lost chunk: holds LAG_HOLD, then catches up over LAG_TIME
	_flash = maxf(_flash - delta, 0.0)
	if _lag_hold > 0.0:
		_lag_hold -= delta
	elif lag > frac:
		if _lag_speed <= 0.0:
			_lag_speed = (lag - frac) / LAG_TIME
		lag = maxf(frac, lag - delta * _lag_speed)
	if lag <= frac:
		lag = frac
		_lag_speed = 0.0
	active = (alive and _freed) or (_dead_t >= 0.0 and _dead_t < FADE_OUT)
	var target := 1.0 if (alive and _freed) else 0.0
	var rate := FADE_IN if target > modulate.a else FADE_OUT
	modulate.a = move_toward(modulate.a, target, delta / rate)
	# art16 P2a: the bar slides in from 40 px above as it fades in (FADE_IN 0.3 s); it fades out in place
	position.y = -40.0 * (1.0 - modulate.a) if target > 0.0 else 0.0
	if suppressed:
		modulate.a = 0.0
	visible = modulate.a > 0.001
	if visible:
		queue_redraw()

func _draw() -> void:
	var w := get_viewport_rect().size.x
	var x := left_x(w)
	var r := Rect2(Vector2(x, BAR_Y), BAR)
	var back := StyleBoxFlat.new()
	back.bg_color = PLATE
	back.border_color = Color(ASH, 0.5)
	back.set_border_width_all(1)
	back.expand_margin_left = 1.0
	back.expand_margin_right = 1.0
	back.expand_margin_top = 1.0
	back.expand_margin_bottom = 1.0
	draw_style_box(back, r)
	if lag > frac: # the ember lag only on the lost chunk: under a guarded (55 %) fill it would tint the ash peach
		draw_rect(Rect2(r.position + Vector2(BAR.x * frac, 0.0), Vector2(BAR.x * (lag - frac), BAR.y)), HURT)
	var fill_c := Color(ASH, 0.55 if guarded else 1.0)
	if _flash > 0.0:
		fill_c = Color(1, 1, 1, 1)
	draw_rect(Rect2(r.position, Vector2(BAR.x * frac, BAR.y)), fill_c)
	for k in [1.0 / 3.0, 2.0 / 3.0]:
		var nx: float = x + BAR.x * k
		draw_line(Vector2(nx, BAR_Y - 1.0), Vector2(nx, BAR_Y + BAR.y + 1.0), NOTCH, 2.0)
	if title != "":
		draw_string_outline(_bold, Vector2(x, NAME_Y + 18.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color(0.06, 0.06, 0.08, 0.9))
		draw_string(_bold, Vector2(x, NAME_Y + 18.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ASH)
