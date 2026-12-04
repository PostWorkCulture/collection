extends Node3D
## The stun grenade's aim (Pete, 4 Dec: "Throwables still feel difficult to aim and not the AAA smooth motion"): while
## you hold the throw (G, D-pad right, or right click when the stun is your item), a dashed white arc shows the path the
## grenade will take, bounces and roll included (gadgets.gd predict(), the same steps as the real flight), with the
## dashes flowing out along it, and a ring on the ground where it will burst, as wide as the stun reaches. Let go to
## throw. Worked out every drawn frame from where you aim, so it follows the mouse smoothly. White only (studio rules).

const WIDTH := 0.045       # the arc's width, m
const DASH := 0.32         # a dash and its gap, m
const FLOW := 1.6          # how fast the dashes run out along it, m/s
const START := 1.1         # not drawn this close to your eye (it would fill the screen)
const RING_SEG := 48

var fighter: Node = null
var gadgets: Node = null
var _arc := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _dot := MeshInstance3D.new()
var _im := ImmediateMesh.new()
var _ring_im := ImmediateMesh.new()
var _t := 0.0
var _show := 0.0          # fades in and out
var last_points := 0      # (the checks) points in the last path drawn
var last_at := Vector3.ZERO

func _ready() -> void:
	top_level = true
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1, 1, 1, 1)
	m.render_priority = 2
	for mi in [_arc, _ring, _dot]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).material_override = m
		add_child(mi)
	_arc.mesh = _im
	_ring.mesh = _ring_im
	var dm := SphereMesh.new()
	dm.radius = 0.09
	dm.height = 0.18
	_dot.mesh = dm
	var dmat := m.duplicate() as StandardMaterial3D
	dmat.vertex_color_use_as_albedo = false
	_dot.material_override = dmat
	visible = false

func _process(dt: float) -> void:
	var on: bool = fighter != null and is_instance_valid(fighter) and fighter.throw_aim and fighter.has_stun and gadgets != null
	_show = move_toward(_show, 1.0 if on else 0.0, dt * (10.0 if on else 14.0))
	global_transform = Transform3D.IDENTITY   # (top level: the arc and ring are drawn in world space)
	visible = _show > 0.01
	if not visible or not on:
		if not visible:
			_im.clear_surfaces()
			_ring_im.clear_surfaces()
		return
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var path: Dictionary = gadgets.predict(fighter)
	var pts: PackedVector3Array = path.points
	last_points = pts.size()
	last_at = path.at
	_draw_arc(pts, cam.global_position)
	_draw_ring(path.at, maxf(0.12, cam.global_position.distance_to(path.at) * 0.006))
	_dot.global_position = (path.at as Vector3) + Vector3.UP * 0.08
	(_dot.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, 0.9 * _show)

func _draw_arc(pts: PackedVector3Array, eye: Vector3) -> void:
	_im.clear_surfaces()
	if pts.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var phase := fmod(_t * FLOW, DASH)
	var tris := 0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var seg := a.distance_to(b)
		var s0 := along
		along += seg
		if s0 < START or seg < 0.0001:
			continue
		# dashes: on for the first 60% of each DASH, running outwards over time
		if fmod(s0 - phase + DASH * 100.0, DASH) > DASH * 0.6:
			continue
		# (as wide on screen far off as close up)
		var side := (b - a).cross(eye - a).normalized() * maxf(WIDTH, a.distance_to(eye) * 0.0055)
		# brightest near you, fading a little to the end; fades in over the first metre too
		var k := clampf((s0 - START) / 1.0, 0.0, 1.0) * lerpf(0.95, 0.7, s0 / maxf(total, 0.01)) * _show
		var c := Color(1, 1, 1, k)
		for v in [a - side, a + side, b + side, a - side, b + side, b - side]:
			_im.surface_set_color(c)
			_im.surface_add_vertex(v)
		tris += 2
	if tris == 0:   # (an ImmediateMesh surface can't be empty)
		_im.surface_set_color(Color(1, 1, 1, 0))
		for k in 3:
			_im.surface_add_vertex(pts[0])
	_im.surface_end()

func _draw_ring(at: Vector3, edge: float) -> void:
	_ring_im.clear_surfaces()
	_ring_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = gadgets.STUN_R   # (gadgets.gd: how far the stun reaches)
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	var c := Color(1, 1, 1, (0.45 + 0.2 * pulse) * _show)
	var c_in := Color(1, 1, 1, 0.0)
	# the ring lies on the ground: each point dropped onto what's under it (slopes, steps), just above it
	var space := get_world_3d().direct_space_state
	var ys := PackedFloat32Array()
	for i in RING_SEG:
		var o := Vector3(cos(TAU * float(i) / RING_SEG), 0, sin(TAU * float(i) / RING_SEG)) * r
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + o + Vector3.UP * 2.5, at + o + Vector3.DOWN * 3.0, 1))
		ys.append((hit.position.y if hit else at.y) + 0.12)
	for i in RING_SEG:
		var a0 := TAU * float(i) / RING_SEG
		var a1 := TAU * float(i + 1) / RING_SEG
		var o0 := Vector3(cos(a0), 0, sin(a0))
		var o1 := Vector3(cos(a1), 0, sin(a1))
		var y0 := ys[i]
		var y1 := ys[(i + 1) % RING_SEG]
		var p0 := Vector3(at.x, y0, at.z) + o0 * r
		var p1 := Vector3(at.x, y1, at.z) + o1 * r
		var q0 := Vector3(at.x, y0, at.z) + o0 * (r - edge)
		var q1 := Vector3(at.x, y1, at.z) + o1 * (r - edge)
		var i0 := Vector3(at.x, lerpf(y0, at.y + 0.08, 0.14), at.z) + o0 * (r - 0.9)
		var i1 := Vector3(at.x, lerpf(y1, at.y + 0.08, 0.14), at.z) + o1 * (r - 0.9)
		for v in [[q0, c], [p0, c], [p1, c], [q0, c], [p1, c], [q1, c]]:   # the crisp edge
			_ring_im.surface_set_color(v[1])
			_ring_im.surface_add_vertex(v[0])
		var cs := Color(1, 1, 1, c.a * 0.35)
		for v in [[i0, c_in], [q0, cs], [q1, cs], [i0, c_in], [q1, cs], [i1, c_in]]:   # a soft glow inside it
			_ring_im.surface_set_color(v[1])
			_ring_im.surface_add_vertex(v[0])
	_ring_im.surface_end()
