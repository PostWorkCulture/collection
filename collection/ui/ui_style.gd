extends RefCounted
## Collection's look for menus and full screens (AAA phase 6, Pete 29 Nov: full screen, no card, a premium typeface):
## monochrome with gold #ffc83a as the one accent; Barlow Condensed for titles and menu items, Inter for everything
## else. Both fonts are free (SIL Open Font Licence) and ship with the game in ui/fonts/ with their licences.

const WHITE := Color(1, 1, 1)
const GREY := Color(0.68, 0.68, 0.68)
const DIM := Color(1, 1, 1, 0.45)
const EDGE := Color(1, 1, 1, 0.16)
const LINE := Color(1, 1, 1, 0.07)
const GOLD := Color("#ffc83a")
const BLUE := Color(0.35, 0.62, 1.0)
const BLACK := Color(0, 0, 0)

## the colours that carry meaning, per colour-blind setting (Settings → Display → Colour-blind markers, AAA phase 6):
## you, other players, marked players through walls, headshots, danger (low health, low ammo, down) and the HUD's health
## bar (green, Pete 1 Dec; a bluish green for red-green so it never looks like the danger colour). Red-green
## (protanopia, deuteranopia) swaps red for a vermillion darker than the gold, a sky blue and a bright orange see-through
## outline that stands out on the lawns and the brick (Okabe-Ito); blue-yellow (tritanopia) keeps red,
## moved towards pink, against cyan
const PALETTES := {
	"off": {"you": Color(0.35, 0.62, 1.0), "them": Color(0.91, 0.27, 0.23), "marked": Color(0.91, 0.16, 0.16, 0.85),
		"head": Color(0.95, 0.22, 0.2), "danger": Color(0.91, 0.27, 0.23), "health": Color("#3fcf72")},
	"red_green": {"you": Color("#56b4e9"), "them": Color("#f0641e"), "marked": Color(1.0, 0.62, 0.1, 0.9),
		"head": Color("#f0641e"), "danger": Color("#f0641e"), "health": Color("#14b8a0")},
	"blue_yellow": {"you": Color("#1fd1d6"), "them": Color("#ff4f74"), "marked": Color(1.0, 0.3, 0.46, 0.9),
		"head": Color("#ff4f74"), "danger": Color("#ff4f74"), "health": Color("#3fcf72")},
}

## a colour by what it means, in the colour-blind setting's palette
static func col(role: String) -> Color:
	var p: Dictionary = PALETTES.get(String(Settings.colour_blind), PALETTES["off"])
	return p[role]

const INTER :="res://ui/fonts/inter_variable.ttf"
const BARLOW := "res://ui/fonts/barlow_condensed_semibold.ttf"
const BARLOW_MED := "res://ui/fonts/barlow_condensed_medium.ttf"

static var _cache := {}

static func _file(path: String) -> Font:
	if _cache.has(path):
		return _cache[path]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path)
	else:   # not imported yet (new file, editor closed): read the font file directly
		var ff := FontFile.new()
		ff.load_dynamic_font(path)
		f = ff
	_thread_safe(f)
	_cache[path] = f
	return f

## (8 Dec) Drawing has a thread of its own (project.godot, thread_model). Godot hands that thread the very picture it
## is still writing new letters into, and the thread reads it half written ("p_image.is_null() || p_image->is_empty()",
## a letter missing for a frame). A font with mipmaps hands over a copy each time instead, so every font here has them.
static func _thread_safe(f: Font) -> void:
	if f is FontFile:
		(f as FontFile).generate_mipmaps = true

## the same for Godot's own font, which any text without one of ours falls back to; main.gd calls this first
static func thread_safe_default() -> void:
	_thread_safe(ThemeDB.fallback_font)
	var th := ThemeDB.get_default_theme()
	if th:
		_thread_safe(th.default_font)

## Inter at a weight: 400 regular, 500 medium, 600 semibold, 700 bold
static func text(weight := 400) -> Font:
	var key := "inter_%d" % weight
	if not _cache.has(key):
		var v := FontVariation.new()
		v.base_font = _file(INTER)
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_cache[key] = v
	return _cache[key]

## Barlow Condensed (semibold, or medium) for titles and menu items
static func title(semibold := true) -> Font:
	return _file(BARLOW if semibold else BARLOW_MED)

## a big title with the font's tall line box trimmed, so it sits close to what's above and below it
static func tight(f: Font, top: int, bottom: int) -> Font:
	var key := "tight_%d_%d_%d" % [f.get_instance_id(), top, bottom]
	if not _cache.has(key):
		var v := FontVariation.new()
		v.base_font = f
		v.spacing_top = top
		v.spacing_bottom = bottom
		_cache[key] = v
	return _cache[key]

## letter-spaced, for small uppercase labels
static func spaced(f: Font, px: int) -> Font:
	var key := "spaced_%d_%d" % [f.get_instance_id(), px]
	if not _cache.has(key):
		var v := FontVariation.new()
		v.base_font = f
		v.spacing_glyph = px
		_cache[key] = v
	return _cache[key]

## a soft round dot (slider grabbers)
static func dot(d: int, col: Color) -> ImageTexture:
	var img := Image.create_empty(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(col, clampf(r - 0.5 - dist, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

## a gradient as a texture: stops = [[offset, Color], ...]; across (left to right) or down (top to bottom)
static func gradient(stops: Array, across := true) -> GradientTexture2D:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for s in stops:
		offs.append(float(s[0]))
		cols.append(s[1])
	g.offsets = offs
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256 if across else 4
	t.height = 4 if across else 256
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(1, 0) if across else Vector2(0, 1)
	return t
