extends RefCounted
## One set of surface finishes for both maps (Pete, 4 Dec: "ensure they both feel like part of the same game"; the look
## is fun and cartoony, made to a premium standard: DESIGN.md §10). The Mansion's surface pass gave its walls, lawn and
## floors photo-like bumps and speckled shine, and its Tripo furniture is scanned-looking; the Valley's surfaces are
## smooth drawn colour. finish() puts every surface of a kind on the same footing: soft relief (the shapes still read,
## the photo grain doesn't), one even sheen per kind instead of a speckled shine map, and a gentle specular.
## The kinds:
## - "matte": brick, plaster, stone, roofs, lawn, leaves, cloth (no shine)
## - "wood": floors, panelling, timber (a satin varnish)
## - "tile": tiles, marble, terrazzo (clean, glossy)
## - "prop": the Tripo furniture (relief halved, softer highlights; their own colours and maps stay)

const Palette := preload("res://level/palette.gd")

const FINISH := {
	"matte": {"normal": 0.35, "rough": 0.88, "spec": 0.3},
	"wood": {"normal": 0.3, "rough": 0.55, "spec": 0.4},
	"tile": {"normal": 0.25, "rough": 0.28, "spec": 0.5},
	"prop": {"normal": 0.45, "spec": 0.35},
}

## the kind of finish for one of the Mansion export's surface classes ("" leaves it as it is)
const SURFACE_KIND := {"brick": "matte", "brick_dark": "matte", "plaster": "matte", "roof": "matte", "grass": "matte",
	"foliage": "matte", "fabric": "matte", "carpet": "matte", "wallpaper": "matte", "rubber": "matte",
	"wood": "wood", "wood_floor": "wood", "panelling": "wood",
	"stone_tile": "tile", "pool_tile": "tile", "glazed_tile": "tile", "checker": "tile", "marble": "tile", "terrazzo": "tile"}

## drawn copies of the Mansion export's photo-like textures, in the same layout (tools/stylise/make_textures.py):
## surface class -> [colour, normal map or "" for none]
const STYLE_TEX := {"brick": ["res://level/style/brick.png", "res://level/style/brick_n.png"],
	"grass": ["res://level/style/grass.png", ""]}

## the shared kit: one material per name for anything either map builds in code (skirting, rails, paths, frames,
## steps, fences, crates), so the same thing looks the same on both maps. Each is a palette colour, one of the finishes
## above and, for the textured ones, a light drawn detail map (tools/stylise/make_textures.py) laid on in world space
## at one texel density for all of them: a 512 px tile every KIT_TILE metres (256 px a metre).
## name -> [palette colour name, detail map ("" for none), finish kind, metallic]
const KIT_TILE := 2.0
const KIT := {
	"paint": ["plaster", "", "wood", 0.0],          # white painted trim: skirting, rails, ladders
	"wood": ["wood_light", "kit_wood", "wood", 0.0],
	"wood_dark": ["wood_dark", "kit_wood", "wood", 0.0],
	"stone": ["stone", "kit_stone", "matte", 0.0],
	"gravel": ["stone", "kit_gravel", "matte", 0.0],
	"rock": ["rock", "", "matte", 0.0],
	"metal": ["slate", "", "tile", 0.8],            # dark painted metal: frames, posts
	"gold": ["gold", "", "tile", 0.9],
	"leaf": ["leaf", "", "matte", 0.0],
	"brick": ["brick", "", "matte", 0.0],
}

static var _kit := {}

## the kit material `name` (shared: don't change it; duplicate() first to tint one)
static func kit(name: String) -> StandardMaterial3D:
	if _kit.has(name):
		return _kit[name]
	var k: Array = KIT.get(name, KIT["paint"])
	var m := StandardMaterial3D.new()
	var target: Color = Palette.ALL[String(k[0])]
	m.albedo_color = target
	var tex_name := String(k[1])
	var path := "res://level/style/%s.png" % tex_name
	if tex_name != "" and ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		m.albedo_texture = t
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / KIT_TILE
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		# the detail map is light grey: lift the colour so the shown average is the palette's own
		var mean := Palette.tex_mean(t)
		var tl := target.srgb_to_linear()
		var ml := mean.srgb_to_linear()
		m.albedo_color = Color(minf(tl.r / maxf(ml.r, 0.05), 1.0), minf(tl.g / maxf(ml.g, 0.05), 1.0),
			minf(tl.b / maxf(ml.b, 0.05), 1.0)).linear_to_srgb()
	m.metallic = float(k[3])
	finish(m, String(k[2]))
	m.set_meta("kit", name)
	_kit[name] = m
	return m

## swaps in the drawn textures for a surface class that has them (before Palette.pull: its colour is measured from them)
static func restyle(m: BaseMaterial3D, surface: String) -> void:
	if m == null or not STYLE_TEX.has(surface) or m.has_meta("restyled"):
		return
	m.set_meta("restyled", true)
	var t: Array = STYLE_TEX[surface]
	if ResourceLoader.exists(String(t[0])):
		m.albedo_texture = load(String(t[0]))
		m.albedo_color = Color.WHITE
	if String(t[1]) != "" and ResourceLoader.exists(String(t[1])):
		m.normal_enabled = true
		m.normal_texture = load(String(t[1]))
	elif String(t[1]) == "":
		m.normal_enabled = false

## sets material m to the finish of `kind` (set, not scaled: materials are shared, and a map can be built twice)
static func finish(m: BaseMaterial3D, kind: String) -> void:
	if m == null or not FINISH.has(kind):
		return
	var f: Dictionary = FINISH[kind]
	if m.normal_enabled:
		m.normal_scale = float(f.normal)
	if f.has("rough"):
		m.roughness_texture = null
		m.roughness = float(f.rough)
	m.metallic_specular = float(f.spec)
	m.set_meta("finish", kind)

## every material under `root` (a Tripo prop's scene, say) to `kind`, each once
static func finish_all(root: Node, kind: String) -> void:
	var ms: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		ms.append(root)
	for n in ms:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si) as BaseMaterial3D
			if m and not m.has_meta("finish"):
				finish(m, kind)

## (Pete, 18 Dec, the review's G1) the glow starts at 1.8, not 1.1 (main.gd GLOW_FROM), so sunlit pale walls, water
## and clothes no longer halo white. Whatever is made to glow (lamps, lanterns, embers, a LED, the stun's stars, a hot
## lock) carries this much more light than before, so it glows as it did: the glow takes what is over the threshold.
const GLOW_LIFT := 0.7

## the energy to add to an emission of colour `col` to lift its brightest channel by GLOW_LIFT
static func glow_lift(col: Color) -> float:
	var l := col.srgb_to_linear()
	return GLOW_LIFT / maxf(0.05, maxf(l.r, maxf(l.g, l.b)))

## an emissive material made to glow, lifted by GLOW_LIFT (once: the energy it came with is kept in a meta, as imported
## materials are shared and the house is built again on a map change)
static func lift(m: BaseMaterial3D) -> void:
	if not m.emission_enabled:
		return
	if not m.has_meta("glow0"):
		m.set_meta("glow0", m.emission_energy_multiplier)
	m.emission_energy_multiplier = float(m.get_meta("glow0")) + glow_lift(m.emission)
