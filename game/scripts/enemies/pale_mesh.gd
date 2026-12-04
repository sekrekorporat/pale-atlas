## Mesh builder for the Pale-born (art pass iteration 4). Everything is made here, in code: smooth lofted bodies
## along a spline (`loft`), ellipsoids, and membrane grids for wings. Vertex colour red = ink amount (0 paper, 1 ink),
## read by shaders/pale_chalk.gdshader. Usage: PaleMesh.new().loft([...]).ellipsoid(...).commit().
class_name PaleMesh
extends RefCounted

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func tri_count() -> int:
	return _i.size() / 3

static func _ink(r: Array) -> float:
	return float(r[3]) if r.size() > 3 else 0.0

## rings: Array of [Vector3 centre, float half-width, float half-height, (float ink)]. The tube runs through the
## centres (Catmull-Rom, `sub` steps between rings); end rings with a tiny radius close it.
func loft(rings: Array, seg := 12, sub := 3) -> PaleMesh:
	var n := rings.size()
	var P := PackedVector3Array()
	var RX := PackedFloat32Array()
	var RY := PackedFloat32Array()
	var INK := PackedFloat32Array()
	for i in n:
		var a: Array = rings[i]
		if i == n - 1:
			P.append(a[0])
			RX.append(float(a[1]))
			RY.append(float(a[2]))
			INK.append(_ink(a))
			break
		var b: Array = rings[i + 1]
		var pa: Array = rings[maxi(i - 1, 0)]
		var pb: Array = rings[mini(i + 2, n - 1)]
		for k in sub:
			var w := float(k) / sub
			P.append((a[0] as Vector3).cubic_interpolate(b[0], pa[0], pb[0], w))
			RX.append(maxf(cubic_interpolate(float(a[1]), float(b[1]), float(pa[1]), float(pb[1]), w), 0.001))
			RY.append(maxf(cubic_interpolate(float(a[2]), float(b[2]), float(pa[2]), float(pb[2]), w), 0.001))
			INK.append(lerpf(_ink(a), _ink(b), w))
	var m := P.size()
	var base := _v.size()
	var cols := seg + 1
	var side := Vector3.RIGHT
	var tangents: Array[Vector3] = []
	for i in m:
		var t := (P[mini(i + 1, m - 1)] - P[maxi(i - 1, 0)]).normalized()
		tangents.append(t)
		if i == 0:
			var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3(0, 0, 1)
			side = ref.cross(t).normalized()
		else:
			side = (side - t * side.dot(t)).normalized()
		var up := t.cross(side)
		for j in cols:
			var a := TAU * j / seg
			_v.append(P[i] + side * cos(a) * RX[i] + up * sin(a) * RY[i])
			_n.append(Vector3.ZERO)
			_uv.append(Vector2(float(j) / seg, float(i) / (m - 1)))
			_c.append(Color(INK[i], 0, 0, 1))
	for i in m - 1:
		for j in seg:
			var A := base + i * cols + j
			var B := A + 1
			var D := A + cols
			var C := D + 1
			_i.append_array(PackedInt32Array([A, D, B, B, D, C]))
			var nrm := (_v[B] - _v[A]).cross(_v[D] - _v[A])
			for idx in [A, B, C, D]:
				_n[idx] += nrm
	for i in m:
		var r0 := base + i * cols
		var seam := _n[r0] + _n[r0 + seg]
		_n[r0] = seam
		_n[r0 + seg] = seam
		for j in cols:
			var nn := _n[r0 + j]
			if RX[i] < 0.006 and RY[i] < 0.006:
				nn = tangents[i] * (-1.0 if i < m / 2 else 1.0)
			_n[r0 + j] = nn.normalized() if nn.length() > 0.000001 else tangents[i]
	return self

## A closed egg along Z: centre c, radii r, ink 0..1.
func ellipsoid(c: Vector3, r: Vector3, ink := 0.0, seg := 10, steps := 6) -> PaleMesh:
	var rings := []
	for k in steps + 1:
		var a := PI * k / steps
		var s := maxf(sin(a), 0.004)
		rings.append([c + Vector3(0, 0, -cos(a) * r.z), r.x * s, r.y * s, ink])
	return loft(rings, seg, 1)

static func _curve(pts: Array, u: float) -> Vector3:
	var n := pts.size()
	var f := clampf(u, 0.0, 1.0) * (n - 1)
	var i := mini(int(f), n - 2)
	var w := f - i
	var a: Vector3 = pts[i]
	var b: Vector3 = pts[i + 1]
	return a.cubic_interpolate(b, pts[maxi(i - 1, 0)], pts[mini(i + 2, n - 1)], w)

## A sheet between two curves (leading and trailing edge), UV = (along, across). `sx` = -1 mirrors it in X.
func membrane(lead: Array, trail: Array, nu := 16, nv := 6, sx := 1.0) -> PaleMesh:
	var base := _v.size()
	var cols := nv + 1
	for iu in nu + 1:
		var u := float(iu) / nu
		var a := _curve(lead, u)
		var b := _curve(trail, u)
		for iv in cols:
			var p := a.lerp(b, float(iv) / nv)
			p.x *= sx
			_v.append(p)
			_n.append(Vector3.UP)
			_uv.append(Vector2(u, float(iv) / nv))
			_c.append(Color(0, 0, 0, 1))
	for iu in nu:
		for iv in nv:
			var A := base + iu * cols + iv
			_i.append_array(PackedInt32Array([A, A + cols, A + 1, A + 1, A + cols, A + cols + 1]))
	return self

func commit() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## Mirror ring centres in X (for left/right limbs).
static func flip(rings: Array, sx: float) -> Array:
	if sx >= 0.0:
		return rings
	var out := []
	for r in rings:
		var q: Array = (r as Array).duplicate()
		var p: Vector3 = q[0]
		q[0] = Vector3(-p.x, p.y, p.z)
		out.append(q)
	return out
