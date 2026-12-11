extends Node3D
const RockLook := preload("res://level/rock_look.gd")
const Materials := preload("res://level/materials.gd")
## The Valley's two perches (Pete, 11 Dec: "Add a couple of high rope ladders where you can climb up the rock walls at
## the end and either perch to shoot or find 2 stars in collection"): a buttress of the cliffs' own rock standing up
## each end wall, the east one towards the south and the west one towards the north, its flat top the perch, with a
## rope ladder hanging down its face from the lip to the grass. Up there you see half the valley; a star that lands on
## one always comes as a pair (twin_spots). The rock is solid from the grass to the top as one upright box: the game's
## ladders hold you against the face behind them (a ladder hanging free under a ledge was tried first: you ran on
## under it), and nothing is turned to wedge into.
## The ladders are the game's own (fighter.gd: walk into one and you climb, 2 m/s; a jump pushes you off), listed for
## the bots as the Mansion's were (links(): level.layout.ladders, collection_game.gd's ladder links and bot_brain's
## climbing). White rungs on pale rope (DESIGN.md §10: white ladders).

const WALL := 79.0      # the end walls' faces (valley.gd _edge_wall)
const DEPTH := 3.0      # the ledge, out from the wall
const WIDTH := 4.0      # and along it
const RISE := 9.5       # its top above the grass at the ladder's foot
const BACK := 4.0       # how far the rock runs on into the cliff behind the wall, so it grows out of it
const TINT := Color(0.7, 0.68, 0.64)   # the cliffs' grey beside it (the Fort's rock is paler)
const RUNG_GAP := 0.4
const RUNG_W := 0.74
const AT := [[1.0, 40.5], [-1.0, -31.0]]   # each: the end (east 1, west -1), z

var valley: Node3D
var perches: Array = []            # {at (the star's spot), top, foot (the grass under the ladder), out, box (the climb)}
var twin_spots: Array[Vector3] = []
var rungs := 0

func build(v: Node3D) -> void:
	valley = v
	name = "Perches"
	var rng := RandomNumberGenerator.new()
	rng.seed = 11122026
	# the cliffs' rock: the look's own rock drawing under the rock look, grass on the flat tops as the zip rocks have
	var base := Materials.kit("rock").duplicate() as StandardMaterial3D
	for mi in v._look_root.find_children("rock_*", "MeshInstance3D", true, false):
		var m: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture:
			base = (m as StandardMaterial3D).duplicate()
			base.vertex_color_use_as_albedo = false
			base.albedo_color = TINT
			base.uv1_triplanar = true
			base.uv1_world_triplanar = true
			base.uv1_scale = Vector3.ONE / 9.0
			break
	var rock: Material = RockLook.make(base, true)
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.9, 0.86, 0.76)
	rope.roughness = 0.9
	var white: Material = Materials.kit("paint")
	var iron: Material = Materials.kit("metal")
	for a in AT:
		var sx := float(a[0])
		var z := float(a[1])
		var out := Vector3(-sx, 0, 0)            # from the wall, out over the valley
		var lip := sx * (WALL - DEPTH)           # the ledge's front edge
		var lx := lip + out.x * 0.12             # the ladder hangs just clear of it
		var foot_y: float = v.height(lx, z)
		var top := snappedf(foot_y + RISE, 0.05)
		# the buttress: one upright box from under the grass to the top (to climb against, to stand on, and for the bots'
		# map), from its lip to behind the wall; drawn as a flat-topped slab on a pile of lumps, their faces a little
		# back from the lip so the ladder hangs clear
		var bed: float = minf(foot_y, v.height(sx * WALL, z)) - 1.0
		var mid := (lip + sx * (WALL + BACK)) * 0.5
		_solid(Vector3(mid, (top + bed) * 0.5, z), Vector3(DEPTH + BACK, top - bed, WIDTH))
		var cap := 1.0
		_box(Vector3(mid, top - cap * 0.5, z), Vector3(DEPTH + BACK + 0.04, cap, WIDTH + 0.1), rock, Vector3(0, rng.randf_range(-1.5, 1.5), 0))
		var y := top - cap * 0.6
		while y > bed + 0.4:
			var h := rng.randf_range(2.2, 3.0)
			var front := rng.randf_range(0.1, 0.28)     # its face, in from the lip
			var s := Vector3(DEPTH + BACK - front, h, WIDTH * rng.randf_range(1.0, 1.12))
			_box(Vector3(lip + sx * (front + s.x * 0.5), y - h * 0.5, z + rng.randf_range(-0.15, 0.15)), s, rock,
				Vector3(rng.randf_range(-2, 2), rng.randf_range(-2.5, 2.5), rng.randf_range(-4, 4)))
			# and a smaller lump through each side, where it shows
			for sd: float in [-1.0, 1.0]:
				var q := s * Vector3(rng.randf_range(0.45, 0.7), rng.randf_range(0.5, 0.75), rng.randf_range(0.3, 0.45))
				_box(Vector3(lip + sx * (front + 0.5 + q.x * 0.5 + rng.randf_range(0.0, 1.2)), y - h * 0.55, z + sd * (WIDTH * 0.5 + q.z * 0.1)), q, rock,
					Vector3(rng.randf_range(-10, 10), rng.randf_range(-20, 20), rng.randf_range(-10, 10)))
			y -= h * 0.8
		# the rope ladder: two ropes over the lip to iron rings in the rock, white rungs down to the grass
		var box := AABB(Vector3(lx - 0.15, foot_y - 0.1, z - 0.45), Vector3(0.3, top - foot_y + 0.1, 0.9))
		for side: float in [-1.0, 1.0]:
			var rz := z + side * RUNG_W * 0.45
			_rod(Vector3(lx, foot_y + 0.12, rz), Vector3(lx, top + 0.03, rz), 0.022, rope)
			var ring := Vector3(lip + sx * 0.55, top + 0.04, rz)
			_rod(Vector3(lx, top + 0.03, rz), ring, 0.022, rope)
			var tm := TorusMesh.new()
			tm.inner_radius = 0.05
			tm.outer_radius = 0.085
			tm.rings = 12
			tm.ring_segments = 6
			_put(tm, ring + Vector3(0, 0.03, 0), iron, Vector3(0, 0, 90))
		var ry := foot_y + 0.35
		while ry < top - 0.1:
			_rod(Vector3(lx, ry, z - RUNG_W * 0.5), Vector3(lx, ry, z + RUNG_W * 0.5), 0.028, white)
			rungs += 1
			ry += RUNG_GAP
		v.level.ladders.append(box)
		v.level.ladder_normals.append(out)
		var spot := Vector3(lip + sx * (DEPTH * 0.55), top, z)
		v.top_spots.append(spot)
		twin_spots.append(spot)
		perches.append({"at": spot, "top": top, "foot": Vector3(lx, foot_y, z), "out": out, "box": box})

## for the bots (level.layout.ladders): each climb as the Mansion's layout lists one, nx/nz pointing in at the wall
func links() -> Array:
	var out: Array = []
	for p in perches:
		var b: AABB = p.box
		out.append({"b": [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z], "nx": -(p.out as Vector3).x, "nz": 0.0})
	return out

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

func _box(at: Vector3, size: Vector3, mat: Material, rot: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	_put(bm, at, mat, rot)

func _put(m: Mesh, at: Vector3, mat: Material, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	mi.position = at
	mi.rotation_degrees = rot
	return mi

## a round rod from a to b
func _rod(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = 6
	cm.rings = 1
	var mi := _put(cm, (a + b) * 0.5, mat, Vector3.ZERO)
	var d := (b - a).normalized()
	if absf(d.y) < 0.999:
		mi.basis = Basis(Quaternion(Vector3.UP, d))
