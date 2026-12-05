extends RefCounted
## The rainbow cone over each shop (Pete, 4 Dec: "Add a rainbow coned shaped cover of the shop which partly (not fully)
## protects so you can't be sniped whilst depositing but people can still enter to attack you and throw throwables
## in"). A tall cone, panels running round the rainbow, centred over where you stand to cash in. Drawn as an outline
## you walk through that still stops bullets (Pete, 5 Dec: "just an outline you can walk through", the outline still
## blocking shots): rainbow tubes along the panels' seams and round three rings, and each panel an invisible slab on
## SHOT_LAYER, a physics layer only shots look at, so players, bots, thrown things and sight lines pass through; the
## front panel is left out (Pete, 4 Dec: "It still covers too
## much so remove 1 panel from the front"), and so are the gaps either side of the kiosk at the back (the kiosk closes
## the middle of the back, so the cone fits against the roof's parapet and the hedges): four panels, two each side.
## Only the open shop's cone, and only while someone cashes in there (Pete, 4 Dec: "the protective cone should only
## appear when using the shop and on that shop only"): it shoots up from the floor when a cash-in starts and is gone,
## look and collider, when it stops. So it is built after the navigation bake, which doesn't route round it.
## While someone cashes in, the cone sparkles (Pete, 4 Dec: "It should sparkle when being used"): the outline lights
## up from the floor to the top over the 5 s, with white-gold glints twinkling along it. On the lines themselves, as
## the gold skin's glitter, not particles (studio rule).

const SHOT_LAYER := 1 << 6   # (layer 7) the cone's slabs: in fighter.gd's SHOT_MASK, in nobody's movement mask
const TUBE := 0.05        # the outline's thickness (radius)
const RINGS := [0.04, 2.3, 4.6]   # heights of the rings round it
const PANELS := 8         # the full ring's panels (10 made the old doorway too narrow for the bots' paths)
const R := 3.4            # base radius
const H := 7.0            # apex height (the kiosk is 4.35 tall: it stands through the back)
const CENTRE := 1.2       # how far in front of the kiosk the cone's middle is (you stand at 1.7)
const FRONT := 1.0        # degrees: the panel this close to straight ahead is left out
const BACK := 118.0       # degrees: panels further round than this from the front are left out (the kiosk side)
const LOOK := """shader_type spatial;
render_mode cull_disabled;
// the outline's rainbow tubes (vertex colours, sRGB), softly lit; while a cash-in runs they light up from the floor
// to the top with it, glints twinkling along them
uniform float sparkle = 0.0;   // 0 to 1: the cash-in's progress
varying vec3 lp;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 c = COLOR.rgb;
	vec3 lin = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ALBEDO = lin;
	ROUGHNESS = 0.45;
	EMISSION = lin * 0.35;
	if (sparkle > 0.0) {
		float fill = step(lp.y, sparkle * 7.4 + 0.2);           // rising up the cone
		float h = hash(floor(lp * 3.0));                        // a third of a metre of tube at a time
		float tw = pow(max(0.0, sin(TIME * 5.0 + h * 60.0)), 6.0);
		EMISSION = lin * (0.35 + fill * 1.6) + vec3(1.0, 0.93, 0.74) * fill * tw * 2.5;
	}
}"""
const THICK := 0.08
const SLICES := 6         # strips per panel in the look
# red, orange, yellow, green, blue, indigo, violet, as dyed canvas rather than pure colours
const RAINBOW := [Color(0.80, 0.22, 0.20), Color(0.88, 0.50, 0.18), Color(0.92, 0.78, 0.25), Color(0.30, 0.66, 0.32),
	Color(0.22, 0.48, 0.80), Color(0.32, 0.28, 0.66), Color(0.58, 0.32, 0.66)]

static func add_all(level: Node3D) -> Array:
	var made: Array = []
	var sh := Shader.new()
	sh.code = LOOK
	for sp in level.shop_spots:
		var mat := ShaderMaterial.new()   # one each, so only the cone in use sparkles
		mat.shader = sh
		mat.set_shader_parameter("sparkle", 0.0)   # (unset, it reads back as null)
		var root := Node3D.new()
		root.name = "ShopCover"
		level.add_child(root)
		var face: Vector3 = sp.face
		root.global_position = sp.pos + face * CENTRE
		root.rotation.y = atan2(face.x, face.z)
		_build(root, mat)
		root.set_meta("look", mat)
		root.set_meta("up", true)
		set_up(root, false)
		made.append(root)
	return made

## put the cone up (it grows from the floor in a moment; its collider is there at once) or take it down
static func set_up(cover: Node3D, on: bool) -> void:
	if bool(cover.get_meta("up")) == on:
		return
	cover.set_meta("up", on)
	var body := cover.get_node("Cone") as StaticBody3D
	body.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED   # disabled = out of physics
	cover.visible = on
	if on:
		var look := cover.get_node("Look") as Node3D
		look.scale = Vector3(1, 0.05, 1)
		look.create_tween().tween_property(look, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## how far the cone's sparkle has filled it (0 = none): the cash-in's progress
static func set_sparkle(cover: Node3D, amount: float) -> void:
	var mat: ShaderMaterial = cover.get_meta("look")
	if absf(float(mat.get_shader_parameter("sparkle")) - amount) > 0.001:
		mat.set_shader_parameter("sparkle", amount)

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
	body.collision_layer = SHOT_LAYER   # shots stop at it; bodies, throws and sight lines don't
	body.collision_mask = 0
	root.add_child(body)
	var step := TAU / PANELS
	var apex := Vector3(0, H, 0)
	# the panels left in, from the back left round the front to the back right: one rainbow across them
	var mids: Array = []
	for i in PANELS:
		var deg := wrapf(i * 360.0 / PANELS, -180.0, 180.0)
		if absf(deg) <= BACK and absf(deg) > FRONT:
			mids.append(deg)
	mids.sort()
	# the rainbow runs round the outline by angle, from the back left to the back right
	var amin := deg_to_rad(float(mids[0])) - step * 0.5
	var amax := deg_to_rad(float(mids[mids.size() - 1])) + step * 0.5
	var col_at := func(a: float) -> Color: return _rainbow((a - amin) / (amax - amin))
	var seams := {}
	for k in mids.size():
		var mid := deg_to_rad(float(mids[k]))
		var a0 := mid - step * 0.5
		var a1 := mid + step * 0.5
		var p0 := _ring(a0, 0.0)
		var p1 := _ring(a1, 0.0)
		var n := (p1 - p0).cross(apex - p0).normalized()
		if n.dot(Vector3(sin(mid), 0, cos(mid))) < 0.0:
			n = -n
		_collider(body, p0, apex, apex, p1, n)
		seams[snappedf(a0, 0.001)] = a0
		seams[snappedf(a1, 0.001)] = a1
		# the rings across this panel, curved (the slabs are flat, up to a quarter metre inside the curve at the foot)
		for y in RINGS:
			for j in SLICES:
				var b0 := lerpf(a0, a1, float(j) / SLICES)
				var b1 := lerpf(a0, a1, float(j + 1) / SLICES)
				_tube(st, _ring(b0, y), _ring(b1, y), col_at.call(b0), col_at.call(b1))
	# the seams, floor to the top
	for a in seams.values():
		_tube(st, _ring(a, 0.0), apex - Vector3(0, 0.15, 0), col_at.call(a), col_at.call(a))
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
	mi.add_child(fin)   # (rises with the look)

## a round tube of the outline from a to b (8 sides, TUBE thick), coloured ca to cb, with a cap of a ball at a's end
## so the joints don't show gaps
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
	# the joint: a small diamond ball at a
	var dirs := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	for f in [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5]]:
		for k in f:
			st.set_color(ca)
			st.set_normal(dirs[k])
			st.add_vertex(a + (dirs[k] as Vector3) * TUBE * 1.15)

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
