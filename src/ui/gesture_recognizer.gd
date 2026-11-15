# STATUS: DONE
# PHASE: 7
# DEPENDS: none (pure functions)
# SPEC: Recognizes the four Utopia-style magic shapes from a finger stroke: lightning (zigzag), circle, triangle
#   (apex up) and V. Template matching on a resampled, size-normalised stroke. Open shapes match in either drawing
#   direction; closed shapes match from any start point and either direction. Circle vs triangle is decided by how
#   constant the radius from the centre is, so rounded triangles are still triangles.
class_name GestureRecognizer
extends RefCounted

const N := 48
const MIN_SCORE := 0.76          # 1.0 = identical to the template
const MIN_LENGTH := 60.0         # px of stroke length below which nothing is recognised
const CLOSED_RATIO := 0.38       # end-to-start gap / size below which a stroke counts as closed
const CIRCLE_CV := 0.13          # radius variation below this => only a circle is possible
const TRIANGLE_CV := 0.19        # radius variation above this => only a triangle is possible
const IDS: Array[String] = ["lightning", "circle", "triangle", "v"]
const TILTS: Array[float] = [0.0, -0.17, 0.17, -0.34, 0.34]   # radians (~ ±10°, ±20°)

static var _templates: Dictionary = {}

## Returns {"id": String ("" when nothing matched), "score": float}.
static func recognize(points: PackedVector2Array) -> Dictionary:
	var none := {"id": "", "score": 0.0}
	if points.size() < 5 or path_length(points) < MIN_LENGTH:
		return none
	var ext := _extent(points)
	if ext < 24.0:
		return none
	var closed := points[0].distance_to(points[points.size() - 1]) < CLOSED_RATIO * ext
	var cand := _normalize(_resample(points, N + 1 if closed else N))
	var allowed: Array[String] = []
	if closed:
		var cv := _radius_cv(cand)
		if cv < TRIANGLE_CV:
			allowed.append("circle")
		if cv > CIRCLE_CV:
			allowed.append("triangle")
	else:
		allowed = ["lightning", "v"]
	var best_id := ""
	var best := 0.0
	for id in allowed:
		var t: Dictionary = _template(id)
		var d := INF
		for ang in TILTS:   # a hand never draws perfectly upright: try small rotations too
			var rc := cand if ang == 0.0 else _rotated(cand, ang)
			var dd: float
			if bool(t["closed"]):
				dd = _closed_distance(rc, t["pts"])
			else:
				dd = _open_distance(rc, t["pts"])
			d = minf(d, dd)
		var score := 1.0 - d / 0.7071
		if score > best:
			best = score
			best_id = id
	if best < MIN_SCORE:
		return {"id": "", "score": best}
	return {"id": best_id, "score": best}

## Template polyline of a shape in the unit box (for drawing the on-screen guides).
static func guide(id: String) -> PackedVector2Array:
	match id:
		"circle":
			var out := PackedVector2Array()
			for i in 49:
				var a := TAU * float(i) / 48.0
				out.append(Vector2(sin(a), -cos(a)) * 0.5)
			return out
		"triangle":
			return PackedVector2Array([Vector2(0, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0, -0.5)])
		"v":
			return PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0, 0.5), Vector2(0.5, -0.5)])
		_:
			return PackedVector2Array([Vector2(0.3, -0.5), Vector2(-0.3, -0.05), Vector2(0.3, 0.05), Vector2(-0.3, 0.5)])

static func path_length(points: PackedVector2Array) -> float:
	var len := 0.0
	for i in range(1, points.size()):
		len += points[i - 1].distance_to(points[i])
	return len

static func _template(id: String) -> Dictionary:
	if _templates.has(id):
		return _templates[id]
	var closed := id == "circle" or id == "triangle"
	var pts := _normalize(_resample(guide(id), N + 1 if closed else N))
	if closed:
		pts.resize(N)   # drop the duplicated closing point
	var t := {"pts": pts, "closed": closed}
	_templates[id] = t
	return t

static func _extent(points: PackedVector2Array) -> float:
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	return maxf(hi.x - lo.x, hi.y - lo.y)

static func _resample(points: PackedVector2Array, n: int) -> PackedVector2Array:
	var total := path_length(points)
	var out := PackedVector2Array()
	if total <= 0.0001:
		for i in n:
			out.append(points[0])
		return out
	var step := total / float(n - 1)
	var acc := 0.0
	out.append(points[0])
	var prev := points[0]
	var i := 1
	while i < points.size() and out.size() < n:
		var cur := points[i]
		var seg := prev.distance_to(cur)
		if seg > 0.0 and acc + seg >= step:
			var q := prev + (cur - prev) * ((step - acc) / seg)
			out.append(q)
			prev = q
			acc = 0.0
		else:
			acc += seg
			prev = cur
			i += 1
	while out.size() < n:
		out.append(points[points.size() - 1])
	return out

static func _normalize(points: PackedVector2Array) -> PackedVector2Array:
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var centre := (lo + hi) * 0.5
	var size := maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.0001)
	var out := PackedVector2Array()
	for p in points:
		out.append((p - centre) / size)
	return out

static func _rotated(points: PackedVector2Array, angle: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p.rotated(angle))
	return out

static func _radius_cv(points: PackedVector2Array) -> float:
	var c := Vector2.ZERO
	for p in points:
		c += p
	c /= float(points.size())
	var mean := 0.0
	var radii := PackedFloat32Array()
	for p in points:
		var r := p.distance_to(c)
		radii.append(r)
		mean += r
	mean /= float(radii.size())
	if mean < 0.0001:
		return 0.0
	var var_sum := 0.0
	for r in radii:
		var_sum += (r - mean) * (r - mean)
	return sqrt(var_sum / float(radii.size())) / mean

static func _open_distance(cand: PackedVector2Array, tmpl: PackedVector2Array) -> float:
	var fwd := 0.0
	var rev := 0.0
	var n := tmpl.size()
	for i in n:
		fwd += cand[i].distance_to(tmpl[i])
		rev += cand[n - 1 - i].distance_to(tmpl[i])
	return minf(fwd, rev) / float(n)

static func _closed_distance(cand: PackedVector2Array, tmpl: PackedVector2Array) -> float:
	var n := tmpl.size()
	var best := INF
	for dir in 2:
		for shift in n:
			var sum := 0.0
			for i in n:
				var j := (i + shift) % n if dir == 0 else (shift - i + n) % n
				sum += cand[j].distance_to(tmpl[i])
				if sum >= best * n:
					break
			best = minf(best, sum / float(n))
	return best
