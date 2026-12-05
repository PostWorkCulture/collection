extends RefCounted
## Local fog (Pete, 5 Dec: #8 of the Godot features review, "FogVolume"): a pocket of mist, steam or smoke in one place,
## drawn by Godot's volumetric fog (level/fog_pocket.gdshader), so the lights around it light it: the cave's smoke glows
## orange when the dragon fires, the waterfall's mist is white in the sun. Used for the Fort cave's smoke
## (valley_fort.gd) and the mist at the waterfall's foot (valley_fall.gd). Only seen with volumetric fog on
## (Settings → Graphics → Light shafts: High and Ultra); without it Godot leaves them out. Pockets need to be a few
## metres across: the fog is worked out on a coarse grid, so finer wisps (steam over the hot tubs, tried 5 Dec) average
## away to nothing.

const SHADER := preload("res://level/fog_pocket.gdshader")

static var _noise: NoiseTexture3D

## a pocket at `at` (in the parent's space), `size` across, of `shape` (RenderingServer.FOG_VOLUME_SHAPE_*);
## opts: the shader's settings (density, albedo, drift, scale, low, edge, breakup, emission)
static func make(parent: Node3D, at: Vector3, size: Vector3, shape: int, opts: Dictionary) -> FogVolume:
	var fv := FogVolume.new()
	fv.name = "Fog"
	fv.shape = shape
	fv.size = size
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", noise())
	for k in opts:
		m.set_shader_parameter(k, opts[k])
	fv.material = m
	parent.add_child(fv)
	fv.position = at
	return fv

## one seamless 3D noise for every pocket (made once, on a thread)
static func noise() -> NoiseTexture3D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.05
		n.fractal_octaves = 3
		n.seed = 5122026
		_noise = NoiseTexture3D.new()
		_noise.width = 64
		_noise.height = 64
		_noise.depth = 64
		_noise.seamless = true
		_noise.noise = n
	return _noise
