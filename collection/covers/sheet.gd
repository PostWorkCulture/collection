extends Node3D
## One of Hide & Seek's cloth covers (Pete, 11 Dec: "create a sheet/cover than be use for some windows/buildings/
## structures to create great hiding spots"; covers.gd places them). Built in code, two kinds:
## - "drape": a long pleated sheet on a wooden pole with rings, hung across a window a step into the room, to the floor:
##   a nook between it and the window to stand or lie in.
## - "tent": a canvas lean-to against a building or rock wall: pinned along a batten on the wall, sloping out to two
##   poles with guy ropes, its front and sides hanging to just off the ground.
## The cloth is soft: anyone walks through it, and it bulges round whoever presses on it (sheet.gdshader), so a hider
## standing against it shows. Bots can't see through it: it's on its own physics layer, LAYER, which bot_brain.gd adds
## to its sight lines in this mode; nothing else collides with it (shots, the bat, the camera, movement).
## The node is only ever moved, never turned: its meshes are built facing the world's way (the shader relies on it).

const SHADER := preload("res://covers/sheet.gdshader")
const LAYER := 1 << 6
const PUSH_R := 3.5          # anyone within this of the cover's middle can press on it

# the fabrics: [base, stripe, stripe every (m), stripe width (m), hem]
const DRAPES := [
	[Color("#e9dfc9"), Color("#8fae7a"), 0.42, 0.07, Color("#b9a98a")],   # cream, thin sage stripes
	[Color("#c96f6a"), Color("#e7c9a8"), 0.0, 0.0, Color("#9c4a47")],     # dusty red
	[Color("#3f8f93"), Color("#e9dfc9"), 0.6, 0.05, Color("#2c6c70")],    # teal, a cream pinstripe
	[Color("#d6a441"), Color("#f1e6cf"), 0.5, 0.16, Color("#a87a25")],    # mustard and cream
]
const TENTS := [
	[Color("#7d8a4b"), Color("#7d8a4b"), 0.0, 0.0, Color("#5c6635")],     # olive canvas
	[Color("#c9473d"), Color("#f1e9da"), 0.5, 0.25, Color("#9b3029")],    # red and white beach stripes
	[Color("#4e6d9a"), Color("#4e6d9a"), 0.0, 0.0, Color("#384f72")],     # denim blue
	[Color("#c0683f"), Color("#e8c48c"), 0.7, 0.12, Color("#8f4a2a")],    # terracotta, a sand stripe
]

var kind := ""
var spot := Vector3.ZERO     # where to hide in it (on the floor)
var middle := Vector3.ZERO
var _cloths: Array = []      # its pieces of cloth (MeshInstance3D), which carry its look and who's pressing on it
var _body: StaticBody3D

## the one cloth material every sheet shares (made while the map loads: hide_mode.gd setup)
static var _shared: ShaderMaterial
static func warm() -> void:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = SHADER

# ---------------------------------------------------------------- the two kinds

## a drape across a window: `wall` on the floor at the wall's inner face under the window's middle, `inward` into the
## room, `w` the window's width, `top` how high over the floor its pole is
func drape(wall: Vector3, inward: Vector3, w: float, top: float, look: int, sway: float) -> void:
	kind = "drape"
	position = wall
	var along := Vector3.UP.cross(inward).normalized()
	var depth := 0.85
	var width := w + 0.7
	var h := top - 0.03
	var fab: Array = DRAPES[look % DRAPES.size()]
	var mat := _mat(fab, h - 0.22, sway)
	# the sheet: pleats across it, fuller towards the floor, its foot just off the floor
	var o := inward * depth + along * (-width * 0.5) + Vector3.UP * top
	var pos := func(u: float, v: float) -> Vector3:
		var pleat := sin(u * width * TAU / 0.34) * (0.045 + 0.04 * v)
		var bell := sin(u * width * TAU / 1.9 + 1.3) * 0.05 * v * v
		return o + along * (u * width) + Vector3.DOWN * (v * h) + inward * (pleat + bell)
	var uv := func(u: float, v: float) -> Vector2: return Vector2(u * width, v * h)
	var free := func(_u: float, v: float) -> float: return clampf(v * 1.15 - 0.05, 0.0, 1.0)
	_add_mesh(_cloth(pos, uv, free, 46, 28), mat)
	# the pole, its rings and finials, and the brackets back to the wall
	var wood := _solid(Color("#6b4026"), 0.55)
	var brass := _solid(Color("#d6a73e"), 0.3, 0.8)
	var pole_at := inward * depth + Vector3.UP * (top + 0.05)
	_rod(pole_at - along * (width * 0.5 + 0.18), pole_at + along * (width * 0.5 + 0.18), 0.035, wood)
	for s in [-1.0, 1.0]:
		_ball(pole_at + along * s * (width * 0.5 + 0.22), 0.075, brass)
		var b: Vector3 = pole_at + along * s * (width * 0.5 - 0.1)
		_rod(b, b - inward * (depth - 0.02), 0.022, brass)
	var n := int(width / 0.34)
	for i in n + 1:
		var r := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.042
		t.outer_radius = 0.055
		t.rings = 12
		t.ring_segments = 6
		r.mesh = t
		r.material_override = brass
		r.basis = _axis(along)
		r.position = pole_at - along * (width * 0.5) + along * (width * float(i) / float(n))
		add_child(r)
	# what bots can't see through: the sheet's plane
	_blocker(inward * depth + Vector3.UP * (top * 0.5), Vector3(width, top, 0.1), inward)
	spot = wall + inward * (depth * 0.45) + Vector3.UP * 0.05
	middle = wall + inward * depth + Vector3.UP * 1.0

## a lean-to on a wall: `wall` on the ground at the wall's face, `out` away from the wall, `w` wide
func tent(wall: Vector3, out: Vector3, w: float, look: int) -> void:
	kind = "tent"
	position = wall
	var along := Vector3.UP.cross(out).normalized()
	var deep := 1.7       # out from the wall
	var hi := 2.85        # pinned this high on the wall
	var lo := 2.2         # the front edge (a standing character's hair reaches about 2.2 m: nobody's head pokes through)
	var foot := 0.12      # the cloth's hem off the ground
	var fab: Array = TENTS[look % TENTS.size()]
	var hang := lo - foot
	var mat := _mat(fab, 99.0, 1.0)
	var front_mat := _mat(fab, hang - 0.2, 1.0)
	# the roof: from the batten down to the front edge, sagging between
	var o := Vector3.UP * hi + along * (-w * 0.5)
	var roof_pos := func(u: float, v: float) -> Vector3:
		var sag := 0.07 * sin(PI * v) * (0.55 + 0.45 * sin(PI * u))
		return o + along * (u * w) + out * (v * deep) + Vector3.UP * ((lo - hi) * v - sag)
	var roof_uv := func(u: float, v: float) -> Vector2: return Vector2(u * w, v * deep)
	var roof_free := func(u: float, v: float) -> float: return 0.25 * sin(PI * v) * sin(PI * u)
	_add_mesh(_cloth(roof_pos, roof_uv, roof_free, 24, 10), mat)
	# the front: hanging from the front edge, a few soft folds, to just off the ground
	var fo := out * deep + Vector3.UP * lo + along * (-w * 0.5)
	var front_pos := func(u: float, v: float) -> Vector3:
		return fo + along * (u * w) + Vector3.DOWN * (v * hang) + out * (sin(u * w * TAU / 0.8) * 0.035 * (0.3 + v))
	var front_uv := func(u: float, v: float) -> Vector2: return Vector2(u * w, v * hang)
	var down_free := func(_u: float, v: float) -> float: return v
	_add_mesh(_cloth(front_pos, front_uv, down_free, 24, 14), front_mat)
	# the sides: from the wall to the front, under the roof's slope, to just off the ground (their hems in line
	# with the front's)
	for s in [-1.0, 1.0]:
		var edge: Vector3 = along * (s * w * 0.5)
		var side_pos := func(u: float, v: float) -> Vector3:
			var top_y := lerpf(hi, lo, u)
			return edge + out * (u * deep) + Vector3.UP * lerpf(top_y, foot, v) + along * (s * sin(u * deep * TAU / 0.7) * 0.03 * v)
		var side_uv := func(u: float, v: float) -> Vector2: return Vector2(u * deep, hang - (1.0 - v) * (lerpf(hi, lo, u) - foot))
		_add_mesh(_cloth(side_pos, side_uv, down_free, 10, 12), front_mat)
	# the batten on the wall, the two poles and their guy ropes to pegs
	var wood := _solid(Color("#6b4026"), 0.6)
	var light := _solid(Color("#c08a52"), 0.6)
	var rope := _solid(Color("#d9c7a0"), 0.9)
	var bat := out * 0.04 + Vector3.UP * (hi + 0.03)
	_rod(bat - along * (w * 0.5 + 0.1), bat + along * (w * 0.5 + 0.1), 0.045, wood)
	for s in [-1.0, 1.0]:
		var at: Vector3 = out * (deep + 0.04) + along * (s * (w * 0.5 + 0.02))
		_rod(at, at + Vector3.UP * (lo + 0.16), 0.04, light)
		_ball(at + Vector3.UP * (lo + 0.17), 0.05, wood)
		var peg: Vector3 = at + out * 0.9 + along * (s * 0.5)
		_rod(at + Vector3.UP * (lo + 0.1), peg + Vector3.UP * 0.12, 0.009, rope)
		_rod(peg - Vector3.UP * 0.05, peg + Vector3.UP * 0.16, 0.022, wood)
	_blocker(out * deep + Vector3.UP * (lo * 0.5), Vector3(w, lo, 0.1), out)
	for s in [-1.0, 1.0]:
		_blocker(along * (s * w * 0.5) + out * (deep * 0.5) + Vector3.UP * 1.25, Vector3(deep, 2.4, 0.1), along)
	_blocker(out * (deep * 0.5) + Vector3.UP * ((hi + lo) * 0.5), Vector3(w, 0.1, deep * 1.15), out, (hi - lo) / deep)
	spot = wall + out * (deep * 0.45) + Vector3.UP * 0.05
	middle = wall + out * (deep * 0.6) + Vector3.UP * 1.0

# ---------------------------------------------------------------- every frame

## press the cloth round anyone near (covers.gd, every physics tick, with up to four within PUSH_R)
var _pressed := true
func press(near: Array) -> void:
	if near.is_empty() and not _pressed:
		return
	_pressed = not near.is_empty()
	for k in 4:
		var v := Vector4.ZERO
		if k < near.size():
			var p: Vector3 = near[k].global_position
			v = Vector4(p.x, p.y, p.z, 1.0)
		for mi in _cloths:
			(mi as MeshInstance3D).set_instance_shader_parameter(PUSH_KEYS[k], v)

## shown, and in the bots' eyes' way, or neither
func set_on(on: bool) -> void:
	visible = on
	if _body:
		_body.collision_layer = LAYER if on else 0

# ---------------------------------------------------------------- building

const PUSH_KEYS: Array[StringName] = [&"push0", &"push1", &"push2", &"push3"]

## a piece of cloth's look (set on its MeshInstance3D by _add_mesh)
func _mat(fab: Array, hem_at: float, sway: float) -> Dictionary:
	return {&"base_col": fab[0], &"stripe_col": fab[1], &"stripe_every": fab[2], &"stripe_w": fab[3],
		&"hem_col": fab[4], &"hem_at": hem_at, &"sway": sway}

## a grid of cloth: pos(u, v), uv(u, v) in metres, free(u, v) (0 pinned, 1 loose), u and v 0..1
func _cloth(pos: Callable, uv: Callable, free: Callable, nu: int, nv: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nv + 1:
		for i in nu + 1:
			var u := float(i) / float(nu)
			var v := float(j) / float(nv)
			st.set_uv(uv.call(u, v))
			st.set_uv2(Vector2(float(free.call(u, v)), 0.0))
			st.add_vertex(pos.call(u, v))
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			var b := a + 1
			var c := a + nu + 1
			var d := c + 1
			for k in [a, b, c, b, d, c]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()

func _add_mesh(mesh: Mesh, look: Dictionary) -> void:
	warm()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _shared
	for k in look:
		mi.set_instance_shader_parameter(k, look[k])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mi.extra_cull_margin = 0.5   # (it sways and bulges past its box)
	add_child(mi)
	_cloths.append(mi)

func _solid(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

## a basis whose Y runs along d
static func _axis(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

func _rod(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 10
	c.rings = 1
	mi.mesh = c
	mi.material_override = mat
	mi.basis = _axis(b - a)
	mi.position = (a + b) * 0.5
	add_child(mi)

func _ball(p: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	mi.material_override = mat
	mi.position = p
	add_child(mi)

## a thin box the bots' eyes stop at: centre c, size (across, high, thick), its thin side facing `facing`, tipped down
## away from it by `slope`
func _blocker(c: Vector3, size: Vector3, facing: Vector3, slope := 0.0) -> void:
	if _body == null:
		_body = StaticBody3D.new()
		_body.collision_layer = LAYER
		_body.collision_mask = 0
		add_child(_body)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	var z := Vector3(facing.x, 0, facing.z).normalized()
	cs.basis = Basis.looking_at(-z, Vector3.UP) * Basis(Vector3.RIGHT, atan(slope))
	cs.position = c
	_body.add_child(cs)
