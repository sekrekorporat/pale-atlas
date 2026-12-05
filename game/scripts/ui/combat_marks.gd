## art18 P1b/P1c (spec 18 MAIN, "a hit you can read"): the 2D combat layer, made by hud.gd. Group "combat_marks",
## process_mode ALWAYS. Drawn in screen space so the same pixels read from every camera (orbit, top-down, side).
## - NUMBERS (Fx.number hands over here): digits 13-16 px at 1280x720 (light, cream, 2 px ink outline), x1.3 and lamp
##   amber for amount >= 18 (finisher 20, heavy 32). BESIDE the target: left edge 14 px right of its screen box, top
##   level with the box top (the left side when there is no room). A new number takes the lowest slot, older ones move
##   up one line (pitch 1.3 x height), at most 5 per target. Life 0.9 s (real time: the hit-stop does not hold them),
##   drift <= 10 px, alpha 1 until the last 0.25 s, pop 1.25 -> 1.0 in 0.07 s. Hidden while the tree is paused.
## - LOCK BRACKETS: four corners round the locked enemy's screen box + 8 px (box clamped 44..260 px a side), arms 25 %
##   of the side, 2 px lamp amber on a 4 px ink line; snap 1.4 -> 1.0 in 0.12 s on lock, jump on a switch. Nothing
##   over the middle 60 % of the box. (The old amber ring 2 m over the target is gone: player.gd.)
## - ENEMY HP BAR: the locked enemy and any non-boss enemy hit in the last 3 s. clamp(0.5 x box width, 44, 90) x 4 px,
##   1 px ink frame, lower edge 12 px above the brackets' top; cream fill; the lost chunk stays amber 0.25 s, then
##   drains in 0.15 s. No name, no level. The boss keeps his top bar only (brackets yes, mini bar no).
## Real game: numbers 11-13 px stacking beside the target ~0.9 s (Automata LgRIzMbgv38 @ 0:10:00), four corner brackets
## on the lock target (automata GUIDE §2 @ 9:01), a mini health bar over the engaged enemy (GUIDE §3; QA 17 (a)).
class_name CombatMarks
extends Control

const NUM_FONT := 20 # digits ~14.5 px tall at 1280x720
const NUM_BIG := 1.3
const NUM_OUTLINE := 6 # art19 P3f (was 4; QA18 render: contrast 0.28 -> 0.32 top / 0.34 chase)
const NUM_LIFE := 0.9
const NUM_FADE := 0.25
const NUM_DRIFT := 8.0
const NUM_POP := 1.25
const NUM_POP_T := 0.07
const NUM_GAP := 14.0
const NUM_PITCH := 1.3
const NUM_MAX := 5
const DIGIT_K := 0.72 # cap height / font size of the fallback font (measured on look_hit frames)
const BOX_MIN := 44.0
const BOX_MAX := 260.0
const BR_GROW := 8.0
const BR_ARM := 0.25
const BR_SNAP := 1.4
const BR_SNAP_T := 0.12
const BAR_H := 4.0
const BAR_LIFT := 12.0
const BAR_SHOW := 3.0
const BAR_HOLD := 0.25
const BAR_DRAIN := 0.15
const CREAM := Color(0.97, 0.95, 0.88)
const AMBER := Color(1.0, 0.70, 0.35)
const INK := Color(0.07, 0.07, 0.09)

## [{target, pos, text, color, big, age}]
var numbers: Array = []
## instance_id -> {node, frac, lag, hold, speed, last_hit}
var bars := {}
var _font: Font
var _lock: Node3D
var _clock := 0.0 # unscaled seconds (stops while frozen or paused): the 3 s "recently hit" window runs on it
var _lock_t := 1.0
var _aabbs := {}

func _ready() -> void:
	name = "CombatMarks"
	add_to_group("combat_marks")
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font

static func is_big(amount: float) -> bool:
	return amount >= 18.0

static func digit_px(big: bool) -> float:
	return NUM_FONT * (NUM_BIG if big else 1.0) * DIGIT_K

## Nearest enemy within 1 m (flat) of the hit position, else null.
func _target_for(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 1.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and (e as Node3D).is_inside_tree():
			var d := Vector2(pos.x - e.global_position.x, pos.z - e.global_position.z).length()
			if d <= bd:
				bd = d
				best = e
	return best

func add_number(pos: Vector3, amount: float, color := Color(1, 1, 1)) -> void:
	var tgt := _target_for(pos)
	var big := is_big(amount)
	var col: Color = AMBER if big else CREAM
	if color != Color(1, 1, 1) and not big:
		col = color # a coloured caller (ember shot) keeps its colour
	numbers.push_front({"target": tgt, "pos": pos, "text": str(int(round(amount))), "color": col, "big": big, "age": 0.0})
	if tgt != null:
		var mine := 0
		for i in range(numbers.size() - 1, -1, -1):
			if numbers[i]["target"] == tgt:
				mine += 1
		while mine > NUM_MAX:
			for i in range(numbers.size() - 1, -1, -1):
				if numbers[i]["target"] == tgt:
					numbers.remove_at(i)
					mine -= 1
					break
		_touch_bar(tgt)
	queue_redraw()

func _touch_bar(e: Node3D) -> void:
	var id := e.get_instance_id()
	if not bars.has(id):
		var f := _hp_frac(e)
		bars[id] = {"node": e, "frac": f, "lag": f, "hold": 0.0, "speed": 0.0, "last_hit": 0.0}
	bars[id]["last_hit"] = _clock

func _hp_frac(e: Node) -> float:
	var h = e.get("health")
	if h == null or not is_instance_valid(h):
		return 1.0
	return clampf(float(h.hp) / maxf(float(h.max_hp), 1.0), 0.0, 1.0)

## The enemy's body on screen (viewport pixels), from the merged AABB of its meshes, clamped to 44..260 px a side.
## Empty Rect2 when it is behind the camera.
func screen_box(e: Node3D) -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(e):
		return Rect2()
	var id := e.get_instance_id()
	var ab: AABB
	if _aabbs.has(id):
		ab = _aabbs[id]
	else:
		var inv := e.global_transform.affine_inverse()
		var first := true
		for vi in e.find_children("*", "GeometryInstance3D", true, false):
			var g := vi as GeometryInstance3D
			if g == null or not g.visible or g.top_level or not (g is MeshInstance3D):
				continue
			var la: AABB = (inv * g.global_transform) * g.get_aabb()
			if la.size.length() > 6.0:
				continue # a stray big helper (shadow disc, tell ring) is not the body
			ab = la if first else ab.merge(la)
			first = false
		if first:
			ab = AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 1.0, 0.8))
		_aabbs[id] = ab
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var xf := e.global_transform
	for i in 8:
		var p: Vector3 = xf * ab.get_endpoint(i)
		if cam.is_position_behind(p):
			return Rect2()
		var s := cam.unproject_position(p)
		lo = lo.min(s)
		hi = hi.max(s)
	var r := Rect2(lo, hi - lo)
	var c := r.get_center()
	var sz := Vector2(clampf(r.size.x, BOX_MIN, BOX_MAX), clampf(r.size.y, BOX_MIN, BOX_MAX))
	return Rect2(c - sz * 0.5, sz)

func _process(delta: float) -> void:
	# unscaled time: the hit-stop (time_scale 0.05) does not hold the numbers; frozen (look scene) or paused does
	var dt := delta / Engine.time_scale if Engine.time_scale > 0.001 else 0.0
	if Fx.frozen or get_tree().paused:
		dt = 0.0
	dt = minf(dt, 0.1)
	_clock += dt
	for i in range(numbers.size() - 1, -1, -1):
		numbers[i]["age"] += dt
		var t = numbers[i]["target"]
		if t != null and not is_instance_valid(t):
			# art19 P6 (QA18-06): a dead enemy is freed after DISSOLVE_TIME 0.55 s, before NUM_LIFE 0.9 s; the killing
			# number stays, drawn from its stored hit pos + NUM_GAP
			numbers[i]["target"] = null
		if numbers[i]["age"] >= NUM_LIFE:
			numbers.remove_at(i)
	var player := get_tree().get_first_node_in_group("player")
	var lk: Node3D = null
	if player != null and is_instance_valid(player.get("lock_target")):
		lk = player.lock_target
	if lk != _lock:
		_lock_t = 0.0 if _lock == null else BR_SNAP_T # a fresh lock snaps in, a switch jumps
		_lock = lk
	_lock_t = minf(_lock_t + dt, BR_SNAP_T)
	if lk != null and not lk.is_in_group("boss"):
		_touch_bar_soft(lk)
	var nows := _clock
	for id in bars.keys():
		var b: Dictionary = bars[id]
		var e = b["node"]
		if not is_instance_valid(e):
			bars.erase(id)
			continue
		var f := _hp_frac(e)
		if f < b["frac"] - 0.0001:
			b["lag"] = maxf(b["lag"], b["frac"])
			b["hold"] = BAR_HOLD
			b["speed"] = 0.0
		b["frac"] = f
		if b["hold"] > 0.0:
			b["hold"] = maxf(b["hold"] - dt, 0.0)
		elif b["lag"] > f:
			if b["speed"] <= 0.0:
				b["speed"] = (b["lag"] - f) / BAR_DRAIN
			b["lag"] = maxf(b["lag"] - b["speed"] * dt, f)
		else:
			b["lag"] = f
		if e != lk and nows - float(b["last_hit"]) > BAR_SHOW + 0.5 and b["hold"] <= 0.0:
			bars.erase(id)
	visible = not get_tree().paused
	queue_redraw()

func _touch_bar_soft(e: Node3D) -> void:
	var id := e.get_instance_id()
	if not bars.has(id):
		var f := _hp_frac(e)
		bars[id] = {"node": e, "frac": f, "lag": f, "hold": 0.0, "speed": 0.0, "last_hit": -100.0}

func _draw() -> void:
	var hide_marks := Fx.debug_hide.has("marks")
	var hide_nums := Fx.debug_hide.has("number")
	var nows := _clock
	if not hide_marks:
		if is_instance_valid(_lock):
			var bx := screen_box(_lock)
			if bx.size.x > 0.0:
				var k := lerpf(BR_SNAP, 1.0, clampf(_lock_t / BR_SNAP_T, 0.0, 1.0))
				var B := bx.grow(BR_GROW)
				B = Rect2(B.get_center() - B.size * 0.5 * k, B.size * k)
				_brackets(B)
		for id in bars:
			var b: Dictionary = bars[id]
			var e: Node3D = b["node"]
			if not is_instance_valid(e) or e.is_in_group("boss"):
				continue
			var h = e.get("health")
			if h != null and is_instance_valid(h) and h.is_dead():
				continue
			if e != _lock and nows - float(b["last_hit"]) > BAR_SHOW:
				continue
			var bx2 := screen_box(e)
			if bx2.size.x <= 0.0:
				continue
			_bar(bx2, b["frac"], b["lag"])
	if hide_nums:
		return
	var slots := {}
	for n in numbers:
		var tgt = n["target"]
		var key = tgt.get_instance_id() if tgt != null else -1
		var slot: int = slots.get(key, 0)
		slots[key] = slot + 1
		_number(n, slot)

func _brackets(B: Rect2) -> void:
	var ax := B.size.x * BR_ARM
	var ay := B.size.y * BR_ARM
	var cs := [[B.position, Vector2(1, 0), Vector2(0, 1)],
		[Vector2(B.end.x, B.position.y), Vector2(-1, 0), Vector2(0, 1)],
		[Vector2(B.position.x, B.end.y), Vector2(1, 0), Vector2(0, -1)],
		[B.end, Vector2(-1, 0), Vector2(0, -1)]]
	for pass_i in 2:
		var col: Color = INK if pass_i == 0 else AMBER
		var w := 4.0 if pass_i == 0 else 2.0
		for c in cs:
			var p: Vector2 = c[0]
			draw_line(p - c[1] * (w * 0.5 if pass_i == 0 else 0.0), p + c[1] * ax, col, w)
			draw_line(p - c[2] * (w * 0.5 if pass_i == 0 else 0.0), p + c[2] * ay, col, w)

func _bar(bx: Rect2, frac: float, lag: float) -> void:
	var B := bx.grow(BR_GROW)
	var w := clampf(0.5 * bx.size.x, 44.0, 90.0)
	var x0: float = round(B.get_center().x - w * 0.5)
	var y1: float = round(B.position.y - BAR_LIFT)
	var r := Rect2(x0, y1 - BAR_H, w, BAR_H)
	draw_rect(r.grow(1.0), INK)
	draw_rect(r, Color(0.16, 0.16, 0.18))
	if lag > frac:
		draw_rect(Rect2(r.position.x + w * frac, r.position.y, w * (lag - frac), BAR_H), AMBER)
	draw_rect(Rect2(r.position, Vector2(w * frac, BAR_H)), CREAM)

func number_rect(n: Dictionary, slot: int) -> Rect2:
	var big: bool = n["big"]
	var fs := int(round(NUM_FONT * (NUM_BIG if big else 1.0)))
	var dh := digit_px(big)
	var tw := _font.get_string_size(n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var vw := get_viewport_rect().size.x
	var tgt = n["target"]
	var top := 0.0
	var x := 0.0
	if tgt != null and is_instance_valid(tgt):
		var bx := screen_box(tgt)
		if bx.size.x <= 0.0:
			return Rect2()
		x = bx.end.x + NUM_GAP
		if x + tw > vw - 4.0:
			x = bx.position.x - NUM_GAP - tw
		top = bx.position.y
	else:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.is_position_behind(n["pos"]):
			return Rect2()
		var s := cam.unproject_position(n["pos"])
		x = s.x + NUM_GAP
		top = s.y - dh
	top -= slot * NUM_PITCH * dh
	top -= NUM_DRIFT * clampf(n["age"] / NUM_LIFE, 0.0, 1.0)
	return Rect2(x, top, tw, dh)

func _number(n: Dictionary, slot: int) -> void:
	var r := number_rect(n, slot)
	if r.size.x <= 0.0:
		return
	var big: bool = n["big"]
	var age: float = n["age"]
	var pop := lerpf(NUM_POP, 1.0, clampf(age / NUM_POP_T, 0.0, 1.0))
	var fs := int(round(NUM_FONT * (NUM_BIG if big else 1.0) * pop))
	var a := clampf((NUM_LIFE - age) / NUM_FADE, 0.0, 1.0)
	var dh := digit_px(big) * pop
	var col: Color = n["color"]
	col.a = a
	var ink := INK
	ink.a = a
	# baseline so the digits' top sits at r.position.y (pop grows round the digits' middle)
	var mid_y := r.position.y + digit_px(big) * 0.5
	var base := Vector2(r.position.x - (r.size.x * (pop - 1.0)) * 0.5, mid_y + dh * 0.5)
	draw_string_outline(_font, base, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NUM_OUTLINE, ink)
	draw_string(_font, base, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## For tests: rects of the numbers on screen, newest first.
func number_rects() -> Array:
	var out := []
	var slots := {}
	for n in numbers:
		var tgt = n["target"]
		var key = tgt.get_instance_id() if tgt != null else -1
		var slot: int = slots.get(key, 0)
		slots[key] = slot + 1
		out.append(number_rect(n, slot))
	return out
