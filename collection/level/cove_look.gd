extends RefCounted
## Lighthouse Cove's ground and water look (phase 4 of docs/collection/plan_lighthouse_cove.md), for level/cove.gd:
## - the ground (cove_ground.gdshader), one mesh: the meadow, sand with its wind ripples and the wet band the tide
##   leaves, cobbles on the quay and the lanes, the sea floor, and the cliffs' rock by the slope at each point (the
##   Valley's cartoon rock drawing in a warm sandstone, dark and wet up to the high-tide line)
## - turf(): the same, for the pieces built apart from the ground (the rock over the caves, the headland's blocks)
## - the sea (cove_sea.gdshader): its depth read from a map of the ground under it, so the shallows, the surf and the
##   foam at the shore follow the tide

const GROUND := preload("res://level/cove_ground.gdshader")
const SEA := preload("res://level/cove_sea.gdshader")
const ROCK_DRAWING := "res://level/valley/hd/valley_17_hd.png"   # (the Valley's rock drawing: rock_look.gd)

static var _ground: ShaderMaterial = null
static var _turf: ShaderMaterial = null

## the ground's material (one, shared: the tide's height is set on it every tick)
static func ground() -> ShaderMaterial:
	if _ground == null:
		_ground = ShaderMaterial.new()
		_ground.shader = GROUND
		if ResourceLoader.exists(ROCK_DRAWING):
			_ground.set_shader_parameter("rock_tex", load(ROCK_DRAWING))
	return _ground

## the ground's look for pieces built without its weights: grass on their flat tops, rock on their faces
static func turf() -> ShaderMaterial:
	if _turf == null:
		_turf = ground().duplicate()
		_turf.set_shader_parameter("use_fixed", true)
		_turf.set_shader_parameter("fixed_kind", Vector4(1, 0, 0, 0))
	return _turf

## the beach's rocks: sand on their flat tops, rock on their faces
static var _beach_rock: ShaderMaterial = null
static func beach_rock() -> ShaderMaterial:
	if _beach_rock == null:
		_beach_rock = ground().duplicate()
		_beach_rock.set_shader_parameter("use_fixed", true)
		_beach_rock.set_shader_parameter("fixed_kind", Vector4(0, 1, 0, 0))
	return _beach_rock

## the sea's material, with the ground under it as a height map (x0, z0: the grid's first point, n points a side, 1 m
## apart; heights row by row)
static func sea(heights: PackedFloat32Array, x0: int, z0: int, n: int) -> ShaderMaterial:
	var img := Image.create(n, n, false, Image.FORMAT_RF)
	for j in n:
		for i in n:
			img.set_pixel(i, j, Color(heights[j * n + i], 0, 0))
	var sm := ShaderMaterial.new()
	sm.shader = SEA
	sm.set_shader_parameter("ground_map", ImageTexture.create_from_image(img))
	sm.set_shader_parameter("map_rect", Vector4(float(x0), float(z0), 1.0 / n, 1.0 / n))
	sm.set_shader_parameter("map_texel", Vector2(0.5 / n, 0.5 / n))
	return sm

## how much of each kind of ground a point is (r grass, g sand, b stone, a sea floor), from what the cove builder says
## about the spot: kinds are blended where their areas meet, and the shader sharpens the blend into a wavy edge
static func kind(grass: float, sand: float, stone: float, floor_: float) -> Color:
	var t := maxf(grass + sand + stone + floor_, 0.001)
	return Color(grass / t, sand / t, stone / t, floor_ / t)
