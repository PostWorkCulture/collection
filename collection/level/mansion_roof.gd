extends RefCounted
## Cover on the Mansion's roof (Pete, 18 Dec: "Maps - yes to all", the whole-game review's M6). The roof is about
## 4,000 m² with a shop, about a quarter of the stars, King of the Hill's Hills and Sniper Splat!'s crates on it, and had
## four chimney stacks (about 12 m²) to hide behind. Now: a small garden shed, five water tanks and seven air-con units,
## all in the two open strips between the rows of skylights and well off them (SKY_CLEAR), off the roof zips' landings
## and the hall zips' line, and clear of the roof shop; the tank by the shop is cover for cashing in there.
## Built in code like the shops and the glass, so they aren't in the baked lighting (lit by its probes, the sun's
## shadow real-time, as everything on the roof is): no re-bake needed. Solid (layer 1: the bots' navmesh goes round
## them, shots stop on them); nothing is placed on top of them ("no_spots": stars, guns).

const Materials := preload("res://level/materials.gd")

const ROOF_Y := 11.35
const SKY_CLEAR := 1.0   # (the checks) how far every piece keeps off a skylight's edge, at least

## the pieces: [kind, middle (x, z), turn (degrees; the shed's door and the units' fans face along +z turned by it)]
const PIECES := [
	["shed", Vector2(-24.0, -9.0), 0.0],
	["tank", Vector2(-9.0, 8.4), 0.0],
	["tank", Vector2(-6.1, 10.1), 0.0],
	["tank", Vector2(27.5, -9.5), 0.0],
	["tank", Vector2(-36.6, -11.2), 0.0],
	["tank", Vector2(-18.6, 9.2), 0.0],
	["ac", Vector2(13.0, -9.6), 0.0],
	["ac", Vector2(14.75, -9.6), 0.0],
	["ac", Vector2(-34.6, 7.5), 90.0],
	["ac", Vector2(-34.6, 9.25), 90.0],
	["ac", Vector2(5.5, 10.6), 180.0],
	["ac", Vector2(21.2, 6.1), -90.0],
	["ac", Vector2(21.2, 7.85), -90.0],
]
const SHED := Vector3(3.2, 2.3, 2.6)   # its walls (along x, up, along z); the ridge is RIDGE over the walls
const RIDGE := 0.85
const TANK_R := 1.2
const TANK_H := 1.9                    # the barrel, on a PLINTH and under a dome lid
const PLINTH := 0.28
const AC := Vector3(1.5, 1.05, 1.0)

var level: Node3D
var root: Node3D
var _tools := {}        # material name -> SurfaceTool
var _mats := {}         # material name -> Material
var footprints: Array = []   # [Rect2 (x, z), top y] each, for the minimap's roof plan

## level_builder.gd: MansionRoof.new().build(self)
func build(lv: Node3D) -> Dictionary:
	level = lv
	root = Node3D.new()
	root.name = "RoofCover"
	lv.add_child(root)
	_materials()
	var n := 0
	for p in PIECES:
		var at := Vector3((p[1] as Vector2).x, ROOF_Y, (p[1] as Vector2).y)
		var b := Basis(Vector3.UP, deg_to_rad(float(p[2])))
		match String(p[0]):
			"shed":
				_shed(at, b)
			"tank":
				_tank(at)
			"ac":
				_ac(at, b)
		n += 1
	for mat in _tools:
		var mi := MeshInstance3D.new()
		mi.name = "roof_" + String(mat)
		mi.mesh = (_tools[mat] as SurfaceTool).commit()
		mi.material_override = _mats[mat]
		root.add_child(mi)
	return {"pieces": n, "footprints": footprints}

func _materials() -> void:
	var tank := StandardMaterial3D.new()   # a soft sky-blue painted steel
	tank.albedo_color = Color("#6f9fbd")
	tank.metallic = 0.1
	Materials.finish(tank, "tile")
	var unit := StandardMaterial3D.new()   # the units' pale grey casing
	unit.albedo_color = Color("#d9dcdc")
	unit.metallic = 0.2
	Materials.finish(unit, "tile")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#30424f")
	glass.metallic = 0.4
	glass.roughness = 0.15
	_mats = {"tank": tank, "unit": unit, "metal": Materials.kit("metal"), "paint": Materials.kit("paint"),
		"wood": Materials.kit("wood"), "wood_dark": Materials.kit("wood_dark"), "tiles": Materials.kit("brick"), "glass": glass}

## a primitive mesh into material `mat`'s merged mesh, placed by xf
func _add(mat: String, mesh: PrimitiveMesh, xf: Transform3D) -> void:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
	(_tools[mat] as SurfaceTool).append_from(mesh, 0, xf)

func _box(mat: String, c: Vector3, size: Vector3, b := Basis()) -> void:
	var m := BoxMesh.new()
	m.size = size
	_add(mat, m, Transform3D(b, c))

func _cyl(mat: String, c: Vector3, r: float, h: float, b := Basis(), sides := 32) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	_add(mat, m, Transform3D(b, c))

## one solid body: shapes [[Shape3D, Transform3D]], its footstep and shot kind
func _body(name: String, shapes: Array, surface: String) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", surface)
	body.set_meta("no_spots", true)
	for s in shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s[0]
		cs.transform = s[1]
		body.add_child(cs)
	root.add_child(body)

func _foot(c: Vector3, sx: float, sz: float, top: float) -> void:
	footprints.append([Rect2(c.x - sx * 0.5, c.z - sz * 0.5, sx, sz), top])

## the garden shed: plank walls with white corner boards, a red tiled pitched roof with white bargeboards, a dark
## plank door with a gold knob towards the middle of the roof and a little four-pane window beside it
func _shed(at: Vector3, b: Basis) -> void:
	var w := SHED.x
	var h := SHED.y
	var d := SHED.z
	var c := at + Vector3.UP * (h * 0.5)
	_box("wood", c, Vector3(w, h, d), b)
	# a plinth of dark timber round its foot and white boards up its corners
	_box("wood_dark", at + Vector3.UP * 0.09, Vector3(w + 0.08, 0.18, d + 0.08), b)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box("paint", at + b * Vector3(sx * (w * 0.5 + 0.01), h * 0.5, sz * (d * 0.5 + 0.01)), Vector3(0.14, h, 0.14), b)
	# the pitched roof (the ridge along x), overhanging, its two slopes red tiles over a white bargeboard at each end
	var half := d * 0.5 + 0.3
	var slope := sqrt(half * half + RIDGE * RIDGE)
	var tilt := atan2(RIDGE, half)
	for side in [-1.0, 1.0]:
		var mid := at + Vector3.UP * (h + RIDGE * 0.5 + 0.05) + b * Vector3(0, 0, side * half * 0.5)
		var rb := b * Basis(Vector3.RIGHT, side * tilt)
		_box("tiles", mid, Vector3(w + 0.5, 0.12, slope + 0.06), rb)
		for ex in [-1.0, 1.0]:
			_box("paint", mid + b * Vector3(ex * (w * 0.5 + 0.27), -0.04, 0), Vector3(0.06, 0.2, slope + 0.1), rb)
	# the gable ends filled under the slopes (wood), and a ridge cap
	for ex in [-1.0, 1.0]:
		var pm := PrismMesh.new()
		pm.size = Vector3(d, RIDGE, 0.1)
		_add("wood", pm, Transform3D(b * Basis(Vector3.UP, PI * 0.5), at + Vector3.UP * (h + RIDGE * 0.5) + b * Vector3(ex * (w * 0.5 - 0.05), 0, 0)))
	_cyl("tiles", at + Vector3.UP * (h + RIDGE + 0.06), 0.09, w + 0.5, b * Basis(Vector3.BACK, PI * 0.5), 12)
	# the door (+z face) with its frame and knob; the window beside it
	var face := d * 0.5 + 0.03
	_box("wood_dark", at + b * Vector3(-0.55, 0.95, face), Vector3(0.85, 1.8, 0.06), b)
	_box("paint", at + b * Vector3(-0.55, 1.88, face + 0.01), Vector3(1.0, 0.09, 0.07), b)
	for ex in [-1.0, 1.0]:
		_box("paint", at + b * Vector3(-0.55 + ex * 0.47, 0.95, face + 0.01), Vector3(0.08, 1.84, 0.07), b)
	var knob := SphereMesh.new()
	knob.radius = 0.05
	knob.height = 0.1
	_add("paint", knob, Transform3D(b, at + b * Vector3(-0.23, 1.0, face + 0.05)))
	_box("glass", at + b * Vector3(0.75, 1.4, face), Vector3(0.7, 0.55, 0.04), b)
	_box("paint", at + b * Vector3(0.75, 1.4, face + 0.02), Vector3(0.06, 0.6, 0.05), b)
	_box("paint", at + b * Vector3(0.75, 1.4, face + 0.02), Vector3(0.75, 0.06, 0.05), b)
	_box("paint", at + b * Vector3(0.75, 1.09, face + 0.05), Vector3(0.86, 0.07, 0.12), b)
	# solid: the walls, and the roof as one wedge
	var bs := BoxShape3D.new()
	bs.size = Vector3(w + 0.1, h, d + 0.1)
	var roof := ConvexPolygonShape3D.new()
	roof.points = PackedVector3Array([Vector3(-w * 0.5 - 0.25, 0, -half), Vector3(w * 0.5 + 0.25, 0, -half), Vector3(-w * 0.5 - 0.25, 0, half),
		Vector3(w * 0.5 + 0.25, 0, half), Vector3(-w * 0.5 - 0.25, RIDGE + 0.12, 0), Vector3(w * 0.5 + 0.25, RIDGE + 0.12, 0)])
	_body("RoofShed", [[bs, Transform3D(b, c)], [roof, Transform3D(b, at + Vector3.UP * h)]], "wood")
	_foot(at, w + 0.5, d + 0.6, h + RIDGE)

## a water tank: a round blue barrel with three dark hoops on a dark plinth, a dome lid with a hatch, a pipe down
func _tank(at: Vector3) -> void:
	_cyl("metal", at + Vector3.UP * (PLINTH * 0.5), TANK_R + 0.1, PLINTH)
	var base := at + Vector3.UP * PLINTH
	_cyl("tank", base + Vector3.UP * (TANK_H * 0.5), TANK_R, TANK_H)
	for k in 3:
		_cyl("metal", base + Vector3.UP * (0.25 + k * 0.7), TANK_R + 0.03, 0.09)
	var dome := SphereMesh.new()
	dome.radius = TANK_R
	dome.height = TANK_R * 0.9
	dome.is_hemisphere = true
	dome.radial_segments = 32
	dome.rings = 8
	_add("tank", dome, Transform3D(Basis().scaled(Vector3(1, 0.42, 1)), base + Vector3.UP * TANK_H))
	_cyl("metal", base + Vector3.UP * (TANK_H + 0.42), 0.32, 0.12)
	_cyl("metal", base + Vector3.UP * (TANK_H + 0.5), 0.12, 0.08)
	# the pipe: out of its side near the foot, down into the roof
	var side := Vector3(0.0, 0.0, -1.0)
	_cyl("metal", base + side * (TANK_R + 0.12) + Vector3.UP * 0.35, 0.07, 0.3, Basis(Vector3.RIGHT, PI * 0.5), 12)
	_cyl("metal", at + side * (TANK_R + 0.3) + Vector3.UP * 0.32, 0.07, 0.62, Basis(), 12)
	var cs := CylinderShape3D.new()
	cs.radius = TANK_R + 0.05
	cs.height = PLINTH + TANK_H + 0.45
	_body("RoofTank", [[cs, Transform3D(Basis(), at + Vector3.UP * (cs.height * 0.5))]], "tile")
	_foot(at, TANK_R * 2.0 + 0.2, TANK_R * 2.0 + 0.2, PLINTH + TANK_H + 0.5)

## an air-con unit: a pale casing on two dark feet, a trim round its top, a round fan on top under a grille of spokes
## and a dome hub, louvres down its front
func _ac(at: Vector3, b: Basis) -> void:
	for sx in [-1.0, 1.0]:
		_box("metal", at + b * Vector3(sx * (AC.x * 0.5 - 0.15), 0.05, 0), Vector3(0.12, 0.1, AC.z + 0.06), b)
	var c := at + Vector3.UP * (0.1 + AC.y * 0.5)
	_box("unit", c, AC, b)
	_box("unit", at + Vector3.UP * (0.1 + AC.y - 0.03), Vector3(AC.x + 0.06, 0.06, AC.z + 0.06), b)
	_box("unit", at + Vector3.UP * 0.13, Vector3(AC.x + 0.04, 0.06, AC.z + 0.04), b)
	var top := at + Vector3.UP * (0.1 + AC.y)
	_cyl("metal", top + Vector3.UP * 0.01, 0.4, 0.03)
	for i in 4:
		_box("unit", top + Vector3.UP * 0.035, Vector3(0.82, 0.025, 0.04), b * Basis(Vector3.UP, i * PI / 4.0))
	var hub := SphereMesh.new()
	hub.radius = 0.09
	hub.height = 0.09
	hub.is_hemisphere = true
	_add("metal", hub, Transform3D(b, top + Vector3.UP * 0.03))
	for k in 5:   # louvres on the +z face
		_box("metal", at + b * Vector3(0, 0.32 + k * 0.14, AC.z * 0.5 + 0.015), Vector3(AC.x - 0.3, 0.04, 0.03), b)
	var bs := BoxShape3D.new()
	bs.size = AC + Vector3(0.06, 0.1, 0.06)
	_body("RoofUnit", [[bs, Transform3D(b, at + Vector3.UP * ((AC.y + 0.1) * 0.5))]], "tile")
	var e := b * Vector3(AC.x, 0, AC.z)
	_foot(at, absf(e.x) + 0.06, absf(e.z) + 0.06, AC.y + 0.1)
