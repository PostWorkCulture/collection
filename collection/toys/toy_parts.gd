extends RefCounted
## What Toybox's toys are built from (toys/train.gd, truck.gd, biplane.gd, robot.gd, jack_box.gd, marbles.gd): a
## moving floor set up as the boats are (boats/boat.gd), a toy's look as one mesh in plain colours (the grey box: the
## art pass dresses them), its moving parts and lamps, and the shove that moves whoever stands in a toy's way to one
## side, with no harm. (The harm some of them do is toys/toy_knock.gd.)

const LAYER_WORLD := 1
const LAYER_BODY := 2

static var _mat: StandardMaterial3D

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

## the look, on the body: one mesh, one material, the colours in its corners
static func show(b: Node3D, st: SurfaceTool) -> MeshInstance3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.8
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = st.commit()
	mi.material_override = _mat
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
