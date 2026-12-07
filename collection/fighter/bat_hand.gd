extends RefCounted
## The first-person hand on the bat (Pete, 7 Dec: "the hand that holds the bat looks nothing like a hand"): a chunky
## glove in your colour gripping the handle. Four fingers curled round it with knuckles, the thumb laid across them,
## the heel of the palm, a cuff, and a sleeve that runs off the screen to where your elbow would be. It was three
## capsules stuck on the handle. Seen close and all round in docs/screenshots/bat_hand_7dec/.
##
## Built in the bat's own space (weapon_model.gd's "Bat": the handle runs up +Y through the origin), as a right hand
## swinging forehand: the palm faces +Z (the side you see), the back of the hand is behind the handle, the wrist is
## out at +X. make() gives the node to add under "Bat"; aim() turns the sleeve to the elbow each frame, so the arm
## stays put while the bat swings.

const WeaponModel := preload("res://weapons/weapon_model.gd")

const WRIST := Vector3(0.102, -0.014, -0.036)   # where the sleeve joins, in the bat's space
const ELBOW := Vector3(0.52, -0.62, -0.02)      # where the sleeve goes to, in the camera's space (low, right, behind the glass)
const FINGERS := [   # [height up the handle, thickness, how far round it reaches (degrees)]: index, middle, ring, little
	[0.0475, 0.0165, 302.0], [0.0160, 0.0172, 306.0], [-0.0160, 0.0165, 302.0], [-0.0462, 0.0148, 294.0]]
const JOINTS := [148.0, 208.0, 258.0]   # where the knuckles come round the handle (degrees)

static var _meshes := {}

class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var i := PackedInt32Array()

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

## the handle's radius (tape and all) at a height up the bat
static func _handle(y: float) -> float:
	return WeaponModel._bat_prof(y / WeaponModel.BAT_LEN + 0.12) * WeaponModel.BAT_RK + 0.0025

## a round tube through pts, with its own radius at each, closed with rounded ends
static func _tube(g: Geo, pts: PackedVector3Array, rad: PackedFloat32Array, seg: int = 14) -> void:
	var p := PackedVector3Array()
	var r := PackedFloat32Array()
	var last := pts.size() - 1
	var t0 := (pts[1] - pts[0]).normalized()
	var t1 := (pts[last] - pts[last - 1]).normalized()
	for a in [PI * 0.5, 1.15, 0.75, 0.38]:
		p.append(pts[0] - t0 * rad[0] * sin(a))
		r.append(maxf(0.00002, rad[0] * cos(a)))
	p.append_array(pts)
	r.append_array(rad)
	for a in [0.38, 0.75, 1.15, PI * 0.5]:
		p.append(pts[last] + t1 * rad[last] * sin(a))
		r.append(maxf(0.00002, rad[last] * cos(a)))
	var base := g.v.size()
	var m := p.size()
	var u := Vector3.ZERO
	for k in m:
		var a0 := p[maxi(0, k - 1)]
		var a1 := p[mini(m - 1, k + 1)]
		var t := (a1 - a0).normalized()
		if k == 0:
			u = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			u = (u - t * u.dot(t)).normalized()
		var w := t.cross(u)
		var slope := (r[mini(m - 1, k + 1)] - r[maxi(0, k - 1)]) / maxf(0.00001, (a1 - a0).length())
		for j in seg:
			var an := TAU * float(j) / seg
			var out := u * cos(an) + w * sin(an)
			g.v.append(p[k] + out * r[k])
			g.n.append((out - t * slope).normalized())
	for k in m - 1:
		for j in seg:
			var a := base + k * seg + j
			var b := base + k * seg + (j + 1) % seg
			var c := base + (k + 1) * seg + (j + 1) % seg
			var d := base + (k + 1) * seg + j
			g.i.append_array(PackedInt32Array([a, d, b, b, d, c]))

static func _pw(x: float, e: float) -> float:
	return signf(x) * pow(absf(x), e)

## a rounded lump: an ellipsoid with half-axes b (its columns) about c; e under 1 squares it off towards a box
static func _blob(g: Geo, c: Vector3, b: Basis, e: float = 1.0, lat: int = 14, lon: int = 24) -> void:
	var base := g.v.size()
	var nb := b.inverse().transposed()
	for a in lat + 1:
		var th := -PI * 0.5 + PI * float(a) / lat
		for k in lon:
			var ph := TAU * float(k) / lon
			var s := Vector3(_pw(cos(th), e) * _pw(cos(ph), e), _pw(sin(th), e), _pw(cos(th), e) * _pw(sin(ph), e))
			var q := 2.0 / e - 1.0
			var gr := Vector3(_pw(s.x, q), _pw(s.y, q), _pw(s.z, q))
			g.v.append(c + b * s)
			g.n.append((nb * gr).normalized() if gr.length() > 0.0001 else (b * s).normalized())
	for a in lat:
		for k in lon:
			var p0 := base + a * lon + k
			var p1 := base + a * lon + (k + 1) % lon
			var p2 := base + (a + 1) * lon + (k + 1) % lon
			var p3 := base + (a + 1) * lon + k
			g.i.append_array(PackedInt32Array([p0, p1, p3, p1, p2, p3]))

## a smooth line through the control points (Catmull-Rom), n steps between each pair
static func _spline(cp: Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in cp.size() - 1:
		var p0: Vector3 = cp[maxi(0, k - 1)]
		var p1: Vector3 = cp[k]
		var p2: Vector3 = cp[k + 1]
		var p3: Vector3 = cp[mini(cp.size() - 1, k + 2)]
		for s in n:
			var t := float(s) / n
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(cp[cp.size() - 1])
	return out

static func _glove() -> ArrayMesh:
	var g := Geo.new()
	# the four fingers: each starts in the back of the hand behind the handle, comes round the far side and curls
	# back over the front, standing a little proud at each knuckle
	for f in FINGERS:
		var y: float = f[0]
		var rf: float = f[1]
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var steps := 30
		for k in steps + 1:
			var u := float(k) / steps
			var ps := lerpf(96.0, float(f[2]), u)
			var knuckle := 0.0
			for jt in JOINTS:
				knuckle += exp(-pow((ps - float(jt)) / 13.0, 2.0))
			var rho := (_handle(y) + rf * 0.9) * (1.0 + 0.12 * knuckle)
			pts.append(Vector3(cos(deg_to_rad(ps)) * rho, y, -sin(deg_to_rad(ps)) * rho))
			rad.append(rf * (1.0 + 0.05 * knuckle) * (1.0 - 0.14 * smoothstep(0.78, 1.0, u)))
		_tube(g, pts, rad)
	# the back of the hand, behind the handle, from the knuckles to the wrist
	_blob(g, Vector3(0.030, 0.001, -0.052), Basis(Vector3(0.066, 0, 0), Vector3(0, 0.068, 0), Vector3(0, 0, 0.0215)), 0.6)
	# the palm against the handle: one pad from the ball of the thumb down to the heel, and the ball itself
	_blob(g, Vector3(0.060, 0.000, -0.006), Basis(Vector3(0.034, 0, 0), Vector3(0, 0.066, 0), Vector3(0, 0, 0.038)), 0.78)
	_blob(g, Vector3(0.054, 0.036, 0.012), Basis(Vector3(0.029, 0, 0), Vector3(0, 0.034, 0), Vector3(0, 0, 0.030)))
	# the wrist: a ball, so the cuff meets it in a clean ring whichever way the arm is turned
	_blob(g, WRIST, Basis(Vector3(0.041, 0, 0), Vector3(0, 0.041, 0), Vector3(0, 0, 0.041)))
	# the thumb: from its ball up over the fingertips and down across the first two fingers, pressed onto them
	var tp := _spline([Vector3(0.062, 0.040, 0.006), Vector3(0.046, 0.059, 0.046), Vector3(0.016, 0.052, 0.070),
		Vector3(-0.012, 0.036, 0.071), Vector3(-0.030, 0.021, 0.064)], 6)
	var tr := PackedFloat32Array()
	for k in tp.size():
		var u := float(k) / (tp.size() - 1)
		tr.append(lerpf(0.0225, 0.0180, u) * (1.0 + 0.07 * exp(-pow((u - 0.55) / 0.12, 2.0))))
	_tube(g, tp, tr, 16)
	return g.mesh()

## the hand (glove, cuff and sleeve) for the first-person bat; add it under the bat's "Bat" node
static func make(colour: Color) -> Node3D:
	if _meshes.is_empty():
		var cuff := Geo.new()
		_tube(cuff, PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, 0.02, 0), Vector3(0, 0.04, 0), Vector3(0, 0.075, 0)]), PackedFloat32Array([0.030, 0.0415, 0.0445, 0.0475]), 20)   # (it starts inside the wrist's ball and comes out of it steeply: a clean edge)
		var rim := PackedVector3Array()   # its rolled edge
		var rim_r := PackedFloat32Array()
		for k in 29:
			var an := TAU * float(k) / 28.0
			rim.append(Vector3(cos(an) * 0.0485, 0.080, sin(an) * 0.0485))
			rim_r.append(0.0075)
		_tube(cuff, rim, rim_r, 10)
		var sleeve := Geo.new()
		_tube(sleeve, PackedVector3Array([Vector3(0, 0.03, 0), Vector3(0, 0.30, 0), Vector3(0, 0.70, 0)]), PackedFloat32Array([0.037, 0.046, 0.054]), 20)
		_meshes = {"glove": _glove(), "cuff": cuff.mesh(), "sleeve": sleeve.mesh()}
	var hand := Node3D.new()
	hand.name = "Hand"
	var arm := Node3D.new()
	arm.name = "Arm"
	hand.add_child(arm)
	for part in [["glove", hand, colour, 0.5], ["cuff", arm, colour.darkened(0.45), 0.6], ["sleeve", arm, Color(0.085, 0.09, 0.105), 0.85]]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[2]
		mat.roughness = part[3]
		var mi := MeshInstance3D.new()
		mi.name = String(part[0]).capitalize()
		mi.mesh = _meshes[part[0]]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(part[1] as Node3D).add_child(mi)
	aim(hand, Transform3D(Basis.IDENTITY, Vector3(0.3, -0.3, -0.45)), 1.0)
	return hand

## turn the sleeve from the wrist to the elbow. in_view: the bat's transform in the camera's space (the view model's
## times the "Bat" node's); zoom: the view model's own push-out when the view zooms
static func aim(hand: Node3D, in_view: Transform3D, zoom: float) -> void:
	var arm := hand.get_node_or_null("Arm") as Node3D
	if arm == null:
		return
	var d := (in_view.affine_inverse() * (ELBOW * zoom) - WRIST).normalized()
	var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	arm.transform = Transform3D(Basis(x, d, x.cross(d)), WRIST)
