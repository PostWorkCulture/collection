extends Node3D
## The Valley's flowing water (Pete, 4 Dec: "improving the water so it's free flowing like we have on Lifes a Beach").
## One surface over the river, the lake, the plunge pool and the sea round the map, drawn by valley_water.gdshader:
## rolling waves that travel down the stream, the surface carried along by the flow, white flecks where it runs fast,
## foam lapping at the banks and round whatever stands in it. It takes the place of 1v1's flat layers (the big water
## sheet, the river's painted streaks and foam edges, the lake's foam ring), which valley_features.gd finds and hands
## over; the mill's chute stays as it was, and the waterfall is valley_fall.gd's.
## Which way the water runs comes from level/valley/valley_flow.bin, made from the ground's grid by
## tools/valley_water/make_flow.py (run it again if the ground changes). Without that file, or if it doesn't fit the
## grid, 1v1's layers stay.
## The shader's time is this script's own clock (`clock`, its `now`), and bend() is the shader's crest bend, so
## valley_spray.gd can tell when a rolling crest reaches a spot on the bank. set_fall() tells the shader where the
## waterfall lands (valley_fall.gd): boiling foam and bubbles there.

const SHADER := preload("res://level/valley_water.gdshader")
const MAP := "res://level/valley/valley_flow.bin"
const QUAD := 1.3             # metres between the surface's points (they ride the rolling waves)
const WAVE_LEN := 3.6         # metres between the rolling crests, and how fast they travel (m/s): the shader's
const WAVE_SPEED := 1.5       # wave_len and wave_speed, set from here (valley_spray.gd times the shore spray by them)

var surface: MeshInstance3D
var material: ShaderMaterial
var replaced := 0             # (the checks) 1v1's flat layers hidden
var level_y := 0.0
var clock := 0.0              # seconds; the shader's `now`
var cells := PackedFloat32Array()   # the flow map: four numbers a cell (flow x, flow z, depth, way from the waterfall)
var nx := 0
var nz := 0
var x0 := 0.0                 # the first cell's place, and the cells' size, metres
var z0 := 0.0
var cell := 1.0

func build(v: Node3D, old: Array) -> void:
	name = "Water"
	var g: Dictionary = v._g
	nx = int(g.nx)
	nz = int(g.nz)
	var tex := _map(nx, nz)
	if tex == null:
		return
	var st: float = float(g.step) * float(v.S)
	x0 = float(g.x0) * float(v.S)
	z0 = float(g.z0) * float(v.S)
	cell = st
	var grid := Rect2(x0, z0, (nx - 1) * st, (nz - 1) * st)
	var sea := grid
	level_y = float(v.WATER_Y)
	for o in old:
		var mi := o as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.size.x > 100.0:   # the big sheet: the water's level, and how far out the sea goes
			level_y = ab.position.y + ab.size.y
			sea = Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).merge(grid)
		mi.visible = false
		replaced += 1
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = -1   # under the waterfall's sheets and foam
	material.set_shader_parameter("flow_map", tex)
	material.set_shader_parameter("wave_len", WAVE_LEN)
	material.set_shader_parameter("wave_speed", WAVE_SPEED)
	material.set_shader_parameter("map_rect", Vector4(x0, z0, 1.0 / (st * nx), 1.0 / (st * nz)))
	material.set_shader_parameter("map_texel", Vector2(0.5 / nx, 0.5 / nz))
	var pm := PlaneMesh.new()
	pm.size = grid.size
	pm.subdivide_width = int(grid.size.x / QUAD)
	pm.subdivide_depth = int(grid.size.y / QUAD)
	surface = _sheet(pm, grid.get_center(), "Surface")
	# the sea beyond the grid, out to where 1v1's sheet ended: four big pieces (the map's edge values carry on)
	for r: Rect2 in [Rect2(sea.position.x, sea.position.y, sea.size.x, grid.position.y - sea.position.y),
			Rect2(sea.position.x, grid.end.y, sea.size.x, sea.end.y - grid.end.y),
			Rect2(sea.position.x, grid.position.y, grid.position.x - sea.position.x, grid.size.y),
			Rect2(grid.end.x, grid.position.y, sea.end.x - grid.end.x, grid.size.y)]:
		if r.size.x > 0.5 and r.size.y > 0.5:
			var far := PlaneMesh.new()
			far.size = r.size
			far.subdivide_width = int(r.size.x / 8.0)
			far.subdivide_depth = int(r.size.y / 8.0)
			_sheet(far, r.get_center(), "Sea")

func _process(dt: float) -> void:
	clock += dt
	if material:
		material.set_shader_parameter("now", clock)

## the waterfall's foot for the shader: x middle, z, half its width, how far its foam reaches
func set_fall(x: float, z: float, half: float, reach: float) -> void:
	if material:
		material.set_shader_parameter("fall", Vector4(x, z, half, reach))

## the shader's bend of the rolling crests at a spot (the same sines)
static func bend(x: float, z: float) -> float:
	return sin(x * 0.21 + z * 0.13) * 1.3 + sin(z * 0.17 - x * 0.11 + 2.0) * 1.5 + sin((x + z) * 0.045 + 4.0) * 2.2

## the flow map's cell at a spot: (flow x, flow z, depth, way); depth below zero is land or off the map
func at(x: float, z: float) -> Vector4:
	var i := int(roundf((x - x0) / cell))
	var j := int(roundf((z - z0) / cell))
	if cells.is_empty() or i < 0 or j < 0 or i >= nx or j >= nz:
		return Vector4(0, 0, -1, 0)
	var k := (j * nx + i) * 4
	return Vector4(cells[k], cells[k + 1], cells[k + 2], cells[k + 3])

func _sheet(m: PlaneMesh, at: Vector2, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, level_y, at.y)
	add_child(mi)
	return mi

## the flow map as a picture: flow x and z, depth, the way from the waterfall
func _map(w0: int, d0: int) -> ImageTexture:
	var f := FileAccess.open(MAP, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "VFLW":
		push_warning("valley_water: no %s (tools/valley_water/make_flow.py makes it)" % MAP)
		return null
	var w := f.get_16()
	var d := f.get_16()
	var n := f.get_32()
	if w != w0 or d != d0 or n != w0 * d0 * 16:
		push_warning("valley_water: %s is for another ground (%d x %d, the grid is %d x %d)" % [MAP, w, d, w0, d0])
		return null
	var raw := f.get_buffer(f.get_length() - f.get_position()).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != n:
		push_warning("valley_water: %s didn't unpack" % MAP)
		return null
	cells = raw.to_float32_array()
	return ImageTexture.create_from_image(Image.create_from_data(w0, d0, false, Image.FORMAT_RGBAF, raw))
