extends RefCounted
## Lighthouse Cove's building kit (plan_lighthouse_cove.md, phase 2): everything built of boxes and prisms, drawn as one
## merged mesh per finish (a handful of draw calls for the whole village) with its colliders on one StaticBody3D per
## finish (layer 1, so the bots' navmesh bakes from them). Each finish knows what it's made of for footsteps and shots.
## The buildings (walls with doors and windows cut out, floors, gable and flat roofs, stairs inside) are made from the
## same pieces, so every cottage is different but they belong together.

## (Pete, 13 Dec: "Make the doorways wider on cove so it's easier to get in and out of buildings") 2.6 m, was 1.6; where
## a window, the stairs inside or the wall's end leave less room a door is as wide as fits and slides along to it
## (building(): DOOR_GAP clear of the next opening or stair, DOOR_END of the corner), never narrower than DOOR_W_MIN,
## the old width
const DOOR_W := 2.6
const DOOR_W_MIN := 1.6
const DOOR_GAP := 0.4         # (the frames: 0.16 a side, and some wall between)
const DOOR_END := 0.95        # (the corner's quoins, 0.71 along each face, and the frame)
const STAIR_NEAR := 1.2       # (a stair or the cellar's hole this near a wall's inside face is in the way of a door in it)
const DOOR_H := 2.6
## windows people use are the Mansion's size (DESIGN.md §9c, plan section "What doesn't change")
const WIN_W := 4.4
const WIN_H := 3.0
const SILL := 0.75   # (over the bots' 0.5 m step: they don't try to walk through a window; you vault it)
const STOREY := 4.2           # floor to floor (a 3.3 m window on a 0.45 m sill fits under it)
const WALL := 0.3
const ROOF_PITCH := 25.0      # degrees: walkable (the map's slope is 50)

## finish: [colour, roughness, footstep / shot kind]
const FINISH := {
	"stone": ["#b8ae9c", 0.9, "stone"],       # the harbour, terrace walls, stairways
	"cobble": ["#9c9487", 0.95, "stone"],     # lanes and the quay's top
	"rock": ["#a1907a", 0.95, "stone"],       # the caves' roofs, the headland's blocks
	"wood": ["#8a6a48", 0.85, "wood"],        # the pier, bridges, the wreck
	"wood_dark": ["#5e4632", 0.85, "wood"],
	"slate": ["#56606b", 0.8, "stone"],       # roofs
	"slate_dark": ["#3d4249", 0.8, "stone"],  # (the fourth review, 11 Dec: every roof was the one slate) roofs: a darker slate,
	"slate_plum": ["#6d5a70", 0.8, "stone"],  # the purple-grey of Delabole slate,
	"slate_sage": ["#5d7264", 0.8, "stone"],  # a green-grey,
	"tile": ["#b3593d", 0.75, "stone"],       # and clay pantiles; also the clay ridge tiles on some slate roofs
	"white": ["#efece4", 0.7, "stone"],       # the lighthouse, keeper's cottage
	"red": ["#c8423b", 0.7, "stone"],         # the lighthouse's bands
	"blue": ["#8fb8d6", 0.85, "stone"],       # cottage pastels
	"coral": ["#e9a08a", 0.85, "stone"],
	"cream": ["#efe2bf", 0.85, "stone"],
	"mint": ["#a8d3b8", 0.85, "stone"],
	"yellow": ["#f0cf74", 0.85, "stone"],
	"sand": ["#e4cf9f", 0.95, "grass"],
	"turf": ["#7fa55a", 0.95, "grass"],      # the clifftop over the caves (the ground's own grass: cove.gd looks)
	"metal": ["#6f7780", 0.5, "stone"],
	"trim": ["#f7f3ea", 0.6, "wood"],      # (phase 5) window and door frames, fascias, brackets
	"navy": ["#3f5f80", 0.6, "wood"],      # shutters and doors
	"sage": ["#6e9479", 0.6, "wood"],
	"berry": ["#b4505a", 0.6, "wood"],
	"leaf": ["#5d8c45", 0.9, "grass"],     # window boxes' plants
	"bloom": ["#f2a0b8", 0.8, "grass"],
	"bloom2": ["#f6d25c", 0.8, "grass"],
	"glass": ["#cfeaf2", 0.04, "stone"],    # the lighthouse's lamp room (see-through)
	"lamp": ["#fff0b8", 0.3, "stone"],     # its lamp (lit), the quay's lanterns
	"brass": ["#d9a441", 0.35, "stone"],    # the chapel's bell
}

var root: Node3D
var _st := {}            # finish -> SurfaceTool
var _body := {}          # finish -> StaticBody3D
var _mat := {}
var looks := {}               # finish -> a material of the map's own in place of the plain one (the rock look)
var aabbs: Array[AABB] = []     # every solid piece's box (floor_at, keeping spots clear)
var chimneys: Array[Vector3] = []   # the top of every chimney pot (cove.gd puts smoke on some)
var flat_tops: Array[AABB] = [] # level pieces (floors, roofs, decks) for floor_at
var stairs: Array = []          # each solid stair's top: [a-, a+, b+, b-] (stair_fill)
var pieces := 0
var tris := 0

func _init(r: Node3D) -> void:
	root = r

## how each finish is drawn (cove_build.gdshader): 0 limewash, 1 cut stone, 2 slates, 3 boards, 4 cobbles, 5 plain
const PATTERN := {"stone": 1, "cobble": 4, "wood": 3, "wood_dark": 3, "slate": 2, "slate_dark": 2, "slate_plum": 2, "slate_sage": 2, "tile": 2, "metal": 5, "sand": 5, "rock": 1, "navy": 3, "sage": 3, "berry": 3, "leaf": 5, "bloom": 5, "bloom2": 5, "trim": 5, "brass": 5}
const BUILD := preload("res://level/cove_build.gdshader")
const Materials := preload("res://level/materials.gd")

func material(finish: String) -> Material:
	if not _mat.has(finish) and finish in ["glass", "lamp"]:
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(String(FINISH[finish][0]))
		if finish == "glass":
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color.a = 0.22
			g.roughness = 0.04
			g.metallic = 0.3
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
		else:
			g.emission_enabled = true
			g.emission = Color(1.0, 0.86, 0.5)
			g.emission_energy_multiplier = 3.0
			Materials.lift(g)   # (G1: glows as before over the 1.8 threshold)
		_mat[finish] = g
	if not _mat.has(finish):
		var f: Array = FINISH[finish]
		var m := ShaderMaterial.new()
		m.shader = BUILD
		m.set_shader_parameter("colour", Color(String(f[0])))
		m.set_shader_parameter("rough", float(f[1]))
		m.set_shader_parameter("pattern", int(PATTERN.get(finish, 0)))
		m.set_shader_parameter("metal", 0.6 if finish in ["metal", "brass"] else 0.0)
		m.set_shader_parameter("tint", 0.12 if finish in ["slate", "slate_dark", "slate_plum", "slate_sage", "tile", "wood", "wood_dark"] else 0.08)
		_mat[finish] = m
	return _mat[finish]

func _tool(finish: String) -> SurfaceTool:
	if not _st.has(finish):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[finish] = st
	return _st[finish]

func body(finish: String) -> StaticBody3D:
	if not _body.has(finish):
		var b := StaticBody3D.new()
		b.name = "Cove_" + finish
		b.set_meta("surface", String(FINISH[finish][2]))
		b.set_meta("finish", finish)
		root.add_child(b)
		_body[finish] = b
	return _body[finish]

## a box: its middle, its size and its turn; solid ones get a collider
func box(c: Vector3, size: Vector3, finish: String, basis := Basis(), solid := true) -> void:
	if size.x <= 0.01 or size.y <= 0.01 or size.z <= 0.01:
		return
	var xf := Transform3D(basis, c)
	var h := size * 0.5
	var st := _tool(finish)
	# six faces, outward normals
	var faces := [
		[Vector3(1, 0, 0), [Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(1, -1, 1)]],
		[Vector3(-1, 0, 0), [Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)]],
		[Vector3(0, 1, 0), [Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1)]],
		[Vector3(0, -1, 0), [Vector3(-1, -1, 1), Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1)]],
		[Vector3(0, 0, 1), [Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(-1, -1, 1)]],
		[Vector3(0, 0, -1), [Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, -1, -1)]],
	]
	for f in faces:
		var n: Vector3 = (basis * (f[0] as Vector3)).normalized()
		var q: Array = f[1]
		var v: Array[Vector3] = []
		for k in 4:
			v.append(xf * ((q[k] as Vector3) * h))
		_quad(st, v, n, size, f[0])
	pieces += 1
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.transform = xf
		body(finish).add_child(cs)
		var ab := xf * AABB(-h, size)
		aabbs.append(ab)
		if basis.y.is_equal_approx(Vector3.UP):   # (level, or only turned about the upright: its top is flat)
			flat_tops.append(ab)

func _quad(st: SurfaceTool, v: Array[Vector3], n: Vector3, size: Vector3, local_n: Vector3) -> void:
	# a 1 m grid in the texture coordinates (for the art pass); faces wound so the outside shows
	var uv := [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
	var su := size.x if absf(local_n.x) < 0.5 else size.z
	var sv := size.y if absf(local_n.y) < 0.5 else size.z
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_normal(n)
		st.set_uv((uv[k] as Vector2) * Vector2(su, sv))
		st.add_vertex(v[k])
	tris += 2

## a gable end: a triangle of wall (width along `along`, from the eave height up to the ridge) of thickness t
func gable(base_mid: Vector3, along: Vector3, width: float, rise: float, t: float, finish: String) -> void:
	var a := along.normalized()
	var out := Vector3(a.z, 0, -a.x)
	var pts := []
	for s in [-0.5, 0.5]:
		var o: Vector3 = out * t * s
		pts.append([base_mid - a * width * 0.5 + o, base_mid + a * width * 0.5 + o, base_mid + Vector3.UP * rise + o])
	var st := _tool(finish)
	# (both faces of each triangle, facing out and in: a gable is seen from outside and from the loft)
	for tr in pts:
		for flip in [false, true]:
			var p0: Vector3 = tr[0]
			var p1: Vector3 = tr[2] if flip else tr[1]
			var p2: Vector3 = tr[1] if flip else tr[2]
			var n := (p1 - p0).cross(p2 - p0).normalized()
			for p in [p0, p2, p1]:
				st.set_normal(n)   # (as _quad: this winding shows the side n points to)
				st.set_uv(Vector2(p.x + p.z, p.y))
				st.add_vertex(p)
			tris += 1
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = PackedVector3Array([pts[0][0], pts[0][1], pts[0][2], pts[1][0], pts[1][1], pts[1][2]])
	cs.shape = cv
	body(finish).add_child(cs)
	pieces += 1

## a slab tilted to run from a (its top surface's middle at one end) to b (at the other), width across, thick below
## (stairs, ramps, roofs, the slipway)
func ramp(a: Vector3, b: Vector3, width: float, thick: float, finish: String, solid := true) -> void:
	var d := b - a
	var run := Vector3(d.x, 0, d.z)
	var along := d.normalized()
	var side := Vector3(run.z, 0, -run.x).normalized()
	var up := along.cross(side).normalized()   # (side × up = along: a right-handed turn)
	if up.y < 0.0:
		side = -side
		up = -up
	var basis := Basis(side, up, along)
	box((a + b) * 0.5 - up * thick * 0.5, Vector3(width, thick, d.length() + 0.1), finish, basis, solid)

## a flight of steps out of doors: solid from its slope down to base_y (nobody gets under it), a to b as ramp(); its
## collider is the smooth slope, its look the steps (steps false: a smooth slope to look at too, the slipway)
func stair(a: Vector3, b: Vector3, width: float, finish: String, base_y := INF, steps := true) -> void:
	if base_y == INF:
		base_y = minf(a.y, b.y) - 0.6
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var side := Vector3(run.z, 0, -run.x).normalized() * width * 0.5
	var top: Array[Vector3] = [a - side, a + side, b + side, b - side]
	var bot: Array[Vector3] = []
	for p in top:
		bot.append(Vector3(p.x, base_y, p.z))
	var mid := Vector3.ZERO
	for p in top + bot:
		mid += p / 8.0
	var st := _tool(finish)
	if steps and absf(b.y - a.y) > 0.3:
		_steps(st, a, b, side, base_y)
		# its underside (12 Dec: from under the lighthouse's flights you looked up into the open shell of the steps)
		_face(st, [bot[0], bot[1], bot[2], bot[3]], Vector3.DOWN)
	else:
		_wedge(st, top, bot, mid)
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = PackedVector3Array(top + bot)
	cs.shape = cv
	body(finish).add_child(cs)
	pieces += 1
	var ab := AABB(top[0], Vector3.ZERO)
	for p in top + bot:
		ab = ab.expand(p)
	aabbs.append(ab)
	stairs.append(top)

## (the review, 10 Dec: the flights were drawn as smooth slopes) the steps drawn: a tread every ~22 cm of rise, its
## riser and its sides down to base_y; each tread level with the slope at its middle, so feet on the collider's slope
## are never more than half a step off it
func _steps(st: SurfaceTool, a: Vector3, b: Vector3, side: Vector3, base_y: float) -> void:
	var n := maxi(2, roundi(absf(b.y - a.y) / 0.22))
	var fwd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var sn := side.normalized()
	var y_prev := base_y
	for i in n:
		var p0 := Vector3(lerpf(a.x, b.x, float(i) / n), 0, lerpf(a.z, b.z, float(i) / n))
		var p1 := Vector3(lerpf(a.x, b.x, float(i + 1) / n), 0, lerpf(a.z, b.z, float(i + 1) / n))
		var y := lerpf(a.y, b.y, (i + 0.5) / n)
		var l0 := p0 - side
		var r0 := p0 + side
		var l1 := p1 - side
		var r1 := p1 + side
		var u := Vector3.UP
		_face(st, [l0 + u * y, r0 + u * y, r1 + u * y, l1 + u * y], Vector3.UP)
		_face(st, [l0 + u * base_y, l0 + u * y, l1 + u * y, l1 + u * base_y], -sn)
		_face(st, [r0 + u * base_y, r0 + u * y, r1 + u * y, r1 + u * base_y], sn)
		# the riser at this tread's near edge (the flight's foot below the first), facing down the flight
		var lo := minf(y_prev, y)
		var hi := maxf(y_prev, y)
		_face(st, [l0 + u * lo, r0 + u * lo, r0 + u * hi, l0 + u * hi], -fwd if (y >= y_prev or i == 0) else fwd)
		y_prev = y
		if i == n - 1:
			_face(st, [l1 + u * base_y, r1 + u * base_y, r1 + u * y, l1 + u * y], fwd)

## one flat four-cornered face drawn facing n (clockwise seen from the front, as _quad)
func _face(st: SurfaceTool, q: Array, n: Vector3) -> void:
	var v0: Vector3 = q[0]
	var v1: Vector3 = q[1]
	var v2: Vector3 = q[2]
	var v3: Vector3 = q[3]
	var tri := [v0, v2, v1, v0, v3, v2]
	if (v2 - v0).cross(v1 - v0).dot(n) > 0.0:
		tri = [v0, v1, v2, v0, v2, v3]
	for p in tri:
		st.set_normal(n)
		st.set_uv(Vector2((p as Vector3).x + (p as Vector3).z, (p as Vector3).y) if absf(n.y) < 0.5 else Vector2((p as Vector3).x, (p as Vector3).z))
		st.add_vertex(p)
	tris += 2

## the flight as one smooth wedge (a slipway)
func _wedge(st: SurfaceTool, top: Array[Vector3], bot: Array[Vector3], mid: Vector3) -> void:
	for q in [[top[0], top[1], top[2], top[3]], [bot[3], bot[2], bot[1], bot[0]], [top[0], bot[0], bot[1], top[1]],
			[top[1], bot[1], bot[2], top[2]], [top[2], bot[2], bot[3], top[3]], [top[3], bot[3], bot[0], top[0]]]:
		var v0: Vector3 = q[0]
		var v1: Vector3 = q[1]
		var v2: Vector3 = q[2]
		var v3: Vector3 = q[3]
		var n := (v1 - v0).cross(v2 - v0).normalized()
		var c := (v0 + v1 + v2 + v3) * 0.25
		if n.dot(c - mid) < 0.0:   # (outward)
			n = -n
		var tri := [v0, v2, v1, v0, v3, v2]   # (clockwise seen from outside, as _quad)
		if (v2 - v0).cross(v1 - v0).dot(n) > 0.0:
			tri = [v0, v1, v2, v0, v2, v3]
		for p in tri:
			st.set_normal(n)
			st.set_uv(Vector2((p as Vector3).x + (p as Vector3).z, (p as Vector3).y) if absf(n.y) < 0.5 else Vector2((p as Vector3).x, (p as Vector3).z))
			st.add_vertex(p)
		tris += 2

## a flat convex piece of surface (3 or 4 points, in order round it) facing out_n: drawn, and solid unless told not
## (the caves' roofs, ceilings and the lintels over their mouths)
var _faces := {}   # finish -> PackedVector3Array: every face() piece's triangles, made one collider at commit()
func face(pts: Array, out_n: Vector3, finish: String, solid := true) -> void:
	var st := _tool(finish)
	var n := ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[2] as Vector3) - (pts[0] as Vector3)).normalized()
	if n.dot(out_n) < 0.0:
		n = -n
	var order := []
	for k in range(1, pts.size() - 1):
		order.append_array([pts[0], pts[k], pts[k + 1]])
	# (clockwise seen from the front: the cross of each triangle's edges points away from the front)
	var c0: Vector3 = order[0]
	if ((order[1] as Vector3) - c0).cross((order[2] as Vector3) - c0).dot(n) > 0.0:
		for k in range(0, order.size(), 3):
			var t: Vector3 = order[k + 1]
			order[k + 1] = order[k + 2]
			order[k + 2] = t
	for p in order:
		st.set_normal(n)
		st.set_uv(Vector2((p as Vector3).x + (p as Vector3).z, (p as Vector3).y) if absf(n.y) < 0.5 else Vector2((p as Vector3).x, (p as Vector3).z))
		st.add_vertex(p)
	tris += order.size() / 3
	if solid:
		# (a packed array is a value: append to it and put it back)
		var fs: PackedVector3Array = _faces.get(finish, PackedVector3Array())
		fs.append_array(PackedVector3Array(order))
		_faces[finish] = fs

## nav-only floors inside each stair every 1.4 m (the bake reads solids as their surfaces, so the inside of a tall
## stair would map as a room nobody can get into; layers closer than a bot's height leave none)
func stair_fill() -> PackedVector3Array:
	var out := PackedVector3Array()
	for top in stairs:
		var up: bool = top[0].y < top[3].y   # (a is the low end: a- a+ along one side, b+ b- the far end)
		var lo: Vector3 = top[0] if up else top[3]
		var hi: Vector3 = top[3] if up else top[0]
		var lo2: Vector3 = top[1] if up else top[2]
		var hi2: Vector3 = top[2] if up else top[1]
		var y := lo.y + 1.4
		while y < hi.y - 0.3:
			var t := (y + 0.3 - lo.y) / (hi.y - lo.y)   # (from where the top is 0.3 above the layer)
			var a := lo.lerp(hi, t)
			var b := lo2.lerp(hi2, t)
			var c := hi2
			var d := hi
			for p in [a, b, c, a, c, d]:
				out.append(Vector3((p as Vector3).x, y, (p as Vector3).z))
			y += 1.4
	return out

## a wall from p0 to p1 (its foot's line, at floor y), height h, with openings: [[u0, u1, y0, y1], ...] in metres
## along it from p0 and up from its foot
func wall(p0: Vector3, p1: Vector3, h: float, openings: Array, finish: String, t := WALL) -> void:
	var d := p1 - p0
	var length := Vector3(d.x, 0, d.z).length()
	var a := Vector3(d.x, 0, d.z).normalized()
	var basis := Basis(Vector3(a.z, 0, -a.x), Vector3.UP, a)   # (z along the wall)
	var cuts: Array[float] = [0.0, length]
	for o in openings:
		cuts.append(clampf(float(o[0]), 0.0, length))
		cuts.append(clampf(float(o[1]), 0.0, length))
	cuts.sort()
	for k in range(cuts.size() - 1):
		var u0: float = cuts[k]
		var u1: float = cuts[k + 1]
		if u1 - u0 < 0.02:
			continue
		var um := (u0 + u1) * 0.5
		var spans: Array = [[0.0, h]]
		for o in openings:
			if um > float(o[0]) and um < float(o[1]):
				spans = [[0.0, float(o[2])], [float(o[3]), h]]
				break
		for s in spans:
			var y0: float = s[0]
			var y1: float = s[1]
			if y1 - y0 < 0.02:
				continue
			box(p0 + a * um + Vector3.UP * (y0 + y1) * 0.5, Vector3(t, y1 - y0, u1 - u0), finish, basis)

## a building: footprint centre (x, z), size along x and z, its ground floor's height; spec:
##   storeys (1+), finish (walls), roof ("gable" along the longer side, or "flat" with a parapet), doors / windows:
##   [[side ("n", "s", "e", "w"), along (-0.5..0.5 of that side), storey], ...], hatch: side of the roof's parapet
##   left open (a roof zip lands there), stair_side: the wall the stairs climb along inside, cellar: depth below
## returns {floors: [y...], roof_y, ridge (Vector3 middle of the ridge or the roof), inside: [spots], top: [spots]}
func building(cx: float, cz: float, sx: float, sz: float, fy: float, spec: Dictionary) -> Dictionary:
	var storeys: int = int(spec.get("storeys", 1))
	var fin: String = spec.get("finish", "cream")
	var h := STOREY * storeys
	var x0 := cx - sx * 0.5
	var x1 := cx + sx * 0.5
	var z0 := cz - sz * 0.5
	var z1 := cz + sz * 0.5
	var sides := {
		"n": [Vector3(x0, fy, z0), Vector3(x1, fy, z0)],
		"s": [Vector3(x0, fy, z1), Vector3(x1, fy, z1)],
		"w": [Vector3(x0, fy, z0), Vector3(x0, fy, z1)],
		"e": [Vector3(x1, fy, z0), Vector3(x1, fy, z1)],
	}
	var open := {"n": [], "s": [], "e": [], "w": []}
	var wide: Array = []   # (the doors at the standard width, fitted to the room they have below)
	for dd in spec.get("doors", []):
		var len_s: float = sx if dd[0] in ["n", "s"] else sz
		var u := (float(dd[1]) + 0.5) * len_s
		var w: float = float(dd[3]) if dd.size() > 3 else DOOR_W
		var y0 := STOREY * float(dd[2]) if dd.size() > 2 else 0.0
		var o := [u - w * 0.5, u + w * 0.5, y0, y0 + (float(dd[4]) if dd.size() > 4 else DOOR_H)]
		open[dd[0]].append(o)
		if dd.size() <= 3:
			wide.append([dd[0], o, len_s])
	for ww in spec.get("windows", []):
		var len_w: float = sx if ww[0] in ["n", "s"] else sz
		var uw := (float(ww[1]) + 0.5) * len_w
		var y0w := STOREY * float(ww[2]) + SILL if ww.size() > 2 else SILL
		open[ww[0]].append([uw - WIN_W * 0.5, uw + WIN_W * 0.5, y0w, y0w + WIN_H])
	# (Pete, 13 Dec) each wide door kept DOOR_GAP clear of the openings either side of it on its storey, of the stairs up
	# and the cellar's hole on the ground floor, and DOOR_END off the corners: as wide as the room there lets it (up to
	# DOOR_W), slid along from where the spec puts it only as far as it must; with less room than DOOR_W_MIN it stays
	# the old door, where the spec puts it
	var blocks: Array[Rect2] = []
	if storeys > 1:
		blocks.append(_stair_hole(x0, z0, sx, sz, spec.get("stair_side", "w")))
	if spec.has("cellar"):
		blocks.append(_stair_hole(x0, z0, sx, sz, spec.get("cellar_side", spec.get("stair_side", "w"))))
	for wd in wide:
		var o: Array = wd[1]
		var sd: String = wd[0]
		var um := (float(o[0]) + float(o[1])) * 0.5
		var lo := DOOR_END
		var hi := float(wd[2]) - DOOR_END
		var spans: Array = []
		for o2 in open[sd]:
			if not is_same(o2, o) and float(o2[2]) < float(o[3]) and float(o2[3]) > float(o[2]):
				spans.append([float(o2[0]), float(o2[1])])
		if float(o[2]) < 0.05:
			for r in blocks:
				var near: float
				match sd:
					"n": near = r.position.y - (z0 + WALL)
					"s": near = (z1 - WALL) - r.end.y
					"w": near = r.position.x - (x0 + WALL)
					_: near = (x1 - WALL) - r.end.x
				if near < STAIR_NEAR:
					spans.append([r.position.x - x0, r.end.x - x0] if sd in ["n", "s"] else [r.position.y - z0, r.end.y - z0])
		for s in spans:
			if (float(s[0]) + float(s[1])) * 0.5 < um:
				lo = maxf(lo, float(s[1]) + DOOR_GAP)
			else:
				hi = minf(hi, float(s[0]) - DOOR_GAP)
		if hi - lo < DOOR_W_MIN:
			o[0] = um - DOOR_W_MIN * 0.5
			o[1] = um + DOOR_W_MIN * 0.5
			continue
		var dw := minf(DOOR_W, hi - lo)
		var dm := clampf(um, lo + dw * 0.5, hi - dw * 0.5)
		o[0] = dm - dw * 0.5
		o[1] = dm + dw * 0.5
	for sd in sides:
		var p0: Vector3 = sides[sd][0]
		var p1: Vector3 = sides[sd][1]
		# walls overlap at the corners: the n/s walls run the full width, the e/w walls fit between them
		if sd in ["w", "e"]:
			p0.z += WALL * 0.5
			p1.z -= WALL * 0.5
			var shift := Vector3(WALL * 0.5 if sd == "w" else -WALL * 0.5, 0, 0)
			p0 += shift
			p1 += shift
			wall(p0, p1, h, (open[sd] as Array).map(func(o): return [float(o[0]) - WALL * 0.5, float(o[1]) - WALL * 0.5, o[2], o[3]]), fin)
		else:
			var sh2 := Vector3(0, 0, WALL * 0.5 if sd == "n" else -WALL * 0.5)
			wall(p0 + sh2, p1 + sh2, h, open[sd], fin)
	var out := {"floors": [], "inside": [], "top": [], "roof_y": fy + h, "openings": [], "finish": fin}
	# (for the dressing: each door and window in the world, its side's outward normal, its bottom middle on the wall's face)
	var dirs := {"n": [Vector3(1, 0, 0), Vector3(0, 0, -1)], "s": [Vector3(1, 0, 0), Vector3(0, 0, 1)],
			"w": [Vector3(0, 0, 1), Vector3(-1, 0, 0)], "e": [Vector3(0, 0, 1), Vector3(1, 0, 0)]}
	for sd in open:
		for o in open[sd]:
			var d: Array = dirs[sd]
			var mid: Vector3 = (sides[sd][0] as Vector3) + (d[0] as Vector3) * (float(o[0]) + float(o[1])) * 0.5 + Vector3.UP * float(o[2])
			out.openings.append({"at": mid, "n": d[1], "along": d[0], "w": float(o[1]) - float(o[0]), "h": float(o[3]) - float(o[2]),
					"door": float(o[2]) < 0.05 or fmod(float(o[2]), STOREY) < 0.05})
	if spec.get("dress", true):
		_dress(sides, open, dirs, fin, sx, sz, h, spec)
	# floors: the ground floor slab (over a cellar, or just a thin floor), then each storey's, with the stair's hole
	var stair: String = spec.get("stair_side", "w")
	var hole := Rect2()
	if storeys > 1 or spec.has("cellar"):
		hole = _stair_hole(x0, z0, sx, sz, stair)
	if not spec.has("cellar"):
		box(Vector3(cx, fy - 0.09, cz), Vector3(sx, 0.22, sz), "wood")   # (its top 2 cm over the ground: the street's cobbles flickered through it)
	else:   # (the cellar's stairs along their own wall, cellar_side: not under the stairs up)
		_slab_with_hole(x0, z0, sx, sz, fy - 0.15, 0.3, _stair_hole(x0, z0, sx, sz, spec.get("cellar_side", stair)), "wood")
	for k in storeys:
		var y := fy + STOREY * k
		out.floors.append(y)
		if k > 0:
			_slab_with_hole(x0 + WALL, z0 + WALL, sx - WALL * 2, sz - WALL * 2, y - 0.15, 0.3, _stair_hole(x0, z0, sx, sz, stair), "wood")
			_stairs_up(x0, z0, sx, sz, y - STOREY, y, stair)
		for o in [Vector2(-0.22, -0.2), Vector2(0.22, 0.15), Vector2(0.0, 0.25)]:
			out.inside.append(Vector3(cx + o.x * sx, y, cz + o.y * sz))
		if spec.get("furnish", true):
			var holes: Array[Rect2] = [hole]
			if spec.has("cellar") and k == 0:
				holes.append(_stair_hole(x0, z0, sx, sz, spec.get("cellar_side", stair)))
			_furnish(cx, cz, sx, sz, y, k, storeys, stair, spec, out.openings, holes)
	if spec.has("cellar"):
		var cy: float = fy - float(spec.cellar)
		_stairs_up(x0, z0, sx, sz, cy, fy, spec.get("cellar_side", stair))
		out.cellar_y = cy
		out.inside.append(Vector3(cx + 0.2 * sx, cy, cz))
		out.inside.append(Vector3(cx - 0.2 * sx, cy, cz - 0.2 * sz))
	var roof_y := fy + h
	if spec.get("roof", "gable") == "flat":
		box(Vector3(cx, roof_y + 0.15, cz), Vector3(sx, 0.3, sz), "slate")
		var ph := 0.9
		var hatch: String = spec.get("hatch", "")
		for sd in sides:
			var p0: Vector3 = sides[sd][0] + Vector3.UP * (roof_y + 0.3 - fy)
			var p1: Vector3 = sides[sd][1] + Vector3.UP * (roof_y + 0.3 - fy)
			var gap: Array = []
			if sd == hatch:
				var ln := p0.distance_to(p1)
				gap = [[ln * 0.5 - 1.2, ln * 0.5 + 1.2, -1.0, ph + 1.0]]
			wall(p0, p1, ph, gap, "stone", 0.25)
		out.ridge = Vector3(cx, roof_y + 0.3, cz)
		out.top.append(out.ridge)
		out.top.append(Vector3(cx + sx * 0.25, roof_y + 0.3, cz + sz * 0.25))
	else:
		var along_x := sx > sz                       # the ridge runs along the longer side
		var half := (sz if along_x else sx) * 0.5    # wall to ridge, across
		var over := 0.35                             # the eaves out past the walls
		var length := (sx if along_x else sz) + over * 2.0
		var tn := tan(deg_to_rad(ROOF_PITCH))
		var rise := half * tn
		var ridge := Vector3(cx, roof_y + rise, cz)
		# (the fourth review, 11 Dec) each roof its own covering, picked by where it stands (or the spec's "roof_finish"):
		# slates in four shades and clay pantiles, each house the next in the list as they're built; on some slate roofs
		# the ridge is capped in clay
		var hsh := _roofs_made
		_roofs_made += 1
		var rf: String = spec.get("roof_finish", ROOF_FINISHES[hsh % ROOF_FINISHES.size()])
		for s in [-1.0, 1.0]:
			var across: Vector3 = Vector3(0, 0, s) if along_x else Vector3(s, 0, 0)
			var eave: Vector3 = Vector3(cx, roof_y - over * tn, cz) + across * (half + over)
			ramp(eave, ridge + across * 0.02, length, 0.25, rf)
		var gw := (sz if along_x else sx) - 0.02
		for e in [-1.0, 1.0]:
			var gm := Vector3(cx + (e * (sx * 0.5 - WALL * 0.5) if along_x else 0.0), roof_y, cz + (0.0 if along_x else e * (sz * 0.5 - WALL * 0.5)))
			gable(gm, Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0), gw, rise - 0.05, WALL, fin)
		out.ridge = ridge
		out.top.append(ridge + Vector3.UP * 0.12)
		var cap := "slate_dark" if rf == "tile" else ("tile" if hsh % 3 == 0 else rf)
		box(ridge + Vector3.UP * 0.02, Vector3(length if along_x else 0.3, 0.2, 0.3 if along_x else length), cap)   # the ridge's cap
		if spec.get("dress", true):
			_roof_dress(cx, cz, sx, sz, roof_y, ridge, along_x, half, over, length, tn, fin, spec)
	out.roof_y = roof_y
	return out

var _roofs_made := 0
const ROOF_FINISHES := ["slate", "tile", "slate_dark", "slate_plum", "tile", "slate_sage", "slate_dark", "slate", "tile", "slate_plum"]

## (phase 5) a building's dressing, all look only (nothing to stand on or bump into): white frames round every door
## and window, a sill under each window, shutters beside them where the wall has room, window boxes of flowers, a little
## slate hood on brackets over each ground-floor door, and stone quoins up the corners
const SHUTTERS := {"blue": "navy", "coral": "sage", "cream": "navy", "mint": "berry", "yellow": "sage", "white": "navy",
		"wood_dark": "trim", "wood": "trim", "stone": "navy", "red": "trim"}
func _dress(sides: Dictionary, open: Dictionary, dirs: Dictionary, fin: String, sx: float, sz: float, h: float, spec: Dictionary) -> void:
	var shut: String = SHUTTERS.get(fin, "navy")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(sides["n"][0].x * 13.0 + sides["n"][0].z * 7.0))
	for sd in open:
		var d: Array = dirs[sd]
		var along: Vector3 = d[0]
		var n: Vector3 = d[1]
		var bs := Basis(along, Vector3.UP, n)   # (x along the wall, z out of it)
		var base: Vector3 = sides[sd][0]
		var len_s: float = sx if sd in ["n", "s"] else sz
		var ops: Array = open[sd]
		for o in ops:
			var u0: float = o[0]
			var u1: float = o[1]
			var y0: float = o[2]
			var y1: float = o[3]
			var w := u1 - u0
			var hh := y1 - y0
			var um := (u0 + u1) * 0.5
			var foot := base + along * um + Vector3.UP * y0
			var door := y0 < 0.05 or fmod(y0, STOREY) < 0.05
			var fr := 0.16
			# the frame: two jambs and a head, standing a little proud of the wall
			for e in [-1.0, 1.0]:
				box(foot + along * e * (w * 0.5 + fr * 0.5) + Vector3.UP * hh * 0.5 + n * 0.04, Vector3(fr, hh, 0.1), "trim", bs, false)
			box(foot + Vector3.UP * (hh + fr * 0.5) + n * 0.04, Vector3(w + fr * 2.0, fr, 0.1), "trim", bs, false)
			if door:
				if y0 < 0.05:
					# a slate hood on two white brackets, 0.4 past the door each side (13 Dec, the doors wider: less where
					# a window's frame or the corner's quoins come nearer, so it doesn't cut through them)
					var el := minf(0.4, u0 - 0.75)
					var er := minf(0.4, len_s - u1 - 0.75)
					for o2 in ops:
						if is_same(o2, o) or float(o2[2]) > hh + 0.6:
							continue
						if float(o2[1]) <= u0:
							el = minf(el, u0 - float(o2[1]) - fr - 0.04)
						elif float(o2[0]) >= u1:
							er = minf(er, float(o2[0]) - u1 - fr - 0.04)
					el = maxf(el, fr + 0.02)
					er = maxf(er, fr + 0.02)
					var top := foot + along * (er - el) * 0.5 + Vector3.UP * (hh + 0.55)
					ramp(top + n * 0.05, top + n * 0.85 + Vector3.DOWN * 0.3, w + el + er, 0.1, "slate", false)
					for e in [-1.0, 1.0]:
						var ex: float = el if e < 0.0 else er
						box(foot + along * e * (w * 0.5 + minf(0.2, ex - 0.06)) + Vector3.UP * (hh + 0.25) + n * 0.3, Vector3(0.12, 0.4, 0.55), "trim", bs, false)
				continue
			# a sill
			box(foot + Vector3.DOWN * 0.06 + n * 0.1, Vector3(w + 0.4, 0.12, 0.26), "trim", bs, false)
			# shutters, where there's wall for them (clear of the corners and the other openings)
			var sw := minf(1.0, w * 0.28)
			var room := true
			for e in [-1.0, 1.0]:
				var a0: float = um + w * 0.5 + fr if e > 0.0 else um - w * 0.5 - fr - sw
				var a1: float = a0 + sw
				if a0 < 0.45 or a1 > len_s - 0.45:
					room = false
				for o2 in ops:
					if o2 != o and a1 > float(o2[0]) - fr and a0 < float(o2[1]) + fr and y1 > float(o2[2]) and y0 < float(o2[3]):
						room = false
			if room:
				for e in [-1.0, 1.0]:
					var c: float = um + e * (w * 0.5 + fr + sw * 0.5)
					var sc := base + along * c + Vector3.UP * (y0 + hh * 0.5) + n * 0.05
					box(sc, Vector3(sw, hh, 0.07), shut, bs, false)
					# (louvres: three darker rails across)
					for k in 3:
						box(sc + Vector3.UP * (hh * (0.25 * (k + 1)) - hh * 0.5) + n * 0.04, Vector3(sw * 0.86, 0.06, 0.03), "trim", bs, false)
			# a window box of flowers on most windows
			if rng.randf() < 0.75:
				var bc := foot + Vector3.DOWN * 0.3 + n * 0.24
				box(bc, Vector3(w * 0.8, 0.28, 0.3), "wood_dark", bs, false)
				box(bc + Vector3.UP * 0.2, Vector3(w * 0.76, 0.14, 0.26), "leaf", bs, false)
				var nf := int(w * 2.2)
				for k in nf:
					var fx := (float(k) + 0.5) / nf - 0.5
					box(bc + along * fx * w * 0.74 + Vector3.UP * (0.3 + rng.randf() * 0.08) + n * rng.randf_range(-0.08, 0.08),
							Vector3(0.13, 0.13, 0.13), "bloom" if k % 2 == 0 else "bloom2", bs, false)
	# quoins: stone blocks up each corner, long and short by turns
	var corners := [sides["n"][0], sides["n"][1], sides["s"][0], sides["s"][1]]
	for c in corners:
		var cc: Vector3 = c
		var sxn := signf(cc.x - (sides["n"][0].x + sides["n"][1].x) * 0.5)
		var szn := signf(cc.z - (sides["n"][0].z + sides["s"][0].z) * 0.5)
		var y := 0.0
		var k := 0
		while y < h - 0.1:
			var hb := minf(0.42, h - y)
			var long_x := k % 2 == 0
			var size := Vector3(0.75 if long_x else 0.3, hb - 0.03, 0.3 if long_x else 0.75)   # (no deeper than the wall: they showed inside)
			box(cc + Vector3(-sxn * (size.x * 0.5 - 0.04), y + hb * 0.5, -szn * (size.z * 0.5 - 0.04)), size, "stone", Basis(), false)
			y += hb
			k += 1

## (phase 5) a gable roof's dressing: white fascia boards along the eaves and the gable ends, and a chimney stack on one
## gable with two pots (the stack is solid: it stands on the roof)
func _roof_dress(cx: float, cz: float, sx: float, sz: float, roof_y: float, ridge: Vector3, along_x: bool, half: float,
		over: float, length: float, tn: float, fin: String, spec: Dictionary) -> void:
	var ax := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var bs := Basis(ax, Vector3.UP, ax.cross(Vector3.UP))
	for s in [-1.0, 1.0]:
		var across: Vector3 = Vector3(0, 0, s) if along_x else Vector3(s, 0, 0)
		var eave: Vector3 = Vector3(cx, roof_y - over * tn - 0.16, cz) + across * (half + over + 0.02)
		box(eave, Vector3(length + 0.04, 0.22, 0.06), "trim", bs, false)
	var e := 1.0 if int(absf(cx * 3.0 + cz)) % 2 == 0 else -1.0
	var lx := (sx if along_x else sz) * 0.5 - 0.7
	# (the fourth review, 11 Dec) a stack on both gables on the longer houses, every other one; the stacks' heights vary
	var ends: Array = [e]
	if (sx if along_x else sz) >= 8.5 and int(absf(cx + cz * 2.0)) % 2 == 0:
		ends.append(-e)
	for ee in ends:
		var cp := ridge + ax * float(ee) * lx
		var stack_h := 1.2 + 0.25 * float(int(absf(cx * 5.0 + cz * 3.0 + float(ee))) % 3)
		box(Vector3(cp.x, (roof_y + cp.y + stack_h) * 0.5, cp.z), Vector3(0.95, cp.y + stack_h - roof_y, 0.75) if along_x else Vector3(0.75, cp.y + stack_h - roof_y, 0.95), fin)
		box(Vector3(cp.x, cp.y + stack_h + 0.06, cp.z), Vector3(1.1, 0.12, 0.9) if along_x else Vector3(0.9, 0.12, 1.1), "stone", Basis(), false)
		for k in [-1.0, 1.0]:   # (round clay pots, a lip at the top)
			var pot: Vector3 = Vector3(cp.x, cp.y + stack_h + 0.12, cp.z) + ax * k * 0.22
			lathe(pot, [Vector2(0.11, 0.0), Vector2(0.11, 0.3), Vector2(0.135, 0.33), Vector2(0.135, 0.38), Vector2(0.085, 0.38), Vector2(0.085, 0.2)], "berry", 10)
			chimneys.append(pot + Vector3.UP * 0.4)

## (phase 5) a floor's furniture, clear of the stairs, the doors and the star spots (cove.gd's inside spots at
## (-0.22, -0.2), (0.22, 0.15), (0, 0.25) of the floor): a solid table (cover to crouch behind) with two chairs on a rug,
## a bed upstairs in a house, a lamp hanging over the middle; the pub's ground floor has its bar along the west wall
const RUGS := ["berry", "navy", "sage", "coral"]
func _furnish(cx: float, cz: float, sx: float, sz: float, y: float, k: int, storeys: int, stair: String, spec: Dictionary,
		openings: Array, holes: Array[Rect2]) -> void:
	var pub: bool = spec.get("furnish", true) is String and spec.furnish == "pub"
	var bed := k > 0 and not pub
	var tp := _furniture_spot(cx, cz, sx, sz, y, openings, holes, pub and k == 0, Vector2(0.7, 1.15) if bed else Vector2(0.75, 0.5))
	var rug: String = RUGS[int(absf(cx * 7.0 + cz * 3.0 + k)) % RUGS.size()]
	if bed:
		# a bed along z: its frame, the mattress, a pillow and a blanket over the foot
		var bp := tp
		box(bp + Vector3(0, 0.25, 0), Vector3(1.4, 0.5, 2.2), "wood_dark")
		box(bp + Vector3(0, 0.58, 0), Vector3(1.3, 0.18, 2.1), "white", Basis(), false)
		box(bp + Vector3(0, 0.72, -0.8), Vector3(1.0, 0.14, 0.4), "cream", Basis(), false)
		box(bp + Vector3(0, 0.69, 0.35), Vector3(1.36, 0.08, 1.3), rug, Basis(), false)
		box(bp + Vector3(0, 0.55, -1.15), Vector3(1.4, 1.1, 0.1), "wood_dark", Basis(), false)
	else:
		box(tp + Vector3(0, 0.035, 0), Vector3(2.6, 0.02, 2.0), rug, Basis(), false)   # (over the ground floor's 2 cm)
		box(tp + Vector3(0, 0.76, 0), Vector3(1.5, 0.08, 1.0), "wood")
		for q in [Vector2(-0.6, -0.38), Vector2(0.6, -0.38), Vector2(-0.6, 0.38), Vector2(0.6, 0.38)]:
			box(tp + Vector3(q.x, 0.36, q.y), Vector3(0.1, 0.72, 0.1), "wood", Basis(), false)
		for e in [-1.0, 1.0]:
			var c := tp + Vector3(0, 0, e * 0.85)
			box(c + Vector3(0, 0.45, 0), Vector3(0.5, 0.08, 0.48), "wood_dark", Basis(), false)
			box(c + Vector3(0, 0.75, e * 0.22), Vector3(0.5, 0.6, 0.06), "wood_dark", Basis(), false)
			for q in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
				box(c + Vector3(q.x, 0.21, q.y), Vector3(0.06, 0.42, 0.06), "wood_dark", Basis(), false)
		# a jug and two mugs on the table
		box(tp + Vector3(0.15, 0.92, 0.05), Vector3(0.18, 0.24, 0.18), "cream", Basis(), false)
		box(tp + Vector3(-0.35, 0.86, -0.2), Vector3(0.12, 0.12, 0.12), "blue", Basis(), false)
		box(tp + Vector3(-0.2, 0.86, 0.25), Vector3(0.12, 0.12, 0.12), "coral", Basis(), false)
	if pub and k == 0:
		# the bar: a counter along the west wall with a brass rail, the pumps, a shelf of bottles behind, barrels
		var bc := Vector3(cx - sx * 0.5 + 1.1, y, cz - 1.5)
		box(bc + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 5.0), "wood_dark")
		box(bc + Vector3(0, 1.04, 0), Vector3(1.05, 0.08, 5.1), "wood", Basis(), false)
		box(bc + Vector3(0.55, 0.15, 0), Vector3(0.06, 0.06, 4.9), "brass", Basis(), false)
		for z in [-1.2, 0.0, 1.2]:
			box(bc + Vector3(0.1, 1.28, z), Vector3(0.08, 0.4, 0.08), "brass", Basis(), false)
			box(bc + Vector3(0.1, 1.5, z), Vector3(0.12, 0.14, 0.12), "navy", Basis(), false)
		var sh := Vector3(cx - sx * 0.5 + 0.35, y, cz - 1.5)
		box(sh + Vector3(0, 1.6, 0), Vector3(0.3, 0.06, 4.0), "wood", Basis(), false)
		for i in 12:
			var bz := -1.8 + i * 0.33
			box(sh + Vector3(0, 1.8, bz), Vector3(0.12, 0.34, 0.12), ["sage", "coral", "yellow", "blue"][i % 4], Basis(), false)
		for x in [-1.4, -0.5]:   # (two barrels by the north wall, clear of the doors)
			box(Vector3(cx + x, y + 0.5, cz - sz * 0.5 + 0.8), Vector3(0.8, 1.0, 0.8), "wood")
	_wall_dressing(cx, cz, sx, sz, y, k, stair, pub, openings)
	# the lamp over the middle, on its cord from the ceiling
	var lp := Vector3(cx, y + STOREY - 0.85, cz)
	box(lp + Vector3(0, 0.45, 0), Vector3(0.03, 0.7, 0.03), "wood_dark", Basis(), false)
	box(lp, Vector3(0.32, 0.26, 0.32), "lamp", Basis(), false)
	box(lp + Vector3(0, 0.17, 0), Vector3(0.5, 0.08, 0.5), "navy", Basis(), false)
	# (its light: warm, no shadows, faded out with distance)
	var li := OmniLight3D.new()
	li.light_color = Color(1.0, 0.82, 0.58)
	li.light_energy = 1.4
	li.omni_range = maxf(sx, sz) * 0.85
	li.omni_attenuation = 0.8
	li.shadow_enabled = false
	li.distance_fade_enabled = true
	li.distance_fade_begin = 45.0
	li.distance_fade_length = 15.0
	root.add_child(li)
	li.position = lp + Vector3.DOWN * 0.3
## (the second review, 10 Dec: the rooms were a table and two chairs and bare walls) things on the walls, clear of the
## doors, the windows and the stair's wall: a seascape in a frame, a shelf of jars and a plate, and on a ground floor a
## fireplace with a mantel (flush to its wall: nothing out in the room, where the bots walk)
func _wall_dressing(cx: float, cz: float, sx: float, sz: float, y: float, k: int, stair: String, pub: bool, openings: Array) -> void:
	var sides := {"n": [Vector3(0, 0, cz - sz * 0.5 + WALL), Vector3(1, 0, 0), Vector3(0, 0, 1), sx],
			"s": [Vector3(0, 0, cz + sz * 0.5 - WALL), Vector3(1, 0, 0), Vector3(0, 0, -1), sx],
			"w": [Vector3(cx - sx * 0.5 + WALL, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), sz],
			"e": [Vector3(cx + sx * 0.5 - WALL, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), sz]}
	var seed_ := int(absf(cx * 13.0 + cz * 7.0)) + k
	var order := ["n", "e", "s", "w"]
	var spots: Array = []   # [where on the wall's face, into the room]
	for i in 4:
		var sd: String = order[(i + seed_) % 4]
		if sd == stair or (pub and k == 0 and sd in ["w", "n"]):
			continue
		var sv: Array = sides[sd]
		var along: Vector3 = sv[1]
		var inn: Vector3 = sv[2]
		var half: float = float(sv[3]) * 0.5 - WALL - 0.9
		for u in [0.0, -half * 0.5, half * 0.5, -half, half]:
			var p: Vector3 = (Vector3(cx, y, cz) * along.abs() + Vector3(sv[0]) * inn.abs()) + along * u
			p.y = y
			var clear := true
			for o in openings:
				var at: Vector3 = o.at
				if Vector3(o.n).dot(inn) > -0.9 or at.y > y + STOREY - 0.2 or at.y < y - 0.2:
					continue
				if absf((at - p).dot(along)) < float(o.w) * 0.5 + 0.8:
					clear = false
			if clear:
				spots.append([p, inn, along])
				break
	var cols := ["coral", "yellow", "sage", "berry", "blue"]
	for i in spots.size():
		var p: Vector3 = spots[i][0]
		var inn: Vector3 = spots[i][1]
		var along: Vector3 = spots[i][2]
		var bs := Basis(along, Vector3.UP, inn)
		if i == 0:
			# a seascape: a frame, a blue sky over a navy sea, a little sail
			var c := p + Vector3.UP * 1.65 + inn * 0.03
			box(c, Vector3(1.0, 0.74, 0.05), "wood_dark", bs, false)
			box(c + inn * 0.03 + Vector3.UP * 0.12, Vector3(0.86, 0.36, 0.02), "blue", bs, false)
			box(c + inn * 0.03 - Vector3.UP * 0.18, Vector3(0.86, 0.24, 0.02), "navy", bs, false)
			box(c + inn * 0.045 + along * 0.12 + Vector3.UP * 0.02, Vector3(0.1, 0.2, 0.02), "white", bs, false)
		elif i == 1:
			# a shelf on two brackets: jars and a plate leaning at the back
			var c := p + Vector3.UP * 1.5 + inn * 0.14
			box(c, Vector3(1.3, 0.05, 0.26), "wood", bs, false)
			for e in [-0.5, 0.5]:
				box(c + along * e - Vector3.UP * 0.12 - inn * 0.04, Vector3(0.05, 0.2, 0.16), "wood_dark", bs, false)
			for j in 3:
				var jp := c + along * (-0.45 + j * 0.22) + Vector3.UP * 0.12
				lathe(jp - Vector3.UP * 0.1, [Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.075, 0.16), Vector2(0.05, 0.19), Vector2(0.0, 0.19)], String(cols[(seed_ + j) % cols.size()]), 10)
			lathe(c + along * 0.35 + Vector3.UP * 0.2 - inn * 0.08, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.18, 0.025), Vector2(0.0, 0.025)], "cream", 14, false, 0.0, TAU, Basis(along, inn, -Vector3.UP).orthonormalized())
		elif k == 0 and _clear_of_spots(p + inn * 0.4, cx, cz, sx, sz, 1.9):
			# a fireplace: a stone surround, the dark hearth, a mantel with two brass candlesticks
			var c := p + inn * 0.2
			box(c + Vector3.UP * 0.6, Vector3(1.7, 1.2, 0.4), "stone", bs)
			box(c + Vector3.UP * 0.4 + inn * 0.19, Vector3(0.9, 0.7, 0.04), "metal", bs, false)
			box(c + Vector3.UP * 1.25 + inn * 0.06, Vector3(1.9, 0.1, 0.55), "wood_dark", bs, false)
			for e in [-0.7, 0.7]:
				lathe(c + Vector3.UP * 1.3 + along * e + inn * 0.1, [Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.025, 0.04), Vector2(0.02, 0.2), Vector2(0.045, 0.22), Vector2(0.0, 0.23)], "brass", 8)
			box(c + Vector3.UP * 0.05 + inn * 0.32, Vector3(1.4, 0.1, 0.3), "stone", bs, false)
## no star spot within r of p (on the floor's plan): the solid things on the walls keep clear of them
func _clear_of_spots(p: Vector3, cx: float, cz: float, sx: float, sz: float, r: float) -> bool:
	for sf in SPOT_FRAC:
		if Vector2(p.x - (cx + sx * sf.x), p.z - (cz + sz * sf.y)).length() < r:
			return false
	return true

## where a floor's table (or bed) goes: of a few places round the room, the one farthest from this floor's doors (a
## bot needs a metre to pass: a table across a doorway shut a row of cottages off from them), clear of the stair's hole
## and a metre and a half from the star spots
const SPOT_FRAC := [Vector2(-0.22, -0.2), Vector2(0.22, 0.15), Vector2(0.0, 0.25)]
func _furniture_spot(cx: float, cz: float, sx: float, sz: float, y: float, openings: Array, holes: Array[Rect2], bar: bool, half: Vector2) -> Vector3:
	var best := Vector3(cx, y, cz)
	var best_d := -INF
	# (and a bot's width, 1.1 m, from the walls: a narrower gap is a pocket the navmesh can't reach)
	var mx := maxf(0.0, sx * 0.5 - WALL - 1.1 - half.x)
	var mz := maxf(0.0, sz * 0.5 - WALL - 1.1 - half.y)
	var cands: Array[Vector2] = []
	for fx in [-1.0, 0.0, 1.0]:
		for fz in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			cands.append(Vector2(fx * mx, fz * mz))
	for f in cands:
		var p := Vector3(cx + f.x, y, cz + f.y)
		if bar and p.x < cx - sx * 0.5 + 2.6:   # (clear of the pub's bar along the west wall)
			continue
		var in_hole := false
		for hl in holes:
			if hl.has_area() and hl.grow(1.4).has_point(Vector2(p.x, p.z)):
				in_hole = true
		if in_hole:
			continue
		var near_spot := false
		for sf in SPOT_FRAC:
			if Vector2(p.x - (cx + sf.x * sx), p.z - (cz + sf.y * sz)).length() < 1.6:
				near_spot = true
		if near_spot:
			continue
		var d := 99.0
		for o in openings:
			var at: Vector3 = o.at
			if o.door and absf(at.y - y) < 1.0:
				d = minf(d, Vector2(p.x - at.x, p.z - at.z).length())
		if d > best_d:
			best_d = d
			best = p
	return best
## where the stairs go up inside, the hole above them: along the side's wall, 1.4 m wide, the whole run
func _stair_hole(x0: float, z0: float, sx: float, sz: float, side: String) -> Rect2:
	var w := 1.5
	var run := STOREY / tan(deg_to_rad(36.0))
	match side:
		"w":
			return Rect2(x0 + WALL, z0 + WALL + 0.4, w, minf(run + 0.6, sz - WALL * 2 - 0.4))
		"e":
			return Rect2(x0 + sx - WALL - w, z0 + WALL + 0.4, w, minf(run + 0.6, sz - WALL * 2 - 0.4))
		"n":
			return Rect2(x0 + WALL + 0.4, z0 + WALL, minf(run + 0.6, sx - WALL * 2 - 0.4), w)
		_:
			return Rect2(x0 + WALL + 0.4, z0 + sz - WALL - w, minf(run + 0.6, sx - WALL * 2 - 0.4), w)

## a slab (x0, z0, size, its middle's y, thickness) with a rectangular hole in it (x, z)
func _slab_with_hole(x0: float, z0: float, sx: float, sz: float, y: float, t: float, hole: Rect2, finish: String) -> void:
	if hole.size == Vector2.ZERO:
		box(Vector3(x0 + sx * 0.5, y, z0 + sz * 0.5), Vector3(sx, t, sz), finish)
		return
	var hx0 := hole.position.x
	var hx1 := hole.end.x
	var hz0 := hole.position.y
	var hz1 := hole.end.y
	# four pieces round the hole: the full-depth strips west and east of it, and the bits north and south between them
	if hx0 > x0:
		box(Vector3((x0 + hx0) * 0.5, y, z0 + sz * 0.5), Vector3(hx0 - x0, t, sz), finish)
	if hx1 < x0 + sx:
		box(Vector3((hx1 + x0 + sx) * 0.5, y, z0 + sz * 0.5), Vector3(x0 + sx - hx1, t, sz), finish)
	if hz0 > z0:
		box(Vector3((hx0 + hx1) * 0.5, y, (z0 + hz0) * 0.5), Vector3(hx1 - hx0, t, hz0 - z0), finish)
	if hz1 < z0 + sz:
		box(Vector3((hx0 + hx1) * 0.5, y, (hz1 + z0 + sz) * 0.5), Vector3(hx1 - hx0, t, z0 + sz - hz1), finish)

## the stairs from y0 up to y1 inside, along the side's wall, under its hole
func _stairs_up(x0: float, z0: float, sx: float, sz: float, y0: float, y1: float, side: String) -> void:
	var hole := _stair_hole(x0, z0, sx, sz, side)
	var a: Vector3
	var b: Vector3
	if side in ["w", "e"]:
		var x := hole.position.x + hole.size.x * 0.5
		a = Vector3(x, y0, hole.end.y + 0.1)
		b = Vector3(x, y1, hole.position.y + 0.1)
	else:
		var z := hole.position.y + hole.size.y * 0.5
		a = Vector3(hole.end.x + 0.1, y0, z)
		b = Vector3(hole.position.x + 0.1, y1, z)
	# (solid underneath: nobody gets wedged under a flight, and the bots' map has no room under it)
	stair(a, b, 1.4, "wood", y0)

# ---------------------------------------------------------------- round shapes (the review, 10 Dec: not everything a box)

## a collider only: a solid box nobody sees (the round tower's wall, under its drawn shell)
func solid_box(c: Vector3, size: Vector3, finish: String, basis := Basis()) -> void:
	var xf := Transform3D(basis, c)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	body(finish).add_child(cs)
	var ab := xf * AABB(-size * 0.5, size)
	aabbs.append(ab)
	if basis.y.is_equal_approx(Vector3.UP):
		flat_tops.append(ab)

## one triangle with a normal at each corner, wound to face the way they point
func tri(finish: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var st := _tool(finish)
	var n := na + nb + nc
	if (b - a).cross(c - a).dot(n) > 0.0:   # (as _quad: clockwise seen from the front)
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for p in [[a, na], [b, nb], [c, nc]]:
		var v: Vector3 = p[0]
		st.set_normal(p[1])
		st.set_uv(Vector2(v.x + v.z, v.y))
		st.add_vertex(v)
	tris += 1

## a quad (4 corners in order round it) with a normal at each corner
func quad4(finish: String, v: Array, ns: Array) -> void:
	tri(finish, v[0], v[1], v[2], ns[0], ns[1], ns[2])
	tri(finish, v[0], v[2], v[3], ns[0], ns[2], ns[3])

## a turned shape round the upright through c: prof is [Vector2(radius, height), ...] from the bottom up (outward
## faces out); smooth round, `sides` of them, from angle a0 to a1; solid: a convex collider round all of it. A profile
## point at radius 0 closes it (a dome's top, a disc's middle).
func lathe(c: Vector3, prof: Array, finish: String, sides := 24, solid := false, a0 := 0.0, a1 := TAU, basis := Basis()) -> void:
	var pts := PackedVector3Array()
	for i in prof.size() - 1:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var d := p1 - p0
		var nr := Vector2(d.y, -d.x).normalized()   # (radial, up) out of the surface
		for j in sides:
			var t0 := a0 + (a1 - a0) * float(j) / sides
			var t1 := a0 + (a1 - a0) * float(j + 1) / sides
			var r0 := Vector3(cos(t0), 0, sin(t0))
			var r1 := Vector3(cos(t1), 0, sin(t1))
			var v := [c + basis * (r0 * p0.x + Vector3.UP * p0.y), c + basis * (r1 * p0.x + Vector3.UP * p0.y),
					c + basis * (r1 * p1.x + Vector3.UP * p1.y), c + basis * (r0 * p1.x + Vector3.UP * p1.y)]
			var n0 := basis * (r0 * nr.x + Vector3.UP * nr.y)
			var n1 := basis * (r1 * nr.x + Vector3.UP * nr.y)
			if p0.x < 0.001:
				tri(finish, v[0], v[2], v[3], n0, n1, n0)
			elif p1.x < 0.001:
				tri(finish, v[0], v[1], v[2], n0, n1, n1)
			else:
				quad4(finish, v, [n0, n1, n1, n0])
			if solid:
				pts.append_array(PackedVector3Array(v))
	pieces += 1
	if solid:
		var cs := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		cv.points = pts
		cs.shape = cv
		body(finish).add_child(cs)
		var ab := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			ab = ab.expand(p)
		aabbs.append(ab)

## a round rod from a to b, radius r (rails, glazing bars, poles, ropes); look only unless solid (then a box round it)
func rod(a: Vector3, b: Vector3, r: float, finish: String, solid := false, sides := 8) -> void:
	var d := b - a
	var up := d.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up).normalized()
	var bs := Basis(side, up, fwd)
	lathe(a, [Vector2(r, 0.0), Vector2(r, d.length())], finish, sides, false, 0.0, TAU, bs)
	if solid:
		solid_box((a + b) * 0.5, Vector3(r * 2.0, d.length(), r * 2.0), finish, bs)

## a barrel standing at foot, height h, radius r (bulging in the middle), hoops round it; solid
func barrel(foot: Vector3, h: float, r: float, finish := "wood_dark", hoops := "metal") -> void:
	var prof := [Vector2(0.0, 0.0), Vector2(r * 0.86, 0.0)]
	for k in 7:
		var u := float(k) / 6.0
		prof.append(Vector2(r * (0.86 + 0.14 * sin(u * PI)), h * u))
	prof.append(Vector2(0.0, h))
	lathe(foot, prof, finish, 14, true)
	for y in [0.14, 0.86]:
		var rr := r * (0.86 + 0.14 * sin(y * PI)) + 0.012
		lathe(foot, [Vector2(rr, h * y - 0.04), Vector2(rr, h * y + 0.04)], hoops, 14)

## the merged meshes: one per finish
func commit() -> void:
	for f in _st:
		var st: SurfaceTool = _st[f]
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.name = "CoveLook_" + f
		mi.mesh = mesh
		mi.material_override = looks[f] if looks.has(f) else material(f)
		root.add_child(mi)
	_st.clear()
	for f in _faces:
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(_faces[f])
		sh.backface_collision = true
		cs.shape = sh
		body(f).add_child(cs)
	_faces.clear()
