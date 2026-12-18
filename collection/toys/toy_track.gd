extends RefCounted
## A closed track a toy rides round (Toybox's train, truck and biplane; reusable): a loop of points, and a timetable
## (a speed, stops with a wait at each), so where a toy is on it is a plain function of the time. Two toys on one
## track run the same timetable some seconds apart.
##   var tr := ToyTrack.new()
##   tr.lay(ToyTrack.rounded([corner, corner, ...], 5.0))      # or ToyTrack.smooth([point, ...]) for a path in the air
##   tr.timetable(6.0, [[tr.nearest(a_station), 5.0], ...], 2.0)
##   var s := tr.along(t)                                     # metres round the loop at time t
##   tr.at(s), tr.dir(s)                                      # where that is, and which way the track runs there

const GAP := 0.5        # metres between the track's points (about)
const TICK := 0.05      # seconds between the timetable's rows

var pts := PackedVector3Array()
var length := 0.0
var lap := 1.0            # seconds for one lap, stops and all
var stops: Array = []     # each [s, wait, arrives, leaves] (seconds into the lap), in the order it reaches them
var speed := 1.0
var _gap := GAP
var _u := PackedFloat32Array()   # metres travelled since the lap began, every TICK (empty: no stops, a steady speed)
var _s0 := 0.0

## a loop through `corners`, each corner an arc of radius r (or as big as its two sides allow)
static func rounded(corners: Array, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := corners.size()
	for i in n:
		var a: Vector3 = corners[(i + n - 1) % n]
		var b: Vector3 = corners[i]
		var c: Vector3 = corners[(i + 1) % n]
		var d1 := (b - a).normalized()
		var d2 := (c - b).normalized()
		var ang := d1.angle_to(d2)
		if ang < 0.02:
			out.append(b)
			continue
		var tl := minf(r * tan(ang * 0.5), minf(a.distance_to(b), b.distance_to(c)) * 0.45)
		var rr := tl / tan(ang * 0.5)
		var p1 := b - d1 * tl
		var axis := d1.cross(d2).normalized()
		var mid := p1 + axis.cross(d1) * rr   # the arc's centre
		var steps := maxi(3, int(ceil(ang * rr / 0.4)))
		for k in steps + 1:
			out.append(mid + (p1 - mid).rotated(axis, ang * k / steps))
	return out

## a smooth loop through every point (Catmull-Rom: four points in a line give a dead straight run between the middle two)
static func smooth(through: Array, per := 16) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := through.size()
	for i in n:
		var p0: Vector3 = through[(i + n - 1) % n]
		var p1: Vector3 = through[i]
		var p2: Vector3 = through[(i + 1) % n]
		var p3: Vector3 = through[(i + 2) % n]
		for k in per:
			var t := k / float(per)
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	return out

## the loop through `raw` (closed: its last point runs on to its first), set out again in even steps
func lay(raw: PackedVector3Array) -> void:
	var n := raw.size()
	var acc := PackedFloat32Array([0.0])
	for i in n:
		acc.append(acc[i] + raw[i].distance_to(raw[(i + 1) % n]))
	length = acc[n]
	var m := maxi(8, int(round(length / GAP)))
	_gap = length / m
	pts.resize(m)
	var j := 0
	for i in m:
		var s := i * _gap
		while j < n - 1 and acc[j + 1] < s:
			j += 1
		var seg := acc[j + 1] - acc[j]
		pts[i] = raw[j].lerp(raw[(j + 1) % n], (s - acc[j]) / seg if seg > 1e-6 else 0.0)
	speed = 1.0
	lap = length
	stops = []
	_u = PackedFloat32Array()

func at(s: float) -> Vector3:
	var x := fposmod(s, length) / _gap
	var i := int(x) % pts.size()
	return pts[i].lerp(pts[(i + 1) % pts.size()], x - floorf(x))

func dir(s: float) -> Vector3:
	return (at(s + 0.4) - at(s - 0.4)).normalized()

## how far round the loop the point nearest p is
func nearest(p: Vector3) -> float:
	var best := 0
	var bd := INF
	for i in pts.size():
		var d := pts[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best * _gap

## at `v` m/s, stopping at each of `at_stops` ([s, seconds]), going no faster than a slow stretch's own speed
## inside it (`slow`: [from s, to s, m/s]), and pulling away and braking at `accel` m/s2. The lap begins as it
## arrives at the first stop (with none: as it leaves the first slow stretch).
func timetable(v: float, at_stops: Array = [], accel := 2.0, slow: Array = []) -> void:
	speed = v
	stops = []
	_u = PackedFloat32Array()
	if at_stops.is_empty() and slow.is_empty():
		lap = length / v
		return
	var list := at_stops.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_s0 = float(list[0][0]) if not list.is_empty() else float(slow[0][1])
	var marks: Array = []   # the stops as metres on from the start, the first again at the lap's end: [u, wait]
	for st in list:
		marks.append([fposmod(float(st[0]) - _s0, length), float(st[1])])
	if not marks.is_empty():
		marks.append([length, 0.0])
	var zones: Array = []   # the slow stretches the same way, and next lap's (to brake for): [from, to, speed]
	for z in slow:
		var long := fposmod(float(z[1]) - float(z[0]), length)
		var u0 := fposmod(float(z[0]) - _s0, length)
		if u0 + long > length + 0.01:
			u0 -= length   # (it runs over the start)
		for lap_n in 2:
			zones.append([u0 + length * lap_n, u0 + long + length * lap_n, float(z[2])])
	var t := 0.0
	var u := 0.0
	var vel := 0.0 if not marks.is_empty() else float(slow[0][2])
	var hold := 0.0
	var k := 0
	var next_row := 0.0
	const DT := 1.0 / 240.0
	if not marks.is_empty():
		hold = float(marks[0][1])
		stops.append([_s0, hold, 0.0, hold])
		k = 1
	while u < length - 0.003:
		while next_row <= t:
			_u.append(u)
			next_row += TICK
		t += DT
		if hold > 0.0:
			hold -= DT
			continue
		var lim := v
		for z in zones:
			if u >= float(z[0]) and u < float(z[1]):
				lim = minf(lim, float(z[2]))
			elif u < float(z[0]):
				lim = minf(lim, sqrt(float(z[2]) * float(z[2]) + 2.0 * accel * (float(z[0]) - u)))
		if k < marks.size():
			lim = minf(lim, sqrt(2.0 * accel * maxf(float(marks[k][0]) - u, 0.0)) + 0.02)
		vel = minf(vel + accel * DT, lim)
		u += vel * DT
		if k < marks.size() and float(marks[k][0]) - u < 0.003:
			u = float(marks[k][0])
			vel = 0.0
			if k < marks.size() - 1:
				hold = float(marks[k][1])
				stops.append([fposmod(_s0 + u, length), hold, t, t + hold])
			k += 1
	while next_row < t:
		_u.append(length)
		next_row += TICK
	_u.append(length)
	lap = (_u.size() - 1) * TICK

## metres round the loop at time t
func along(t: float) -> float:
	if _u.is_empty():
		return fposmod(t * speed, length)
	var x := fposmod(t, lap) / TICK
	var i := mini(int(x), _u.size() - 2)
	return fposmod(_s0 + lerpf(_u[i], _u[i + 1], x - i), length)

## the stop it is waiting at at time t and the seconds till it leaves ([-1, 0.0] between stops)
func waiting(t: float) -> Array:
	var tt := fposmod(t, lap)
	for i in stops.size():
		if tt >= float(stops[i][2]) and tt < float(stops[i][3]):
			return [i, float(stops[i][3]) - tt]
	return [-1, 0.0]
