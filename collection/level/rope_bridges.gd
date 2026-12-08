extends Node3D
## The Valley's two rope bridges (1v1's high route: the arch's east pillar to the midstone, the ledge to the Crown's
## shoulder) give under your feet (Pete, 4 Dec): the plank you stand on and the one beside it dip a few centimetres and
## spring back, with one small bounce, once you're off. The span sags a touch more towards whoever's on it (most in the
## middle), and the planks lean a little to the side you walk on.
## Shakier (Pete, 5 Dec: "make the rope bridges wooden slates move more so you get a sense of shaky movement when you walk
## over it"): deeper dips, a knock each time you step onto a plank, a rattle (lean and twist) round your feet that grows
## with your speed, a ripple through the neighbouring planks, and a few bounces before it settles.
## 1v1 drew the planks inside one merged mesh with the rest of its boards, so each plank's faces are lifted out here into
## a mesh of its own. Its collider box becomes an AnimatableBody3D that moves with it, so feet stay on the wood.
## Sounds (Pete, 7 Dec: "No sound effect from crossing the rickety wooden bridges?"): each plank stepped onto knocks
## hollow and creaks as it gives (plank1-3), and the ropes creak under the weight now and then while someone's on the
## span, more often the faster they go (rope_creak).
## The hand ropes and hangers (Pete, 8 Dec: "make maps feel alive") sway in the wind's gusts and give with the planks
## (RAILS and below).

const Sfx := preload("res://audio/sfx.gd")
const Wind := preload("res://level/wind.gd")
const S := 1.3
## 1v1's rope bridges (tag valley-v1, ropeBridge(ax, a0, a1, c, ...)): along x or z from a0 to a1, centred on c across
const SPANS := [["x", -8.25, 10.3, -6.0], ["z", -42.9, -24.3, -9.9]]
const HALF := 1.7 * S        # half the planks' width
const THICK := 0.12 * S      # a plank's thickness
const DIP := 0.13            # how far the plank under your feet goes down (m) (Pete, 5 Dec: shakier; was 0.075)
const REACH := 1.9           # how far along the span one walker's weight reaches: the plank underfoot and the next (1.27 m apart)
const SAG := 0.07            # the whole span's extra sag towards a walker, most in the middle (was 0.035)
const SAG_REACH := 7.0
const ROLL := 0.07           # how far (rad) the planks lean to the side you walk on (was 0.03)
const K := 170.0             # spring
const C := 5.5               # damping while someone's on it: the planks bounce a few times (was 9)
const C_OFF := 8.0           # and once everyone's off: they settle within a second or so
const KICK := 0.75           # a plank you step onto is knocked down this fast (m/s)...
const KICK_TURN := 0.9       # ...and given a random knock this hard (rad/s) to its lean and twist
const RATTLE := 0.03         # the planks near a walker rattle: lean and twist this far (rad) at full walking speed
const RATTLE_HZ := 9.0
const COUPLE := 55.0         # each plank tugs its neighbours, so a step sends a ripple along the span

## each: {axis, a0, a1, c, w (walkers this frame: Vector3(along, across -1..1, speed 0..1)), still, planks:
## [{box, s (along), mi, body, rest (Vector3), off, vel, roll, rvel, yaw, yvel, held, ph}]}
var spans: Array = []
var planks := 0
var faces := 0               # triangles lifted out of the merged mesh
var on_frames := 0           # fighter-frames spent on a bridge (the check)
var _all: Array = []         # every plank, both spans
var kicks := 0               # planks knocked by a step (the check)
var knocks := 0              # plank sounds played (the check)
var creaks := 0              # rope creaks played (the check)
var _t := 0.0
const KNOCK_GAP := 0.09      # at most one plank sound a span this often (two walkers' steps together are one)
const PLANK_RANGE := 18.0
const ROPE_RANGE := 22.0

## The hand ropes (Pete, 8 Dec: "make maps feel alive", the rest of the review): they sway in the wind's gusts (wind.gd)
## and give with the planks under whoever's on the span, and the hangers between them and the planks follow both. 1v1's
## ropes and hangers (ropeBridge: a rope 1.05 m over the planks either side, 1.8 m out from the middle, a hanger at
## every plank's end) are taken out of the look and drawn again here, bent in the vertex shader from the planks' dips.
const RAILS := [[4.7, 5.1, 0.9], [5.0, 4.0, 0.8]]   # per span (1v1's units, ropeBridge y0, y1, sg): the planks' top at a0, at a1, and the sag
const RH := 1.8 * S          # the ropes, out from the middle
const ROPE_UP := 1.05 * S    # how far over the planks
const ROPE_R := 0.045 * S
const HANGER_R := 0.02 * S
const ROPE_SEGS := 48
const ROPE_COL := Color("#c8b48a")
const ROPE_SWAY := 0.09      # metres the middle of a rope leans in a full gust
const ROPE := """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(0.78, 0.71, 0.54, 1.0);
uniform vec2 deck[24];                       // each plank: how far down (m, - is down), its lean (rad)
uniform int n = 19;
uniform vec3 across = vec3(0.0, 0.0, 1.0);  // the way across the span
uniform float lever = 2.34;                  // a rope's distance out from the middle
uniform vec3 mid = vec3(0.0);                // the span's middle (where its gusts are worked out)
uniform vec2 wind = vec2(0.8, 0.6);
uniform float amp = 0.09;
vec2 deck_at(float t) {
	float x = t * float(n) - 0.5;
	int k0 = clamp(int(floor(x)), 0, n - 1);
	int k1 = clamp(k0 + 1, 0, n - 1);
	float f = x < 0.0 ? 0.0 : clamp(x - floor(x), 0.0, 1.0);
	return mix(deck[k0], deck[k1], f);
}
void vertex() {
	float t = UV.x;          // along the span, 0 to 1
	float kind = UV2.x;      // 0 a rope, 1 a hanger's foot, 2 a hanger's top
	float side = UV2.y;      // which rope, -1 or 1
	vec2 dk = deck_at(t);
	float foot = dk.x - side * lever * sin(dk.y);
	if (kind > 0.5 && kind < 1.5) {
		VERTEX.y += foot;
	} else {
		float hold = sqrt(max(sin(3.14159 * t), 0.0));   // tied at the posts
		vec2 wd = normalize(wind);
		vec2 xw = vec2(-wd.y, wd.x);
		float g = 0.5 + 0.5 * sin(dot(mid.xz, wd) * 0.09 - TIME * 0.75 + sin(dot(mid.xz, xw) * 0.035) * 1.6);
		g = g * g * (3.0 - 2.0 * g);
		float push = dot(wd, across.xz);
		float lean = amp * hold * ((0.3 + 0.7 * g) * push + sin(TIME * 1.3 + side * 1.7 + t * 2.0) * (0.25 + 0.35 * g));
		VERTEX += across * lean;
		VERTEX.y += foot * 0.8 * hold + amp * 0.2 * hold * sin(TIME * 1.7 + side + t * 3.0) * (0.3 + 0.7 * g);
	}
}
void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.9;
}
"""
var rope_faces := 0          # (the checks) triangles of 1v1's ropes and hangers taken out of the look
var ropes := 0               # ropes drawn again
var rope_fit := 0.0          # (the checks) the planks' tops against 1v1's curve: the largest gap (m)

func build(v: Node3D, look: Node3D) -> void:
	name = "RopeBridges"
	for sp in SPANS:
		var ax := String(sp[0])
		var a0 := float(sp[1]) * S
		var a1 := float(sp[2]) * S
		var d := {"axis": ax, "a0": minf(a0, a1), "a1": maxf(a0, a1), "c": float(sp[3]) * S, "w": [], "still": true, "planks": [],
				"knock_t": 0.0, "creak_t": randf_range(0.3, 0.8), "rail": RAILS[spans.size()], "top_off": 0.0, "rope": null}
		for b: AABB in v.boxes:
			var ctr := b.get_center()
			var al := ctr.x if ax == "x" else ctr.z
			var cr := ctr.z if ax == "x" else ctr.x
			var wide := b.size.z if ax == "x" else b.size.x
			if absf(b.size.y - THICK) < 0.01 and absf(cr - float(d.c)) < 0.05 and absf(wide - 2.0 * HALF) < 0.05 and al > float(d.a0) and al < float(d.a1):
				d.planks.append({"box": b, "s": al, "rest": ctr, "off": 0.0, "vel": 0.0, "roll": 0.0, "rvel": 0.0, "yaw": 0.0, "yvel": 0.0, "held": false, "ph": randf() * TAU, "mi": null, "body": null, "surf": []})
		d.planks.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p.s) < float(q.s))
		spans.append(d)
		planks += d.planks.size()
		_all.append_array(d.planks)
	_bodies(v)
	if look:
		_lift_faces(v, look)
	for d in spans:
		for pl in d.planks:
			if pl.surf.is_empty():
				continue
			var am := ArrayMesh.new()
			for s in pl.surf:
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
				am.surface_set_material(am.get_surface_count() - 1, s[0])
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.position = pl.rest
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) its dips drawn between ticks, as the walker on it is
			add_child(mi)
			mi.reset_physics_interpolation()
			pl.mi = mi
			pl.surf = []
	for d in spans:
		_fit_rail(d)
	if look:
		_drop_ropes(v, look)
	for d in spans:
		_make_ropes(d)

# ---------------------------------------------------------------- the hand ropes

## 1v1's curve for the planks' top along the span (`t` 0 to 1), fitted to where the planks really are
func _rail_y(d: Dictionary, t: float) -> float:
	var r: Array = d.rail
	return (float(r[0]) + (float(r[1]) - float(r[0])) * t - float(r[2]) * 4.0 * t * (1.0 - t)) * S + float(d.top_off)

func _fit_rail(d: Dictionary) -> void:
	if d.planks.is_empty():
		return
	var gaps: Array = []
	var sum := 0.0
	for pl in d.planks:
		var t := (float(pl.s) - float(d.a0)) / (float(d.a1) - float(d.a0))
		var g := (pl.box as AABB).end.y - _rail_y(d, t)
		gaps.append(g)
		sum += g
	d.top_off = sum / gaps.size()
	for g in gaps:
		rope_fit = maxf(rope_fit, absf(float(g) - float(d.top_off)))

## a point on a span: `t` along it, `across` out from its middle, `y` up
func _at(d: Dictionary, t: float, across: float, y: float) -> Vector3:
	var al := float(d.a0) + (float(d.a1) - float(d.a0)) * t
	return Vector3(al, y, float(d.c) + across) if d.axis == "x" else Vector3(float(d.c) + across, y, al)

## whether a point of the look is part of 1v1's ropes or hangers
func _in_rope(p: Vector3) -> bool:
	for d in spans:
		var al := p.x if d.axis == "x" else p.z
		if al < float(d.a0) - 0.15 or al > float(d.a1) + 0.15:
			continue
		var cr := (p.z if d.axis == "x" else p.x) - float(d.c)
		if absf(absf(cr) - RH) > 0.12:
			continue
		var y := _rail_y(d, clampf((al - float(d.a0)) / (float(d.a1) - float(d.a0)), 0.0, 1.0))
		if p.y > y - 0.06 and p.y < y + ROPE_UP + ROPE_R + 0.1:
			return true
	return false

## takes 1v1's ropes and hangers out of the look (every triangle wholly on one)
func _drop_ropes(v: Node3D, look: Node3D) -> void:
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm == "valley_ground" or nm.begins_with("rock_") or not mi.mesh is ArrayMesh:
			continue
		var xf := _xf_to(mi, v)
		var src := mi.mesh as ArrayMesh
		var near := false
		for d in spans:
			var lo := _at(d, 0.0, -RH - 0.2, -100.0)
			var hi := _at(d, 1.0, RH + 0.2, 100.0)
			var box := AABB(Vector3(minf(lo.x, hi.x), -100.0, minf(lo.z, hi.z)), Vector3(absf(hi.x - lo.x), 200.0, absf(hi.z - lo.z))).grow(0.3)
			near = near or (xf * src.get_aabb()).intersects(box)
		if not near:
			continue
		var out := ArrayMesh.new()
		var cut := false
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var mat := src.surface_get_material(si)
			if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr)
				out.surface_set_material(si, mat)
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
			var keep := PackedInt32Array()
			var dropped := 0
			for t in range(0, idx.size(), 3):
				if _in_rope(xf * vs[idx[t]]) and _in_rope(xf * vs[idx[t + 1]]) and _in_rope(xf * vs[idx[t + 2]]):
					dropped += 1
					continue
				keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
			if dropped > 0:
				cut = true
				rope_faces += dropped
				if keep.is_empty():
					keep = PackedInt32Array([0, 0, 0])
				arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(si, mat)
		if cut:
			mi.mesh = out

## the span's two ropes and their hangers, one mesh, its own material (the planks' dips go into it as they move)
func _make_ropes(d: Dictionary) -> void:
	if d.planks.is_empty():
		return
	var n: int = d.planks.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in [-1.0, 1.0]:
		var pts: Array = []
		for i in ROPE_SEGS + 1:
			var t := float(i) / ROPE_SEGS
			pts.append(_at(d, t, e * RH, _rail_y(d, t) + ROPE_UP))
		for i in ROPE_SEGS:
			_tube(st, pts[i], pts[i + 1], float(i) / ROPE_SEGS, float(i + 1) / ROPE_SEGS, ROPE_R, 6, Vector2(0.0, e), Vector2(0.0, e))
		ropes += 1
		for i in n + 1:
			var t := float(i) / n
			var foot := _at(d, t, e * RH, _rail_y(d, t))
			_tube(st, foot, foot + Vector3.UP * ROPE_UP, t, t, HANGER_R, 4, Vector2(1.0, e), Vector2(2.0, e))
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = ROPE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("albedo", ROPE_COL)
	m.set_shader_parameter("n", n)
	m.set_shader_parameter("across", Vector3(0, 0, 1) if d.axis == "x" else Vector3(1, 0, 0))
	m.set_shader_parameter("lever", RH)
	m.set_shader_parameter("mid", _at(d, 0.5, 0.0, 0.0))
	m.set_shader_parameter("wind", Wind.DIR)
	m.set_shader_parameter("amp", ROPE_SWAY)
	var still := PackedVector2Array()
	still.resize(24)
	m.set_shader_parameter("deck", still)
	var mi := MeshInstance3D.new()
	mi.name = "Ropes"
	mi.mesh = mesh
	mi.material_override = m
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.custom_aabb = mesh.get_aabb().grow(1.0)
	add_child(mi)
	d.rope = m

## a round tube from a to b (`sides` round), `ta`/`tb` how far along the span each end is (UV.x), `ka`/`kb` what each
## end is (UV2: kind, side) for the shader
func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ta: float, tb: float, r: float, sides: int, ka: Vector2, kb: Vector2) -> void:
	var ax := (b - a).normalized()
	var side := ax.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(ax).normalized()
	for k in sides:
		var a0 := float(k) / sides * TAU
		var a1 := float(k + 1) / sides * TAU
		var n0 := side * cos(a0) + up * sin(a0)
		var n1 := side * cos(a1) + up * sin(a1)
		for c in [[a, n0, ta, ka], [b, n1, tb, kb], [b, n0, tb, kb], [a, n0, ta, ka], [a, n1, ta, ka], [b, n1, tb, kb]]:
			st.set_normal(c[1])
			st.set_uv(Vector2(c[2], 0.0))
			st.set_uv2(c[3])
			st.add_vertex((c[0] as Vector3) + (c[1] as Vector3) * r)

## the planks' dips and leans into the span's rope material
func _deck(d: Dictionary) -> void:
	var m: ShaderMaterial = d.rope
	if m == null:
		return
	var arr := PackedVector2Array()
	arr.resize(24)
	var ps: Array = d.planks
	for i in mini(ps.size(), 24):
		arr[i] = Vector2(float(ps[i].off), float(ps[i].roll))
	m.set_shader_parameter("deck", arr)

## each plank's collider box: the same box as an AnimatableBody3D, which carries whoever stands on it as it moves
func _bodies(v: Node3D) -> void:
	var at := {}
	for n in v.get_children():
		if n is StaticBody3D and not n is AnimatableBody3D:
			at[_key((n as Node3D).position)] = n
	for d in spans:
		for pl in d.planks:
			var old: StaticBody3D = at.get(_key(pl.rest))
			if old == null:
				continue
			var body := AnimatableBody3D.new()
			body.name = "Plank"
			body.set_meta("surface", "wood")   # (footsteps, 8 Dec)
			body.collision_layer = old.collision_layer
			body.collision_mask = old.collision_mask
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = (pl.box as AABB).size
			cs.shape = sh
			body.add_child(cs)
			body.position = pl.rest
			add_child(body)
			pl.body = body
			v.remove_child(old)
			old.queue_free()

func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))

## lift every triangle that lies wholly inside a plank's box out of the look's meshes into that plank's own
func _lift_faces(v: Node3D, look: Node3D) -> void:
	var all := AABB()
	var first := true
	for d in spans:
		for pl in d.planks:
			all = (pl.box as AABB) if first else all.merge(pl.box)
			first = false
	if first:
		return
	all = all.grow(0.1)
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm == "valley_ground" or nm.begins_with("rock_") or not mi.mesh is ArrayMesh:
			continue
		var xf := _xf_to(mi, v)
		var src := mi.mesh as ArrayMesh
		if not (xf * src.get_aabb()).intersects(all):
			continue
		var out := ArrayMesh.new()
		var cut := false
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var mat := src.surface_get_material(si)
			if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr)
				out.surface_set_material(si, mat)
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
			var keep := PackedInt32Array()
			var took := {}   # plank (its place in _all) -> its triangles' indices
			for t in range(0, idx.size(), 3):
				var p0 := xf * vs[idx[t]]
				var pi := _plank_at(p0) if all.has_point(p0) else -1
				if pi >= 0:
					var g := (_all[pi].box as AABB).grow(0.03)
					if g.has_point(xf * vs[idx[t + 1]]) and g.has_point(xf * vs[idx[t + 2]]):
						var tri: PackedInt32Array = took.get(pi, PackedInt32Array())   # (packed arrays copy: put it back)
						tri.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
						took[pi] = tri
						faces += 1
						continue
				keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
			if not took.is_empty():
				cut = true
				for pi: int in took:
					_all[pi].surf.append([mat, _sub(arr, took[pi], xf, _all[pi].rest)])
				if keep.is_empty():
					keep = PackedInt32Array([0, 0, 0])   # (keeps the surface, so its index and override material stay put)
				arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(si, mat)
		if cut:
			mi.mesh = out

## the plank whose (slightly grown) box has this point in it (its place in _all), or -1
func _plank_at(p: Vector3) -> int:
	for i in _all.size():
		if (_all[i].box as AABB).grow(0.03).has_point(p):
			return i
	return -1

## the given triangles as arrays of their own (no index), moved from the mesh's space to the plank's
func _sub(arr: Array, idx: PackedInt32Array, xf: Transform3D, pivot: Vector3) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var v2 := PackedVector3Array()
	for i in idx:
		v2.append(xf * vs[i] - pivot)
	out[Mesh.ARRAY_VERTEX] = v2
	if arr[Mesh.ARRAY_NORMAL] != null:
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var n2 := PackedVector3Array()
		for i in idx:
			n2.append((xf.basis * ns[i]).normalized())
		out[Mesh.ARRAY_NORMAL] = n2
	if arr[Mesh.ARRAY_TANGENT] != null:
		var ts: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
		var t2 := PackedFloat32Array()
		for i in idx:
			var t := (xf.basis * Vector3(ts[i * 4], ts[i * 4 + 1], ts[i * 4 + 2])).normalized()
			t2.append_array(PackedFloat32Array([t.x, t.y, t.z, ts[i * 4 + 3]]))
		out[Mesh.ARRAY_TANGENT] = t2
	for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arr[k] != null:
			var us: PackedVector2Array = arr[k]
			var u2 := PackedVector2Array()
			for i in idx:
				u2.append(us[i])
			out[k] = u2
	if arr[Mesh.ARRAY_COLOR] != null:
		var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var c2 := PackedColorArray()
		for i in idx:
			c2.append(cs[i])
		out[Mesh.ARRAY_COLOR] = c2
	return out

## a node's transform in `top`'s space
func _xf_to(n: Node3D, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != top:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

# ---------------------------------------------------------------- the match

func tick(dt: float, fighters: Array) -> void:
	_t += dt
	for d in spans:
		d.w = []
	for f in fighters:
		if not is_instance_valid(f) or not f.alive:
			continue
		var p: Vector3 = f.global_position
		for d in spans:
			var al := p.x if d.axis == "x" else p.z
			var cr := (p.z if d.axis == "x" else p.x) - float(d.c)
			if al < float(d.a0) or al > float(d.a1) or absf(cr) > HALF + 0.3:
				continue
			var top := _top_at(d, al)
			if p.y - top > 0.35 or p.y - top < -0.3:   # (in the air over it, or under it)
				continue
			var fv: Vector3 = f.velocity if "velocity" in f else Vector3.ZERO
			d.w.append(Vector3(al, clampf(cr / HALF, -1.0, 1.0), clampf(Vector2(fv.x, fv.z).length() / 6.0, 0.0, 1.0)))
			on_frames += 1
	for d in spans:
		if d.still and d.w.is_empty():
			continue
		_rope_creak(d, dt)
		var still := true
		var ps: Array = d.planks
		var span_len := float(d.a1) - float(d.a0)
		var damp := C if not d.w.is_empty() else C_OFF
		for i in ps.size():
			var pl: Dictionary = ps[i]
			var tgt := 0.0
			var rt := 0.0
			var yt := 0.0
			var held := false
			for w: Vector3 in d.w:
				var ds := absf(float(pl.s) - w.x)
				var k := clampf(1.0 - ds / REACH, 0.0, 1.0)
				k = k * k * (3.0 - 2.0 * k)
				tgt += DIP * k + SAG * sin(PI * (w.x - float(d.a0)) / span_len) * maxf(0.0, 1.0 - ds / SAG_REACH)
				var shake := RATTLE * k * (0.35 + 0.65 * w.z)   # (a little even standing still)
				rt += ROLL * k * w.y + shake * sin(_t * RATTLE_HZ * TAU * 0.5 + float(pl.ph))
				yt += shake * sin(_t * RATTLE_HZ * TAU * 0.37 + float(pl.ph) * 1.7)
				held = held or ds < 0.64
			tgt = minf(tgt, DIP * 2.0)
			rt = clampf(rt, -ROLL - RATTLE, ROLL + RATTLE)
			if held and not pl.held:   # stepped onto: a knock down and a random jolt
				pl.vel = float(pl.vel) - KICK
				pl.rvel = float(pl.rvel) + randf_range(-KICK_TURN, KICK_TURN)
				pl.yvel = float(pl.yvel) + randf_range(-KICK_TURN, KICK_TURN)
				kicks += 1
				if _t >= float(d.knock_t):
					d.knock_t = _t + KNOCK_GAP
					knocks += 1
					Sfx.play(self, "plank%d" % (1 + randi() % 3), (pl.rest as Vector3) + Vector3(0, float(pl.off), 0), -3.0, 1.0, PLANK_RANGE, 0.08)
			pl.held = held
			var na: float = ps[maxi(i - 1, 0)].off
			var nb: float = ps[mini(i + 1, ps.size() - 1)].off
			var pull := COUPLE * ((na + nb) * 0.5 - float(pl.off))   # the neighbours' tug: a ripple along the span
			pl.vel = float(pl.vel) + (K * (-tgt - float(pl.off)) + pull - damp * float(pl.vel)) * dt
			pl.off = float(pl.off) + float(pl.vel) * dt
			pl.rvel = float(pl.rvel) + (K * (rt - float(pl.roll)) - damp * float(pl.rvel)) * dt
			pl.roll = float(pl.roll) + float(pl.rvel) * dt
			pl.yvel = float(pl.yvel) + (K * (yt - float(pl.yaw)) - damp * float(pl.yvel)) * dt
			pl.yaw = float(pl.yaw) + float(pl.yvel) * dt
			if absf(float(pl.off)) > 0.0005 or absf(float(pl.vel)) > 0.002 or absf(float(pl.roll)) > 0.0005 or absf(float(pl.yaw)) > 0.0005 or tgt > 0.0:
				still = false
		for i in ps.size():   # each plank follows the dip's slope along the span, and leans across it
			var pl: Dictionary = ps[i]
			var pa: Dictionary = ps[maxi(i - 1, 0)]
			var pb: Dictionary = ps[mini(i + 1, ps.size() - 1)]
			var ds := float(pb.s) - float(pa.s)
			var g := (float(pb.off) - float(pa.off)) / ds if ds > 0.01 else 0.0
			var b: Basis
			if d.axis == "x":
				b = Basis(Vector3.UP, float(pl.yaw)) * Basis(Vector3.BACK, atan(g)) * Basis(Vector3.RIGHT, float(pl.roll))
			else:
				b = Basis(Vector3.UP, float(pl.yaw)) * Basis(Vector3.RIGHT, -atan(g)) * Basis(Vector3.BACK, -float(pl.roll))
			var xf := Transform3D(b, (pl.rest as Vector3) + Vector3(0, float(pl.off), 0))
			if pl.mi:
				(pl.mi as Node3D).transform = xf
			if pl.body:
				(pl.body as Node3D).transform = xf
		d.still = still
		if still:   # back to rest exactly
			for pl in ps:
				pl.off = 0.0
				pl.vel = 0.0
				pl.roll = 0.0
				pl.rvel = 0.0
				pl.yaw = 0.0
				pl.yvel = 0.0
				pl.held = false
				if pl.mi:
					(pl.mi as Node3D).transform = Transform3D(Basis.IDENTITY, pl.rest)
				if pl.body:
					(pl.body as Node3D).transform = Transform3D(Basis.IDENTITY, pl.rest)
		_deck(d)   # (8 Dec) the hand ropes give with the planks

## the ropes creak under whoever's on the span: every 0.6-1.8 s, sooner and louder the faster they move, from beside
## the walker (where the hand rope takes the pull)
func _rope_creak(d: Dictionary, dt: float) -> void:
	if d.w.is_empty():
		return
	var w: Vector3 = d.w[0]
	for o: Vector3 in d.w:
		if o.z > w.z:
			w = o
	d.creak_t = float(d.creak_t) - dt * (0.6 + 1.4 * w.z)
	if float(d.creak_t) > 0.0:
		return
	d.creak_t = randf_range(0.9, 1.8)
	creaks += 1
	var side := (1.0 if randf() < 0.5 else -1.0) * HALF
	var y := _top_at(d, w.x) + 0.9
	var at := Vector3(w.x, y, float(d.c) + side) if d.axis == "x" else Vector3(float(d.c) + side, y, w.x)
	Sfx.play(self, "rope_creak", at, -9.0 + 6.0 * w.z, randf_range(0.85, 1.15), ROPE_RANGE)

## the top of the plank under this point along the span, as it is now
func _top_at(d: Dictionary, al: float) -> float:
	var best: Dictionary = d.planks[0]
	for pl in d.planks:
		if absf(float(pl.s) - al) < absf(float(best.s) - al):
			best = pl
	return (best.box as AABB).end.y + float(best.off)

## how far the plank nearest this point is down now (the check)
func dip_at(p: Vector3) -> float:
	for d in spans:
		var al := p.x if d.axis == "x" else p.z
		if al < float(d.a0) or al > float(d.a1):
			continue
		var best: Dictionary = d.planks[0]
		for pl in d.planks:
			if absf(float(pl.s) - al) < absf(float(best.s) - al):
				best = pl
		return -float(best.off)
	return 0.0
