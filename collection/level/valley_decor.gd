extends Node3D
## The Valley's three huts, each with a character of its own (Pete, 9 Dec 2026: "Give each wooden hut it's own
## personality without adding things that get in the way on the floor, use shelves, decoration, pictures, hanging
## items etc").
## - Hut 1 (honey boards, by the village): the explorer's cabin. A big map of the valley, a mountain painting, a coil of
##   rope and a sun hat on pegs, a shelf with a globe, books and a telescope, a brass compass, bunting, two lanterns.
## - Hut 2 (dark boards, green roof): the music den. Three guitars on the wall, a shelf with a radio and speakers, gold
##   records, two posters, strings of coloured lights under the beams and three paper lanterns.
## - Hut 3 (pale green boards): the potting shed. Two shelves of plants in pots, a board of garden tools, flower prints,
##   a watering can and a straw hat, hanging baskets and bunches of drying herbs.
## Nothing stands on the floor and nothing is solid: it is all on the walls or hangs from the new roof beams, and below
## LOW (a head's height) only flat things hang, so you never run or look into any of it. Each hut's things are one mesh
## with a surface a colour (a dozen draws a hut, none past SEEN).

const Materials := preload("res://level/materials.gd")

const S := 1.3
const FLOOR := 1.6 * S
const EAVE := 4.8 * S           # the walls' tops
const RIDGE := 7.46 * S
const LOW := 2.15               # m over the floor: below it, flat things only
const SEEN := 80.0
const I := Transform3D.IDENTITY
const COLOURS := {
	"wood": "#9a6a40", "wood_dark": "#5e3d24", "wood_pale": "#d3a877", "cream": "#ece6da", "iron": "#33363c",
	"brass": "#d6a73e", "rope": "#c9ad7a", "red": "#c8473a", "blue": "#3f79b8", "teal": "#2b8c8c", "green": "#4c9638",
	"leaf_dark": "#2f6e3f", "terracotta": "#c26a40", "yellow": "#e8c44a", "pink": "#e58aa5", "white": "#f4f1ea",
	"black": "#1e1e22", "straw": "#dcc072", "soil": "#4a3526", "purple": "#8b5fb0", "sunburst": "#d98a3a",
}
const GLOWS := {"glow": "#ffd27a", "glow_red": "#ff6a5a", "glow_blue": "#6ab8ff", "glow_green": "#8be36a"}

var valley: Node3D
var huts := 0           # (the checks)
var pieces := 0
var draws := 0
var lowest := 99.0      # the lowest any thing that stands out from a wall comes, over the floor
var lowest_hung := 99.0 # the lowest thing hung from a beam, over the floor
var _w := Transform3D() # the wall being hung on
var _hang := false      # hanging things from the beams now, not a wall
var _plants := {}       # the flower prints, by kind
var _parts: Array = []  # the hut being made: [Mesh, Transform3D, its material's name]
var _pics: Array = []   # its pictures: [Transform3D, Vector2 (size), Texture2D]
var _mats := {}

func build(v: Node3D) -> void:
	valley = v
	name = "Decor"
	_explorer()
	_music()
	_garden()

# ---------------------------------------------------------------- the three huts

## hut 1: its west end wall is whole (9.75 m, with the gable over it), the ridge runs east-west
func _explorer() -> void:
	var w := _wall(Vector3(13.25 * S, FLOOR, -40.0 * S), Vector3.RIGHT)
	_picture(w, 0.0, 2.75, 3.6, 2.35, _pic_map())
	_picture(w, -3.0, 2.3, 1.7, 1.15, _pic_peaks())
	# a coil of rope and a sun hat on pegs
	var g := _g(w, -4.4, 2.45, 1.4)
	_peg(g, 0.0, 0.22)
	for k in 3:
		_ring(g, 0.24 - k * 0.012, 0.03, Vector3(k * 0.015, -k * 0.01, 0.04 + k * 0.035), "rope", Vector3(PI * 0.5, 0, 0))
	g = _g(w, -3.0, 3.45, 1.5)
	_peg(g, 0.0, 0.2)
	_cyl(g, 0.29, 0.29, 0.02, Vector3(0, 0, 0.04), "straw", Vector3(PI * 0.5, 0, 0), 20)
	_ball(g, 0.17, Vector3(0, 0, 0.05), "straw", Vector3(1, 1, 0.85))
	_cyl(g, 0.172, 0.172, 0.04, Vector3(0, 0, 0.07), "red", Vector3(PI * 0.5, 0, 0), 20)
	# the shelf: a globe, books, a telescope
	g = _g(w, 3.35, 2.4, 1.3)
	var top := _shelf(g, -1.05, 1.05, 0.0)
	_cyl(g, 0.09, 0.1, 0.03, Vector3(-0.68, top + 0.015, 0.15), "brass")
	_rod(g, Vector3(-0.68, top + 0.02, 0.15), Vector3(-0.68, top + 0.1, 0.15), 0.014, "brass")
	_ball(g, 0.16, Vector3(-0.68, top + 0.25, 0.15), "blue")
	for b: Array in [[0.1, 0.06, 0.09, 0.07], [-0.08, -0.04, 0.1, 0.06], [0.02, -0.11, -0.08, 0.05], [-0.06, 0.09, -0.1, 0.055]]:
		_ball(g, float(b[3]), Vector3(-0.68 + float(b[0]), top + 0.25 + float(b[1]), 0.15 + float(b[2])), "green", Vector3(1, 1, 0.6))
	_ring(g, 0.185, 0.008, Vector3(-0.68, top + 0.25, 0.15), "brass", Vector3(PI * 0.5, 0.0, 0.3))
	var u := -0.32
	for b: Array in [[0.07, 0.3, "red"], [0.05, 0.26, "teal"], [0.08, 0.32, "wood_dark"], [0.06, 0.27, "yellow"], [0.07, 0.29, "blue"]]:
		_box(g, Vector3(float(b[0]), float(b[1]), 0.2), Vector3(u + float(b[0]) * 0.5, top + float(b[1]) * 0.5, 0.14), String(b[2]))
		u += float(b[0]) + 0.006
	_box(g, Vector3(0.06, 0.28, 0.2), Vector3(u + 0.1, top + 0.13, 0.14), "green", Vector3(0, 0, 0.32))
	_cyl(g, 0.035, 0.05, 0.46, Vector3(0.7, top + 0.05, 0.15), "brass", Vector3(0, 0, PI * 0.5))
	for k: float in [-0.14, 0.12]:
		_cyl(g, 0.054, 0.054, 0.03, Vector3(0.7 + k, top + 0.05, 0.15), "black", Vector3(0, 0, PI * 0.5))
	# the compass over it
	g = _g(w, 3.35, 3.38, 1.35)
	_cyl(g, 0.3, 0.3, 0.03, Vector3(0, 0, 0.03), "cream", Vector3(PI * 0.5, 0, 0), 24)
	_ring(g, 0.3, 0.025, Vector3(0, 0, 0.04), "brass", Vector3(PI * 0.5, 0, 0))
	_prism(g, Vector3(0.09, 0.24, 0.012), Vector3(0, 0.12, 0.055), "red")
	_prism(g, Vector3(0.09, 0.24, 0.012), Vector3(0, -0.12, 0.055), "iron", Vector3(0, 0, PI))
	_ball(g, 0.03, Vector3(0, 0, 0.06), "brass")
	for k in 4:
		var d := Vector3(cos(k * PI * 0.5), sin(k * PI * 0.5), 0)
		_box(g, Vector3(0.02, 0.05, 0.01), Vector3(0, 0, 0.05) + d * 0.25, "iron", Vector3(0, 0, k * PI * 0.5 + PI * 0.5))
	# bunting up the gable, from each corner to the ridge
	var cols := ["red", "yellow", "blue", "cream"]
	for s: float in [-1.0, 1.0]:
		_bunting(w, Vector3(s * 4.4, 4.05, 0.06), Vector3(0, 6.1, 0.06), 0.3, 9, cols, 1.5)
	# paintings by the doors
	_picture(_wall(Vector3(21.1 * S, FLOOR, -43.75 * S), Vector3.BACK), 0.0, 2.5, 2.2, 1.45, _pic_lake())
	_picture(_wall(Vector3(14.9 * S, FLOOR, -36.25 * S), Vector3.FORWARD), 0.0, 2.5, 1.5, 2.0, _pic_balloon())
	# the roof's beams, a lantern under each, and bunting from beam to beam along the room
	_hang = true
	var xs: Array[float] = [15.5 * S, 18.0 * S, 20.5 * S]
	for x in xs:
		_beam(false, x, -43.75 * S, -36.25 * S)
		_lantern(_gw(Vector3(x, EAVE - 0.24, -40.0 * S), 1.4), Vector3.ZERO, 0.3)
	for z: float in [-42.1 * S, -37.9 * S]:
		for k in 2:
			_bunting(I, Vector3(xs[k], EAVE - 0.26, z), Vector3(xs[k + 1], EAVE - 0.26, z), 0.3, 6, cols, 1.4)
	_commit("Explorer")

## hut 2: its north wall is whole (12.35 m, with the gable over it), the ridge runs north-south
func _music() -> void:
	var w := _wall(Vector3(42.0 * S, FLOOR, -41.75 * S), Vector3.BACK)
	_guitar(_g(w, -5.1, 2.2, 1.6), "sunburst", 0.06, false)
	_guitar(_g(w, -3.6, 2.2, 1.5), "red", -0.05, true)
	_guitar(_g(w, -2.3, 2.25, 1.05), "teal", 0.08, false)
	_picture(w, -0.9, 2.6, 1.3, 1.8, _pic_notes(Color("#2b8c8c"), Color("#f4f1ea")), "black")
	_picture(w, 5.1, 2.6, 1.3, 1.8, _pic_notes(Color("#e8c44a"), Color("#1e1e22")), "black")
	var g := _g(w, 2.05, 2.35, 1.4)
	var top := _shelf(g, -1.5, 1.5, 0.0, 0.32)
	for u: float in [-1.18, 1.18]:   # the speakers
		_box(g, Vector3(0.3, 0.46, 0.22), Vector3(u, top + 0.23, 0.16), "wood_dark")
		_cyl(g, 0.1, 0.1, 0.02, Vector3(u, top + 0.16, 0.275), "black", Vector3(PI * 0.5, 0, 0), 16)
		_cyl(g, 0.045, 0.045, 0.03, Vector3(u, top + 0.16, 0.28), "cream", Vector3(PI * 0.5, 0, 0), 12)
		_cyl(g, 0.05, 0.05, 0.02, Vector3(u, top + 0.36, 0.275), "black", Vector3(PI * 0.5, 0, 0), 12)
	_box(g, Vector3(0.66, 0.3, 0.2), Vector3(0, top + 0.15, 0.16), "red")   # the radio
	for k: float in [-0.2, 0.2]:
		_cyl(g, 0.095, 0.095, 0.02, Vector3(k, top + 0.13, 0.265), "black", Vector3(PI * 0.5, 0, 0), 16)
		_cyl(g, 0.04, 0.04, 0.03, Vector3(k, top + 0.13, 0.27), "cream", Vector3(PI * 0.5, 0, 0), 12)
	_box(g, Vector3(0.2, 0.06, 0.02), Vector3(0, top + 0.245, 0.265), "cream")
	for k in 3:
		_cyl(g, 0.016, 0.016, 0.03, Vector3(-0.08 + k * 0.08, top + 0.305, 0.16), "brass")
	_rod(g, Vector3(-0.25, top + 0.3, 0.16), Vector3(-0.2, top + 0.4, 0.16), 0.012, "iron")
	_rod(g, Vector3(0.25, top + 0.3, 0.16), Vector3(0.2, top + 0.4, 0.16), 0.012, "iron")
	_rod(g, Vector3(-0.2, top + 0.4, 0.16), Vector3(0.2, top + 0.4, 0.16), 0.014, "iron")
	_rod(g, Vector3(0.3, top + 0.3, 0.2), Vector3(0.52, top + 0.62, 0.2), 0.006, "iron")   # its aerial
	for k in 2:   # a few records leaning by the speakers
		_cyl(g, 0.15, 0.15, 0.012, Vector3(-0.72 + k * 1.3, top + 0.15, 0.1 + k * 0.03), "black", Vector3(PI * 0.5 - 0.2, 0, 0), 18)
		_cyl(g, 0.05, 0.05, 0.014, Vector3(-0.72 + k * 1.3, top + 0.15, 0.108 + k * 0.03), "yellow" if k == 0 else "teal", Vector3(PI * 0.5 - 0.2, 0, 0), 12)
	for u: float in [0.85, 2.05, 3.25]:
		_record(_g(w, u, 3.75, 1.3))
	# coloured lights up the gable and under the beams, paper lanterns from the middle beam
	var glows := ["glow", "glow_red", "glow_blue", "glow_green"]
	for s: float in [-1.0, 1.0]:
		_lights(w, Vector3(s * 5.6, 4.15, 0.07), Vector3(0, 6.9, 0.07), 0.2, 18, glows)
	_picture(_wall(Vector3(37.25 * S, FLOOR, -35.4 * S), Vector3.RIGHT), 0.0, 2.6, 1.3, 1.8, _pic_notes(Color("#c8473a"), Color("#f4f1ea")), "black")
	_picture(_wall(Vector3(46.75 * S, FLOOR, -40.6 * S), Vector3.LEFT), 0.0, 2.6, 1.3, 1.8, _pic_notes(Color("#8b5fb0"), Color("#f4f1ea")), "black")
	_hang = true
	for z: float in [-40.0 * S, -38.0 * S, -36.0 * S]:
		_beam(true, z, 37.25 * S, 46.75 * S)
	for z: float in [-40.0 * S, -36.0 * S]:
		for k in 3:
			var x0 := 37.25 * S + 0.3 + k * 3.92
			_lights(I, Vector3(x0, EAVE - 0.26, z), Vector3(x0 + 3.9, EAVE - 0.26, z), 0.28, 9, glows)
	var cols := ["red", "yellow", "teal"]
	for k in 3:
		_paper_lantern(_gw(Vector3(42.0 * S + (k - 1) * 3.1, EAVE - 0.24, -38.0 * S), 1.3), Vector3.ZERO, 0.1 + 0.1 * (k % 2), String(cols[k]))
	_commit("Music")

## hut 3: its south wall is whole (12.35 m, with the gable over it), the ridge runs north-south
func _garden() -> void:
	var w := _wall(Vector3(51.5 * S, FLOOR, -21.25 * S), Vector3.FORWARD)
	var kind := 0
	for v: float in [2.35, 3.45]:
		var g := _g(w, -3.6, v, 1.35)
		var top := _shelf(g, -1.7, 1.7, 0.0, 0.34)
		for k in 6:
			_pot(g, Vector3(-1.42 + k * 0.57, top, 0.17), (kind * 3 + k) % 5, 1.0 if (k + kind) % 2 == 0 else 0.82)
		kind += 1
	# the board of tools
	var b := _g(w, 0.75, 2.7, 1.4)
	_box(b, Vector3(2.3, 1.5, 0.03), Vector3(0, 0, 0.015), "wood_pale")
	for e: Array in [[2.3, 0.06, 0.0, 0.75], [2.3, 0.06, 0.0, -0.75], [0.06, 1.56, 1.15, 0.0], [0.06, 1.56, -1.15, 0.0]]:
		_box(b, Vector3(float(e[0]), float(e[1]), 0.045), Vector3(float(e[2]), float(e[3]), 0.0225), "wood_dark")
	_trowel(b, -0.8, 0.25)
	_hand_fork(b, -0.35, 0.25)
	_shears(b, 0.2, 0.2)
	_rake(b, 0.8, 0.0)
	_ring(b, 0.16, 0.022, Vector3(-0.6, -0.4, 0.06), "green", Vector3(PI * 0.5, 0, 0))   # a coil of hose
	_ring(b, 0.12, 0.022, Vector3(-0.6, -0.4, 0.085), "green", Vector3(PI * 0.5, 0, 0))
	_peg(b, -0.6, -0.24)
	var twine := ["rope", "red", "rope"]
	for k in 3:   # balls of twine
		_ball(b, 0.07, Vector3(-0.05 + k * 0.2, -0.5, 0.08), String(twine[k]), Vector3(1, 1, 0.8))
	# flower prints, a watering can and a straw hat over them
	for k in 3:
		_picture(w, 3.2 + k * 0.95, 2.4, 0.75, 1.02, _pic_plant(k), "wood_pale")
	_watering_can(_g(w, 3.6, 3.6, 1.4))
	var h := _g(w, 5.0, 3.55, 1.4)
	_peg(h, 0.0, 0.2)
	_cyl(h, 0.31, 0.31, 0.02, Vector3(0, 0, 0.04), "straw", Vector3(PI * 0.5, 0, 0), 20)
	_cyl(h, 0.13, 0.155, 0.14, Vector3(0, 0, 0.11), "straw", Vector3(PI * 0.5, 0, 0), 16)
	_cyl(h, 0.158, 0.158, 0.04, Vector3(0, 0, 0.07), "pink", Vector3(PI * 0.5, 0, 0), 16)
	# big prints either side of the north window
	for k in 2:
		_picture(_wall(Vector3((48.2 + k * 6.55) * S, FLOOR, -28.75 * S), Vector3.BACK), 0.0, 2.6, 1.3, 1.78, _pic_plant(k + 1), "wood_pale")
	# the beams: baskets of flowers from the outer two, herbs drying along the middle one
	_hang = true
	var zs: Array[float] = [-27.0 * S, -25.0 * S, -23.0 * S]
	for z in zs:
		_beam(true, z, 46.75 * S, 56.25 * S)
	var fl := ["pink", "yellow", "purple", "red"]
	var n := 0
	for z: float in [zs[0], zs[2]]:
		for x: float in [49.0 * S, 54.0 * S]:
			_basket(_gw(Vector3(x, EAVE - 0.24, z), 1.3), Vector3.ZERO, 0.55, String(fl[n]))
			n += 1
	var herbs := ["purple", "leaf_dark", "yellow", "green", "pink"]
	for k in 9:
		_herbs(_gw(Vector3(47.6 * S + k * 1.25, EAVE - 0.24, zs[1]), 1.3), Vector3.ZERO, String(herbs[k % herbs.size()]), 0.16 + 0.06 * (k % 3))
	_commit("Garden")

# ---------------------------------------------------------------- putting things up

## a wall to hang things on: `p` its inner face's middle at the floor, `out` the way it faces. In it, x runs to your
## right as you face the wall, y is the height over the floor and z how far a thing stands out from the wall.
func _wall(p: Vector3, out: Vector3) -> Transform3D:
	_w = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), p)
	_hang = false
	return _w

## a place on a wall (u along it, v up it) to build a thing `k` times its made size
func _g(at: Transform3D, u: float, v: float, k: float) -> Transform3D:
	return at * Transform3D(Basis.from_scale(Vector3(k, k, k)), Vector3(u, v, 0))

## a place to hang a thing from (the valley's own space), `k` times its made size
func _gw(p: Vector3, k: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(k, k, k)), p)

## (the checks) how low each thing comes
func _note(xf: Transform3D) -> void:
	var h := xf.origin.y - FLOOR
	if _hang:
		lowest_hung = minf(lowest_hung, h)
	elif (xf.origin - _w.origin).dot(_w.basis.z) > 0.2:
		lowest = minf(lowest, h)

func _put(at: Transform3D, mesh: Mesh, pos: Vector3, mat: String, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> void:
	var xf := at * Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), pos)
	_parts.append([mesh, xf, mat])
	_note(xf)

func _box(at: Transform3D, size: Vector3, pos: Vector3, mat: String, rot: Vector3 = Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	_put(at, m, pos, mat, rot)

## a cylinder or cone standing up (`r_top` and `r_bot`), turned by `rot`
func _cyl(at: Transform3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: String, rot: Vector3 = Vector3.ZERO, sides: int = 12) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = sides
	m.rings = 0
	_put(at, m, pos, mat, rot)

func _ball(at: Transform3D, r: float, pos: Vector3, mat: String, scale: Vector3 = Vector3.ONE) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12 if r > 0.06 else 8
	m.rings = 6 if r > 0.06 else 4
	_put(at, m, pos, mat, Vector3.ZERO, scale)

## a ring lying flat (round the y axis), `thick` its tube's radius
func _ring(at: Transform3D, r: float, thick: float, pos: Vector3, mat: String, rot: Vector3 = Vector3.ZERO) -> void:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = 20
	m.ring_segments = 8
	_put(at, m, pos, mat, rot)

## a flat triangle, its point up
func _prism(at: Transform3D, size: Vector3, pos: Vector3, mat: String, rot: Vector3 = Vector3.ZERO) -> void:
	var m := PrismMesh.new()
	m.size = size
	_put(at, m, pos, mat, rot)

## a thin round rod from a to b
func _rod(at: Transform3D, a: Vector3, b: Vector3, r: float, mat: String) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var y := d / length
	var x := (y.cross(Vector3.BACK) if absf(y.dot(Vector3.BACK)) < 0.95 else y.cross(Vector3.RIGHT)).normalized()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = length
	m.radial_segments = 6
	m.rings = 0
	var xf := at * Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	_parts.append([m, xf, mat])
	_note(xf)

func _peg(at: Transform3D, u: float, v: float) -> void:
	_cyl(at, 0.02, 0.02, 0.14, Vector3(u, v, 0.07), "wood_dark", Vector3(PI * 0.5, 0, 0), 8)

## a shelf on two or more brackets, from u0 to u1 at height v; returns its top
func _shelf(at: Transform3D, u0: float, u1: float, v: float, depth: float = 0.3) -> float:
	_box(at, Vector3(u1 - u0, 0.05, depth), Vector3((u0 + u1) * 0.5, v, depth * 0.5), "wood")
	var n := maxi(2, int(ceilf((u1 - u0) / 1.4)) + 1)
	for i in n:
		var u := lerpf(u0 + 0.18, u1 - 0.18, float(i) / float(n - 1))
		_box(at, Vector3(0.05, 0.26, 0.04), Vector3(u, v - 0.155, 0.02), "wood_dark")
		_rod(at, Vector3(u, v - 0.26, 0.03), Vector3(u, v - 0.03, depth * 0.85), 0.02, "wood_dark")
	return v + 0.025

## a picture in a frame, `w` by `h`, its middle at u, v
func _picture(at: Transform3D, u: float, v: float, w: float, h: float, tex: Texture2D, frame: String = "wood_dark") -> void:
	var f := 0.06
	for sy: float in [-1.0, 1.0]:
		_box(at, Vector3(w + f * 2.0, f, 0.05), Vector3(u, v + sy * (h + f) * 0.5, 0.025), frame)
		_box(at, Vector3(f, h, 0.05), Vector3(u + sy * (w + f) * 0.5, v, 0.025), frame)
	_pics.append([at * Transform3D(Basis(), Vector3(u, v, 0.018)), Vector2(w, h), tex])

## a tie beam across the hut under its eaves (along x, or along z) with a post up to the ridge
func _beam(along_x: bool, at: float, a0: float, a1: float) -> void:
	var mid := (a0 + a1) * 0.5
	var c := Vector3(mid, EAVE - 0.13, at) if along_x else Vector3(at, EAVE - 0.13, mid)
	_box(I, Vector3(a1 - a0 + 0.3, 0.22, 0.18) if along_x else Vector3(0.18, 0.22, a1 - a0 + 0.3), c, "wood_dark")
	var post := RIDGE - 0.4 - EAVE
	_box(I, Vector3(0.16, post, 0.16), Vector3(c.x, EAVE - 0.02 + post * 0.5, c.z), "wood_dark")
	for s: float in [-1.0, 1.0]:   # a strut each side, from the beam up to the post
		var foot := c + (Vector3(s * 1.5, 0.1, 0) if along_x else Vector3(0, 0.1, s * 1.5))
		_rod(I, foot, Vector3(c.x, EAVE + post * 0.55, c.z), 0.06, "wood_dark")

## a lantern hanging `drop` under `top`
func _lantern(at: Transform3D, top: Vector3, drop: float) -> void:
	var p := top - Vector3.UP * drop
	_rod(at, top, p, 0.012, "iron")
	_ring(at, 0.045, 0.01, p - Vector3.UP * 0.04, "iron", Vector3(PI * 0.5, 0, 0))
	_cyl(at, 0.03, 0.13, 0.1, p - Vector3.UP * 0.13, "iron")
	_cyl(at, 0.085, 0.085, 0.22, p - Vector3.UP * 0.29, "glow", Vector3.ZERO, 10)
	for k in 4:
		var o := Vector3(cos(k * PI * 0.5 + 0.785), 0, sin(k * PI * 0.5 + 0.785)) * 0.098
		_rod(at, p + o - Vector3.UP * 0.18, p + o - Vector3.UP * 0.4, 0.008, "iron")
	_cyl(at, 0.12, 0.1, 0.05, p - Vector3.UP * 0.425, "iron")

## a round paper lantern hanging `drop` under `top`
func _paper_lantern(at: Transform3D, top: Vector3, drop: float, col: String) -> void:
	var p := top - Vector3.UP * (drop + 0.3)
	_rod(at, top, p + Vector3.UP * 0.26, 0.008, "black")
	_ball(at, 0.3, p, col, Vector3(1, 0.9, 1))
	for y: float in [-0.26, 0.26]:
		_cyl(at, 0.09, 0.09, 0.03, p + Vector3.UP * y, "black")
	for k: float in [-0.12, 0.0, 0.12]:
		_ring(at, sqrt(0.09 - k * k * 1.2) * 1.005, 0.006, p + Vector3.UP * k, "black")
	_rod(at, p - Vector3.UP * 0.27, p - Vector3.UP * 0.5, 0.012, "brass")

## a string sagging from a to b with `n` little flags on it
func _bunting(at: Transform3D, a: Vector3, b: Vector3, sag: float, n: int, cols: Array, k: float = 1.0) -> void:
	var prev := a
	for i in range(1, n * 2 + 1):
		var t := float(i) / float(n * 2)
		var p := a.lerp(b, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t))
		_rod(at, prev, p, 0.007, "rope")
		if i % 2 == 1:
			_prism(at, Vector3(0.24 * k, 0.27 * k, 0.012), p - Vector3.UP * (0.14 * k), String(cols[(i / 2) % cols.size()]), Vector3(0, 0, PI))
		prev = p

## a string of little coloured lights sagging from a to b
func _lights(at: Transform3D, a: Vector3, b: Vector3, sag: float, n: int, glows: Array) -> void:
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := a.lerp(b, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t))
		_rod(at, prev, p, 0.007, "black")
		if i < n:
			_cyl(at, 0.016, 0.016, 0.03, p - Vector3.UP * 0.02, "black", Vector3.ZERO, 6)
			_ball(at, 0.05, p - Vector3.UP * 0.08, String(glows[i % glows.size()]), Vector3(1, 1.3, 1))
		prev = p

## a guitar hung flat on the wall, its body's middle at `at`; `tilt` how far it leans
func _guitar(at: Transform3D, col: String, tilt: float, electric: bool) -> void:
	var s := 1.0
	var g := at * Transform3D(Basis(Vector3.BACK, tilt), Vector3.ZERO)
	_peg(g, 0.0, 0.7 * s)
	_ball(g, 0.21 * s, Vector3(0, -0.2 * s, 0.06), col, Vector3(1, 0.92, 0.24))
	_ball(g, 0.16 * s, Vector3(0, 0.08 * s, 0.06), col, Vector3(1, 0.92, 0.3))
	_box(g, Vector3(0.055 * s, 0.58 * s, 0.03), Vector3(0, 0.47 * s, 0.085), "wood_dark")
	_box(g, Vector3(0.09 * s, 0.17 * s, 0.03), Vector3(0, 0.84 * s, 0.08), "wood_dark" if electric else "wood_pale", Vector3(0.12, 0, 0))
	for k in 4:
		_ball(g, 0.016 * s, Vector3((0.055 if k % 2 == 0 else -0.055) * s, (0.8 + 0.08 * (k / 2)) * s, 0.08), "brass")
	_box(g, Vector3(0.13 * s, 0.028 * s, 0.02), Vector3(0, -0.29 * s, 0.112), "wood_dark")
	if electric:
		_cyl(g, 0.1 * s, 0.1 * s, 0.01, Vector3(0.05 * s, -0.14 * s, 0.111), "cream", Vector3(PI * 0.5, 0, 0), 14)
		for y: float in [-0.1, -0.2]:
			_box(g, Vector3(0.1 * s, 0.03 * s, 0.014), Vector3(0, y * s, 0.118), "black")
		for k in 2:
			_cyl(g, 0.018 * s, 0.018 * s, 0.02, Vector3(0.11 * s, (-0.26 - 0.06 * k) * s, 0.115), "brass", Vector3(PI * 0.5, 0, 0), 8)
	else:
		_cyl(g, 0.058 * s, 0.058 * s, 0.01, Vector3(0, -0.03 * s, 0.113), "black", Vector3(PI * 0.5, 0, 0), 14)
		_ring(g, 0.066 * s, 0.006, Vector3(0, -0.03 * s, 0.113), "wood_dark", Vector3(PI * 0.5, 0, 0))
	for k in 3:   # the strings
		_rod(g, Vector3((k - 1) * 0.014 * s, -0.29 * s, 0.122), Vector3((k - 1) * 0.012 * s, 0.76 * s, 0.103), 0.0022, "cream")

## a gold record in a frame
func _record(at: Transform3D) -> void:
	var u := 0.0
	var v := 0.0
	_box(at, Vector3(0.56, 0.62, 0.03), Vector3(u, v, 0.015), "black")
	for sy: float in [-1.0, 1.0]:
		_box(at, Vector3(0.64, 0.04, 0.045), Vector3(u, v + sy * 0.33, 0.0225), "brass")
		_box(at, Vector3(0.04, 0.62, 0.045), Vector3(u + sy * 0.3, v, 0.0225), "brass")
	_cyl(at, 0.2, 0.2, 0.012, Vector3(u, v + 0.04, 0.036), "brass", Vector3(PI * 0.5, 0, 0), 22)
	_cyl(at, 0.066, 0.066, 0.014, Vector3(u, v + 0.04, 0.037), "red", Vector3(PI * 0.5, 0, 0), 14)
	_cyl(at, 0.012, 0.012, 0.016, Vector3(u, v + 0.04, 0.038), "black", Vector3(PI * 0.5, 0, 0), 8)
	_box(at, Vector3(0.22, 0.05, 0.01), Vector3(u, v - 0.235, 0.035), "brass")

## a plant in a clay pot standing at `p` (on a shelf); five kinds
func _pot(at: Transform3D, p: Vector3, kind: int, s: float) -> void:
	_cyl(at, 0.13 * s, 0.09 * s, 0.2 * s, p + Vector3.UP * 0.1 * s, "terracotta")
	_cyl(at, 0.145 * s, 0.145 * s, 0.045 * s, p + Vector3.UP * 0.2 * s, "terracotta")
	_cyl(at, 0.125 * s, 0.125 * s, 0.01, p + Vector3.UP * 0.224 * s, "soil")
	var t := p + Vector3.UP * 0.22 * s
	match kind:
		0:   # a round bush
			_ball(at, 0.15 * s, t + Vector3(0, 0.12, 0) * s, "green")
			_ball(at, 0.11 * s, t + Vector3(0.1, 0.2, 0.03) * s, "leaf_dark")
			_ball(at, 0.1 * s, t + Vector3(-0.09, 0.22, -0.02) * s, "green")
		1:   # a cactus in flower
			_cyl(at, 0.065 * s, 0.065 * s, 0.24 * s, t + Vector3.UP * 0.12 * s, "leaf_dark", Vector3.ZERO, 10)
			_ball(at, 0.065 * s, t + Vector3.UP * 0.24 * s, "leaf_dark")
			_rod(at, t + Vector3(0.06, 0.1, 0) * s, t + Vector3(0.13, 0.12, 0) * s, 0.03 * s, "leaf_dark")
			_rod(at, t + Vector3(0.13, 0.11, 0) * s, t + Vector3(0.13, 0.2, 0) * s, 0.03 * s, "leaf_dark")
			_ball(at, 0.035 * s, t + Vector3.UP * 0.31 * s, "pink")
		2:   # a flower on a stem
			_rod(at, t, t + Vector3(0.02, 0.34, 0) * s, 0.012, "leaf_dark")
			_ball(at, 0.07 * s, t + Vector3(0.07, 0.12, 0) * s, "green", Vector3(1, 0.35, 0.6))
			_ball(at, 0.07 * s, t + Vector3(-0.06, 0.18, 0) * s, "green", Vector3(1, 0.35, 0.6))
			for k in 5:
				_ball(at, 0.045 * s, t + (Vector3(0.02, 0.36, 0.01) + Vector3(cos(k * TAU / 5.0), sin(k * TAU / 5.0), 0) * 0.06) * s, "yellow", Vector3(1, 1, 0.5))
			_ball(at, 0.04 * s, t + Vector3(0.02, 0.36, 0.03) * s, "sunburst")
		3:   # a trailing plant, over the shelf's edge
			_ball(at, 0.14 * s, t + Vector3(0, 0.08, 0) * s, "green", Vector3(1, 0.7, 1))
			for k in 3:
				var x := (k - 1) * 0.09 * s
				for j in 5:
					_ball(at, (0.055 - j * 0.006) * s, t + Vector3(x + sin(j * 1.3 + k) * 0.02, 0.02 - j * 0.085, 0.13 + minf(j, 1.0) * 0.06) * s, "green" if (j + k) % 2 == 0 else "leaf_dark")
		_:   # tall leaves
			for k in 5:
				var a := (k - 2) * 0.32
				_ball(at, 0.2 * s, t + Vector3(sin(a) * 0.16, 0.17, 0) * s, "leaf_dark" if k % 2 == 0 else "green", Vector3(0.22, 1, 0.16))
			_ball(at, 0.04 * s, t + Vector3(0, 0.34, 0.02) * s, "pink")

func _trowel(at: Transform3D, u: float, v: float) -> void:
	_peg(at, u, v + 0.2)
	_rod(at, Vector3(u, v + 0.2, 0.05), Vector3(u, v + 0.02, 0.05), 0.022, "wood")
	_rod(at, Vector3(u, v + 0.02, 0.05), Vector3(u, v - 0.06, 0.05), 0.01, "iron")
	_prism(at, Vector3(0.13, 0.24, 0.014), Vector3(u, v - 0.17, 0.05), "iron", Vector3(0, 0, PI))

func _hand_fork(at: Transform3D, u: float, v: float) -> void:
	_peg(at, u, v + 0.2)
	_rod(at, Vector3(u, v + 0.2, 0.05), Vector3(u, v + 0.02, 0.05), 0.022, "wood")
	_rod(at, Vector3(u, v + 0.02, 0.05), Vector3(u, v - 0.08, 0.05), 0.01, "iron")
	_rod(at, Vector3(u - 0.05, v - 0.08, 0.05), Vector3(u + 0.05, v - 0.08, 0.05), 0.01, "iron")
	for k in 3:
		_rod(at, Vector3(u + (k - 1) * 0.05, v - 0.08, 0.05), Vector3(u + (k - 1) * 0.05, v - 0.26, 0.05), 0.009, "iron")

func _shears(at: Transform3D, u: float, v: float) -> void:
	_peg(at, u, v + 0.02)
	for s: float in [-1.0, 1.0]:
		_rod(at, Vector3(u + s * 0.07, v + 0.24, 0.05), Vector3(u - s * 0.03, v - 0.04, 0.05), 0.011, "iron")
		_prism(at, Vector3(0.05, 0.26, 0.012), Vector3(u - s * 0.05, v - 0.16, 0.05), "iron", Vector3(0, 0, PI - s * 0.14))
		_ring(at, 0.045, 0.013, Vector3(u + s * 0.085, v + 0.28, 0.05), "red", Vector3(PI * 0.5, 0, 0))

func _rake(at: Transform3D, u: float, v: float) -> void:
	_peg(at, u, v + 0.52)
	_rod(at, Vector3(u, v + 0.6, 0.05), Vector3(u, v - 0.4, 0.05), 0.02, "wood")
	_rod(at, Vector3(u - 0.16, v - 0.4, 0.05), Vector3(u + 0.16, v - 0.4, 0.05), 0.014, "iron")
	for k in 7:
		_rod(at, Vector3(u - 0.15 + k * 0.05, v - 0.4, 0.05), Vector3(u - 0.15 + k * 0.05, v - 0.5, 0.06), 0.007, "iron")

## a watering can on a hook, its middle at `at`
func _watering_can(at: Transform3D) -> void:
	var u := 0.0
	var v := 0.0
	_cyl(at, 0.02, 0.02, 0.32, Vector3(u, v + 0.24, 0.16), "iron", Vector3(PI * 0.5, 0, 0), 8)
	_cyl(at, 0.14, 0.15, 0.28, Vector3(u, v, 0.2), "teal", Vector3.ZERO, 16)
	_cyl(at, 0.15, 0.15, 0.02, Vector3(u, v + 0.14, 0.2), "teal", Vector3.ZERO, 16)
	_ring(at, 0.11, 0.013, Vector3(u, v + 0.16, 0.2), "teal", Vector3(PI * 0.5, 0, 0))
	_ring(at, 0.1, 0.013, Vector3(u - 0.19, v, 0.2), "teal", Vector3(PI * 0.5, 0, 0))
	_rod(at, Vector3(u + 0.12, v - 0.08, 0.2), Vector3(u + 0.42, v + 0.14, 0.2), 0.022, "teal")
	_cyl(at, 0.055, 0.03, 0.06, Vector3(u + 0.44, v + 0.155, 0.2), "teal", Vector3(0, 0, -0.94), 10)

## a basket of flowers hanging `drop` under `top` on three chains
func _basket(at: Transform3D, top: Vector3, drop: float, flower: String) -> void:
	var c := top - Vector3.UP * drop
	_ring(at, 0.03, 0.008, top - Vector3.UP * 0.03, "iron", Vector3(PI * 0.5, 0, 0))
	for k in 3:
		var o := Vector3(cos(k * TAU / 3.0), 0, sin(k * TAU / 3.0)) * 0.25
		_rod(at, top - Vector3.UP * 0.05, c + o, 0.007, "iron")
	_ball(at, 0.27, c - Vector3.UP * 0.03, "wood_dark", Vector3(1, 0.62, 1))
	_ring(at, 0.255, 0.018, c, "rope")
	for k in 6:
		var a := k * TAU / 6.0
		_ball(at, 0.13, c + Vector3(cos(a) * 0.14, 0.07, sin(a) * 0.14), "green" if k % 2 == 0 else "leaf_dark")
		_ball(at, 0.055, c + Vector3(cos(a + 0.5) * 0.17, 0.17, sin(a + 0.5) * 0.17), flower)
		if k % 2 == 0:   # a trail of leaves over the rim
			for j in 5:
				_ball(at, 0.055 - j * 0.006, c + Vector3(cos(a) * (0.27 + j * 0.008), -0.02 - j * 0.09, sin(a) * (0.27 + j * 0.008)), "green" if j % 2 == 0 else "leaf_dark")
	_ball(at, 0.15, c + Vector3.UP * 0.12, "green")
	_ball(at, 0.06, c + Vector3.UP * 0.27, flower)

## a bunch of herbs drying head down, on a string `drop` long
func _herbs(at: Transform3D, top: Vector3, col: String, drop: float) -> void:
	var p := top - Vector3.UP * drop
	_rod(at, top, p, 0.006, "rope")
	_cyl(at, 0.02, 0.035, 0.12, p - Vector3.UP * 0.06, "leaf_dark", Vector3.ZERO, 8)
	_ring(at, 0.03, 0.008, p - Vector3.UP * 0.07, "rope")
	_cyl(at, 0.035, 0.11, 0.22, p - Vector3.UP * 0.23, "leaf_dark", Vector3.ZERO, 9)
	for k in 5:
		var a := k * TAU / 5.0
		_ball(at, 0.05, p + Vector3(cos(a) * 0.07, -0.35, sin(a) * 0.07), col)
	_ball(at, 0.055, p - Vector3.UP * 0.38, col)

# ---------------------------------------------------------------- one mesh a hut

func _commit(nm: String) -> void:
	var by := {}
	for p: Array in _parts:
		if not by.has(p[2]):
			by[p[2]] = []
		(by[p[2]] as Array).append(p)
	var mesh := ArrayMesh.new()
	for k: String in by:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Array in by[k]:
			st.append_from(p[0] as Mesh, 0, p[1] as Transform3D)
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat(k))
	for p: Array in _pics:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q := QuadMesh.new()
		q.size = p[1]
		st.append_from(q, 0, p[0] as Transform3D)
		st.commit(mesh)
		var m := StandardMaterial3D.new()
		m.albedo_texture = p[2] as Texture2D
		m.roughness = 0.9
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = SEEN
	mi.visibility_range_end_margin = 6.0
	add_child(mi)
	mi.set_meta("hut", nm)
	huts += 1
	pieces += _parts.size() + _pics.size()
	draws += mesh.get_surface_count()
	_parts.clear()
	_pics.clear()

func _mat(k: String) -> Material:
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	if GLOWS.has(k):
		m.albedo_color = Color(String(GLOWS[k]))
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.4
		Materials.lift(m)   # (G1: glows as before over the 1.8 threshold)
	else:
		m.albedo_color = Color(String(COLOURS.get(k, "#ff00ff")))
		m.roughness = 0.8
		if k == "brass":
			m.metallic = 0.7
			m.roughness = 0.35
		elif k == "iron":
			m.metallic = 0.4
			m.roughness = 0.5
	# the walkways' own drawn boards on the shelves and beams
	var dm: Dictionary = valley.dressing._mats if valley != null and valley.get("dressing") != null else {}
	if (k == "wood" or k == "wood_dark") and dm.has(k):
		_mats[k] = dm[k]
		return dm[k]
	_mats[k] = m
	return m

# ---------------------------------------------------------------- the pictures (drawn here)

func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	_oval(img, c, r, r, col)

func _oval(img: Image, c: Vector2, rx: float, ry: float, col: Color) -> void:
	for y in range(maxi(0, int(c.y - ry)), mini(img.get_height(), int(c.y + ry) + 2)):
		for x in range(maxi(0, int(c.x - rx)), mini(img.get_width(), int(c.x + rx) + 2)):
			var d := Vector2((x - c.x) / rx, (y - c.y) / ry)
			if d.length_squared() <= 1.0:
				img.set_pixel(x, y, col)

func _line(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n := int(a.distance_to(b) / maxf(0.5, w * 0.4)) + 1
	for i in n + 1:
		_disc(img, a.lerp(b, float(i) / float(n)), w * 0.5, col)

func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var x0 := maxi(0, int(minf(a.x, minf(b.x, c.x))))
	var x1 := mini(img.get_width() - 1, int(maxf(a.x, maxf(b.x, c.x))) + 1)
	var y0 := maxi(0, int(minf(a.y, minf(b.y, c.y))))
	var y1 := mini(img.get_height() - 1, int(maxf(a.y, maxf(b.y, c.y))) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x, y)
			var d0 := (b - a).cross(p - a)
			var d1 := (c - b).cross(p - b)
			var d2 := (a - c).cross(p - c)
			if (d0 >= 0.0 and d1 >= 0.0 and d2 >= 0.0) or (d0 <= 0.0 and d1 <= 0.0 and d2 <= 0.0):
				img.set_pixel(x, y, col)

func _peak(img: Image, x: float, base: float, w: float, h: float, col: Color, snow: Color) -> void:
	_tri(img, Vector2(x - w, base), Vector2(x + w, base), Vector2(x, base - h), col)
	_tri(img, Vector2(x - w * 0.3, base - h * 0.7), Vector2(x + w * 0.3, base - h * 0.7), Vector2(x, base - h), snow)

## an old map of the valley: mountains, woods, the river down to the lake, a dotted trail to a red cross
func _pic_map() -> ImageTexture:
	var img := Image.create(256, 168, false, Image.FORMAT_RGBA8)
	img.fill(Color("#e9dcc0"))
	var ink := Color("#5a4630")
	for e: Array in [[6, 6, 244, 2], [6, 160, 244, 2], [6, 6, 2, 156], [248, 6, 2, 156]]:
		img.fill_rect(Rect2i(int(e[0]), int(e[1]), int(e[2]), int(e[3])), ink)
	for k in 5:
		_peak(img, 36.0 + k * 26.0, 52.0 + (k % 2) * 8.0, 17.0, 30.0 - (k % 3) * 4.0, Color("#9c937f"), Color("#f4f1ea"))
	var river: Array[Vector2] = [Vector2(120, 44), Vector2(132, 66), Vector2(118, 88), Vector2(140, 108), Vector2(170, 118), Vector2(196, 132)]
	for i in river.size() - 1:
		_line(img, river[i], river[i + 1], 6.0, Color("#5f9fc0"))
	_oval(img, Vector2(206, 136), 26, 13, Color("#5f9fc0"))
	for k in 16:
		_disc(img, Vector2(30.0 + (k * 37) % 70, 92.0 + (k * 23) % 52), 6.0, Color("#6c9a4c") if k % 2 == 0 else Color("#4f7f3c"))
	for k in 9:
		_disc(img, Vector2(168.0 + (k * 29) % 64, 52.0 + (k * 17) % 34), 5.0, Color("#6c9a4c"))
	var trail: Array[Vector2] = [Vector2(40, 146), Vector2(84, 128), Vector2(112, 132), Vector2(150, 92), Vector2(190, 82), Vector2(224, 96)]
	for i in trail.size() - 1:
		var n := int(trail[i].distance_to(trail[i + 1]) / 7.0)
		for j in n:
			_disc(img, trail[i].lerp(trail[i + 1], float(j) / float(n)), 1.6, Color("#b03a2e"))
	_line(img, Vector2(218, 90), Vector2(230, 102), 3.0, Color("#b03a2e"))
	_line(img, Vector2(230, 90), Vector2(218, 102), 3.0, Color("#b03a2e"))
	_disc(img, Vector2(226, 34), 13.0, ink)
	_disc(img, Vector2(226, 34), 11.0, Color("#e9dcc0"))
	_tri(img, Vector2(226, 20), Vector2(222, 34), Vector2(230, 34), Color("#b03a2e"))
	_tri(img, Vector2(226, 48), Vector2(222, 34), Vector2(230, 34), ink)
	return _tex(img)

## a painting: snowy peaks over green hills at sunrise
func _pic_peaks() -> ImageTexture:
	var img := Image.create(192, 132, false, Image.FORMAT_RGBA8)
	for y in 132:
		img.fill_rect(Rect2i(0, y, 192, 1), Color("#f2b27a").lerp(Color("#7fb6d9"), clampf(1.0 - y / 90.0, 0.0, 1.0)))
	_disc(img, Vector2(140, 52), 15.0, Color("#fff1c2"))
	_peak(img, 52, 104, 56, 74, Color("#6f7f96"), Color("#f4f1ea"))
	_peak(img, 128, 104, 50, 58, Color("#8090a6"), Color("#f4f1ea"))
	_peak(img, 92, 104, 34, 44, Color("#5c6c84"), Color("#f4f1ea"))
	_oval(img, Vector2(40, 136), 90, 40, Color("#5d9a48"))
	_oval(img, Vector2(160, 140), 80, 40, Color("#4c863e"))
	for k in 7:
		_tri(img, Vector2(18.0 + k * 26.0 - 6.0, 118), Vector2(18.0 + k * 26.0 + 6.0, 118), Vector2(18.0 + k * 26.0, 98.0 + (k % 2) * 4.0), Color("#2f6e3f"))
	return _tex(img)

## a painting: a red boat on a blue lake
func _pic_lake() -> ImageTexture:
	var img := Image.create(192, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color("#a9d4ea"))
	_disc(img, Vector2(44, 30), 12.0, Color("#fff6d0"))
	for k in 3:
		_oval(img, Vector2(96.0 + k * 34.0, 26.0 + k * 5.0), 20, 6, Color("#f4f1ea"))
	_oval(img, Vector2(50, 70), 70, 22, Color("#5d9a48"))
	_oval(img, Vector2(150, 70), 60, 18, Color("#4c863e"))
	img.fill_rect(Rect2i(0, 68, 192, 60), Color("#3f8fb8"))
	for k in 6:
		_line(img, Vector2(14.0 + k * 30.0, 84.0 + (k % 3) * 12.0), Vector2(34.0 + k * 30.0, 84.0 + (k % 3) * 12.0), 2.0, Color("#8fc6e2"))
	_tri(img, Vector2(76, 92), Vector2(124, 92), Vector2(114, 106), Color("#c8473a"))
	_tri(img, Vector2(76, 92), Vector2(86, 106), Vector2(114, 106), Color("#c8473a"))
	_line(img, Vector2(100, 92), Vector2(100, 56), 2.0, Color("#5a4630"))
	_tri(img, Vector2(102, 58), Vector2(102, 88), Vector2(124, 88), Color("#f4f1ea"))
	return _tex(img)

## a poster: notes in `ink` on `bg`
func _pic_notes(bg: Color, ink: Color) -> ImageTexture:
	var img := Image.create(128, 178, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	_disc(img, Vector2(64, 86), 46.0, bg.lightened(0.18))
	_disc(img, Vector2(64, 86), 30.0, bg)
	for e: Array in [[38.0, 112.0, 34.0], [84.0, 100.0, 40.0]]:
		var x: float = e[0]
		var y: float = e[1]
		var h: float = e[2]
		_oval(img, Vector2(x, y), 11, 8, ink)
		_line(img, Vector2(x + 9.0, y), Vector2(x + 9.0, y - h * 1.6), 3.5, ink)
		_line(img, Vector2(x + 9.0, y - h * 1.6), Vector2(x + 24.0, y - h * 1.2), 4.5, ink)
	for k in 5:
		img.fill_rect(Rect2i(14, 142 + k * 6, 100, 1), ink)
	img.fill_rect(Rect2i(14, 14, 100, 5), ink)
	img.fill_rect(Rect2i(14, 24, 64, 3), ink)
	return _tex(img)

## a flower print; three kinds
func _pic_plant(kind: int) -> ImageTexture:
	if _plants.has(kind % 3):
		return _plants[kind % 3]
	var img := Image.create(96, 132, false, Image.FORMAT_RGBA8)
	img.fill(Color("#f3ecda"))
	var stem := Color("#4c863e")
	var petal: Color = [Color("#e58aa5"), Color("#e8c44a"), Color("#8b5fb0")][kind % 3]
	_line(img, Vector2(48, 118), Vector2(48 + (kind - 1) * 4.0, 52), 3.0, stem)
	_oval(img, Vector2(36, 92), 12, 5, stem)
	_oval(img, Vector2(61, 80), 12, 5, stem)
	var c := Vector2(48 + (kind - 1) * 4.0, 44)
	match kind % 3:
		0:
			for k in 6:
				_disc(img, c + Vector2(cos(k * TAU / 6.0), sin(k * TAU / 6.0)) * 13.0, 9.0, petal)
			_disc(img, c, 7.0, Color("#e8c44a"))
		1:
			for k in 12:
				_line(img, c, c + Vector2(cos(k * TAU / 12.0), sin(k * TAU / 12.0)) * 21.0, 5.0, petal)
			_disc(img, c, 9.0, Color("#6b4026"))
		_:
			for k in 5:
				_oval(img, c + Vector2(0, 16.0 - k * 9.0), 9.0 - k, 7.0, petal)
	for k in 3:
		img.fill_rect(Rect2i(26, 122 + k * 3, 44, 1), Color("#8a7a5c"))
	_plants[kind % 3] = _tex(img)
	return _plants[kind % 3]

## a painting: a striped balloon over the valley
func _pic_balloon() -> ImageTexture:
	var img := Image.create(120, 160, false, Image.FORMAT_RGBA8)
	for y in 160:
		img.fill_rect(Rect2i(0, y, 120, 1), Color("#7fb6d9").lerp(Color("#d9ecf5"), y / 160.0))
	for k in 2:
		_oval(img, Vector2(26.0 + k * 66.0, 30.0 + k * 22.0), 18, 6, Color("#f4f1ea"))
	_oval(img, Vector2(30, 168), 70, 30, Color("#5d9a48"))
	_oval(img, Vector2(104, 172), 60, 30, Color("#4c863e"))
	_peak(img, 92, 146, 26, 34, Color("#8090a6"), Color("#f4f1ea"))
	var c := Vector2(58, 62)
	_oval(img, c, 34, 38, Color("#c8473a"))
	_oval(img, c, 21, 38, Color("#e8c44a"))
	_oval(img, c, 8, 38, Color("#c8473a"))
	_tri(img, Vector2(36, 86), Vector2(80, 86), Vector2(58, 112), Color("#c8473a"))
	_line(img, Vector2(50, 104), Vector2(52, 120), 1.5, Color("#5a4630"))
	_line(img, Vector2(66, 104), Vector2(64, 120), 1.5, Color("#5a4630"))
	img.fill_rect(Rect2i(51, 120, 14, 11), Color("#8a5a34"))
	return _tex(img)
