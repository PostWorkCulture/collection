extends RefCounted
## The three gadget pickups' looks, each built from simple meshes like the guns in weapons/weapon_model.gd. First made
## 26 Nov (a dark disc, a pale canister, a black can); made chunkier and brighter on 6 Dec (Pete: "speed boost needs
## making much more fun and wonder if the others can be improved too"), cartoony toys that read at a glance:
## - mine: a squat dark puck ringed with yellow-and-black hazard stripes, stubby spikes round a domed top and a big red
##   light (named "Led" so the mine on the floor can blink it)
## - stun: a round electric-blue toy grenade with a navy bottom, cap and lever, a glowing white band and yellow
##   lightning bolts ("electric blue", Pete, 10 Dec; white and blue before, which washed out on the crates)
## - boost: a lime-green energy can with black ends, glowing white rings and a big black bolt, edged white, on four
##   sides ("lime surge", Pete, 10 Dec; yellow and blue before)
## The glowing parts pulse (a shader on TIME), so they shimmer on the pickup and stay lit in the crate pictures.

const Materials := preload("res://level/materials.gd")

const YELLOW := Color(1.0, 0.8, 0.08)
const DARK := Color(0.13, 0.14, 0.16)
const STUN_BLUE := Color("#00a8ff")
const STUN_NAVY := Color("#0b1a6e")
const BOLT_YELLOW := Color("#ffe600")
const LIME := Color("#7dff00")
const CAN_BLACK := Color("#101114")
const PULSE := """shader_type spatial;
// a gadget's glowing part: its colour, lit, with a glow that pulses
uniform vec4 col : source_color = vec4(1.0);
uniform float glow = 2.0;
uniform float rate = 6.0;
void fragment() {
	ALBEDO = col.rgb;
	ROUGHNESS = 0.35;
	EMISSION = col.rgb * glow * (0.75 + 0.25 * sin(TIME * rate + NODE_POSITION_WORLD.x * 3.0));
}"""
## the zigzag bolt, 1 high, centred (x right, y up)
const BOLT := [Vector2(0.16, 0.5), Vector2(-0.22, -0.04), Vector2(0.0, -0.04), Vector2(-0.16, -0.5),
	Vector2(0.24, 0.08), Vector2(0.02, 0.08)]

static var _pulse_shader: Shader
static var _bolt_mesh: ArrayMesh

static func _mat(col: Color, metal := 0.0, rough := 0.5, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow + (Materials.glow_lift(col) if glow >= 1.0 else 0.0)   # (G1: a light, the mine's)
	return m

static func _pulse(col: Color, glow := 2.0, rate := 6.0) -> ShaderMaterial:
	if _pulse_shader == null:
		_pulse_shader = Shader.new()
		_pulse_shader.code = PULSE
	var m := ShaderMaterial.new()
	m.shader = _pulse_shader
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("glow", glow + Materials.glow_lift(col))   # (G1: glows as before over the 1.8 threshold)
	m.set_shader_parameter("rate", rate)
	return m

static func _cyl(parent: Node3D, r: float, h: float, at: Vector3, m: Material, r2 := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0.0 else r2
	c.height = h
	c.radial_segments = 28
	mi.mesh = c
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi

static func _ball(parent: Node3D, r: float, h: float, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = 28
	s.rings = 14
	mi.mesh = s
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi

static func _ring(parent: Node3D, r: float, thick: float, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 32
	t.ring_segments = 8
	mi.mesh = t
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi

## the bolt as a thin slab (1 high, 0.1 deep, facing +z)
static func _bolt_shape() -> ArrayMesh:
	if _bolt_mesh:
		return _bolt_mesh
	var pts := PackedVector2Array(BOLT)
	var tris := Geometry2D.triangulate_polygon(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := 0.05
	for side in [1.0, -1.0]:   # front and back
		st.set_normal(Vector3(0, 0, side))
		for k in range(0, tris.size(), 3):
			var order := [0, 1, 2] if side > 0.0 else [0, 2, 1]
			if Geometry2D.is_polygon_clockwise(pts):
				order.reverse()
			for o in order:
				var p: Vector2 = pts[tris[k + o]]
				st.add_vertex(Vector3(p.x, p.y, d * side))
	for i in pts.size():   # the edges
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var n := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		if Geometry2D.is_polygon_clockwise(pts):
			n = -n
		st.set_normal(n)
		for v in [Vector3(a.x, a.y, d), Vector3(b.x, b.y, d), Vector3(b.x, b.y, -d), Vector3(a.x, a.y, d), Vector3(b.x, b.y, -d), Vector3(a.x, a.y, -d)]:
			st.add_vertex(v)
	_bolt_mesh = st.commit()
	return _bolt_mesh

## a bolt h high at `at`, facing `out` (flat on a side), with a darker outline behind it
static func _bolt(parent: Node3D, h: float, at: Vector3, out: Vector3, m: Material, edge: Material = null) -> void:
	var yaw := atan2(out.x, out.z)
	for k in (2 if edge else 1):
		var mi := MeshInstance3D.new()
		mi.mesh = _bolt_shape()
		var big := h * (1.28 if k == 1 else 1.0)
		mi.basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(big, big, h * (0.1 if k == 1 else 0.12)))
		mi.position = at + out * (0.0 if k == 1 else h * 0.04)
		mi.material_override = edge if k == 1 else m
		parent.add_child(mi)

## kind: "mine", "stun" or "boost"
static func make(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"mine":
			var dark := _mat(DARK, 0.5, 0.45)
			var metal := _mat(Color(0.42, 0.44, 0.47), 0.8, 0.3)
			_cyl(root, 0.19, 0.07, Vector3(0, 0.035, 0), dark, 0.21)
			# the hazard band: yellow and black blocks round the rim
			var n := 16
			var yel := _mat(YELLOW, 0.1, 0.45)
			var blk := _mat(Color(0.05, 0.05, 0.06), 0.1, 0.5)
			for i in n:
				var a := TAU * (i + 0.5) / n
				var seg := _box(root, Vector3(TAU * 0.205 / n + 0.004, 0.04, 0.02), Vector3(sin(a), 0, cos(a)) * 0.198 + Vector3(0, 0.036, 0), yel if i % 2 == 0 else blk)
				seg.rotation.y = a
			# the domed top with stubby spikes round it
			_cyl(root, 0.14, 0.03, Vector3(0, 0.085, 0), metal, 0.15)
			_ball(root, 0.11, 0.09, Vector3(0, 0.1, 0), dark)
			for i in 6:
				var a := TAU * i / 6.0
				var sp := _cyl(root, 0.0, 0.05, Vector3(sin(a) * 0.125, 0.115, cos(a) * 0.125), metal, 0.018)
				sp.rotation = Vector3(0.6 * cos(a), 0, -0.6 * sin(a))
			_cyl(root, 0.045, 0.02, Vector3(0, 0.14, 0), metal)
			var led := _ball(root, 0.035, 0.05, Vector3(0, 0.155, 0), _mat(Color(1.0, 0.05, 0.03), 0.0, 0.3, 2.2))
			led.name = "Led"
		"stun":
			var body := _mat(STUN_BLUE, 0.0, 0.32, 0.12)   # (a little glow keeps the colour in shade)
			var blue := _mat(STUN_NAVY, 0.1, 0.4, 0.1)
			var cap := MeshInstance3D.new()   # a round, toy-like body
			var cm := CapsuleMesh.new()
			cm.radius = 0.062
			cm.height = 0.19
			cm.radial_segments = 28
			cap.mesh = cm
			cap.position = Vector3(0, 0.095, 0)
			cap.material_override = body
			root.add_child(cap)
			_ball(root, 0.0645, 0.07, Vector3(0, 0.035, 0), blue)   # a navy bottom
			_cyl(root, 0.066, 0.024, Vector3(0, 0.072, 0), _pulse(Color.WHITE, 2.4, 7.0))   # the glowing band
			var yel := _mat(BOLT_YELLOW, 0.0, 0.4, 0.9)
			for k in 4:
				var a := TAU * k / 4.0 + PI * 0.25
				var out := Vector3(sin(a), 0, cos(a))
				_bolt(root, 0.075, out * 0.066 + Vector3(0, 0.128, 0), out, yel, _mat(STUN_NAVY, 0.0, 0.5))
			_cyl(root, 0.032, 0.035, Vector3(0, 0.198, 0), blue)
			_box(root, Vector3(0.018, 0.1, 0.026), Vector3(0.05, 0.16, 0), blue).rotation.z = -0.15
			var ring := _ring(root, 0.022, 0.005, Vector3(-0.035, 0.215, 0), _mat(Color(0.8, 0.82, 0.85), 0.9, 0.25))
			ring.rotation.z = PI * 0.5
		"boost":
			var can := _mat(LIME, 0.0, 0.3, 0.12)        # the can
			var ends := _mat(CAN_BLACK, 0.1, 0.3, 0.1)    # its ends
			var silver := _mat(Color(0.85, 0.87, 0.9), 0.9, 0.2)
			_cyl(root, 0.07, 0.036, Vector3(0, 0.018, 0), ends, 0.064)   # bottom
			_cyl(root, 0.07, 0.19, Vector3(0, 0.131, 0), can)              # body
			_cyl(root, 0.056, 0.03, Vector3(0, 0.241, 0), ends, 0.07)      # shoulder
			_cyl(root, 0.056, 0.012, Vector3(0, 0.262, 0), silver)         # lid
			_ring(root, 0.018, 0.004, Vector3(0.012, 0.27, 0), silver)     # ring pull
			var glow := _pulse(Color.WHITE, 2.6, 8.0)
			for y in [0.045, 0.218]:
				_ring(root, 0.071, 0.005, Vector3(0, y, 0), glow)
			var bolt := _mat(CAN_BLACK, 0.1, 0.4)             # a black bolt, edged white
			var edge := _mat(Color.WHITE, 0.2, 0.4, 0.4)
			for k in 4:   # a big bolt on every side, so it reads from anywhere
				var a := TAU * k / 4.0 + PI * 0.5
				var out := Vector3(sin(a), 0, cos(a))
				_bolt(root, 0.13, out * 0.074 + Vector3(0, 0.131, 0), out, bolt, edge)
	return root
