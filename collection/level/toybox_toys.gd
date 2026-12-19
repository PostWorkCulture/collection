extends RefCounted
## Toybox's toys and hidden places, dressed (docs/collection/plan_toybox.md phase 5). Everything here is only looked at:
## level/toybox.gd keeps every collider, so the movement and the bots' map are the grey box's. What its solid blocks are
## drawn in is toybox_look.gd's table (cardboard, the dollhouse, painted wood, plastic); this file adds, in the "toys"
## finishes of that table:
## - the box fort: KEEP OUT in crayon, its flaps folded out, a paper flag, lanterns inside;
## - under the bed: the shoeboxes' lids, the slipper, dust, fairy lights; fairy lights in the pillow fort;
## - the toy chest: its straps, latch and open lid, the small toys in its pit, fairy lights;
## - the rocking horse: its head, mane, tail, saddle and rockers (_horse(): drawn by toybox_life.gd, on a look that rocks);
## - the marble run: corner posts, portholes, the gutters down its east face;
## - the wardrobe: four coats on hangers, a shoe, a lantern; on top the suitcase's straps and a rocket;
## - the desk's drawers: a torch hung from the top, pencils in the corner, a ruler; the ruler up to the desk;
## - the bookcase's bookmarks, the dungeon's lantern and chains, the mouse hole's frame and the mice's pictures;
## - the floor's blocks (a frame and a shape on each face), the two pencils, the sock, the road's lines.
## Nothing stands on a floor where you run but things under a hand's height (the rug's fringe is the measure): the
## rest is on walls, hung over head height, or drawn where a collider already is.
## lights(): the dark places' lights, one each, no shadows, where the lantern, fairy lights or torch is.

const Look := preload("res://level/toybox_look.gd")
const Parts := preload("res://toys/toy_parts.gd")
const GLOW := preload("res://level/toybox_glow.gdshader")

const FAIRY := ["#fff0c0", "#ff9db0", "#8fc0ff", "#a6f0c0", "#ffc46a"]
## crayon letters: strokes in a box 1 wide and 2 tall
const FONT := {"K": [[0, 0, 0, 2], [0, 1, 1, 2], [0, 1, 1, 0]], "E": [[0, 0, 0, 2], [0, 2, 1, 2], [0, 1, 0.8, 1], [0, 0, 1, 0]],
		"P": [[0, 0, 0, 2], [0, 2, 1, 2], [1, 2, 1, 1], [1, 1, 0, 1]], "O": [[0, 0, 0, 2], [0, 2, 1, 2], [1, 2, 1, 0], [1, 0, 0, 0]],
		"U": [[0, 2, 0, 0], [0, 0, 1, 0], [1, 0, 1, 2]], "T": [[0, 2, 1, 2], [0.5, 2, 0.5, 0]]}

static func dress(site: Node3D) -> void:
	var d = site.toyk
	var st := Parts.begin()   # the fairy lights: one mesh
	_box_fort(d)
	_den(d, st)
	_pillow_fort(st)
	_chest(d, st)
	_marble_run(d)
	_wardrobe(d)
	_desk(d)
	_bookcase(d)
	_dungeon(d)
	_blocks(d, site.BLOCKS, site.PENCILS)
	_road(d, site)
	_tunnel(d)
	Look.soft(d, site.SOCK_X - 3.0, site.SOCK_X, 0.0, 2.6, -27.0, -21.0, 1.1, "trim")   # the sock that stops the marbles
	var mi := MeshInstance3D.new()
	mi.name = "FairyLights"
	mi.mesh = st.commit()
	var gm := ShaderMaterial.new()
	gm.shader = GLOW
	mi.material_override = gm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	(d.root as Node3D).add_child(mi)

# ---------------------------------------------------------------- shapes

## a flat disc (or a triangle, a diamond: `sides`) lying on a face that looks along n
static func disc(d, c: Vector3, n: Vector3, r: float, fin: String, sides := 18, t := 0.03) -> void:
	var up := n.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	d.lathe(c, [Vector2(r, 0.0), Vector2(r, t), Vector2(0.0, t)], fin, sides, false, 0.0, TAU, Basis(side, up, side.cross(up).normalized()))

## a flat bar a to b lying on a face that looks along n
static func bar(d, a: Vector3, b: Vector3, n: Vector3, w: float, t: float, fin: String) -> void:
	var dir := (b - a).normalized()
	d.box((a + b) * 0.5 + n * t * 0.5, Vector3(a.distance_to(b) + w, w, t), fin, Basis(dir, n.cross(dir), n), false)

## a paper lantern hung by its cord from `top`
static func lantern(d, c: Vector3, r: float, top: float) -> void:
	Look.ball(d, c, r, "lamp", 12, 7, 0.92)
	for s: float in [-1.0, 1.0]:
		d.lathe(c + Vector3.UP * (r * 0.86 * s - 0.05), [Vector2(r * 0.42, 0.0), Vector2(r * 0.42, 0.1)], "slate", 10)
	d.rod(c + Vector3.UP * r * 0.9, Vector3(c.x, top, c.z), 0.04, "slate", false, 4)

## words in crayon on a face: from `at` (the first letter's foot) along `right`, letters `h` tall
static func write(d, text: String, at: Vector3, right: Vector3, n: Vector3, h: float, fin: String) -> void:
	var sc := h * 0.5
	var x := 0.0
	var k := 0
	for ch in text:
		if FONT.has(ch):
			for sg: Array in FONT[ch]:
				k += 1
				var wob := Vector3(0, sin(float(k) * 2.3) * 0.05 * sc, 0)   # (a child's hand)
				var a := at + right * (x + float(sg[0]) * sc) + Vector3.UP * float(sg[1]) * sc + wob
				var b := at + right * (x + float(sg[2]) * sc) + Vector3.UP * float(sg[3]) * sc - wob
				bar(d, a, b, n, 0.2 * sc, 0.03, fin)
			x += sc * 1.4
		else:
			x += sc * 0.9

## a pencil lying a (its rubber) to b (its point)
static func pencil(d, a: Vector3, b: Vector3, r: float, fin: String) -> void:
	var ax := (b - a).normalized()
	d.rod(a, a + ax * 0.4, r * 0.95, "coral", false, 8)
	d.rod(a + ax * 0.4, a + ax * 0.9, r * 1.05, "metal", false, 8)
	d.rod(a + ax * 0.9, b - ax * 1.2, r, fin, false, 6)
	Look.cone(d, b - ax * 1.2, ax, r, 0.9, "wood")
	Look.cone(d, b - ax * 0.6, ax, r * 0.34, 0.3, "slate")

## a string of fairy lights hung from point to point, sagging between; k: the bulbs so far
static func fairy(st: SurfaceTool, pts: Array, sag: float, k: int) -> int:
	var dark := Color(0.05, 0.05, 0.05, 0.0)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := maxi(2, roundi(a.distance_to(b) / 1.5))
		var last := a
		for j in range(1, n + 1):
			var u := float(j) / n
			var p := a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u)
			Parts.cyl(st, last, p, 0.03, dark, 4)
			last = p
			if j < n:
				k += 1
				var col := Color(String(FAIRY[k % FAIRY.size()]))
				col.a = 0.05 + 0.9 * fposmod(float(k) * 0.381, 1.0)
				Parts.cyl(st, p, p + Vector3.DOWN * 0.12, 0.07, dark, 5)
				Parts.cyl(st, p + Vector3.DOWN * 0.12, p + Vector3.DOWN * 0.42, 0.15, col, 6)
	return k

# ---------------------------------------------------------------- the box fort

static func _box_fort(d) -> void:
	# KEEP OUT in red crayon between its two doors
	write(d, "KEEP OUT", Vector3(-26.0, 4.5, -40.0), Vector3.RIGHT, Vector3.BACK, 1.8, "turf")
	# a crayon window frame round each upstairs window on that wall
	for wx: Array in [[-25.5, -21.1], [-20.1, -15.7]]:
		for sg: Array in [[wx[0] - 0.25, 8.25, wx[1] + 0.25, 8.25], [wx[0] - 0.25, 11.75, wx[1] + 0.25, 11.75], [wx[0] - 0.25, 8.25, wx[0] - 0.25, 11.75], [wx[1] + 0.25, 8.25, wx[1] + 0.25, 11.75]]:
			bar(d, Vector3(sg[0], sg[1], -40.0), Vector3(sg[2], sg[3], -40.0), Vector3.BACK, 0.16, 0.03, "blue")
	# the box's flaps, folded out and down from its top on the three open sides (over head height, past the roof's edge)
	var ang := 0.41
	d.box(Vector3(-22.0, 15.0 - 0.7, -40.0 + 1.6), Vector3(27.6, 0.12, 3.5), "sand", Basis(Vector3.RIGHT, ang), false)
	d.box(Vector3(-36.0 - 1.6, 15.0 - 0.7, -52.6), Vector3(3.5, 0.12, 24.4), "sand", Basis(Vector3.BACK, ang), false)
	d.box(Vector3(-8.0 + 1.6, 15.0 - 0.7, -52.6), Vector3(3.5, 0.12, 24.4), "sand", Basis(Vector3.BACK, -ang), false)
	# a paper flag on a straw at its corner
	d.rod(Vector3(-9.0, 15.0, -41.0), Vector3(-9.0, 20.6, -41.0), 0.09, "cream", false, 6)
	var fa := Vector3(-9.0, 20.4, -41.0)
	var fb := Vector3(-9.0, 18.8, -41.0)
	var fc := Vector3(-6.5, 19.6, -41.0)
	d.tri("coral", fa, fb, fc, Vector3.BACK, Vector3.BACK, Vector3.BACK)
	d.tri("coral", fa, fb, fc, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	# a lantern in each of its two dark rooms, hung from the floor above
	lantern(d, Vector3(-29.0, 6.1, -57.0), 0.6, 7.0)
	lantern(d, Vector3(-15.0, 6.1, -52.0), 0.6, 7.0)

# ---------------------------------------------------------------- under the bed, and the pillow fort

static func _den(d, st: SurfaceTool) -> void:
	# the shoeboxes' lids and labels
	var lids := ["navy", "mint", "coral"]
	var k := 0
	for b: Array in [[-70.0, -62.0, 4.0, -50.0, -45.0], [-58.0, -52.0, 3.0, -38.0, -30.0], [-71.0, -66.0, 5.0, -24.0, -16.0]]:
		Look.bx(d, float(b[0]) - 0.12, float(b[1]) + 0.12, float(b[2]) - 0.9, float(b[2]) + 0.02, float(b[3]) - 0.12, float(b[4]) + 0.12, lids[k])
		var zc: float = (float(b[3]) + float(b[4])) * 0.5
		Look.bx(d, float(b[1]) + 0.12, float(b[1]) + 0.15, float(b[2]) - 0.75, float(b[2]) - 0.15, zc - 1.2, zc + 1.2, "cream")
		k += 1
	# the slipper: soft, a pale sole, a pompom on its toe
	Look.soft(d, -56.0, -49.0, 0.0, 2.6, -14.0, -10.0, 1.0, "bloom2")
	Look.soft(d, -56.04, -48.96, 0.0, 0.45, -14.04, -9.96, 0.2, "cream")
	Look.ball(d, Vector3(-50.3, 2.95, -12.0), 0.7, "white", 10, 6)
	# dust in the corners
	for b: Array in [[-70.2, -60.4, 1.0], [-73.7, -30.0, 1.2], [-47.4, -60.6, 0.8], [-73.9, -9.0, 0.9]]:
		var c := Vector3(b[0], float(b[2]) * 0.7, b[1])
		Look.ball(d, c, b[2], "slate_plum", 9, 6, 0.75)
		Look.ball(d, c + Vector3(float(b[2]) * 0.8, -float(b[2]) * 0.25, 0.3), float(b[2]) * 0.55, "slate_plum", 8, 5, 0.75)
		Look.ball(d, c + Vector3(-0.2, -float(b[2]) * 0.3, float(b[2]) * 0.8), float(b[2]) * 0.45, "slate_plum", 8, 5, 0.75)
	# fairy lights under the bed's base: along its open side, along the wall, across the head
	var n := 0
	var e: Array = []
	var w: Array = []
	for i in 9:
		e.append(Vector3(-43.3, 8.55, -58.6 + 6.5 * i))
		w.append(Vector3(-74.7, 8.55, -58.6 + 6.5 * i))
	n = fairy(st, e, 0.55, n)
	n = fairy(st, w, 0.55, n)
	fairy(st, [Vector3(-71.8, 8.55, -58.8), Vector3(-65.3, 8.55, -58.8), Vector3(-58.8, 8.55, -58.8), Vector3(-52.3, 8.55, -58.8), Vector3(-46.2, 8.55, -58.8)], 0.5, n)

static func _pillow_fort(st: SurfaceTool) -> void:
	fairy(st, [Vector3(-67.6, 21.2, -57.75), Vector3(-61.8, 21.2, -57.75), Vector3(-56.0, 21.2, -57.75), Vector3(-50.4, 21.2, -57.75),
			Vector3(-50.4, 21.2, -50.3), Vector3(-56.0, 21.2, -50.3), Vector3(-61.8, 21.2, -50.3), Vector3(-67.6, 21.2, -50.3)], 0.45, 200)

# ---------------------------------------------------------------- the toy chest and the rocking horse

static func _chest(d, st: SurfaceTool) -> void:
	# its straps and latch, and its lid open against the wall
	for z: float in [43.2, 49.8]:
		Look.bx(d, -51.0, -50.93, 0.0, 13.0, z, z + 1.0, "metal")
		Look.bx(d, -74.45, -74.38, 13.0, 26.4, z, z + 1.0, "metal")
	for x: float in [-70.0, -57.0]:
		Look.bx(d, x, x + 1.0, 0.0, 13.0, 39.93, 40.0, "metal")
		Look.bx(d, x, x + 1.0, 0.0, 13.0, 54.0, 54.07, "metal")
	Look.bx(d, -50.93, -50.8, 8.6, 11.6, 46.0, 48.0, "metal")
	disc(d, Vector3(-50.8, 10.5, 47.0), Vector3.RIGHT, 0.32, "slate", 10)
	Look.bx(d, -50.8, -50.77, 9.4, 10.3, 46.88, 47.12, "slate")
	Look.bx(d, -75.0, -74.45, 13.0, 26.4, 40.0, 54.0, "navy")
	# the pit: small toys lying about its floor (under a hand's height), fairy lights along two of its walls
	var cols := ["red", "blue", "yellow", "mint", "coral", "white"]
	for i in 30:
		var x := -73.0 + 20.0 * fposmod(float(i) * 0.618 + 0.13, 1.0)
		var z := 42.4 + 9.2 * fposmod(float(i) * 0.377 + 0.4, 1.0)
		var fin: String = cols[i % cols.size()]
		var turn := Basis(Vector3.UP, float(i) * 1.3)
		match i % 4:
			0:
				Look.ball(d, Vector3(x, 0.28, z), 0.28, fin, 10, 6)
			1:
				d.rod(Vector3(x, 0.11, z) - turn.x * 0.7, Vector3(x, 0.11, z) + turn.x * 0.7, 0.11, fin, false, 6)
			2:
				d.box(Vector3(x, 0.2, z), Vector3(0.4, 0.4, 0.4), "white", turn, false)
			_:
				for ax: Vector3 in [Vector3(1, 0.5, 0), Vector3(-0.5, 0.5, 0.86), Vector3(-0.5, 0.5, -0.86)]:
					var a := (turn * ax).normalized() * 0.34
					d.rod(Vector3(x, 0.26, z) - a, Vector3(x, 0.26, z) + a, 0.045, "metal", false, 5)
	var n := fairy(st, [Vector3(-74.5, 7.2, 52.55), Vector3(-69.0, 7.2, 52.55), Vector3(-63.5, 7.2, 52.55), Vector3(-58.0, 7.2, 52.55), Vector3(-52.6, 7.2, 52.55)], 0.6, 100)
	fairy(st, [Vector3(-74.75, 7.2, 52.4), Vector3(-74.75, 7.2, 47.0), Vector3(-74.75, 7.2, 41.6)], 0.6, n)

static func _horse(d) -> void:
	# its head and neck out past the end of its back, mane, ears, eyes and bridle; its tail; a saddle; its rockers
	var lean := Basis(Vector3.BACK, 0.6)
	var nod := Basis(Vector3.BACK, 0.45)
	d.box(Vector3(-49.3, 13.3, 48.5), Vector3(1.7, 5.4, 1.5), "rock", lean, false)
	d.box(Vector3(-48.35, 13.9, 48.5), Vector3(0.5, 4.8, 0.5), "coral", lean, false)
	d.box(Vector3(-51.7, 15.5, 48.5), Vector3(3.5, 1.8, 1.4), "rock", nod, false)
	d.box(Vector3(-52.5, 15.15, 48.5), Vector3(0.3, 1.9, 1.5), "red", nod, false)
	for s: float in [-1.0, 1.0]:
		Look.cone(d, Vector3(-50.4, 16.7, 48.5 + 0.42 * s), Vector3(0.2, 1, 0), 0.26, 0.75, "rock")
		Look.ball(d, Vector3(-51.3, 16.05, 48.5 + 0.7 * s), 0.19, "slate", 8, 5)
	d.rod(Vector3(-37.0, 11.4, 48.5), Vector3(-35.3, 7.4, 48.5), 0.36, "coral", false, 7)
	for b: Array in [[-46.8, 10.9, 0.42], [-45.9, 9.9, 0.3], [-39.6, 10.8, 0.45], [-38.6, 9.8, 0.3], [-40.4, 9.6, 0.24]]:   # its dapples
		disc(d, Vector3(b[0], b[1], 50.0), Vector3.BACK, b[2], "slate_plum", 12, 0.02)
		disc(d, Vector3(b[0], b[1], 47.0), Vector3.FORWARD, b[2], "slate_plum", 12, 0.02)
	Look.bx(d, -45.5, -40.5, 12.0, 12.07, 47.0, 50.0, "red")
	Look.bx(d, -44.5, -41.5, 10.2, 12.0, 46.93, 47.0, "red")
	Look.bx(d, -44.5, -41.5, 10.2, 12.0, 50.0, 50.07, "red")
	for z: float in [45.75, 51.25]:
		var last := Vector3.ZERO
		for i in 11:
			var x := -50.5 + 1.6 * i
			var p := Vector3(x, 0.18 + 0.55 * pow((x + 42.5) / 8.0, 2.0), z)
			if i > 0:
				var dir := (p - last).normalized()
				d.box((p + last) * 0.5, Vector3(p.distance_to(last) + 0.06, 0.36, 0.7), "red", Basis(dir, Vector3.BACK.cross(dir), Vector3.BACK), false)
			last = p

# ---------------------------------------------------------------- the marble run

static func _marble_run(d) -> void:
	# a white post up each corner, a porthole in each section, the gutters zigzagging down its east face with a marble
	# or two on their way
	for c: Array in [[38.0, -22.0], [50.0, -22.0], [38.0, -10.0], [50.0, -10.0]]:
		d.rod(Vector3(c[0], 0.0, c[1]), Vector3(c[0], 30.25, c[1]), 0.5, "white", false, 10)
	for k in 6:
		var y := 2.5 + 5.0 * k
		for x: float in [41.0, 47.0]:
			disc(d, Vector3(x, y, -10.0), Vector3.BACK, 1.05, "slate", 16)
		if k < 5:
			disc(d, Vector3(44.0, y, -22.0), Vector3.FORWARD, 1.05, "slate", 16)
	for k in 5:
		var top := 27.5 - 5.0 * k
		var sg := 1.0 if k % 2 == 0 else -1.0
		var bs := Basis(Vector3.RIGHT, 0.381 * sg)
		d.box(Vector3(50.32, top - 2.0, -16.0), Vector3(0.64, 0.2, 10.8), "blue", bs, false)
		d.box(Vector3(50.6, top - 1.75, -16.0), Vector3(0.08, 0.5, 10.8), "blue", bs, false)
		if k % 2 == 1:   # (a marble 3 m down from the gutter's middle)
			Look.ball(d, Vector3(50.32, top - 2.65, -16.0 + 3.0 * sg), 0.45, "red" if k == 1 else "white", 10, 6)

# ---------------------------------------------------------------- the wardrobe

static func _wardrobe(d) -> void:
	# four coats on hangers from a rail, a shoe by the door, a lantern inside the door
	d.rod(Vector3(11.2, 33.0, 58.0), Vector3(40.8, 33.0, 58.0), 0.35, "wood_dark", false, 10)
	var coats := [[17.5, 20.5, 0.0, 54.0, 62.0, "leaf"], [23.5, 26.5, 3.7, 54.0, 62.0, "tile"], [29.5, 32.5, 0.0, 54.0, 62.0, "slate_dark"], [36.5, 39.5, 3.7, 52.0, 57.0, "bloom"]]
	for c: Array in coats:
		Look.soft(d, c[0], c[1], c[2], 30.0, c[3], c[4], 1.2, String(c[5]))
		var cx: float = (float(c[0]) + float(c[1])) * 0.5
		var cz: float = (float(c[3]) + float(c[4])) * 0.5
		if cz > 57.0:
			d.rod(Vector3(cx, 29.8, cz), Vector3(cx, 33.0, cz), 0.1, "metal", false, 6)
		else:   # (the short one hangs from a peg in the side)
			d.rod(Vector3(cx, 29.8, cz), Vector3(cx, 32.0, cz), 0.1, "metal", false, 6)
			d.rod(Vector3(cx, 32.0, cz), Vector3(41.0, 32.0, cz), 0.1, "metal", false, 6)
	Look.soft(d, 33.5, 40.5, 0.0, 2.6, 50.4, 53.0, 0.8, "slate_sage")
	Look.soft(d, 33.46, 40.54, 0.0, 0.5, 50.36, 53.04, 0.2, "white")
	for i in 4:
		Look.bx(d, 35.4 + 0.75 * i, 35.7 + 0.75 * i, 2.6, 2.64, 51.0, 52.4, "white")
	lantern(d, Vector3(26.0, 33.6, 52.5), 0.9, 35.0)
	# on top: the suitcase's straps and handle; the rocket
	for x: float in [14.5, 18.7]:
		Look.bx(d, x, x + 0.8, 48.0, 51.06, 57.94, 64.0, "berry")
	for x: float in [16.2, 17.8]:
		d.rod(Vector3(x, 49.7, 58.0), Vector3(x, 49.7, 57.55), 0.1, "berry", false, 6)
	d.rod(Vector3(16.1, 49.7, 57.55), Vector3(17.9, 49.7, 57.55), 0.12, "berry", false, 6)
	var rc := Vector3(38.5, 48.0, 52.5)
	d.lathe(rc, [Vector2(1.2, 0.0), Vector2(1.45, 1.2), Vector2(1.45, 4.4), Vector2(1.15, 6.0)], "white", 16)
	d.lathe(rc, [Vector2(1.15, 6.0), Vector2(0.75, 7.3), Vector2(0.0, 8.3)], "red", 16)
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * float(i) / 3.0 + 0.5)
		d.box(rc + turn.z * 1.75 + Vector3.UP * 1.1, Vector3(0.14, 2.2, 1.1), "red", turn, false)
	disc(d, rc + Vector3(0, 3.6, -1.45), Vector3.FORWARD, 0.5, "blue", 14)

# ---------------------------------------------------------------- the desk's drawers

static func _desk(d) -> void:
	# a pocket torch hung from the top of the drawers' block, its glass lit
	d.rod(Vector3(66.0, 4.5, -58.0), Vector3(68.4, 4.5, -58.0), 0.42, "red", false, 10)
	d.rod(Vector3(65.3, 4.5, -58.0), Vector3(66.0, 4.5, -58.0), 0.62, "metal", false, 12)
	disc(d, Vector3(65.3, 4.5, -58.0), Vector3.LEFT, 0.56, "lamp", 12)
	for x: float in [66.4, 68.0]:
		d.rod(Vector3(x, 4.9, -58.0), Vector3(x, 5.5, -58.0), 0.03, "cream", false, 4)
	# pencils leaning in its far corner, a ruler along its back
	var cols := ["blue", "yellow", "coral"]
	for i in 3:
		var foot := Vector3(73.5 - 0.6 * i, 0.0, -64.45)
		var head := Vector3(74.6, 5.0, -64.62)
		var ax := (head - foot).normalized()
		d.rod(foot, head - ax * 0.8, 0.22, cols[i], false, 6)
		Look.cone(d, head - ax * 0.8, ax, 0.22, 0.55, "wood")
	_ruler(d, Vector3(60.0, 3.6, -65.0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, 11.0, 0.9)
	# a small lantern under the pulled-out drawer's top
	lantern(d, Vector3(53.5, 3.95, -57.5), 0.45, 4.6)
	# the ruler up from the chair to the desk
	Look.bx(d, 54.0, 57.2, 21.6, 22.0, -45.5, -42.5, "yellow")
	for i in 12:
		Look.bx(d, 54.25 + 0.25 * i, 54.29 + 0.25 * i, 22.0, 22.012, -45.5, -45.5 + (0.9 if i % 4 == 0 else 0.5), "slate")

## a ruler flat on a face: from `at` along `along`, `up` its width's way, n out of the face
static func _ruler(d, at: Vector3, along: Vector3, up: Vector3, n: Vector3, ln: float, w: float) -> void:
	d.box(at + along * ln * 0.5 + up * w * 0.5 + n * 0.03, Vector3(ln, w, 0.06), "yellow", Basis(along, up, n), false)
	var i := 0
	var x := 0.5
	while x < ln - 0.2:
		var h := w * (0.5 if i % 4 == 0 else 0.3)
		d.box(at + along * x + up * (w - h * 0.5) + n * 0.065, Vector3(0.06, h, 0.012), "slate", Basis(along, up, n), false)
		x += 0.5
		i += 1

# ---------------------------------------------------------------- the bookcase, the dungeon, the tunnel

static func _bookcase(d) -> void:
	# bookmarks hanging out of the row that hides the book tunnel
	var cols := ["red", "blue", "yellow"]
	var k := 0
	for z: float in [22.0, 31.5, 39.0]:
		Look.bx(d, 71.44, 71.5, 22.6, 26.0, z, z + 0.5, cols[k])
		Look.bx(d, 71.44, 72.36, 26.0, 26.05, z, z + 0.5, cols[k])
		Look.bx(d, 72.3, 72.36, 23.6, 26.0, z, z + 0.5, cols[k])
		k += 1

static func _dungeon(d) -> void:
	# a lantern on a bracket on its west wall, chains on its east
	d.rod(Vector3(-1.5, 6.5, 6.0), Vector3(-0.85, 6.5, 6.0), 0.07, "slate", false, 6)
	lantern(d, Vector3(-0.85, 5.75, 6.0), 0.5, 6.5)
	for z: float in [4.6, 7.4]:
		d.rod(Vector3(5.42, 8.2, z), Vector3(5.42, 5.4, z), 0.06, "metal", false, 5)
		d.lathe(Vector3(5.42, 5.15, z), [Vector2(0.3, -0.06), Vector2(0.3, 0.06)], "metal", 10, false, 0.0, TAU, Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD))
		Look.bx(d, 5.44, 5.5, 8.1, 8.5, z - 0.2, z + 0.2, "metal")

static func _tunnel(d) -> void:
	# the mouse hole's frame on the room's side, and the mice's pictures inside: postage stamps
	Look.bx(d, -75.0, -74.86, 0.0, 3.6, 35.7, 36.0, "wood_dark")
	Look.bx(d, -75.0, -74.86, 0.0, 3.6, 39.0, 39.3, "wood_dark")
	Look.bx(d, -75.0, -74.86, 3.3, 3.6, 35.7, 39.3, "wood_dark")
	var cols := ["blue", "coral", "mint", "yellow"]
	var k := 0
	for z: float in [44.0, 56.0]:
		Look.bx(d, -79.2, -79.15, 1.5, 2.9, z, z + 1.1, "cream")
		Look.bx(d, -79.15, -79.13, 1.65, 2.75, z + 0.14, z + 0.96, cols[k])
		k += 1
	for x: float in [-52.0, -30.0, -4.0, 14.0]:
		Look.bx(d, x, x + 1.1, 1.5, 2.9, 69.15, 69.2, "cream")
		Look.bx(d, x + 0.14, x + 0.96, 1.65, 2.75, 69.13, 69.15, cols[k % cols.size()])
		k += 1

# ---------------------------------------------------------------- the floor's blocks, pencils and the road

## a frame and a shape on a block's face: c its middle, u and v along it (u x v = n), w and h its size
static func _face(d, c: Vector3, u: Vector3, v: Vector3, n: Vector3, w: float, h: float, shape: int) -> void:
	if w < 2.2 or h < 2.2:
		return
	var m := 0.32
	var bw := 0.2
	var a := w * 0.5 - m
	var b := h * 0.5 - m
	for s: float in [-1.0, 1.0]:
		bar(d, c - u * a + v * b * s, c + u * a + v * b * s, n, bw, 0.04, "wood")
		bar(d, c + u * a * s - v * b, c + u * a * s + v * b, n, bw, 0.04, "wood")
	var r := minf(w, h) * 0.27
	var bs := Basis(u, n, u.cross(n))
	var sides: int = [20, 3, 4, 6][shape % 4]
	d.lathe(c, [Vector2(r, 0.0), Vector2(r, 0.035), Vector2(0.0, 0.035)], "white", sides, false, 0.0, TAU, bs)

static func _blocks(d, blocks: Array, pencils: Array) -> void:
	var k := 0
	for b: Array in blocks:
		var x0: float = b[0]
		var x1: float = b[1]
		var h: float = b[2]
		var z0: float = b[3]
		var z1: float = b[4]
		var c := Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5)
		_face(d, Vector3(c.x, c.y, z1), Vector3.RIGHT, Vector3.UP, Vector3.BACK, x1 - x0, h, k)
		_face(d, Vector3(c.x, c.y, z0), Vector3.LEFT, Vector3.UP, Vector3.FORWARD, x1 - x0, h, k + 1)
		_face(d, Vector3(x1, c.y, c.z), Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, z1 - z0, h, k + 2)
		_face(d, Vector3(x0, c.y, c.z), Vector3.BACK, Vector3.UP, Vector3.LEFT, z1 - z0, h, k + 3)
		_face(d, Vector3(c.x, h, c.z), Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, x1 - x0, z1 - z0, k + 1)
		k += 1
	var cols := ["blue", "mint"]
	k = 0
	for p: Array in pencils:
		var along_x: bool = float(p[1]) - float(p[0]) > float(p[4]) - float(p[3])
		var a := Vector3(float(p[0]) + (0.0 if along_x else 0.5), 0.27, float(p[3]) + (0.5 if along_x else 0.0))
		var b := Vector3(float(p[1]) - (0.0 if along_x else 0.5), 0.27, float(p[4]) - (0.5 if along_x else 0.0))
		pencil(d, a, b, 0.27, cols[k % 2])
		k += 1

static func _road(d, site: Node3D) -> void:
	# the road's middle line, painted in dashes; a green lamp on the charger's post
	var s := 1.0
	while s < float(site.road.length) - 0.5:
		var p: Vector3 = site.road.at(s)
		d.box(p + Vector3.UP * 0.04, Vector3(0.22, 0.02, 1.4), "stone", Basis.looking_at(site.road.dir(s), Vector3.UP), false)
		s += 4.0
	var post: Vector3 = site.CHARGER + Vector3(-2.6, 1.2, -5.2)
	Look.bx(d, post.x - 0.56, post.x + 0.56, 1.2, 1.28, post.z - 0.56, post.z + 0.56, "slate")
	Look.ball(d, post + Vector3.UP * 0.32, 0.24, "sage", 10, 6)

# ---------------------------------------------------------------- the light

## the dark places' lights: warm, no shadows (the plan's section 7: only the sun casts them), one where each place's
## lantern, fairy lights or torch is
static func lights(site: Node3D) -> void:
	for l: Array in [[-66.0, 6.5, -46.0, 30.0, 1.4], [-58.0, 6.5, -16.0, 30.0, 1.4],      # under the bed: the fairy lights
			[26.0, 14.0, 57.0, 34.0, 1.4],                                                   # in the wardrobe: its lantern
			[66.0, 4.0, -57.0, 14.0, 1.4], [53.5, 3.6, -57.5, 9.0, 1.4],                     # the drawers: the torch, the small lantern
			[2.0, 5.0, 6.0, 9.0, 1.4],                                                       # the dungeon's lantern
			[-29.0, 5.0, -57.0, 16.0, 1.4], [-15.0, 5.0, -52.0, 18.0, 1.4],                  # the box fort's two
			[-66.0, 6.0, 47.0, 16.0, 1.4],                                                   # the chest's pit: fairy lights
			[-59.0, 19.2, -54.0, 10.0, 1.0]]:                                                # the pillow fort's
		var o := OmniLight3D.new()
		o.position = Vector3(l[0], l[1], l[2])
		o.omni_range = float(l[3])
		o.light_color = Color("#ffd9a0")
		o.light_energy = float(l[4])
		o.shadow_enabled = false
		site.add_child(o)
