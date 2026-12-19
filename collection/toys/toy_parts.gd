extends RefCounted
## What Toybox's toys are built from (toys/train.gd, truck.gd, biplane.gd, robot.gd, jack_box.gd, marbles.gd): a
## moving floor set up as the boats are (boats/boat.gd), a toy's look as one mesh with its colours in its corners
## (boxes, round bars, cones, balls, wheels), painted by the map's own paint if it gives one (`paint`), its moving parts
## and lamps, and the shove that moves whoever stands in a toy's way to one
## side, with no harm. (The harm some of them do is toys/toy_knock.gd.)

const LAYER_WORLD := 1
const LAYER_BODY := 2

static var _mat: StandardMaterial3D
static var paint: Material    # a map's own paint for its toys (Toybox: its room's shader, toybox_look.gd TOY); none: plain colours

## a floor that moves and carries whoever stands on it
static func body(nm: String, surface := "wood") -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.name = nm
	b.collision_layer = LAYER_WORLD
	b.collision_mask = 0
	b.sync_to_physics = true
	# it moves at the physics tick and its riders are drawn between ticks: so is it, or it judders under them (boat.gd)
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	b.set_meta("surface", surface)
	b.set_meta("finish", "toy")
	return b

static func solid(b: Node3D, c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = c
	b.add_child(cs)

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## what every toy is painted with: the map's paint, or plain colours
static func mat() -> Material:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.8
	return paint if paint != null else _mat

## the look, on the body: one mesh, one material, the colours in its corners
static func show(b: Node3D, st: SurfaceTool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = st.commit()
	mi.material_override = mat()
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	b.add_child(mi)
	return mi

## a toy's moving part (a leg, a lid, a key): a mesh on a pivot of its own on `parent`, drawn between ticks as it moves
static func part(parent: Node3D, st: SurfaceTool, pivot: Vector3, nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pivot
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	parent.add_child(n)
	show(n, st)
	return n

## a material that glows (a toy's lamps, the robot's eyes): its own, so its colour can change
static func lit(col: Color, energy := 1.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m

static func _quad(st: SurfaceTool, q: Array, n: Vector3, col: Color) -> void:
	var face: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
	for i in ([0, 2, 1, 0, 3, 2] if face.dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]):   # (wound to face along n: Godot's fronts wind clockwise)
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(q[i])

static func box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color, bs := Basis()) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 1.0
			var hu: float = h[(ax + 1) % 3]
			var hv: float = h[(ax + 2) % 3]
			var q := []
			for k: Array in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				q.append(c + bs * (n * h[ax] + u * hu * float(k[0]) * sg + v * hv * float(k[1])))
			_quad(st, q, (bs * n).normalized(), col)

## a round bar from a to b
static func cyl(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, sides := 14) -> void:
	var ax := (b - a).normalized()
	var x := ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := ax.cross(x).normalized()
	for i in sides:
		var a0 := i * TAU / sides
		var a1 := (i + 1) * TAU / sides
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		var q := [a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r]
		_quad(st, q, (d0 + d1).normalized(), col)
		for e: Array in [[a, -ax, d0, d1], [b, ax, d1, d0]]:
			var m: Vector3 = e[0]
			var en: Vector3 = e[1]
			var t := [m, m + (e[2] as Vector3) * r, m + (e[3] as Vector3) * r]
			var tf: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
			for k in ([0, 2, 1] if tf.dot(en) > 0.0 else [0, 1, 2]):
				st.set_normal(en)
				st.set_color(col)
				st.add_vertex(t[k])

## a round bar that narrows, r0 at a to r1 at b, smooth round its side (a funnel, a nose, a rounded body)
static func cone(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides := 14) -> void:
	var ax := (b - a).normalized()
	var x := ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := ax.cross(x).normalized()
	var slope := (r0 - r1) / maxf(a.distance_to(b), 0.001)
	for i in sides:
		var d0 := x * cos(i * TAU / sides) + y * sin(i * TAU / sides)
		var d1 := x * cos((i + 1) * TAU / sides) + y * sin((i + 1) * TAU / sides)
		var q := [a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1]
		var ns := [(d0 + ax * slope).normalized(), (d1 + ax * slope).normalized(), (d1 + ax * slope).normalized(), (d0 + ax * slope).normalized()]
		var face: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]) + (q[2] - q[0]).cross(q[3] - q[0])
		for k in ([0, 2, 1, 0, 3, 2] if face.dot(d0 + d1) > 0.0 else [0, 1, 2, 0, 2, 3]):
			st.set_normal(ns[k])
			st.set_color(col)
			st.add_vertex(q[k])
		for e: Array in [[a, -ax, r0], [b, ax, r1]]:
			if float(e[2]) < 0.001:
				continue
			var m: Vector3 = e[0]
			var en: Vector3 = e[1]
			var t := [m, m + d0 * float(e[2]), m + d1 * float(e[2])]
			var tf: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
			for k in ([0, 2, 1] if tf.dot(en) > 0.0 else [0, 1, 2]):
				st.set_normal(en)
				st.set_color(col)
				st.add_vertex(t[k])

## a ball (squash: its size along each axis, for a rounded lump)
static func ball(st: SurfaceTool, c: Vector3, r: float, col: Color, sides := 12, rings := 7, squash := Vector3.ONE, bs := Basis()) -> void:
	for i in rings:
		for j in sides:
			var q := []
			for k: Array in [[0, 0], [0, 1], [1, 1], [1, 0]]:
				var lat := PI * (i + int(k[0])) / rings
				var lon := TAU * (j + int(k[1])) / sides
				q.append(Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon)))
			var mid: Vector3 = (q[0] + q[2]) * 0.5
			var face: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]) + (q[2] - q[0]).cross(q[3] - q[0])
			for k in ([0, 2, 1, 0, 3, 2] if face.dot(mid) > 0.0 else [0, 1, 2, 0, 2, 3]):
				st.set_normal((bs * ((q[k] as Vector3) / squash)).normalized())
				st.set_color(col)
				st.add_vertex(c + bs * ((q[k] as Vector3) * squash * r))

## a wheel at c on an axle along ax (out of the toy): a tyre w wide, a hub and its nut in a second colour
static func wheel(st: SurfaceTool, c: Vector3, ax: Vector3, r: float, w: float, tyre: Color, hub: Color, lugs := 0) -> void:
	cyl(st, c, c + ax * w, r, tyre, 16)
	cyl(st, c + ax * (w - 0.02), c + ax * (w + 0.05), r * 0.58, hub, 12)
	cyl(st, c + ax * (w + 0.05), c + ax * (w + 0.11), r * 0.2, tyre, 8)
	if lugs > 0:   # a tyre's tread
		var x := ax.cross(Vector3.UP).normalized()
		var y := ax.cross(x).normalized()
		for i in lugs:
			var d := x * cos(i * TAU / lugs) + y * sin(i * TAU / lugs)
			box(st, c + ax * w * 0.5 + d * r, Vector3(w * 0.96, r * 0.16, r * 0.2), tyre.darkened(0.25), Basis(ax, d, ax.cross(d)))

## whoever stands in front of a moving toy is moved to one side of it and carried along till clear: no harm (the
## plan: "the engine pushes you off the track and does no harm"). `front`: the toy's nose, -z the way it's going;
## half: half its width; v: its speed now. Returns how many it moved this tick.
static func shove(front: Transform3D, half: float, v: float, fighters: Array, dt: float, sides: Dictionary) -> int:
	if v < 0.3:
		return 0
	var n := 0
	var reach := 0.9 + v * 0.12
	for f in fighters:
		if not is_instance_valid(f) or not f.alive or f.zip_ride:
			continue
		var q: Vector3 = front.affine_inverse() * (f.global_position as Vector3)
		# (not whoever stands on the toy's own nose, or on a block beside its way: their feet are on something up off its floor)
		if q.z > 0.6 or q.z < -reach or absf(q.x) > half + 0.5 or q.y < -1.0 or q.y > 2.6 or (q.y > 0.6 and f.is_on_floor()):
			sides.erase(f.get_instance_id())
			continue
		var id: int = f.get_instance_id()
		if not sides.has(id):
			sides[id] = signf(q.x) if absf(q.x) > 0.15 else (1.0 if id % 2 == 0 else -1.0)
		var side: float = sides[id]
		var out := front.basis.x * side * maxf(7.0, v * 1.2) * dt
		var hit: KinematicCollision3D = (f as CharacterBody3D).move_and_collide(out - front.basis.z * v * dt)
		if hit != null and hit.get_remainder().length() > out.length() * 0.6 and not (hit.get_collider() is AnimatableBody3D):
			sides[id] = -side   # (a wall on that side: out the other way)
		n += 1
	return n
