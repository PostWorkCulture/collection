extends RefCounted
## The rocks' look (rock.gdshader): 1v1's cartoon rock drawing laid on in world space, its cracks cut in, painted light
## and shade, and grass on the flattest tops (Pete, 4 Dec: "improve the rock textures without losing too much of the
## style"). make() turns a rock's own material into one of these, keeping its colour; one per source material.

const Palette := preload("res://level/palette.gd")
const SHADER := preload("res://level/rock.gdshader")
const DRAWING := "res://level/valley/hd/valley_17_hd.png"

static var _made := {}
static var _blotch: NoiseTexture2D = null

## soft tiling noise for the big patches, the foot's edge and the grass edge
static func blotch() -> NoiseTexture2D:
	if _blotch == null:
		var nz := FastNoiseLite.new()
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = 0.012
		nz.fractal_octaves = 3
		_blotch = NoiseTexture2D.new()
		_blotch.width = 256
		_blotch.height = 256
		_blotch.seamless = true
		_blotch.generate_mipmaps = true
		_blotch.noise = nz
	return _blotch

## the rock look for material `from` (its shown colour kept), with grass caps unless `grass` is false
static func make(from: BaseMaterial3D, grass := true) -> ShaderMaterial:
	var key := "%d:%s" % [from.get_instance_id(), grass]
	if _made.has(key):
		return _made[key]
	var sm := ShaderMaterial.new()
	sm.shader = SHADER
	var tex: Texture2D = from.albedo_texture if from.albedo_texture else load(DRAWING)
	sm.set_shader_parameter("drawing", tex)
	sm.set_shader_parameter("blotch", blotch())
	var c := Palette.shown(from) if from.albedo_texture else from.albedo_color
	sm.set_shader_parameter("tint", c)
	sm.set_shader_parameter("grass", Palette.GRASS)
	sm.set_shader_parameter("grass_on", 1.0 if grass else 0.0)
	sm.set_shader_parameter("use_vc", from.vertex_color_use_as_albedo)
	sm.set_meta("rock_look", true)
	_made[key] = sm
	return sm
