extends Node3D
## The Fort, the Valley's landmark in the middle (Pete, 4 Dec: "the old fort but with 2 clear levels, you can land on the
## roof with rock protection around you or go into the secret, dark cave where there are some times extra goodies below
## but sometimes a dragon that breaths fire that attacks you"). It stands in the pond where 1v1's flat rock island was
## (the island, its stone ramp and the flag on it are cut out of the look and the colliders), built in code in the
## Valley's own style:
## - Outside: an old stone keep on a rock, its walls rising out of the water, a round tower at one corner with a flag
##   (seen from all over the valley), arrow slits and a stone band. No way in that shows.
## - The roof (level 1): a stone deck 6.4 m up, ringed with big rocks to hide behind (gaps between them to jump down
##   into the pond) and a few more in the middle. Three launch pads on the banks (west, north, south) land you on it
##   (valley_dressing.gd PADS), and since 10 Dec there is a way up on foot: five rocks to jump up the south wall
##   (_climb).
## - The cave (level 2, below): the keep's inside, a dark rock cave lit only by a few dim crystals, reached by a narrow
##   crack at water level on the east side behind two boulders, up a rock step from the pond. A rock shelf at the back
##   is the dragon's lair, a low dais in the middle, two rock pillars to duck behind.
##   The dragon (dragon/dragon.gd) is always there, asleep on its shelf (it snores, and puffs of its smoke drift out of
##   the crack), but now and then it wakes all of a sudden and blasts fire all round the cave and out of the crack
##   (Pete, 4 Dec). Every ROLL_T seconds while nobody is inside and it's asleep, the cave rolls: GOODIES_CHANCE of the
##   time goodies (a gun from CAVE_GUNS and a mine or stun in crates, and half of those times a bonus star on the dais:
##   taken or not, they go at the next roll), else nothing.
## The cave's walls see no sun and no sky light (CAVE_LAYER; the sun leaves that layer out, main.gd), so it stays dark
## whatever the shadow setting.

const Materials := preload("res://level/materials.gd")
const RockLook := preload("res://level/rock_look.gd")
const Dragon := preload("res://dragon/dragon.gd")
const Star := preload("res://stars/star.gd")
const Pickup := preload("res://pickups/pickup.gd")
const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const Sfx := preload("res://audio/sfx.gd")
const FogPocket := preload("res://level/fog_pocket.gd")
const Wind := preload("res://level/wind.gd")

const S := 1.3                      # valley.gd S
const CAVE_LAYER := 1 << 18         # render layer 19: the cave's insides (no sun)
## 1v1's island, its ramp and the flag on it (1v1's units: min, max), cut out of the look and the colliders; the rock
## beside the island's north-east corner (KEEP) stays
const CUT := [[Vector3(0.4, -3.2, 1.9), Vector3(11.6, 14.0, 11.3)], [Vector3(5.0, -3.0, 10.0), Vector3(8.0, 4.0, 17.3)]]
## (5 Dec) the way in to the crack (1v1's units): the island's rocks (rock_24, every rock in one mesh) left big faces
## across the crack's mouth and the step up to it, part in and part out of CUT (Pete: "The entrance to the dragon cave
## is blocked"). Any face touching this box goes.
const DOOR_CUT := [Vector3(10.0, -3.2, 5.8), Vector3(15.4, 2.0, 8.0)]
const KEEP := [Vector3(9.6, -5.0, -1.0), Vector3(16.0, 5.0, 3.0)]
## the keep (metres): outside, the walls' thickness, the cave's floor, its ceiling and the roof's deck
const X0 := 0.8
const X1 := 14.2
const Z0 := 3.4
const Z1 := 14.6
const WALL := 1.2
const BASE_Y := -2.8
const FLOOR_Y := -0.2
const CEIL_Y := 5.0
const ROOF_Y := 6.4
const DOOR_Z := Vector2(7.9, 10.1)  # the crack in the east wall (5 Dec: 2.2 m wide, was 1.6, to draw you in)
const DOOR_H := 2.8                 # (was 2.4)
const TOWER := Vector3(1.4, 0, 4.0) # the round tower's middle
const TOWER_R := 2.4
const TOWER_TOP := 12.6
const DAIS := Vector3(8.8, 0, 9.0)
const LAIR := Vector3(3.4, 0.5, 9.0) # the dragon's shelf top, its middle
const ROLL_T := 60.0
const GOODIES_CHANCE := 0.6
const STAR_CHANCE := 0.5
const CAVE_GUNS := ["rocket", "shotgun", "crossbow"]
const CAVE_SMOKE := 0.035           # the cave's smoke at rest (fog_pocket.gd density, per metre)
const PILLARS := [Vector2(6.6, 6.4), Vector2(10.6, 11.8)]   # the cave's two pillars (x, z)
const BLAST_SMOKE := 0.045         # more of it while the dragon fires, then thinning over about 8 s

var valley: Node3D
var dragon: Node3D
var cave_box := AABB()              # the cave's inside (and the crack)
var exit_out := Vector3.ZERO        # outside the crack, at the foot of the step (bots run here from the dragon)
var landings: Array[Vector3] = []   # where the roof's launch pads set you down
var gaps: Array[Vector3] = []       # the gaps in the roof's rim of rocks (at its edge)
var state := "empty"                # the cave: "goodies" or "empty"
var rolls := {"goodies": 0, "empty": 0}
var pillars: Array[Vector2] = []    # the cave's two pillars (x, z): cover from the fire
var goodies: Array = []             # the pickups and the star in the cave now
var cut_faces := 0                  # (the checks) faces of the old island cut out of the look
var dropped := 0                    # (the checks) its collider boxes dropped
var squared := 0                    # (the checks) the cave's wall rocks made solid as plain upright boxes
var _roll_t := 0.0
var _started := false
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _smoke_t := 2.0
var _torches: Array = []            # [light, flame or null]: the entrance's lights, flickering
var _flick_t := 0.0
var _fog: FogVolume                 # the cave's smoke (fog_pocket.gd)
var smoke := 0.0                    # (and the checks) its extra thickness after a blast

## (valley.gd _colliders) whether one of 1v1's collider boxes (scaled to metres) is part of the old island
static func drops(box: AABB) -> bool:
	return _cut_point(box.get_center() / S)

## (valley.gd _zips) a zip end that stood on the old island (metres) moved up onto the roof: 1v1's zip from the
## south-east rock now comes down onto the fort's roof
static func roof_spot(p: Vector3) -> Vector3:
	if p.x > X0 and p.x < X1 and p.z > Z0 and p.z < Z1 and _cut_point(p / S):
		return Vector3(p.x, ROOF_Y, p.z)
	return p

static func _cut_point(p: Vector3) -> bool:
	var keep := AABB(KEEP[0], KEEP[1] - KEEP[0])
	if keep.has_point(p):
		return false
	for c in CUT:
		if AABB(c[0], c[1] - c[0]).has_point(p):
			return true
	return false

## (valley.gd _look) the old island's faces out of one of the look's meshes: every face wholly inside the cut goes.
## xf: from the mesh to the look's root (1v1's units). Returns how many faces went.
static func cut_mesh(mi: MeshInstance3D, xf: Transform3D) -> int:
	if not mi.mesh is ArrayMesh:
		return 0
	var ab := xf * mi.get_aabb()
	var door := AABB(DOOR_CUT[0], DOOR_CUT[1] - DOOR_CUT[0])
	var any := ab.intersects(door)
	for c in CUT:
		if ab.intersects(AABB(c[0], c[1] - c[0])):
			any = true
	if not any:
		return 0
	var src := mi.mesh as ArrayMesh
	var out := ArrayMesh.new()
	var gone := 0
	var mats: Array = []
	for si in src.get_surface_count():
		mats.append(mi.get_surface_override_material(si))
		var arr := src.surface_get_arrays(si)
		var prim := src.surface_get_primitive_type(si)
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var inside := PackedByteArray()   # 1: in CUT, 2: in DOOR_CUT (as well)
			inside.resize(vs.size())
			var hit := false
			for i in vs.size():
				var p := xf * vs[i]
				var b := _cut_point(p)
				inside[i] = (2 if door.has_point(p) else 0) | (1 if b else 0)
				hit = hit or inside[i] != 0
			if hit:
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
				var keep := PackedInt32Array()
				for t in range(0, idx.size(), 3):
					var a0 := inside[idx[t]]
					var a1 := inside[idx[t + 1]]
					var a2 := inside[idx[t + 2]]
					if (a0 & 1 and a1 & 1 and a2 & 1) or (a0 | a1 | a2) & 2:
						gone += 1
						continue
					keep.append(idx[t])
					keep.append(idx[t + 1])
					keep.append(idx[t + 2])
				arr[Mesh.ARRAY_INDEX] = keep
				if keep.is_empty():
					mats.pop_back()
					continue
		out.add_surface_from_arrays(prim, arr)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
	if gone > 0:
		mi.mesh = out
		for si in mats.size():
			if mats[si] and si < out.get_surface_count():
				mi.set_surface_override_material(si, mats[si])
	return gone

# ---------------------------------------------------------------- building it

func build(v: Node3D, look_root: Node3D) -> void:
	valley = v
	name = "Fort"
	_rng.seed = 4122026
	_materials(look_root)
	cave_box = AABB(Vector3(X0 + WALL, FLOOR_Y - 0.5, Z0 + WALL), Vector3(X1 + 0.4, CEIL_Y, Z1 - WALL) - Vector3(X0 + WALL, FLOOR_Y - 0.5, Z0 + WALL))
	_keep()
	_tower()
	_roof()
	_cave()
	_climb()
	# (5 Dec) smoke hanging in the cave, thicker on the floor, drifting slowly to the crack: the crystals light it
	# teal and the dragon's fire orange, and each blast leaves the cave smokier for a while (tick)
	var hh := CEIL_Y - FLOOR_Y
	_fog = FogPocket.make(self, Vector3((X0 + X1) * 0.5 + 0.2, FLOOR_Y + hh * 0.5, (Z0 + Z1) * 0.5),
		Vector3(X1 - X0 - WALL * 2.0 + 0.6, hh, Z1 - Z0 - WALL * 2.0), RenderingServer.FOG_VOLUME_SHAPE_BOX,
		{"density": CAVE_SMOKE, "albedo": Color(0.52, 0.49, 0.46), "scale": 0.22, "drift": Vector3(0.14, 0.03, 0.0),
		"low": 0.55, "edge": 0.5, "breakup": 0.55})
	dragon = Dragon.new()
	dragon.name = "Dragon"
	add_child(dragon)
	dragon.build(LAIR, CAVE_LAYER)
	dragon.position = LAIR
	dragon.rotation.y = -PI * 0.5   # facing east, at the crack
	dragon.set_door(Vector3(X1 - WALL - 0.3, FLOOR_Y + 1.1, (DOOR_Z.x + DOOR_Z.y) * 0.5), Vector3.RIGHT)
	dragon.set_present(true)
	_trim()

func _materials(look_root: Node3D) -> void:
	_mats.stone = Materials.kit("stone")
	var rock := Materials.kit("rock").duplicate() as StandardMaterial3D
	if look_root:
		for mi in look_root.find_children("rock_*", "MeshInstance3D", true, false):
			var m: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)   # (its own, under the rock look)
			if m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture:
				rock = (m as StandardMaterial3D).duplicate()
				rock.vertex_color_use_as_albedo = false
				rock.albedo_color = Color(0.9, 0.88, 0.84)
				rock.uv1_triplanar = true
				rock.uv1_world_triplanar = true
				rock.uv1_scale = Vector3.ONE / 9.0
				break
	_mats.rock = RockLook.make(rock, false)   # (4 Dec) the Valley's rock look (no moss: the boxes' flat tops would be all green)
	var cave := rock.duplicate() as StandardMaterial3D
	cave.albedo_color = Color(0.36, 0.33, 0.33)
	cave.disable_ambient_light = true
	cave.roughness = 0.95
	_mats.cave = cave
	var floor_m := cave.duplicate() as StandardMaterial3D
	floor_m.albedo_color = Color(0.3, 0.27, 0.25)
	_mats.cave_floor = floor_m
	var crystal := StandardMaterial3D.new()
	crystal.albedo_color = Color(0.35, 0.95, 0.85)
	crystal.emission_enabled = true
	crystal.emission = Color(0.3, 0.9, 0.8)
	crystal.emission_energy_multiplier = 1.4
	Materials.lift(crystal)   # (G1)
	crystal.roughness = 0.15
	_mats.crystal = crystal
	var slit := StandardMaterial3D.new()
	slit.albedo_color = Color(0.08, 0.07, 0.07)
	slit.roughness = 1.0
	_mats.slit = slit
	_mats.gold = Materials.kit("gold")
	var flag := StandardMaterial3D.new()
	flag.albedo_color = Color("#c8433a")
	flag.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats.flag = flag
	_mats.wood = Materials.kit("wood_dark")
	var flame := StandardMaterial3D.new()   # the entrance's torches
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.68, 0.25)
	_mats.flame = flame

## a box (centre, size, material, turn in degrees), solid and known to the valley's collider list unless said otherwise
func _b(at: Vector3, size: Vector3, mat: String, rot := Vector3.ZERO, solid := true, cave := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _put(bm, at, mat, rot, solid, cave, size)

func _put(m: Mesh, at: Vector3, mat: String, rot: Vector3, solid: bool, cave: bool, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _mats[mat]
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	mi.position = at
	mi.rotation_degrees = rot
	if cave:
		mi.layers = CAVE_LAYER
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		if m is BoxMesh:
			var sh := BoxShape3D.new()
			sh.size = size
			cs.shape = sh
		else:
			cs.shape = m.create_convex_shape()
		body.add_child(cs)
		mi.add_child(body)
		valley.boxes.append(mi.transform * mi.get_aabb())
	return mi

## a lump of rock: a box and two smaller ones through it at odd angles. `square`: its solid part is a plain upright box
## (a little inside the drawn rock) instead of the turned one (Pete, 9 Dec: "I got stuck inside dragons lair again in
## the corner by the door": a turned box against a wall makes a sharp V that a body wedges into; the cave's rocks along
## its walls are square now)
func _lump(at: Vector3, size: Vector3, mat := "rock", solid := true, cave := false, square := false) -> void:
	_b(at, size, mat, Vector3(_rng.randf_range(-6, 6), _rng.randf() * 360.0, _rng.randf_range(-6, 6)), solid and not square, cave)
	if solid and square:
		_solid(at, size * Vector3(0.85, 1.0, 0.85))
	for k in 2:
		var s := size * Vector3(_rng.randf_range(0.55, 0.8), _rng.randf_range(0.6, 0.9), _rng.randf_range(0.55, 0.8))
		var off := Vector3(_rng.randf_range(-0.3, 0.3) * size.x, _rng.randf_range(0.0, 0.3) * size.y, _rng.randf_range(-0.3, 0.3) * size.z)
		_b(at + off, s, mat, Vector3(_rng.randf_range(-12, 12), _rng.randf() * 360.0, _rng.randf_range(-12, 12)), false, cave)

## a solid box that isn't drawn (upright, known to the valley's collider list)
func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	body.position = at
	valley.boxes.append(AABB(at - size * 0.5, size))
	squared += 1

## the keep's four walls up to the roof, the crack in the east wall, a stone band, arrow slits, and the rock it stands on
func _keep() -> void:
	var h := ROOF_Y - BASE_Y
	var cy := BASE_Y + h * 0.5
	_b(Vector3((X0 + X1) * 0.5, cy, Z0 + WALL * 0.5), Vector3(X1 - X0, h, WALL), "stone")          # north
	_b(Vector3((X0 + X1) * 0.5, cy, Z1 - WALL * 0.5), Vector3(X1 - X0, h, WALL), "stone")          # south
	_b(Vector3(X0 + WALL * 0.5, cy, (Z0 + Z1) * 0.5), Vector3(WALL, h, Z1 - Z0 - WALL * 2.0), "stone")   # west
	# east: either side of the crack, and over it
	var ex := X1 - WALL * 0.5
	var zn := Z0 + WALL
	var zs := Z1 - WALL
	_b(Vector3(ex, cy, (zn + DOOR_Z.x) * 0.5), Vector3(WALL, h, DOOR_Z.x - zn), "stone")
	_b(Vector3(ex, cy, (DOOR_Z.y + zs) * 0.5), Vector3(WALL, h, zs - DOOR_Z.y), "stone")
	var top := FLOOR_Y + DOOR_H
	_b(Vector3(ex, (top + ROOF_Y) * 0.5, (DOOR_Z.x + DOOR_Z.y) * 0.5), Vector3(WALL, ROOF_Y - top, DOOR_Z.y - DOOR_Z.x), "stone")
	_b(Vector3(ex, FLOOR_Y - 1.5, (DOOR_Z.x + DOOR_Z.y) * 0.5), Vector3(WALL, 3.0, DOOR_Z.y - DOOR_Z.x), "cave_floor", Vector3.ZERO, true, true)   # the crack's floor
	# corner buttresses and a stone band round the walls
	for c in [Vector2(X0, Z0), Vector2(X1, Z0), Vector2(X0, Z1), Vector2(X1, Z1)]:
		if Vector2(c.x - TOWER.x, c.y - TOWER.z).length() < TOWER_R + 1.0:
			continue
		_b(Vector3(c.x, cy, c.y), Vector3(1.8, h + 0.2, 1.8), "stone")
	for y in [2.6]:
		_b(Vector3((X0 + X1) * 0.5, y, Z0 - 0.05), Vector3(X1 - X0 + 0.3, 0.3, 0.3), "stone", Vector3.ZERO, false)
		_b(Vector3((X0 + X1) * 0.5, y, Z1 + 0.05), Vector3(X1 - X0 + 0.3, 0.3, 0.3), "stone", Vector3.ZERO, false)
		_b(Vector3(X0 - 0.05, y, (Z0 + Z1) * 0.5), Vector3(0.3, 0.3, Z1 - Z0 + 0.3), "stone", Vector3.ZERO, false)
		_b(Vector3(X1 + 0.05, y, (Z0 + DOOR_Z.x) * 0.5 - 0.3), Vector3(0.3, 0.3, DOOR_Z.x - Z0 - 0.6), "stone", Vector3.ZERO, false)
		_b(Vector3(X1 + 0.05, y, (DOOR_Z.y + Z1) * 0.5 + 0.3), Vector3(0.3, 0.3, Z1 - DOOR_Z.y - 0.6), "stone", Vector3.ZERO, false)
	# arrow slits (dark, a hair proud of the wall: there's no seeing in)
	for i in 4:
		var x := lerpf(X0 + 2.6, X1 - 2.4, i / 3.0)
		_b(Vector3(x, 4.3, Z0 - 0.02), Vector3(0.22, 1.2, 0.06), "slit", Vector3.ZERO, false)
		_b(Vector3(x, 4.3, Z1 + 0.02), Vector3(0.22, 1.2, 0.06), "slit", Vector3.ZERO, false)
	for i in 3:
		var z := lerpf(Z0 + 2.8, Z1 - 2.4, i / 2.0)
		_b(Vector3(X0 - 0.02, 4.3, z), Vector3(0.06, 1.2, 0.22), "slit", Vector3.ZERO, false)
	_b(Vector3(X1 + 0.02, 4.3, Z0 + 2.4), Vector3(0.06, 1.2, 0.22), "slit", Vector3.ZERO, false)
	_b(Vector3(X1 + 0.02, 4.3, Z1 - 2.2), Vector3(0.06, 1.2, 0.22), "slit", Vector3.ZERO, false)
	# the rock it stands on: big lumps round the foot of the walls, at the water line (none in front of the crack)
	var per := []
	for i in 7:
		per.append(Vector3(lerpf(X0, X1, (i + 0.5) / 7.0), 0, Z0 - 0.9))
		per.append(Vector3(lerpf(X0, X1, (i + 0.5) / 7.0), 0, Z1 + 0.9))
	for i in 6:
		per.append(Vector3(X0 - 0.9, 0, lerpf(Z0, Z1, (i + 0.5) / 6.0)))
		var z := lerpf(Z0, Z1, (i + 0.5) / 6.0)
		if z < DOOR_Z.x - 1.6 or z > DOOR_Z.y + 1.6:
			per.append(Vector3(X1 + 0.9, 0, z))
	for p in per:
		var q: Vector3 = p
		_lump(Vector3(q.x, -1.2 + _rng.randf_range(-0.2, 0.5), q.z), Vector3(_rng.randf_range(2.4, 3.4), _rng.randf_range(2.4, 3.4), _rng.randf_range(2.0, 2.8)))
	# the step up out of the pond to the crack, and the two boulders that hide it
	var foot_x := X1 + 3.6
	var bed: float = valley.height(foot_x, (DOOR_Z.x + DOOR_Z.y) * 0.5)
	var rise := FLOOR_Y - bed
	var run := foot_x - X1
	var ang := -rad_to_deg(atan2(rise, run))   # down towards the pond (+x); turned the other way it was a 1.4 m wall at the foot (Pete, 5 Dec: "The entrance to the dragon cave is blocked")
	_b(Vector3((X1 + foot_x) * 0.5, (FLOOR_Y + bed) * 0.5 - 0.35, (DOOR_Z.x + DOOR_Z.y) * 0.5), Vector3(sqrt(run * run + rise * rise) + 0.4, 0.7, DOOR_Z.y - DOOR_Z.x + 0.6), "rock", Vector3(0, 0, ang))
	exit_out = Vector3(foot_x + 1.0, bed, (DOOR_Z.x + DOOR_Z.y) * 0.5)
	_lump(Vector3(X1 + 2.2, 0.2, DOOR_Z.x - 2.2), Vector3(2.6, 3.2, 2.4))
	_lump(Vector3(X1 + 2.6, 0.0, DOOR_Z.y + 2.4), Vector3(2.8, 3.0, 2.6))
	_entrance(foot_x, bed)

## (Pete, 5 Dec: "make the entrance to the cave more enticing to enter") a lit way in: a torch on a post either side of
## the crack, a warm gold glow from just inside it, and gold coins spilling out of the crack down the step (non-solid:
## the dragon's hoard leaking out, a hint at the goodies)
func _entrance(foot_x: float, bed: float) -> void:
	var mz := (DOOR_Z.x + DOOR_Z.y) * 0.5
	for z in [DOOR_Z.x - 0.55, DOOR_Z.y + 0.55]:
		var base := Vector3(X1 + 0.45, FLOOR_Y, z)
		_b(base + Vector3(0, 0.95, 0), Vector3(0.16, 1.9, 0.16), "wood", Vector3.ZERO, false)
		_b(base + Vector3(0, 1.95, 0), Vector3(0.3, 0.14, 0.3), "wood", Vector3.ZERO, false)   # the cup
		var fl := PrismMesh.new()
		fl.size = Vector3(0.24, 0.5, 0.24)
		var flame := _put(fl, base + Vector3(0, 2.25, 0), "flame", Vector3.ZERO, false, false, Vector3.ZERO)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 1.6
		l.omni_range = 6.0
		l.shadow_enabled = false
		add_child(l)
		l.position = base + Vector3(0.2, 2.4, 0)
		_torches.append([l, flame])
	# the glow from inside: warm gold, just in from the crack, so the way in shines from across the pond
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.32)
	glow.light_energy = 2.2
	glow.omni_range = 5.5
	glow.shadow_enabled = false
	add_child(glow)
	glow.position = Vector3(X1 - WALL - 0.8, FLOOR_Y + 1.0, mz)
	_torches.append([glow, null])
	# coins: thick on the crack's floor, thinning down the step towards the pond
	for i in 34:
		var t := pow(_rng.randf(), 1.6)   # most near the crack
		var x := lerpf(X1 - WALL - 0.6, foot_x - 0.2, t)
		var y := FLOOR_Y if x < X1 else lerpf(FLOOR_Y, bed, (x - X1) / (foot_x - X1))
		var z := mz + _rng.randf_range(-1.0, 1.0) * lerpf(0.9, 0.5, t)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.09
		cm.bottom_radius = 0.09
		cm.height = 0.025
		cm.radial_segments = 10
		var coin := _put(cm, Vector3(x, y + 0.02, z), "gold", Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-20, 20)), false, x < X1 - WALL, Vector3.ZERO)
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## the round tower at the north-west corner: up past the roof to a crenellated top with a flag (no way up: it's the
## landmark you see from everywhere)
func _tower() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = TOWER_R
	cm.bottom_radius = TOWER_R + 0.25
	cm.height = TOWER_TOP - BASE_Y
	cm.radial_segments = 14
	cm.rings = 1
	_put(cm, Vector3(TOWER.x, (TOWER_TOP + BASE_Y) * 0.5, TOWER.z), "stone", Vector3.ZERO, true, false, Vector3.ZERO)
	var band := CylinderMesh.new()
	band.top_radius = TOWER_R + 0.18
	band.bottom_radius = TOWER_R + 0.18
	band.height = 0.35
	band.radial_segments = 14
	_put(band, Vector3(TOWER.x, ROOF_Y + 2.2, TOWER.z), "stone", Vector3.ZERO, false, false, Vector3.ZERO)
	var cap := CylinderMesh.new()
	cap.top_radius = TOWER_R + 0.3
	cap.bottom_radius = TOWER_R + 0.3
	cap.height = 0.5
	cap.radial_segments = 14
	_put(cap, Vector3(TOWER.x, TOWER_TOP + 0.1, TOWER.z), "stone", Vector3.ZERO, false, false, Vector3.ZERO)
	for i in 10:
		if i % 2 == 1:
			continue
		var a := TAU * i / 10.0
		_b(Vector3(TOWER.x + sin(a) * (TOWER_R + 0.1), TOWER_TOP + 0.85, TOWER.z + cos(a) * (TOWER_R + 0.1)), Vector3(1.2, 1.0, 0.55), "stone", Vector3(0, rad_to_deg(a), 0), false)
	for i in 3:
		var a := TAU * (i + 0.3) / 3.0
		_b(Vector3(TOWER.x + sin(a) * (TOWER_R + 0.02), 9.0, TOWER.z + cos(a) * (TOWER_R + 0.02)), Vector3(0.24, 1.2, 0.06), "slit", Vector3(0, rad_to_deg(a), 0), false)
	_b(Vector3(TOWER.x, TOWER_TOP + 2.4, TOWER.z), Vector3(0.12, 4.2, 0.12), "wood", Vector3.ZERO, false)
	# the flag ripples in the wind (Pete, 8 Dec; level/wind.gd), flying off the pole where the flat box stood
	var flag := Wind.flag(Vector2(1.8, 1.0), (_mats.flag as StandardMaterial3D).albedo_color)
	add_child(flag)
	flag.position = Vector3(TOWER.x + 0.95, TOWER_TOP + 3.9, TOWER.z)
	flag.rotation_degrees = Vector3(0, 12, 0)

## the roof's deck, its rim of rocks with gaps, and a few in the middle
func _roof() -> void:
	_b(Vector3((X0 + X1) * 0.5, (CEIL_Y + ROOF_Y) * 0.5, (Z0 + Z1) * 0.5), Vector3(X1 - X0, ROOF_Y - CEIL_Y, Z1 - Z0), "stone")
	var pts := []
	var n := 20
	for i in n:
		var t := float(i) / n
		var per := 2.0 * ((X1 - X0) + (Z1 - Z0))
		var d := t * per
		var p := Vector2.ZERO
		var w := X1 - X0
		var dz := Z1 - Z0
		if d < w:
			p = Vector2(X0 + d, Z0)
		elif d < w + dz:
			p = Vector2(X1, Z0 + d - w)
		elif d < 2.0 * w + dz:
			p = Vector2(X1 - (d - w - dz), Z1)
		else:
			p = Vector2(X0, Z1 - (d - 2.0 * w - dz))
		pts.append(p)
	for i in n:
		var p: Vector2 = pts[i]
		if i % 5 == 2:
			gaps.append(Vector3(p.x, ROOF_Y, p.y))
			continue   # a gap to jump down into the pond
		if Vector2(p.x - TOWER.x, p.y - TOWER.z).length() < TOWER_R + 1.2:
			continue
		var c := Vector2((X0 + X1) * 0.5, (Z0 + Z1) * 0.5)
		var inn := (c - p).normalized() * 0.55
		_lump(Vector3(p.x + inn.x, ROOF_Y + 0.55, p.y + inn.y), Vector3(_rng.randf_range(1.7, 2.3), _rng.randf_range(1.25, 1.6), _rng.randf_range(1.2, 1.5)))
	for p in [Vector2(6.4, 10.6), Vector2(10.4, 7.2)]:
		_lump(Vector3(p.x, ROOF_Y + 0.5, p.y), Vector3(1.6, 1.3, 1.3))
	landings = [Vector3(5.2, ROOF_Y, 9.6), Vector3(8.2, ROOF_Y, 6.6), Vector3(8.8, ROOF_Y, 10.8)]   # (valley_dressing.gd PADS)

## (Pete, 10 Dec: "make at 1 jump up to be able to get on top of the castle with the dragon in, using the same type of
## rock that's already there") the way up on foot: five rocks climbing the south wall from the pond to the gap in the
## roof's rim there, each one jump above the last (a jump clears 2.0 m; the steps are 1.15 to 1.4 m): two boulders
## out in the water, then three piled against the wall. The same rock as the roof's rim and the boulders at the crack.
## Each is solid as one upright box from under the pond's bed to its flat top (nothing turned to wedge into: the
## cave's lesson of 9 Dec) and drawn as a flat-topped slab on a pile of lumps. It draws its own random numbers, so the
## rest of the Fort is rock for rock as it was.
## (11 Dec, Pete: bots climb them too) each top is 2.2 m across and each rock stands 2.1 m on from the last, so every
## top keeps a patch of the bots' map (their body's half metre in from each edge and from the taller rock beside it;
## at 1.9 m the fourth's was a sliver) and the map's own ledge links (collection_game._ledge_links) join pond, rocks
## and roof. The third rock wraps the keep's south-east buttress, which stood on half its top where it was first put
## (no map on it at all, so the bots' way up stopped there): it runs from the wall out past the buttress's face, the
## two lower rocks stepping on out into the pond from it.
const CLIMB := [   # each step: [x, z, its top's height, how wide (x), how deep (z)]
	[14.35, 21.0, -0.15, 2.3, 2.2], [14.7, 18.8, 1.25, 2.2, 2.2], [13.6, 16.15, 2.65, 2.2, 3.1],
	[11.4, 15.7, 4.0, 2.2, 2.2], [9.3, 15.7, 5.25, 2.2, 2.2]]
var climb: Array[Vector3] = []      # the middle of each step's top, from the water up (the checks)

func _climb() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 10122026
	var was := squared
	for c in CLIMB:
		var x := float(c[0])
		var z := float(c[1])
		var top := float(c[2])
		var w := float(c[3])
		var d := float(c[4])
		var bed: float = minf(valley.height(x, z), top - 1.2) - 0.4
		_solid(Vector3(x, (top + bed) * 0.5, z), Vector3(w, top - bed, d))
		var cap := 1.0
		_b(Vector3(x, top - cap * 0.5, z), Vector3(w + 0.06, cap, d + 0.06), "rock", Vector3(0, rng.randf_range(-9, 9), 0), false)
		var y := top - cap * 0.55
		while y > bed + 0.3:
			var h := rng.randf_range(1.8, 2.4)
			var s := Vector3(w * rng.randf_range(1.0, 1.12), h, d * rng.randf_range(1.0, 1.12))
			_b(Vector3(x + rng.randf_range(-0.1, 0.1), y - h * 0.5, z + rng.randf_range(-0.05, 0.12)), s, "rock",
				Vector3(rng.randf_range(-5, 5), rng.randf_range(-24, 24), rng.randf_range(-5, 5)), false)
			if y - h * 0.5 > valley.WATER_Y - 0.6:   # a smaller lump through its side, where it shows
				var side := Vector3(rng.randf_range(-0.45, 0.45) * w, 0, rng.randf_range(0.15, 0.5) * d)
				_b(Vector3(x, y - h * 0.6, z) + side, s * Vector3(rng.randf_range(0.5, 0.7), rng.randf_range(0.55, 0.75), rng.randf_range(0.5, 0.7)),
					"rock", Vector3(rng.randf_range(-12, 12), rng.randf() * 360.0, rng.randf_range(-12, 12)), false)
			y -= h * 0.8
		climb.append(Vector3(x, top, z))
	squared = was   # (that count is the cave's wall rocks)

## (valley.gd, for the bots: Pete, 11 Dec) the climb as links, one jump each: from the pond's bed south of the first
## rock, top to top, and from the last onto the roof inside the gap
func step_links() -> Array:
	var out: Array = []
	if climb.is_empty():
		return out
	var c0 := climb[0]
	var d0 := float(CLIMB[0][4]) * 0.5 + 0.9
	var last := Vector3(c0.x, valley.height(c0.x, c0.z + d0), c0.z + d0)
	for c in climb:
		out.append([last, c, 0.5])
		last = c
	out.append([last, Vector3(last.x, ROOF_Y, Z1 - 1.1), 0.5])
	return out

## (valley.gd, after the dressing) the bots' way down off the roof: from each pad's landing, out through the nearest
## gap in the rocks and into the pond below
func bot_ways(dressing: Node) -> void:
	var c := Vector3((X0 + X1) * 0.5, ROOF_Y, (Z0 + Z1) * 0.5)
	for l in landings:
		var best := Vector3.INF
		for g in gaps:
			if best == Vector3.INF or g.distance_to(l) < best.distance_to(l):
				best = g
		if best == Vector3.INF:
			continue
		var out := Vector3(best.x - c.x, 0, best.z - c.z)
		out = Vector3(signf(out.x) if absf(best.x - X0) < 0.1 or absf(best.x - X1) < 0.1 else 0.0, 0, signf(out.z) if absf(best.z - Z0) < 0.1 or absf(best.z - Z1) < 0.1 else 0.0).normalized()
		var t := best + out * 1.2
		var b := best + out * 4.5
		b.y = valley.height(b.x, b.z)
		dressing.warps.append({"a": [l.x, l.y, l.z], "b": [b.x, b.y, b.z], "t": [t.x, t.z], "c": 2.0})

## the cave inside: a dark floor, walls and ceiling of rock, the dragon's shelf, the dais, two pillars, stalactites,
## crystals and the dragon's little hoard
func _cave() -> void:
	var ix0 := X0 + WALL
	var ix1 := X1 - WALL
	var iz0 := Z0 + WALL
	var iz1 := Z1 - WALL
	var cx := (ix0 + ix1) * 0.5
	var cz := (iz0 + iz1) * 0.5
	_b(Vector3(cx, FLOOR_Y - 1.5, cz), Vector3(ix1 - ix0, 3.0, iz1 - iz0), "cave_floor", Vector3.ZERO, true, true)
	# lining: the inside faces of the walls and the ceiling in dark rock (the stone outside never shows in here)
	var hh := CEIL_Y - FLOOR_Y
	_b(Vector3(cx, FLOOR_Y + hh * 0.5, iz0 + 0.15), Vector3(ix1 - ix0, hh, 0.3), "cave", Vector3.ZERO, false, true)
	_b(Vector3(cx, FLOOR_Y + hh * 0.5, iz1 - 0.15), Vector3(ix1 - ix0, hh, 0.3), "cave", Vector3.ZERO, false, true)
	_b(Vector3(ix0 + 0.15, FLOOR_Y + hh * 0.5, cz), Vector3(0.3, hh, iz1 - iz0), "cave", Vector3.ZERO, false, true)
	_b(Vector3(ix1 - 0.15, FLOOR_Y + hh * 0.5, (iz0 + DOOR_Z.x) * 0.5), Vector3(0.3, hh, DOOR_Z.x - iz0), "cave", Vector3.ZERO, false, true)
	_b(Vector3(ix1 - 0.15, FLOOR_Y + hh * 0.5, (DOOR_Z.y + iz1) * 0.5), Vector3(0.3, hh, iz1 - DOOR_Z.y), "cave", Vector3.ZERO, false, true)
	_b(Vector3(ix1 - 0.15, (FLOOR_Y + DOOR_H + CEIL_Y) * 0.5, (DOOR_Z.x + DOOR_Z.y) * 0.5), Vector3(0.3, CEIL_Y - FLOOR_Y - DOOR_H, DOOR_Z.y - DOOR_Z.x), "cave", Vector3.ZERO, false, true)
	_b(Vector3(cx, CEIL_Y - 0.15, cz), Vector3(ix1 - ix0, 0.3, iz1 - iz0), "cave", Vector3.ZERO, false, true)
	# the tower's corner, filled with rock
	_lump(Vector3(ix0 + 1.1, FLOOR_Y + 2.0, iz0 + 1.1), Vector3(2.4, 4.2, 2.4), "cave", true, true)
	# lumps along the foot of the walls and the corners, so it reads as a cave, not a room
	for i in 6:
		var x := lerpf(ix0 + 3.0, ix1 - 0.8, i / 5.0)
		for z in [iz0 + 0.5, iz1 - 0.5]:
			var sz := Vector3(_rng.randf_range(1.2, 1.8), _rng.randf_range(1.0, 2.2), 1.0)
			# (9 Dec) one against a pillar leaves a crevice on its top, narrower than a body, between the pillar and the
			# wall, where a body wedged (seen under Jolt): its solid there runs up to the ceiling, so there's no top
			var by_pillar := false
			for pp in PILLARS:
				if Vector2(x - pp.x, z - pp.y).length() < sz.x * 0.5 + 1.2:
					by_pillar = true
			_lump(Vector3(x, FLOOR_Y + 0.5, z), sz, "cave", not by_pillar, true, true)
			if by_pillar:
				_solid(Vector3(x, (FLOOR_Y + CEIL_Y) * 0.5, z), Vector3(sz.x * 0.85, CEIL_Y - FLOOR_Y, sz.z * 0.85))
	for z in [iz0 + 1.6, iz1 - 1.0]:
		_lump(Vector3(ix1 - 0.6, FLOOR_Y + 0.6, z), Vector3(1.0, 1.6, 1.4), "cave", true, true, true)
	# the dragon's shelf at the back (west), with its hoard
	_lump(Vector3(LAIR.x, (FLOOR_Y + LAIR.y) * 0.5 - 0.3, LAIR.z), Vector3(3.0, LAIR.y - FLOOR_Y + 0.6, 6.2), "cave_floor", true, true)
	for k in 9:
		var g := SphereMesh.new()
		g.radius = _rng.randf_range(0.25, 0.45)
		g.height = g.radius * 0.9
		g.radial_segments = 10
		g.rings = 4
		var mi := _put(g, Vector3(LAIR.x + _rng.randf_range(-0.9, 0.6), LAIR.y + 0.08, LAIR.z + 2.4 + _rng.randf_range(-0.5, 0.5)), "gold", Vector3.ZERO, false, true, Vector3.ZERO)
		mi.layers = CAVE_LAYER
	# the dais in the middle, where the goodies turn up
	var dais := CylinderMesh.new()
	dais.top_radius = 1.4
	dais.bottom_radius = 1.55
	dais.height = 0.4
	dais.radial_segments = 10
	_put(dais, Vector3(DAIS.x, FLOOR_Y + 0.2, DAIS.z), "cave_floor", Vector3.ZERO, true, true, Vector3.ZERO)
	# two pillars to hide behind
	for p in PILLARS:
		pillars.append(p)
		var pm := CylinderMesh.new()
		pm.top_radius = 0.75
		pm.bottom_radius = 0.95
		pm.height = CEIL_Y - FLOOR_Y
		pm.radial_segments = 9
		_put(pm, Vector3(p.x, (FLOOR_Y + CEIL_Y) * 0.5, p.y), "cave", Vector3(0, _rng.randf() * 90.0, 0), true, true, Vector3.ZERO)
	# stalactites
	for i in 14:
		var st := CylinderMesh.new()
		st.top_radius = _rng.randf_range(0.18, 0.4)
		st.bottom_radius = 0.0
		st.height = _rng.randf_range(0.5, 1.4)
		st.radial_segments = 6
		st.rings = 1
		var p := Vector3(_rng.randf_range(ix0 + 1.0, ix1 - 1.0), CEIL_Y - 0.3 - st.height * 0.5, _rng.randf_range(iz0 + 1.0, iz1 - 1.0))
		if Vector2(p.x - DAIS.x, p.z - DAIS.z).length() < 1.2:
			continue
		_put(st, p, "cave", Vector3.ZERO, false, true, Vector3.ZERO)
	# crystals, each with a dim light: just enough to see the shape of the place
	for c in [Vector3(ix1 - 0.7, FLOOR_Y, iz0 + 0.8), Vector3(ix1 - 0.8, FLOOR_Y, iz1 - 0.7), Vector3(7.2, FLOOR_Y, iz1 - 0.5), Vector3(7.6, FLOOR_Y, iz0 + 0.5)]:
		var q: Vector3 = c
		for k in 4:
			var pr := PrismMesh.new()
			pr.size = Vector3(0.22, _rng.randf_range(0.5, 1.0), 0.22)
			var mi := _put(pr, q + Vector3(_rng.randf_range(-0.3, 0.3), pr.size.y * 0.45, _rng.randf_range(-0.3, 0.3)), "crystal", Vector3(_rng.randf_range(-25, 25), _rng.randf() * 180.0, _rng.randf_range(-25, 25)), false, true, Vector3.ZERO)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.light_color = Color(0.45, 0.95, 0.85)
		l.light_energy = 0.7
		l.omni_range = 5.0
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		add_child(l)
		l.position = q + Vector3(0, 0.8, 0)

## (frame rate) the little pieces stop drawing far off
func _trim() -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var sz: Vector3 = gi.get_aabb().size
		if maxf(sz.x, maxf(sz.y, sz.z)) < 1.0:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gi.visibility_range_end = 60.0

# ---------------------------------------------------------------- the cave in play

func in_cave(p: Vector3) -> bool:
	return cave_box.has_point(p + Vector3.UP * 0.5)

## (the match, every tick) the cave's rolls, its dragon, the goodies left in it
func tick(dt: float, fighters: Array, game: Node) -> void:
	_game = game
	if not _started:
		_started = true
		roll(game)
	var inside: Array = []
	for f in fighters:
		if f.alive and in_cave(f.global_position):
			inside.append(f)
	_roll_t -= dt
	if _roll_t <= 0.0 and inside.is_empty() and not dragon.busy():
		roll(game)
	dragon.tick(dt, inside, fighters, game)
	for i in range(goodies.size() - 1, -1, -1):
		if not is_instance_valid(goodies[i]) or not goodies[i].active:
			goodies.remove_at(i)
	if state == "goodies" and goodies.is_empty():
		state = "empty"
	# the entrance's torches and glow flicker
	_flick_t += dt
	for k in _torches.size():
		var tl: Array = _torches[k]
		var f := 0.82 + 0.1 * sin(_flick_t * 9.0 + k * 2.1) + 0.08 * sin(_flick_t * 23.0 + k)
		(tl[0] as OmniLight3D).light_energy = (2.2 if tl[1] == null else 1.6) * f
		if tl[1] != null:
			(tl[1] as Node3D).scale = Vector3(1.0, 0.8 + 0.3 * f, 1.0)
	# the cave fills with smoke while it fires and slowly clears after
	if String(dragon.phase) == "fire":
		smoke = minf(BLAST_SMOKE, smoke + BLAST_SMOKE * dt * 0.8)
	else:
		smoke *= exp(-dt / 8.0)
	if _fog:
		(_fog.material as ShaderMaterial).set_shader_parameter("boost", smoke)
	# the dragon's smoke drifts out of the crack now and then while it sleeps
	if not dragon.busy():
		_smoke_t -= dt
		if _smoke_t <= 0.0:
			_smoke_t = _rng.randf_range(2.5, 4.5)
			dragon.smoke_puff(Vector3(X1 + 0.3, FLOOR_Y + DOOR_H - 0.3, (DOOR_Z.x + DOOR_Z.y) * 0.5), Vector3(1.2, 0.8, 0), self)

## (12 Dec) a new match in the same world (valley.gd reset_match, also at every countdown): the cave empty, rolled
## afresh at the next tick, the dragon asleep
var _game: Node = null   # the match, from the last tick
func reset_match() -> void:
	if _game:
		clear_goodies(_game)
	goodies.clear()
	state = "empty"
	_started = false
	_roll_t = 0.0
	smoke = 0.0
	_smoke_t = 2.0
	if _fog:
		(_fog.material as ShaderMaterial).set_shader_parameter("boost", 0.0)
	dragon.set_present(true)

## a new roll for the cave: what was there goes, then goodies or nothing (or `force`: the checks)
func roll(game: Node, force := "") -> void:
	_roll_t = ROLL_T
	clear_goodies(game)
	var what := force if force != "" else ("goodies" if _rng.randf() < GOODIES_CHANCE else "empty")
	if force == "" and game.get("hide_seek") != null:   # (Hide & Seek: no guns, gadgets or stars out)
		what = "empty"
	state = what
	rolls[what] = int(rolls.get(what, 0)) + 1
	if what == "goodies":
		_goodies(game, force != "")

func _goodies(game: Node, with_star: bool) -> void:
	var gun := String(CAVE_GUNS[_rng.randi() % CAVE_GUNS.size()])
	var splat: bool = game.get("splat") != null   # (Splat Snipers: a sniper, and no star, DESIGN §13)
	if splat:
		gun = Weapons.random_sniper()
		with_star = false
	var no_star: bool = splat or game.get("race") != null   # (Kill Race: no stars either)
	if no_star:
		with_star = false
	var gad := "mine" if _rng.randf() < 0.5 else "stun"
	var spots := [Vector3(DAIS.x - 2.3, FLOOR_Y, DAIS.z + 1.4), Vector3(DAIS.x + 1.6, FLOOR_Y, DAIS.z - 2.0)]
	for k in 2:
		var p := Pickup.new()
		p.game = game
		p.kind = "gun" if k == 0 else gad
		p.temporary = true
		p.crated = true
		if k == 0:
			p.skin = WeaponModel.SKINS.pick_random()
			p.ammo = Weapons.full(gun)
		game.add_child(p)
		game.pickups.append(p)
		p.show_at(spots[k], gun if k == 0 else "")
		p.life = 1.0e9
		goodies.append(p)
	if with_star or (not no_star and _rng.randf() < STAR_CHANCE):
		var s := Star.new()
		s.bonus = true
		game.add_child(s)
		s.move_to(Vector3(DAIS.x, FLOOR_Y + 0.4, DAIS.z))
		game.bonus.append(s)
		goodies.append(s)

func clear_goodies(game: Node) -> void:
	for g in goodies:
		if not is_instance_valid(g):
			continue
		if g in game.bonus:
			game.bonus.erase(g)
			g.queue_free()
		elif g.has_method("_remove") and g.active:
			g._remove()
	goodies.clear()

## (bot_brain.gd) where a bot runs to while the dragon is up (else Vector3.INF): in the cave, behind the nearer pillar
## from it; out in front of the crack, off to the side, behind a boulder
func escape_for(f: Node) -> Vector3:
	if not dragon.awake:
		return Vector3.INF
	var p: Vector3 = f.global_position
	var dz := (DOOR_Z.x + DOOR_Z.y) * 0.5
	if in_cave(p):
		var d := Vector2(dragon.global_position.x, dragon.global_position.z)
		var best := Vector2.INF
		for pl in pillars:
			if best == Vector2.INF or pl.distance_to(Vector2(p.x, p.z)) < best.distance_to(Vector2(p.x, p.z)):
				best = pl
		var hide := best + (best - d).normalized() * 1.7
		return Vector3(hide.x, FLOOR_Y, hide.y)
	if p.x > X1 - 0.5 and p.x < X1 + Dragon.JET_LEN + 1.0 and absf(p.z - dz) < 2.6 and p.y < FLOOR_Y + 3.0:
		var side := 4.6 if p.z > dz else -4.6
		return Vector3(X1 + 5.0, valley.height(X1 + 5.0, dz + side), dz + side)
	return Vector3.INF
