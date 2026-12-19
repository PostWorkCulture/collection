extends RefCounted
## Toybox's look (docs/collection/plan_toybox.md phase 4: the art of the room and the furniture). What level/toybox.gd
## draws its blocks in, and everything that is only looked at:
## - the finishes (toybox_room.gdshader): floorboards, wallpaper with its skirting board, the rug's wool, furniture
##   wood, bedding, the castle's building bricks, the books; one material per finish, per kit (finish());
## - soft shapes for the bedding in place of square blocks (soft(): a box with rounded edges, the block's own size, so
##   feet stand where they did);
## - the dressing (dress()): the window's frame, bars and curtains, the door, the rug's fringe, the studs on the castle's
##   bricks, the wall shelf's brackets and cups, plant pots, the desk's lamp, pencil pot, snow globe and sketchbook,
##   drawer and wardrobe panels and knobs, treetops outside the window. None of it is solid: every collider is the grey
##   box's, so the movement and the bots' map are phase 3's;
## - the light: the sun through the window (the shader's own: make() tells every material where the glass is) and the
##   desk lamp (lights()).
## The toys and the hidden places (phase 5) keep their plain colours till then.

const Kit := preload("res://level/cove_kit.gd")
const Palette := preload("res://level/palette.gd")
const Maps := preload("res://level/maps.gd")
const ROOM := preload("res://level/toybox_room.gdshader")

const PAINT := 0
const BOARDS := 1
const WALL := 2
const RUG := 3
const WOOD := 4
const CLOTH := 5
const BRICKS := 6
const BOOKS := 7
const ENAMEL := 8
const CARD := 9
const MODULES := 10
const HOUSE := 11
const TOY := 12

const DOLLHOUSE := Vector3(-20.0, 0.0, 59.0)   # its middle (the shader's `centre` for HOUSE)

## the window in the north wall: x0, x1, y0, y1 of its opening; its glazing bars (3 panes by 2)
const WIN := [-2.0, 44.0, 27.0, 60.0]
const WIN_Z := -65.5
const WIN_FRAME := 0.6
const WIN_BARS_X := [13.33, 28.67]
const WIN_BAR_Y := 43.5
const WIN_BAR := 0.3         # half a bar's width
const BEAM := 1.2            # how much stronger the sun is where it comes in by the window (the shader's `beam`): by eye
                             # against the spot's patch it replaces (0.85 hardly showed the bars, 1.6 was a little over it)

const C_WHITE := "#f4f1ea"
const C_PAPER := "#ece6da"

static func make(pattern: int, c: Color, o := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROOM
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("colour", c)
	# the sun through the window (toybox_room.gdshader light()): which way the sun is, where the glass and its bars are
	m.set_shader_parameter("sun_to", -sun_dir())
	m.set_shader_parameter("win", Vector4(float(WIN[0]) + WIN_FRAME, float(WIN[1]) - WIN_FRAME, float(WIN[2]) + WIN_FRAME, float(WIN[3]) - WIN_FRAME))
	m.set_shader_parameter("win_bars", Vector4(WIN_BARS_X[0], WIN_BARS_X[1], WIN_BAR_Y, WIN_BAR))
	m.set_shader_parameter("win_z", WIN_Z)
	m.set_shader_parameter("beam", BEAM)
	for k in o:
		m.set_shader_parameter(k, o[k])
	return m

static func _plain(c: String, rough := 0.85) -> ShaderMaterial:
	return make(PAINT, Color(c), {"rough": rough})

## a kit's finishes: "shell" (the room itself), "kit" (everything solid in it), "dress" (what is only looked at), "far"
## (outside the window). The names are the Cove's kit's (level/cove_kit.gd FINISH: it knows no others); what each
## means here is this table
static func finish(k, which: String, rug := Vector3.ZERO) -> void:
	var wood_l := Palette.WOOD_LIGHT
	var wood_d := Color("#8d6a45").lerp(Palette.WOOD_DARK, 0.6)
	var t := {}
	if which == "shell":
		t = {"wood": make(BOARDS, wood_l, {"rough": 0.6, "tint": 0.1}),
			"cream": make(WALL, Palette.PLASTER, {"colour2": Color("#dfe4e2"), "colour3": Color(C_WHITE), "rough": 0.92}),
			"white": _plain(C_WHITE, 0.92)}
	elif which == "kit":
		t = {"wood": make(WOOD, wood_l, {"rough": 0.58, "size": 2.4, "tint": 0.09}),
			"wood_dark": make(WOOD, wood_d, {"rough": 0.55, "size": 2.4, "tint": 0.1, "seed": 3.0}),
			"white": _plain(C_WHITE, 0.6),
			# the rug: wool, navy with a pale ring and a cream border
			"turf": make(RUG, Color("#44669b"), {"colour2": Color(C_PAPER), "colour3": Color("#8fb0d8"), "centre": rug, "tint": 0.1}),
			# the castle: red building bricks, 7 in a hundred blue (`print`); its steps cream bricks
			"red": make(BRICKS, Color("#d9534a"), {"colour2": Color("#4e73ad"), "print": 7, "rough": 0.34, "tint": 0.04}),
			"rock": make(BRICKS, Color("#ebe4d3"), {"colour2": Color("#ebe4d3"), "rough": 0.38, "tint": 0.04, "seed": 5.0}),
			# bedding: the pillow fort's front, its blanket roof, the blanket hanging at the bed's side
			"trim": make(CLOTH, Color("#f3efe6"), {"size": 0.0}),
			"bloom": make(CLOTH, Color("#e79aa9"), {"colour2": Color("#f3d9d6"), "print": 4, "size": 0.0}),
			"slate": make(CLOTH, Color("#6f8fd0"), {"colour2": Color("#b8c9ea"), "print": 4, "size": 0.0, "seed": 2.0}),
			# books: the bookcase's rows standing, the flights and stacks lying flat
			"sage": make(BOOKS, Color.WHITE, {"print": 0, "size": 6.0, "seed": 1.0}),
			"slate_sage": make(BOOKS, Color.WHITE, {"print": 0, "size": 6.0, "seed": 8.0}),
			"slate_plum": make(BOOKS, Color.WHITE, {"print": 0, "size": 6.0, "seed": 15.0}),
			"berry": make(BOOKS, Color.WHITE, {"print": 1, "size": 0.66, "seed": 4.0}),
			# the lamp: teal enamel; bare metal
			"brass": make(ENAMEL, Color("#2f8496"), {"rough": 0.3}),
			"metal": make(ENAMEL, Color("#8a9199"), {"rough": 0.4, "metal": 0.6}),
			# the toys (phase 5). Cardboard: the box fort and the den's shoeboxes
			"sand": make(CARD, Color("#c9a574"), {"colour2": Color("#8a4f3a"), "rough": 0.93}),
			# the dollhouse: pink boards outside, a wallpaper to each room, a plum roof
			"coral": make(HOUSE, Color("#e79aa9"), {"colour2": Color(C_WHITE), "colour3": Color("#8c6a8e"), "centre": DOLLHOUSE, "rough": 0.7}),
			# the toy chest and the rocking horse: painted wood
			"navy": make(WOOD, Color("#4e73ad"), {"print": 2, "rough": 0.42, "size": 3.2, "tint": 0.1, "seed": 6.0}),
			"cream": make(WOOD, Color("#e9e2d0"), {"print": 2, "rough": 0.45, "size": 3.0, "tint": 0.08, "seed": 9.0}),
			# the marble run: plastic sections, yellow, mint and pink; its slide and chute
			"yellow": make(MODULES, Color("#f2cf5e"), {"colour2": Color("#9fd0b4"), "colour3": Color("#e79aa9"), "size": 5.0, "rough": 0.3}),
			"mint": make(ENAMEL, Color("#9fd0b4"), {"rough": 0.3}),
			# the building blocks out on the floor: painted wood, a colour each
			"blue": make(WOOD, Color("#5b82c4"), {"print": 2, "rough": 0.4, "size": 6.0, "tint": 0.06}),
			"bloom2": make(WOOD, Color("#d9534a"), {"print": 2, "rough": 0.4, "size": 6.0, "tint": 0.06, "seed": 2.0}),
			"leaf": make(WOOD, Color("#7fae8c"), {"print": 2, "rough": 0.4, "size": 6.0, "tint": 0.06, "seed": 4.0}),
			"tile": make(WOOD, Color("#e9b84a"), {"print": 2, "rough": 0.4, "size": 6.0, "tint": 0.06, "seed": 7.0}),
			"slate_dark": make(WOOD, Color("#e79aa9"), {"print": 2, "rough": 0.4, "size": 6.0, "tint": 0.06, "seed": 11.0}),
			# the truck's road (a play mat's grey), the suitcase's leather
			"stone": _plain("#666b73", 0.9),
			"cobble": _plain("#a9744a", 0.55)}
	elif which == "dress":
		var glow := StandardMaterial3D.new()   # the lamp's bulb and the inside of its shade, the landing under the door
		glow.albedo_color = Color("#fff1d0")
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.86, 0.6)
		glow.emission_energy_multiplier = 1.5
		t = {"white": _plain(C_WHITE, 0.55),
			"stone": _plain(C_PAPER, 0.9),
			"wood": make(WOOD, wood_l, {"rough": 0.58, "size": 2.4, "tint": 0.09}),
			"wood_dark": make(WOOD, wood_d.darkened(0.08), {"rough": 0.55, "size": 2.4, "tint": 0.1, "seed": 3.0}),
			# bedding: pillows, the mattress's ticking, the quilted duvet, the cushion, the curtains
			"trim": make(CLOTH, Color("#f3efe6"), {"size": 0.0}),
			"blue": make(CLOTH, Color("#ebe6da"), {"colour2": Color("#6f8fd0"), "print": 1, "size": 0.0}),
			"navy": make(CLOTH, Color("#4e73ad"), {"colour3": Color("#b8c9ea"), "size": 3.0}),
			"leaf": make(CLOTH, Color("#9fd0b4"), {"colour2": Color("#f3efe6"), "print": 2, "size": 0.0}),
			"cream": make(CLOTH, Color("#f1ece0"), {"colour2": Color("#9bb8dc"), "print": 5, "size": 0.0}),
			"tile": _plain("#b8623f", 0.8),                      # terracotta
			"sage": _plain("#5a9a48", 0.8),                      # plants
			"metal": make(ENAMEL, Color("#b9bec4"), {"rough": 0.3, "metal": 0.8}),
			"brass": make(ENAMEL, Color("#2f8496"), {"rough": 0.3}),
			"red": make(ENAMEL, Color("#d9534a"), {"rough": 0.34}),   # the bricks' studs
			"mint": _plain("#9fd0b4", 0.5), "bloom": _plain("#e8846f", 0.6), "bloom2": _plain("#5b82c4", 0.6),
			"yellow": _plain("#e9b84a", 0.6), "sand": _plain("#d9b98a", 0.8), "slate": _plain("#3a3f47", 0.5),
			"lamp": glow}
	elif which == "toys":
		# what the toys and the hidden places are dressed in (toybox_toys.gd): nothing solid
		var glow := StandardMaterial3D.new()   # paper lanterns, the torch's glass
		glow.albedo_color = Color("#fff1d0")
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.84, 0.56)
		glow.emission_energy_multiplier = 1.8
		t = {"white": make(ENAMEL, Color(C_WHITE), {"rough": 0.4}),
			"cream": _plain("#f1ece0", 0.85),                # paper
			"sand": make(CARD, Color("#c9a574"), {"colour2": Color("#8a4f3a"), "rough": 0.93}),
			"wood": make(WOOD, wood_l, {"rough": 0.5, "size": 1.2, "tint": 0.08}),
			"wood_dark": make(WOOD, wood_d, {"rough": 0.5, "size": 1.2, "tint": 0.1, "seed": 3.0}),
			"red": make(ENAMEL, Color("#d9534a"), {"rough": 0.32}),
			"blue": make(ENAMEL, Color("#5b82c4"), {"rough": 0.32}),
			"yellow": make(ENAMEL, Color("#e9b84a"), {"rough": 0.32}),
			"mint": make(ENAMEL, Color("#9fd0b4"), {"rough": 0.32}),
			"coral": make(ENAMEL, Color("#e79aa9"), {"rough": 0.32}),
			"navy": make(ENAMEL, Color("#4e73ad"), {"rough": 0.35}),
			"sage": make(ENAMEL, Color("#5fae6c"), {"rough": 0.32}),
			"slate": make(ENAMEL, Color("#3a3f47"), {"rough": 0.5}),
			"metal": make(ENAMEL, Color("#b9bec4"), {"rough": 0.3, "metal": 0.8}),
			"berry": _plain("#7a4a30", 0.6),                 # leather straps
			"stone": _plain("#e4e0d6", 0.8),                 # the road's painted lines
			"turf": _plain("#c8423b", 0.95),                 # crayon
			"slate_plum": _plain("#9a958f", 1.0),            # dust
			"rock": make(WOOD, Color("#e9e2d0"), {"print": 2, "rough": 0.45, "size": 3.0, "tint": 0.08, "seed": 9.0}),   # the horse's head
			# cloth: four coats, the slipper, the sock, the shoe
			"leaf": make(CLOTH, Color("#6f9a7c"), {"colour2": Color("#a9c8b2"), "print": 4, "size": 0.0}),
			"tile": make(CLOTH, Color("#b4505a"), {"colour2": Color("#f0d6d2"), "print": 3, "size": 0.0}),
			"slate_dark": make(CLOTH, Color("#4e73ad"), {"colour3": Color("#b8c9ea"), "size": 2.4}),
			"bloom": make(CLOTH, Color("#e79aa9"), {"colour2": Color("#f6eee6"), "print": 2, "size": 0.0}),
			"bloom2": make(CLOTH, Color("#d98a6a"), {"colour2": Color("#f3d9c6"), "print": 3, "size": 0.0}),
			"trim": make(CLOTH, Color("#f3efe6"), {"colour2": Color("#d9534a"), "print": 4, "size": 0.0}),
			"slate_sage": make(CLOTH, Color("#5b82c4"), {"size": 0.0}),
			"lamp": glow}
	else:
		t = {"leaf": _plain("#4c9638", 0.95), "sage": _plain("#3b7f3f", 0.95)}
	for f in t:
		k.looks[f] = t[f]

## what's underfoot on each finish (the footsteps: audio/surfaces.gd reads a body's "surface"), once the kit's bodies exist
static func surfaces(k) -> void:
	for f: String in k._body:
		var b: Node = k._body[f]
		if f == "turf":   # the rug
			b.set_meta("surface", "carpet")
		elif f in ["trim", "bloom", "slate"]:   # the bedding, and the coats, slippers and sock (toybox.gd _c)
			b.set_meta("surface", "soft")
		elif f == "sand":   # cardboard: the box fort, the den's shoeboxes
			b.set_meta("surface", "card")
		elif f in ["red", "rock", "yellow"]:   # plastic: the castle's building bricks, the marble run
			b.set_meta("surface", "brick")
		elif f in ["mint", "metal", "brass"]:   # enamel and metal
			b.set_meta("surface", "tile")
		else:   # painted wood, wooden blocks and books: the Cove's names say stone or grass
			b.set_meta("surface", "wood")

# ---------------------------------------------------------------- shapes

## a look-only box by its corners
static func bx(d, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, fin: String) -> void:
	d.box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), fin, Basis(), false)

## a box with rounded edges and corners, to look at: its flat faces where the box's are
static func soft(d, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, r: float, fin: String) -> void:
	var c := Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5
	var h := Vector3(x1 - x0, y1 - y0, z1 - z0) * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)))
	var inner := h - Vector3(r, r, r)
	for a in 3:
		var b := (a + 1) % 3
		var cc := (a + 2) % 3
		var ub := _cuts(h[b], r)
		var uc := _cuts(h[cc], r)
		for s: float in [-1.0, 1.0]:
			for i in ub.size() - 1:
				for j in uc.size() - 1:
					if ub[i + 1] - ub[i] < 0.001 or uc[j + 1] - uc[j] < 0.001:
						continue
					var v: Array = []
					var ns: Array = []
					for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var p := Vector3.ZERO
						p[a] = s * h[a]
						p[b] = ub[q[0]]
						p[cc] = uc[q[1]]
						var core := p.clamp(-inner, inner)
						var n := (p - core).normalized()
						v.append(c + core + n * r)
						ns.append(n)
					d.quad4(fin, v, ns)

static func _cuts(hh: float, r: float) -> Array:
	return [-hh, -hh + r * 0.3, -hh + r * 0.65, -hh + r, hh - r, hh - r * 0.65, hh - r * 0.3, hh]

## a ball (squashed by `sy`) round c
static func ball(d, c: Vector3, r: float, fin: String, sides := 12, rings := 7, sy := 1.0) -> void:
	var prof: Array = []
	for k in rings + 1:
		var a := -PI * 0.5 + PI * float(k) / rings
		prof.append(Vector2(maxf(r * cos(a), 0.0) if k > 0 and k < rings else 0.0, r * sy * sin(a)))
	d.lathe(c, prof, fin, sides)

## a cone on `base`, pointing along `axis`
static func cone(d, base: Vector3, axis: Vector3, r: float, hgt: float, fin: String, sides := 6) -> void:
	var up := axis.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	d.lathe(base, [Vector2(r, 0.0), Vector2(0.0, hgt)], fin, sides, false, 0.0, TAU, Basis(side, up, side.cross(up).normalized()))

## a curtain: a hanging cloth in folds, x0 to x1 along the wall, facing +z
static func curtain(d, x0: float, x1: float, y0: float, y1: float, z: float, fin: String) -> void:
	var n := int((x1 - x0) / 0.3)
	var at := func(x: float) -> float: return z + 0.42 * sin((x - x0) * 2.3) + 0.14 * sin((x - x0) * 5.3 + 1.0)
	var nrm := func(x: float) -> Vector3: return Vector3(-(0.42 * 2.3 * cos((x - x0) * 2.3) + 0.14 * 5.3 * cos((x - x0) * 5.3 + 1.0)), 0.0, 1.0).normalized()
	for i in n:
		var xa := x0 + (x1 - x0) * float(i) / n
		var xb := x0 + (x1 - x0) * float(i + 1) / n
		var za: float = at.call(xa)
		var zb: float = at.call(xb)
		var na: Vector3 = nrm.call(xa)
		var nb: Vector3 = nrm.call(xb)
		d.quad4(fin, [Vector3(xa, y0, za), Vector3(xb, y0, zb), Vector3(xb, y1, zb), Vector3(xa, y1, za)], [na, nb, nb, na])
		d.quad4(fin, [Vector3(xa, y0, za - 0.14), Vector3(xb, y0, zb - 0.14), Vector3(xb, y1, zb - 0.14), Vector3(xa, y1, za - 0.14)], [-na, -nb, -nb, -na])
	for x: float in [x0, x1]:   # its two edges
		var zz: float = at.call(x)
		var e := Vector3(-1.0 if x == x0 else 1.0, 0, 0)
		d.quad4(fin, [Vector3(x, y0, zz - 0.14), Vector3(x, y0, zz), Vector3(x, y1, zz), Vector3(x, y1, zz - 0.14)], [e, e, e, e])

# ---------------------------------------------------------------- the dressing

static func dress(site: Node3D) -> void:
	var d = site.dress
	_window(d)
	_door(d)
	_fringe(d, site.RUG, site.RUG_R)
	_bed(d)
	_sill(d)
	_desk(d)
	_wardrobe(d)
	_studs(d, site.studs)
	_outside(site.far)

static func _window(d) -> void:
	var z := -65.0
	# the frame round the opening, proud of the wall
	bx(d, WIN[0] - 1.2, WIN[1] + 1.2, WIN[3], WIN[3] + 1.4, z - 0.2, z + 0.35, "white")
	bx(d, WIN[0] - 1.2, WIN[0], WIN[2], WIN[3], z - 0.2, z + 0.35, "white")
	bx(d, WIN[1], WIN[1] + 1.2, WIN[2], WIN[3], z - 0.2, z + 0.35, "white")
	# the sashes: a frame inside the opening and the glazing bars
	bx(d, WIN[0], WIN[0] + WIN_FRAME, WIN[2], WIN[3], WIN_Z - 0.3, WIN_Z + 0.2, "white")
	bx(d, WIN[1] - WIN_FRAME, WIN[1], WIN[2], WIN[3], WIN_Z - 0.3, WIN_Z + 0.2, "white")
	bx(d, WIN[0], WIN[1], WIN[3] - WIN_FRAME, WIN[3], WIN_Z - 0.3, WIN_Z + 0.2, "white")
	bx(d, WIN[0], WIN[1], WIN[2], WIN[2] + WIN_FRAME, WIN_Z - 0.3, WIN_Z + 0.2, "white")
	for x: float in WIN_BARS_X:
		bx(d, x - WIN_BAR, x + WIN_BAR, WIN[2] + WIN_FRAME, WIN[3] - WIN_FRAME, WIN_Z - 0.25, WIN_Z + 0.15, "white")
	bx(d, WIN[0] + WIN_FRAME, WIN[1] - WIN_FRAME, WIN_BAR_Y - WIN_BAR, WIN_BAR_Y + WIN_BAR, WIN_Z - 0.25, WIN_Z + 0.15, "white")
	# (the curtains are toybox_life.gd's, which sets them breathing: curtains() below); their rail
	d.rod(Vector3(-18.0, 63.2, -63.9), Vector3(59.5, 63.2, -63.9), 0.3, "metal", false, 8)
	for x: float in [-18.4, 59.9]:
		ball(d, Vector3(x, 63.2, -63.9), 0.75, "metal")
	for x: float in [-16.8, 20.8, 58.3]:
		bx(d, x - 0.2, x + 0.2, 62.9, 63.5, -65.0, -63.7, "metal")

## the curtains, drawn back each side, short of the furniture under them (toybox_life.gd draws them on a kit of its
## own, in a cloth the room's shader moves)
static func curtains(d) -> void:
	curtain(d, -15.5, -3.6, 22.5, 62.7, -64.2, "cream")
	curtain(d, 45.6, 56.6, 22.5, 62.7, -64.2, "cream")

static func _door(d) -> void:
	# the door in the west wall (z 10 to 34, 60 m tall; out of bounds): its frame, six panels, its knob, and the bright
	# strip of the landing under it
	var x := -75.0
	bx(d, x, x + 0.4, 0.0, 61.2, 8.8, 10.0, "white")
	bx(d, x, x + 0.4, 0.0, 61.2, 34.0, 35.2, "white")
	bx(d, x, x + 0.4, 60.0, 61.2, 10.0, 34.0, "white")
	for zr: Array in [[12.0, 21.0], [23.0, 32.0]]:
		for yr: Array in [[3.5, 18.0], [21.0, 36.0], [39.0, 57.0]]:
			bx(d, x + 0.1, x + 0.26, yr[0], yr[1], zr[0], zr[1], "white")
			bx(d, x + 0.1, x + 0.34, float(yr[0]) + 0.9, float(yr[1]) - 0.9, float(zr[0]) + 0.9, float(zr[1]) - 0.9, "white")
	d.rod(Vector3(x + 0.1, 30.0, 32.4), Vector3(x + 1.0, 30.0, 32.4), 0.3, "metal", false, 8)
	ball(d, Vector3(x + 1.5, 30.0, 32.4), 0.95, "metal")
	bx(d, x + 0.1, x + 0.16, 0.0, 0.4, 10.0, 34.0, "lamp")
	# a light switch beside it
	bx(d, x, x + 0.2, 37.0, 40.6, 37.2, 39.8, "white")
	bx(d, x + 0.2, x + 0.38, 38.0, 39.6, 38.1, 38.9, "white")

static func _fringe(d, rug: Vector3, r: float) -> void:
	# the rug's fringe: tassels lying on the boards all round it
	var n := 132
	for i in n:
		var a := TAU * float(i) / n
		var dir := Vector3(cos(a), 0, sin(a))
		var ln := 1.25 + 0.3 * sin(float(i) * 2.7)
		d.box(rug + dir * (r - 0.1 + ln * 0.5) + Vector3.UP * 0.04, Vector3(0.36, 0.07, ln), "stone", Basis(Vector3(dir.z, 0, -dir.x), Vector3.UP, dir), false)

static func _bed(d) -> void:
	# the bed's base under the mattress (what the den's roof is), the headboard's cap, and two rails across its face
	bx(d, -75.0, -43.0, 8.72, 9.04, -62.0, -3.0, "wood_dark")
	bx(d, -75.0, -42.7, 29.3, 30.0, -62.0, -61.65, "wood_dark")
	bx(d, -75.0, -43.0, 26.4, 27.2, -62.0, -61.8, "wood_dark")
	# the wall shelf's brackets
	for z: float in [-49.0, -36.0, -23.0]:
		bx(d, -75.0, -74.5, 35.5, 41.0, z - 0.4, z + 0.4, "white")
		bx(d, -75.0, -70.0, 40.4, 41.0, z - 0.4, z + 0.4, "white")
		bx(d, -74.6, -71.4, 37.9, 38.5, z - 0.3, z + 0.3, "white")
	# its cups: three silver trophies (the stars keep the gold)
	for z: float in [-43.0, -35.0, -26.0]:
		d.lathe(Vector3(-73.0, 42.0, z), [Vector2(0.85, 0.0), Vector2(0.85, 0.25), Vector2(0.25, 0.5), Vector2(0.2, 1.2), Vector2(0.85, 1.9),
				Vector2(1.0, 3.0), Vector2(0.86, 3.0), Vector2(0.72, 2.0), Vector2(0.0, 1.7)], "metal", 12)

static func _sill(d) -> void:
	# three plants in terracotta pots (the sill's only cover: the blocks are the grey box's)
	var k := 0
	for px: float in [6.5, 21.5, 36.5]:
		var c := Vector3(px, 27.0, -63.15)
		d.lathe(c, [Vector2(0.95, 0.0), Vector2(1.22, 2.2), Vector2(1.34, 2.2), Vector2(1.34, 2.75), Vector2(1.14, 2.75), Vector2(1.1, 2.4), Vector2(0.0, 2.4)], "tile", 14)
		for i in 7:
			var a := float(i) * 0.9 + float(k) * 1.7
			var out := 0.25 + 0.5 * absf(sin(float(i) * 1.9 + float(k)))
			var tip := c + Vector3(cos(a) * out * 1.6, 3.6 + float(i % 4) * 0.75, sin(a) * out * 1.1)
			d.rod(c + Vector3(cos(a) * 0.3, 2.4, sin(a) * 0.3), tip, 0.07, "sage", false, 5)
			ball(d, tip, 0.62 + 0.12 * float(i % 3), "sage", 8, 5, 0.6)
		k += 1

static func _desk(d) -> void:
	# two drawer fronts on the drawers' block, and their knobs
	for yr: Array in [[6.2, 12.4], [13.2, 19.4]]:
		bx(d, 56.84, 57.0, yr[0], yr[1], -64.4, -51.8, "wood_dark")
		ball(d, Vector3(56.35, (float(yr[0]) + float(yr[1])) * 0.5, -58.1), 0.55, "metal")
	# (the lamp's shade is toybox_life.gd's, which sets it wobbling when someone lands on it: shade() below)
	# the pencil pot and its pencils
	var pc := Vector3(60.5, 22.0, -31.5)
	d.lathe(pc, [Vector2(1.45, 0.0), Vector2(1.45, 7.0), Vector2(1.3, 7.0), Vector2(1.3, 0.6), Vector2(0.0, 0.6)], "mint", 14)
	var cols := ["bloom", "bloom2", "yellow", "bloom2", "bloom"]
	for i in 5:
		var a := float(i) * 1.3 + 0.4
		var foot := pc + Vector3(cos(a) * 0.5, 0.7, sin(a) * 0.5)
		var head := pc + Vector3(cos(a) * 1.25, 9.2 + float(i % 3) * 0.7, sin(a) * 1.25)
		var ax := (head - foot).normalized()
		d.rod(foot, head, 0.24, cols[i], false, 6)
		cone(d, head, ax, 0.24, 0.55, "sand")
		cone(d, head + ax * 0.36, ax, 0.085, 0.2, "slate")
	# the snow globe: a wooden base, a glass ball, a snowy hill and a fir tree inside
	var gc := Vector3(61.5, 22.0, -50.0)
	d.lathe(gc, [Vector2(2.4, 0.0), Vector2(2.4, 1.0), Vector2(2.1, 1.3), Vector2(0.0, 1.3)], "wood_dark", 16)
	ball(d, gc + Vector3.UP * 2.0, 1.6, "white", 12, 6, 0.5)
	cone(d, gc + Vector3(0.2, 2.3, 0.1), Vector3.UP, 0.75, 1.1, "sage", 8)
	cone(d, gc + Vector3(0.2, 2.9, 0.1), Vector3.UP, 0.58, 1.0, "sage", 8)
	cone(d, gc + Vector3(0.2, 3.5, 0.1), Vector3.UP, 0.4, 0.9, "sage", 8)
	ball(d, gc + Vector3.UP * 2.8, 2.2, "glass", 16, 9)
	# a sketchbook lying open under the lamp: a house, a sun and a tree in crayon; its wire binding
	bx(d, 58.2, 66.4, 22.0, 22.14, -64.2, -57.4, "white")
	bx(d, 59.4, 62.2, 22.14, 22.17, -62.6, -60.4, "bloom")
	d.box(Vector3(60.8, 22.155, -63.0), Vector3(2.4, 0.03, 2.4), "bloom2", Basis(Vector3.UP, PI * 0.25), false)
	bx(d, 59.0, 66.0, 22.14, 22.17, -59.2, -58.6, "sage")
	d.lathe(Vector3(64.6, 22.14, -62.4), [Vector2(0.8, 0.0), Vector2(0.8, 0.03), Vector2(0.0, 0.03)], "yellow", 12)
	bx(d, 64.4, 64.8, 22.14, 22.17, -60.6, -59.2, "sand")
	d.lathe(Vector3(64.6, 22.14, -60.9), [Vector2(0.7, 0.0), Vector2(0.7, 0.03), Vector2(0.0, 0.03)], "sage", 10)
	var z := -64.0
	while z < -57.5:
		d.rod(Vector3(58.2, 22.1, z), Vector3(58.2, 22.3, z), 0.12, "metal", false, 5)
		z += 0.6

## the desk lamp's shade (toybox_life.gd draws it on a kit of its own, with the flat top you stand on)
static func shade(d) -> void:
	# the lamp: its shade flares down from the flat top you stand on, lit inside, a bulb round the stem
	var top := [Vector3(64.0, 35.0, -60.0), Vector3(72.0, 35.0, -60.0), Vector3(72.0, 35.0, -52.0), Vector3(64.0, 35.0, -52.0)]
	var bot := [Vector3(62.9, 31.8, -61.1), Vector3(73.1, 31.8, -61.1), Vector3(73.1, 31.8, -50.9), Vector3(62.9, 31.8, -50.9)]
	for i in 4:
		var j := (i + 1) % 4
		var mid: Vector3 = (top[i] + top[j] + bot[i] + bot[j]) * 0.25
		var n := (Vector3(mid.x - 68.0, 0, mid.z + 56.0).normalized() + Vector3.UP * 0.35).normalized()
		d.quad4("brass", [bot[i], bot[j], top[j], top[i]], [n, n, n, n])
		d.quad4("lamp", [bot[i] + Vector3.UP * 0.02, bot[j] + Vector3.UP * 0.02, top[j] - Vector3.UP * 0.02, top[i] - Vector3.UP * 0.02], [-n, -n, -n, -n])
	ball(d, Vector3(68.0, 33.0, -56.0), 1.5, "lamp", 12, 7)

static func _wardrobe(d) -> void:
	# panels on its front (the open way in is x 22 to 30), and two knobs
	for xr: Array in [[12.2, 20.8], [31.2, 39.8]]:
		for yr: Array in [[3.0, 20.5], [23.5, 44.5]]:
			bx(d, xr[0], xr[1], yr[0], yr[1], 48.84, 49.0, "wood_dark")
			bx(d, float(xr[0]) + 1.0, float(xr[1]) - 1.0, float(yr[0]) + 1.0, float(yr[1]) - 1.0, 48.72, 49.0, "wood_dark")
	bx(d, 22.8, 29.2, 36.0, 45.0, 48.84, 49.0, "wood_dark")
	for x: float in [21.2, 30.8]:
		d.rod(Vector3(x, 22.0, 49.0), Vector3(x, 22.0, 48.2), 0.22, "metal", false, 8)
		ball(d, Vector3(x, 22.0, 47.9), 0.62, "metal")

## the studs on the castle's bricks: one on every metre of every top you stand on ([x0, x1, z0, z1, y, hole])
static func _studs(d, rects: Array) -> void:
	for rc: Array in rects:
		var hole: Rect2 = rc[5]
		var x := floorf(float(rc[0])) + 0.5
		while x < float(rc[1]):
			var z := floorf(float(rc[2])) + 0.5
			while z < float(rc[3]):
				if x > float(rc[0]) + 0.3 and z > float(rc[2]) + 0.3 and x < float(rc[1]) - 0.3 and z < float(rc[3]) - 0.3 \
						and not (hole.size.x > 0.0 and hole.grow(0.35).has_point(Vector2(x, z))):
					d.lathe(Vector3(x, float(rc[4]), z), [Vector2(0.3, 0.0), Vector2(0.29, 0.13), Vector2(0.0, 0.14)], "red", 8)
				z += 1.0
			x += 1.0

static func _outside(far) -> void:
	# treetops past the window (out of bounds: to look at)
	for t: Array in [[-34.0, 16.0, -150.0, 34.0, "leaf"], [8.0, 6.0, -132.0, 30.0, "sage"], [46.0, 24.0, -165.0, 40.0, "leaf"],
			[84.0, 10.0, -140.0, 28.0, "sage"], [-78.0, 30.0, -172.0, 36.0, "sage"], [24.0, -6.0, -110.0, 22.0, "leaf"]]:
		ball(far, Vector3(t[0], t[1], t[2]), t[3], String(t[4]), 18, 9)

# ---------------------------------------------------------------- the light

## the way the map's sun shines (maps.gd "look": [pitch, yaw] in degrees, as main.gd turns its sun)
static func sun_dir() -> Vector3:
	var sd: Array = (Maps.look("toybox") as Dictionary).get("sun", [-48.0, 35.0])
	return (Basis.from_euler(Vector3(deg_to_rad(float(sd[0])), deg_to_rad(float(sd[1])), 0.0)) * Vector3.FORWARD).normalized()

## the desk lamp. The map's own sun (main.gd) lights the whole room from the window's side, through the walls, as
## daylight fills a room (the room's shell casts no shadow: a sun shut out by walls would come back in past the
## shadows' reach, 60 m on Low). The patch of sun through the window is the room's shader's (toybox_room.gdshader
## light(): the sun stronger where its ray comes through the glass), not a light: till the cost cut after phase 4 it
## was a spot 260 m outside the window with the window's shape as its picture, which drew everything solid in the room
## again for its shadows every frame (50 to 110 draw calls and about 100,000 triangles a view).
static func lights(site: Node3D) -> void:
	# the desk lamp: a warm pool on the desk (no shadow)
	var l := SpotLight3D.new()
	l.name = "DeskLamp"
	site.add_child(l)
	l.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(68.0, 34.4, -56.0))
	l.spot_angle = 62.0
	l.spot_range = 22.0
	l.spot_attenuation = 0.6
	l.light_color = Color("#ffd9a0")
	l.light_energy = 5.0
	l.shadow_enabled = false
