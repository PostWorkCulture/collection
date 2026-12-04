extends RefCounted
## The game's twelve master colours, shared by both maps (Pete, 4 Dec: "I like both looks but I do want to ensure they
## both feel like part of the same game"). Every material that plays one of these roles on either map is pulled most
## of the way to it, so the lawn and the meadow are one green, the floors and the huts one wood, the brick and the barn
## one red. Colours are sRGB, picked from what both maps already showed (measured: a material's texture mean times its
## colour), leaning warm and a little rich for the fun, cartoony look (DESIGN.md §10).
## pull() keeps each texture's own detail and a share of each material's own shade, so rooms and rocks still vary.

const GRASS := Color("#68a438")        # lawns, meadows, grassy rock tops (the Valley meadow's own green)
const LEAF := Color("#4c9638")         # hedges, broadleaf canopies (the Valley's sunny canopies)
const PINE := Color("#2f6e3f")         # conifers, the darkest foliage
const WOOD_LIGHT := Color("#c08a52")   # planks, floors, crates, new timber
const WOOD_DARK := Color("#6b4026")    # beams, fences, trunks, old timber
const BRICK := Color("#a54e36")        # brick, the barn's red, roof tiles
const STONE := Color("#d8cfbf")        # cream stone, paths, steps, trim
const ROCK := Color("#7a756c")         # cliffs and boulders
const SLATE := Color("#3a3f47")        # slate, dark metal, dark trim
const WATER := Color("#2b7c90")        # the lake, the river, the pool
const GOLD := Color("#d6a73e")         # stars, brass, the shops' trim
const PLASTER := Color("#ece6da")      # walls, white paint

const ALL := {"grass": GRASS, "leaf": LEAF, "pine": PINE, "wood_light": WOOD_LIGHT, "wood_dark": WOOD_DARK, "brick": BRICK,
	"stone": STONE, "rock": ROCK, "slate": SLATE, "water": WATER, "gold": GOLD, "plaster": PLASTER}

static var _means := {}   # texture path -> its mean colour (sRGB), worked out once

## the colour a material shows on average (sRGB): its texture's mean times its colour
static func shown(m: BaseMaterial3D) -> Color:
	return tex_mean(m.albedo_texture) * m.albedo_color

static func tex_mean(t: Texture2D) -> Color:
	if t == null:
		return Color.WHITE
	var key := t.resource_path if t.resource_path != "" else str(t.get_instance_id())
	if _means.has(key):
		return _means[key]
	var c := Color.WHITE
	var img := t.get_image()
	if img:
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
		var s := Color(0, 0, 0, 0)
		for y in 16:
			for x in 16:
				s += img.get_pixel(x, y)
		c = s / 256.0
		c.a = 1.0
	_means[key] = c
	return c

## moves the colour material m shows `k` of the way to `target` (0 keeps it, 1 lands on it) by changing its colour, so
## the texture's detail stays. Done once per material (they're shared between meshes and between builds of a map).
static func pull(m: BaseMaterial3D, target: Color, k: float) -> void:
	if m == null or m.has_meta("palette"):
		return
	m.set_meta("palette", true)
	pull_from(m, shown(m), target, k)

## as pull(), for a material whose shown colour is already known (vertex colours, say)
static func pull_from(m: BaseMaterial3D, now: Color, target: Color, k: float) -> void:
	var want := now.lerp(target, k)
	var a := m.albedo_color.srgb_to_linear()
	var nl := now.srgb_to_linear()
	var wl := want.srgb_to_linear()
	var r := Color(a.r * wl.r / maxf(nl.r, 0.002), a.g * wl.g / maxf(nl.g, 0.002), a.b * wl.b / maxf(nl.b, 0.002))
	var top := maxf(r.r, maxf(r.g, r.b))
	if top > 1.0:   # a texture darker than the target: as near as a colour of 1 gets
		r = Color(r.r / top, r.g / top, r.b / top)
	var out := r.linear_to_srgb()
	out.a = m.albedo_color.a
	m.albedo_color = out

## the master colour nearest c among `names` (keys of ALL), by plain distance in sRGB
static func nearest(c: Color, names: Array) -> Color:
	var best: Color = ALL[names[0]]
	var bd := INF
	for n in names:
		var p: Color = ALL[n]
		var d := Vector3(c.r - p.r, c.g - p.g, c.b - p.b).length_squared()
		if d < bd:
			bd = d
			best = p
	return best

static func lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

static func sat(c: Color) -> float:
	var hi := maxf(c.r, maxf(c.g, c.b))
	var lo := minf(c.r, minf(c.g, c.b))
	return 0.0 if hi <= 0.0 else (hi - lo) / hi
