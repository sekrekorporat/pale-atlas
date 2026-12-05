## Minimap (art loop 14, side a; owner directive msg 37157 + REAL-GAME REFERENCE): the small square map at the bottom
## right that both reference games use instead of a compass strip or a world marker (MASTER.md "Overall" 1). Made by
## the Wayfinder layer in every playable scene; everything is drawn in _draw() (no image files, no icons from a game).
## - 132x132 px since art17b (was 170), 20 px from the right and bottom edges (x 1128-1260, y 568-700 at 1280x720), paper #e9e4d6 at 0.86 with
##   an 8 % darker edge, 1.5 px ink #3a3833 frame, radius 4, contents in ink at 70 %.
## - 2.0 px per metre (85 m across), HEADING-UP: the map turns with the camera; a bold "N" rides the inside of the frame.
## - Teo = ink arrowhead at the centre, pointing where his body faces.
## - Goal = ember circle r 6 with a 2 px ring #b8691e, pulsing r 6 -> 9 every 1.2 s, at Wayfinder.target["pos"]; outside
##   the square an ember triangle on the inside of the frame (inset 8 px) points out. No metres, no name.
## - Hidden on the title, in dialogue, under the pause card or the map, during area cards and the boss intro; shown in
##   the boss fight with the frame tinted #8a3b2a and the paper 12 % darker (a closed arena). Fades in/out over 0.25 s,
##   redraws at most 20 times a second (the web build is main-thread bound).
class_name Minimap
extends Control

const SIZE := 132.0 # art17b B1: 170 -> 132 (Replicant's is 128 px); x 1128-1260, y 568-700 at 1280x720: in the top-down room it sits in the dark right margin
const MARGIN := 20.0
const PX_PER_M := 2.0
## art15 P2.6: the Belfry is drawn as a room plan at 4 px/m (nave 23 m -> 92 px; the real games turn the minimap
## into a room schematic indoors: automata GUIDE §3); the hub and the Downs stay at 2 px/m.
const PX_PER_M_BELFRY := 4.0
static func px_per_m(key: String) -> float:
	return PX_PER_M_BELFRY if key == "belfry" else PX_PER_M

func ppm() -> float:
	return px_per_m(_key())
const PAPER := Color(0.913725, 0.894118, 0.839216, 0.86) # #e9e4d6 @ 0.86
const INK := Color(0.227451, 0.219608, 0.2) # #3a3833
const EMBER := Color(0.94902, 0.627451, 0.290196) # #f2a04a
const RING := Color(0.721569, 0.411765, 0.117647) # #b8691e
const LOCKED := Color(0.541176, 0.231373, 0.164706) # #8a3b2a
const SOLVED := Color(0.45, 0.43, 0.40, 0.6) # art20 P6: solved brazier numerals, wall grey (QA19-06)
const FADE := 0.25
const REDRAW := 0.05
const GOAL_INSET := 8.0
## Hub (Thistlecombe): the west-east road and the fence with the west gate gap at x -30 (metres, XZ).
const HUB_ROAD := [Vector2(-30, 0), Vector2(46, 0)]
const HUB_FENCE := [[Vector2(-30, -34), Vector2(-30, -3.5)], [Vector2(-30, 3.5), Vector2(-30, 34)]]
const WELL_R := 1.2
## Saltgrass Downs: the cart track home (south, the real track in prologue.gd::_road_home) and the north road.
const DOWNS_TRACK := [Vector2(0, 59), Vector2(0, -5)]
const DOWNS_NORTH := [Vector2(0, -11), Vector2(0, -59)]
## Drowned Belfry: nave, stair passage, bell chamber outlines (x0, z0, x1, z1); braziers come from belfry.gd.
const BELFRY_RECTS := [[-8.5, -20.0, 14.5, 2.0], [-1.8, -24.0, 1.8, -20.0], [-11.0, -43.0, 11.0, -23.0]]
const BELFRY_BRAZIERS := [Vector3(5.5, 0, -15), Vector3(-5.5, 0, -4), Vector3(-5.5, 0, -15)] # = belfry.gd BRAZIERS
const MARKS := ["I", "II", "III"]
## art19a A3 (spec 19, NieR gap 4.1): enemies on the minimap in a fight. Real game: Replicant marks every enemy on its
## minimap (white ~10 px arrows, KHq3bFyyPtw @ 1:01:05), Automata a boss as a dark ~5 px dot (LgRIzMbgv38 @ 1:21:24;
## GUIDE §1). Ours: one rust dot (LOCKED #8a3b2a, the fight colour of the palette) per living enemy inside the square
## (inset 6 px), r 3 px; anything also in group "boss" r 4.5 px; at most 12 (the boss first, then the nearest).
## No arrows: a heading drawn in 6 px does not read at 640x360. Drawn after the goal, under the frame and Teo.
const ENEMY_R := 3.0
const BOSS_R := 4.5
const ENEMY_INSET := 6.0
const ENEMY_MAX := 12
## art23 P1.2 (spec 23 MAIN P1 step 2, NieR gap 4.4): a field pack still waiting in its idle pose is one hollow INK ring
## at its centre, r 4 px, stroke 1.5 px, no fill, clamped to the map edge like the goal (inset 6 px), drawn under the
## goal and the rust dots. When the pack wakes its ring goes and the members' rust dots take over; a cleared pack shows
## nothing. Real game: Replicant marks every enemy on its minimap before it notices you (replicant_full KHq3bFyyPtw @ 1:01:05).
const PACK_R := 4.0
const PACK_STROKE := 1.5
const PACK_INSET := 6.0

var wayfinder: Wayfinder
## Camera heading in degrees (0 = north = -Z, 90 = east = +X): the map turns by -heading.
var heading := 0.0
## true while the arena is closed (boss fight): red frame, darker paper.
var locked := false
## Wanted visibility (the fade follows it) and the last goal layout (tests read these).
var want := false
var goal_inside := true
var goal_local := Vector2.ZERO
var _acc := 0.0
var _t := 0.0
var _font: Font
var _bold: FontVariation

func _ready() -> void:
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	clip_contents = true
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -MARGIN - SIZE
	offset_right = -MARGIN
	offset_top = -MARGIN - SIZE
	offset_bottom = -MARGIN
	modulate.a = 0.0
	visible = false
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 1.0

# ---------- maths (static, tested headless) ----------

## A world offset on XZ (metres, from Teo) to minimap pixels from the centre, heading-up.
static func to_map(d: Vector2, head_deg: float, scale := PX_PER_M) -> Vector2:
	return (d * scale).rotated(-deg_to_rad(head_deg))

## Clamp a point (pixels from the centre) into the square inset px inside the frame along the ray from the centre.
## Returns [point, inside].
static func clamp_square(p: Vector2, inset: float) -> Array:
	var h := SIZE * 0.5 - inset
	var m := maxf(absf(p.x), absf(p.y))
	if m <= h:
		return [p, true]
	return [p * (h / m), false]

# ---------- node ----------

func _process(delta: float) -> void:
	_t += delta
	var a := move_toward(modulate.a, 1.0 if want else 0.0, delta / FADE)
	if a != modulate.a:
		modulate.a = a
	visible = modulate.a > 0.001
	if not visible:
		return
	_acc += delta
	if _acc >= REDRAW:
		_acc = 0.0
		queue_redraw()

func _player() -> Player:
	return wayfinder.player if wayfinder and is_instance_valid(wayfinder.player) else null

func _key() -> String:
	return wayfinder.scene_key if wayfinder else ""

## Pixels on the minimap (local, top-left origin) of a world point.
func _pt(w: Vector2) -> Vector2:
	var p := _player()
	var me := Vector2(p.global_position.x, p.global_position.z) if p else Vector2.ZERO
	return Vector2(SIZE, SIZE) * 0.5 + to_map(w - me, heading, ppm())

func _line(a: Vector2, b: Vector2, col: Color, dashed := false, w := 1.5) -> void:
	var pa := _pt(a)
	var pb := _pt(b)
	if not dashed:
		draw_line(pa, pb, col, w, true)
		return
	var n := maxi(int(pa.distance_to(pb) / 8.0), 1)
	for i in n:
		var t0 := float(i) / n
		draw_line(pa.lerp(pb, t0), pa.lerp(pb, t0 + 0.55 / n), col, w, true)

func _poly_world(pts: Array, col: Color, w := 1.5) -> void:
	var out := PackedVector2Array()
	for q in pts:
		out.append(_pt(q))
	out.append(out[0])
	draw_polyline(out, col, w, true)

func _rect_world(x0: float, z0: float, x1: float, z1: float, col: Color, w := 1.5) -> void:
	_poly_world([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)], col, w)

## A house footprint 8 x 6 m, its long side towards the well (door side = towards the origin, + extra yaw).
func _house(c: Vector3, extra_yaw: float, col: Color) -> void:
	var cc := Vector2(c.x, c.z)
	var to_well := (-cc).normalized() if cc.length() > 0.1 else Vector2(0, 1)
	to_well = to_well.rotated(deg_to_rad(extra_yaw))
	var side := Vector2(-to_well.y, to_well.x)
	var hw := 4.0
	var hd := 3.0
	_poly_world([cc + side * hw + to_well * hd, cc - side * hw + to_well * hd, cc - side * hw - to_well * hd, cc + side * hw - to_well * hd], col)

func _rounded(r: Rect2, rad: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	var corners := [[r.position + Vector2(r.size.x - rad, rad), -PI * 0.5], [r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), PI * 0.5], [r.position + Vector2(rad, rad), PI]]
	for c in corners:
		for k in 5:
			var a: float = c[1] + PI * 0.5 * k / 4.0
			pts.append(c[0] + Vector2(cos(a), sin(a)) * rad)
	pts.append(pts[0])
	draw_polyline(pts, col, w, true)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
	var paper := PAPER.darkened(0.12) if locked else PAPER
	var sb := StyleBoxFlat.new()
	sb.bg_color = paper
	sb.set_corner_radius_all(4)
	sb.border_color = Color(paper.darkened(0.08), paper.a)
	sb.set_border_width_all(7)
	sb.border_blend = true # the 8 % darker edge
	draw_style_box(sb, r)
	var ink := Color(INK, 0.7)
	match _key():
		"hub": _draw_hub(ink)
		"downs": _draw_downs(ink)
		"belfry": _draw_belfry(ink)
	_draw_packs()
	_draw_goal()
	_draw_enemies()
	_rounded(r.grow(-0.75), 4.0, LOCKED if locked else INK, 1.5)
	_draw_north()
	_draw_teo()

func _draw_hub(ink: Color) -> void:
	for h in ThistlecombeSet.HOUSES:
		_house(h[1], float(h[2]), ink)
	draw_arc(_pt(Vector2.ZERO), WELL_R * ppm(), 0.0, TAU, 14, ink, 1.5, true)
	_line(HUB_ROAD[0], HUB_ROAD[1], ink, true)
	for seg in HUB_FENCE:
		_line(seg[0], seg[1], ink)
	for n in get_tree().get_nodes_in_group("npcs"):
		var p := (n as Node3D).global_position
		var marked := false
		for c in n.get_children():
			if c is NameTag and c.marked:
				marked = true
		if marked:
			draw_circle(_pt(Vector2(p.x, p.z)), 3.0, EMBER)
		else:
			draw_circle(_pt(Vector2(p.x, p.z)), 2.5, ink)

func _draw_downs(ink: Color) -> void:
	_line(DOWNS_TRACK[0], DOWNS_TRACK[1], ink, false, 2.0)
	_line(DOWNS_NORTH[0], DOWNS_NORTH[1], ink, true)
	var w := get_tree().get_first_node_in_group("waystones") as Node3D
	var wp := Vector2(w.global_position.x, w.global_position.z) if w else Vector2(0, -8)
	var c := _pt(wp)
	draw_rect(Rect2(c + Vector2(-3, -5), Vector2(6, 10)), ink, false, 1.5) # the pillar
	var flame := PackedVector2Array([c + Vector2(0, -15)])
	for i in 13:
		var a := deg_to_rad(-60.0 + 25.0 * i)
		flame.append(c + Vector2(0, -9) + Vector2(cos(a), sin(a)) * 3.0)
	if Save.flag("saltgrass_lit"):
		draw_colored_polygon(flame, EMBER) # a save point that is awake
	else:
		flame.append(flame[0])
		draw_polyline(flame, ink, 1.5, true)

func _draw_belfry(ink: Color) -> void:
	for b in BELFRY_RECTS:
		_rect_world(b[0], b[1], b[2], b[3], ink)
	var lit := wayfinder.brazier_lit() if wayfinder else [false, false, false]
	# art20 P6 (QA19-06): once the water is low the brazier puzzle is solved; the numerals go wall grey so the only
	# orange left on the map is the goal (Automata: the finished arena goes neutral, only the exit is marked).
	var solved := bool(Save.flag("belfry_water_low"))
	for i in BELFRY_BRAZIERS.size():
		var p: Vector3 = BELFRY_BRAZIERS[i]
		var c := _pt(Vector2(p.x, p.z))
		var on: bool = lit[i] if i < lit.size() else false
		var col := SOLVED if solved else (EMBER if on else ink)
		draw_circle(c, 4.5, col) # art15 P2.6: marks >= 9 px at 4 px/m
		draw_string(_bold, c + Vector2(7, 5), MARKS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SOLVED if solved else (EMBER.darkened(0.25) if on else ink))

func _draw_goal() -> void:
	var t: Dictionary = wayfinder.target if wayfinder else {}
	var p := _player()
	if t.is_empty() or p == null:
		goal_inside = true
		return
	var tp: Vector3 = t["pos"]
	var off := to_map(Vector2(tp.x - p.global_position.x, tp.z - p.global_position.z), heading, ppm())
	var cl: Array = clamp_square(off, GOAL_INSET + 6.0)
	goal_inside = cl[1]
	var centre := Vector2(SIZE, SIZE) * 0.5
	if goal_inside:
		goal_local = centre + off
		var ph := fmod(_t, 1.2) / 1.2
		var rr := lerpf(6.0, 9.0, sin(ph * PI))
		draw_circle(goal_local, rr, EMBER)
		draw_arc(goal_local, rr, 0.0, TAU, 20, RING, 2.0, true)
		return
	# off the map: an ember triangle on the inside of the frame, pointing out
	var edge: Vector2 = clamp_square(off, GOAL_INSET)[0]
	goal_local = centre + edge
	var n := off.normalized()
	var side := Vector2(-n.y, n.x)
	var tip := goal_local
	draw_colored_polygon(PackedVector2Array([tip, tip - n * 12.0 + side * 5.0, tip - n * 12.0 - side * 5.0]), EMBER)
	draw_polyline(PackedVector2Array([tip, tip - n * 12.0 + side * 5.0, tip - n * 12.0 - side * 5.0, tip]), RING, 1.0, true)

## art19a A3: the enemy dots to draw now, as [[local point, radius], ...] (the boss first, then nearest first; tests read it).
func enemy_marks() -> Array:
	var out := []
	var p := _player()
	if p == null or not is_inside_tree():
		return out
	var me := Vector2(p.global_position.x, p.global_position.z)
	var centre := Vector2(SIZE, SIZE) * 0.5
	var found := []
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not is_instance_valid(n) or not n.is_inside_tree() or n.is_queued_for_deletion():
			continue
		var h = n.get("health")
		if h is Health and (h as Health).is_dead():
			continue
		var off := to_map(Vector2(n.global_position.x, n.global_position.z) - me, heading, ppm())
		if not clamp_square(off, ENEMY_INSET)[1]:
			continue
		var boss := n.is_in_group("boss")
		found.append([(0.0 if boss else 1.0e6) + off.length_squared(), centre + off, BOSS_R if boss else ENEMY_R])
	found.sort_custom(func(a, b): return a[0] < b[0])
	for f in found.slice(0, ENEMY_MAX):
		out.append([f[1], f[2]])
	return out

## art23 P1.2: the waiting packs' rings to draw now, as local points (tests read it).
func pack_marks() -> Array:
	var out := []
	var p := _player()
	if p == null or not is_inside_tree():
		return out
	var fp := get_tree().get_first_node_in_group("field_packs")
	if fp == null or not fp.has_method("waiting_centres"):
		return out
	var me := Vector2(p.global_position.x, p.global_position.z)
	var centre := Vector2(SIZE, SIZE) * 0.5
	for c in fp.waiting_centres():
		var off := to_map((c as Vector2) - me, heading, ppm())
		out.append(centre + (clamp_square(off, PACK_INSET)[0] as Vector2))
	return out

func _draw_packs() -> void:
	for c in pack_marks():
		draw_arc(c, PACK_R, 0.0, TAU, 18, INK, PACK_STROKE, true)

func _draw_enemies() -> void:
	for m in enemy_marks():
		draw_circle(m[0], m[1], LOCKED)

func _draw_north() -> void:
	var dir := Vector2(0, -1).rotated(-deg_to_rad(heading))
	var p: Vector2 = clamp_square(dir * SIZE, 10.0)[0] + Vector2(SIZE, SIZE) * 0.5
	var s := "N"
	var w := _bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(_bold, p + Vector2(-w * 0.5, 4.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LOCKED if locked else INK)

func _draw_teo() -> void:
	var p := _player()
	var c := Vector2(SIZE, SIZE) * 0.5
	var f := Vector2(0, -1)
	if p and p.body:
		var fy := p.body.rotation.y
		f = to_map(Vector2(sin(fy), cos(fy)), heading).normalized()
	var side := Vector2(-f.y, f.x)
	# art16 P1f (QA15-13): x1.4 (tip 11, back 8.5, half-width 8.5, notch 3.5) so the tip still reads at 640x360,
	# with a 1.5 px paper outline under it (the ink arrow sits on ink roads/houses too)
	var pts := PackedVector2Array([c + f * 11.0, c - f * 8.5 + side * 8.5, c - f * 3.5, c - f * 8.5 - side * 8.5])
	var rim := Color(PAPER.r, PAPER.g, PAPER.b, 1.0)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), rim, 3.0, true)
	draw_colored_polygon(pts, INK)
