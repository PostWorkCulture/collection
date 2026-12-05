extends RefCounted
## The closed shop spots as outlines you walk through (Pete, 5 Dec: "The outline message related to shops that are
## placeholders and not currently active - the places where shops can possibly appear"; earlier "wanting just an
## outline you can walk through instead"). Only the open shop is the solid kiosk; the other three spots show the
## kiosk's box as rainbow tubes along its twelve edges (the cone's colours, red at the floor to violet at the top),
## and their colliders are off, so players, bots, shots and throws go through. Asked, Pete chose this knowing it
## shows from afar which shop is open (until then all four looked the same and you went to look).

const ShopCover := preload("res://shop/shop_cover.gd")
const TUBE := 0.04       # the outline's thickness (radius)
const LOOK := """shader_type spatial;
render_mode cull_disabled;
// the outline's rainbow tubes (vertex colours, sRGB), softly lit
void fragment() {
	vec3 c = COLOR.rgb;
	vec3 lin = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ALBEDO = lin;
	ROUGHNESS = 0.45;
	EMISSION = lin * 0.5;
}"""

## one outline per shop spot, under the level, hidden; call show_open() after
static func add_all(level: Node3D, size: Vector3) -> Array:
	var made: Array = []
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = LOOK
	mat.shader = sh
	var mesh := _box_mesh(size)
	for sp in level.shop_spots:
		var mi := MeshInstance3D.new()
		mi.name = "ShopOutline"
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add_child(mi)
		var face: Vector3 = sp.face
		mi.global_position = sp.pos
		mi.rotation.y = atan2(face.x, face.z)
		mi.visible = false
		made.append(mi)
	return made

## shop i is the solid kiosk with its collider; the others are outlines with theirs off. Anyone standing where the
## kiosk comes back is put in front of it.
static func show_open(level: Node3D, outlines: Array, i: int, fighters: Array, size: Vector3) -> void:
	for j in level.shop_spots.size():
		var sp: Dictionary = level.shop_spots[j]
		var open: bool = j == i
		(sp.look as Node3D).visible = open
		if j < outlines.size() and is_instance_valid(outlines[j]):
			(outlines[j] as Node3D).visible = not open
		var body: Node = sp.get("body")
		if body != null and is_instance_valid(body):
			body.process_mode = Node.PROCESS_MODE_INHERIT if open else Node.PROCESS_MODE_DISABLED
		if open:
			var face: Vector3 = sp.face
			var side := face.cross(Vector3.UP)
			for f in fighters:
				if not is_instance_valid(f):
					continue
				var d: Vector3 = (f as Node3D).global_position - sp.pos
				var along := d.dot(face)
				var across := d.dot(side)
				if absf(along) < size.z * 0.5 + 0.4 and absf(across) < size.x * 0.5 + 0.4 and d.y > -0.5 and d.y < size.y:
					(f as Node3D).global_position = sp.pos + face * (size.z * 0.5 + 0.9) + side * across + Vector3.UP * (d.y + 0.05)

## the kiosk's box (centred on the floor, facing +z) as twelve tubes
static func _box_mesh(size: Vector3) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var c := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * hx, y * size.y, z * hz)
	var col := func(y: float) -> Color: return ShopCover._rainbow(y)
	var edges: Array = []
	for y in [0.0, 1.0]:   # the floor and top rectangles
		edges.append([c.call(-1, y, -1), c.call(1, y, -1)])
		edges.append([c.call(1, y, -1), c.call(1, y, 1)])
		edges.append([c.call(1, y, 1), c.call(-1, y, 1)])
		edges.append([c.call(-1, y, 1), c.call(-1, y, -1)])
	for x in [-1.0, 1.0]:   # the four uprights
		for z in [-1.0, 1.0]:
			edges.append([c.call(x, 0.0, z), c.call(x, 1.0, z)])
	for e in edges:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		_tube(st, a, b, col.call(a.y / size.y), col.call(b.y / size.y))
	return st.commit()

## a round tube from a to b (8 sides, TUBE thick), coloured ca to cb, with a small diamond at each end for the corners
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ca: Color, cb: Color) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	const SIDES := 8
	for i in SIDES:
		var t0 := TAU * i / SIDES
		var t1 := TAU * (i + 1) / SIDES
		var n0 := u * cos(t0) + w * sin(t0)
		var n1 := u * cos(t1) + w * sin(t1)
		for v in [[a, n0, ca], [b, n0, cb], [b, n1, cb], [a, n0, ca], [b, n1, cb], [a, n1, ca]]:
			st.set_color(v[2])
			st.set_normal(v[1])
			st.add_vertex((v[0] as Vector3) + (v[1] as Vector3) * TUBE)
	var dirs := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	for p in [[a, ca], [b, cb]]:
		for f in [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5]]:
			for k in f:
				st.set_color(p[1])
				st.set_normal(dirs[k])
				st.add_vertex((p[0] as Vector3) + (dirs[k] as Vector3) * TUBE * 1.2)
