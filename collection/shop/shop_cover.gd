extends RefCounted
## The rainbow cone over each shop (Pete, 4 Dec: "Add a rainbow coned shaped cover of the shop which partly (not fully)
## protects so you can't be sniped whilst depositing but people can still enter to attack you and throw throwables
## in"). A tall fabric cone, ten panels running round the rainbow, centred over where you stand to cash in. The panels
## are solid (bullets, sight and bodies stop at them); the way in is a doorway in the front panel and the gaps either
## side of the kiosk at the back (the kiosk closes the middle of the back, so the cone fits against the roof's parapet
## and the hedges). Built before the navigation bake, so bots walk in through the openings.

const PANELS := 8         # (10 made the doorway too narrow for the bots' paths)
const R := 3.4            # base radius
const H := 7.0            # apex height (the kiosk is 4.35 tall: it stands through the back)
const CENTRE := 1.2       # how far in front of the kiosk the cone's middle is (you stand at 1.7)
const DOOR_H := 2.4       # the front doorway's height
const BACK := 118.0       # degrees: panels further round than this from the front are left out (the kiosk side)
const THICK := 0.08
const SLICES := 6         # strips per panel in the look
# red, orange, yellow, green, blue, indigo, violet, as dyed canvas rather than pure colours
const RAINBOW := [Color(0.80, 0.22, 0.20), Color(0.88, 0.50, 0.18), Color(0.92, 0.78, 0.25), Color(0.30, 0.66, 0.32),
	Color(0.22, 0.48, 0.80), Color(0.32, 0.28, 0.66), Color(0.58, 0.32, 0.66)]

static func add_all(level: Node3D) -> Array:
	var made: Array = []
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.82
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for sp in level.shop_spots:
		var root := Node3D.new()
		root.name = "ShopCover"
		level.add_child(root)
		var face: Vector3 = sp.face
		root.global_position = sp.pos + face * CENTRE
		root.rotation.y = atan2(face.x, face.z)
		_build(root, mat)
		made.append(root)
	return made

## t from 0 to 1 along RAINBOW (red to violet)
static func _rainbow(t: float) -> Color:
	var x := clampf(t, 0.0, 1.0) * (RAINBOW.size() - 1)
	var i := mini(int(x), RAINBOW.size() - 2)
	return (RAINBOW[i] as Color).lerp(RAINBOW[i + 1], x - i)

## the base ring point at angle a (0 = the front, where you come in), at height y up the cone
static func _ring(a: float, y: float) -> Vector3:
	var r := R * (1.0 - y / H)
	return Vector3(sin(a) * r, y, cos(a) * r)

static func _build(root: Node3D, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = "Cone"
	root.add_child(body)
	var step := TAU / PANELS
	var apex := Vector3(0, H, 0)
	# the panels left in, from the back left round the front to the back right: one rainbow across them
	var mids: Array = []
	for i in PANELS:
		var deg := wrapf(i * 360.0 / PANELS, -180.0, 180.0)
		if absf(deg) <= BACK:
			mids.append(deg)
	mids.sort()
	for k in mids.size():
		var mid := deg_to_rad(float(mids[k]))
		var a0 := mid - step * 0.5
		var a1 := mid + step * 0.5
		var col: Color = _rainbow(float(k) / maxf(1.0, mids.size() - 1.0))
		var door := absf(float(mids[k])) < 1.0   # the front panel: open below DOOR_H (2.6 m wide at the floor)
		var y0 := DOOR_H if door else 0.0
		var p0 := _ring(a0, y0)
		var p1 := _ring(a1, y0)
		var n := (p1 - p0).cross(apex - p0).normalized()
		if n.dot(Vector3(sin(mid), 0, cos(mid))) < 0.0:
			n = -n
		_collider(body, p0, apex, apex, p1, n)
		# the look: the panel in SLICES thin strips with round normals, so it reads as a cone, not a pyramid (its
		# collider stays one flat slab, up to a quarter metre inside the curve at the foot, less higher up)
		for j in SLICES:
			var b0 := lerpf(a0, a1, float(j) / SLICES)
			var b1 := lerpf(a0, a1, float(j + 1) / SLICES)
			for v in [[_ring(b0, y0), b0], [apex, (b0 + b1) * 0.5], [_ring(b1, y0), b1]]:
				var a: float = v[1]
				st.set_color(col)
				st.set_normal(Vector3(sin(a) * H, R, cos(a) * H).normalized())
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = st.commit()
	mi.material_override = mat
	root.add_child(mi)
	# a small gold finial at the top
	var fin := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	fin.mesh = sm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.9, 0.72, 0.3)
	gold.metallic = 1.0
	gold.roughness = 0.3
	fin.material_override = gold
	fin.position = apex + Vector3.UP * 0.1
	root.add_child(fin)

## a thin solid slab through four corners (two may be the same point), THICK deep, inwards from the outside face
static func _collider(body: StaticBody3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var pts := PackedVector3Array()
	for p in [a, b, c, d]:
		pts.append(p)
		pts.append(p - n * THICK)
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
