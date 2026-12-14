extends RefCounted
## The first-person hands (Pete, 7 Dec: "the hand that holds the bat looks nothing like a hand"; then "hands need to
## hold all guns rather than random floating" and "no one has blue hands"). One hand shape, in your character's own
## hand colour, with a cuff and a sleeve in their own sleeve colour running off the screen to where the elbow would
## be: four fingers curled round a handle with knuckles, the thumb, the heel of the palm. It is on the bat's handle,
## on every gun's grip, and (the left one, its mirror image) under or on every gun's front end.
##
## The hand is modelled on the bat's handle (R0 across, running up +Y through the origin) as a right hand: the palm
## faces +Z, the back of the hand is behind the handle at -Z, the wrist is out at +X, the thumb side is +Y. For a
## gun it is squeezed onto that gun's grip (GUNS: how deep, how wide, where) and made smaller. add() puts the hands
## on a first-person weapon; aim() turns each sleeve to its elbow every frame, so the arms stay put while the weapon
## moves; bat_pose() is the bat's swing.

const WeaponModel := preload("res://weapons/weapon_model.gd")

const R0 := 0.03                                # the handle the hand is modelled on
const WRIST := Vector3(0.102, -0.014, -0.036)   # where the sleeve joins the modelled hand
const FINGERS := [   # [height up the handle, thickness, how far round it reaches (degrees)]: index, middle, ring, little
	[0.0475, 0.0165, 302.0], [0.0160, 0.0172, 306.0], [-0.0160, 0.0165, 302.0], [-0.0462, 0.0148, 294.0]]
const JOINTS := [148.0, 208.0, 258.0]   # where the knuckles come round the handle (degrees)
# the hold on a pistol: the middle, ring and little fingers round the grip, slimmer, under the trigger guard; the
# index finger and the thumb are their own shapes (_model)
const PISTOL_FINGERS := [[0.0160, 0.0150, 300.0], [-0.0150, 0.0145, 298.0], [-0.0440, 0.0130, 292.0]]

const SKIN := Color(0.89, 0.72, 0.58)           # for a fighter with no character model
const SLEEVE := Color(0.085, 0.09, 0.105)
const GUN_SIZE := 0.76                          # the hand on a gun, against the one on the bat's thick handle
const ELBOW_R := Vector3(0.42, -0.64, 0.02)     # the elbows with a gun, in the camera's space (low, wide, behind the glass)
const ELBOW_L := Vector3(-0.30, -0.64, -0.04)
const BAT_REST := Vector3(0.30, -0.27, -0.47)   # the bat's handle at rest, in the camera's space
const BINOS_HAND := Vector3(0.036, -0.012, -0.02)   # (Hide & Seek's binoculars) the right hand under the right barrel, in their space
const BINOS_GRIP := Vector3(0.033, 0.031, 0.8)       # its half width, half height and size
const BINOS_ELBOW := Vector3(0.3, -0.64, 0.05)       # the right elbow, in the camera's space

## Where the hands go on each gun, in the gun's own space (it points down -Z; metres), from cutting each model:
## "r": the right hand on the grip: [height, how far back, the grip's rake in degrees (its foot further back), half
##      its depth front to back, half its width]
## "l": the left hand: ["grip", ...the same five] on a front grip or the magazine; ["cup", height of the middle of
##      the front end, how far forward (as z), half its width, half its height] holding it from underneath;
##      none: the pistols are held in the right hand alone (two hands wrapped on one small grip were a lump)
## "s": the hands' size on this gun, if not GUN_SIZE
## "hold": "pistol": the pistols' own hold (Pete, 7 Dec: "the hands shouldn't be bigger than the pistols", and they
##      were the weakest of the hands): a slimmer hand sized to the grip, three fingers round it under the trigger
##      guard, the index finger out along the side to the trigger, the thumb lying forward along the other side. Its
##      height is the hand's middle, set so the index finger is at the trigger. (Pete, 8 Dec: "slightly smaller for
##      pistols": each about an eighth smaller again)
const GUNS := {
	"mp5": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.015, -0.239, 0.022, 0.023]},
	"uzi": {"r": [-0.068, 0.030, 0.0, 0.040, 0.019], "l": ["cup", 0.014, -0.114, 0.024, 0.021]},
	"vector": {"r": [-0.086, 0.046, 14.0, 0.035, 0.018], "l": ["grip", -0.090, -0.115, 0.0, 0.045, 0.021]},
	"p90": {"r": [-0.066, 0.025, 0.0, 0.026, 0.025], "l": ["grip", -0.062, -0.060, 0.0, 0.022, 0.025]},
	"ump": {"r": [-0.092, 0.036, 12.0, 0.035, 0.018], "l": ["cup", 0.000, -0.172, 0.024, 0.026]},
	"sting": {"r": [-0.074, 0.040, 13.0, 0.034, 0.014], "l": ["grip", -0.100, -0.107, -5.0, 0.027, 0.012], "s": 0.52, "hold": "pistol"},
	"crossbow": {"r": [-0.062, 0.042, 15.0, 0.028, 0.021], "l": ["cup", 0.000, -0.229, 0.030, 0.030]},
	"shotgun": {"r": [-0.092, 0.032, 14.0, 0.036, 0.018], "l": ["cup", 0.010, -0.239, 0.029, 0.027]},
	"rocket": {"r": [-0.046, 0.027, 0.0, 0.027, 0.017], "l": ["grip", -0.038, -0.175, 0.0, 0.027, 0.016]},
	"aug": {"r": [-0.100, 0.050, 12.0, 0.030, 0.018], "l": ["grip", -0.072, -0.200, 0.0, 0.022, 0.021]},
	"akm": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", -0.005, -0.216, 0.024, 0.026]},
	"m4": {"r": [-0.092, 0.040, 12.0, 0.036, 0.018], "l": ["cup", -0.005, -0.252, 0.024, 0.026]},
	"sniper": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},
	"rainbow": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},   # (the HDR in gold)
	# 1v1's other snipers (11 Dec): the HDR's hands, the left under each one's handguard (tools/gun_export/ puts every
	# grip at GUN_GRIP)
	"scout": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},
	"reaper": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},
	"titan": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},
	"vanguard": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},
	"phantom": {"r": [-0.092, 0.040, 14.0, 0.036, 0.018], "l": ["cup", 0.006, -0.250, 0.019, 0.019]},
	"pistol": {"r": [-0.056, -0.010, 8.0, 0.042, 0.024], "s": 0.48, "hold": "pistol"},
	"revolver": {"r": [-0.071, 0.006, 6.0, 0.029, 0.019], "s": 0.45, "hold": "pistol"},
}

## no hands on the SMGs and the rifles while aimed (Pete, 10 Dec: "I don't really think we need to show hands on
## ARs/SMGs at all, it doesn't really add anything ... I meant we don't need to show hands when ADSing"): they go as the
## gun comes up to the eye and come back as it goes down (fighter.gd _update_view). The other guns keep theirs aimed.
const AIMED_NO_HANDS := ["mp5", "uzi", "vector", "p90", "ump", "sting", "aug", "akm", "m4"]

static var _meshes := {}    # shape key -> [glove mesh, its wrist]; "cuff", "sleeve" -> mesh
static var _colours := {}   # character id -> {"skin": Color, "sleeve": Color}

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

## the bat handle's radius (tape and all) at a height up the bat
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

## the modelled hand squeezed onto another handle: half-depth a (along X), half-width b (along Z), a rounded
## rectangle; everything standing off the handle keeps its distance from it, times s
static func _fit(p: Vector3, a: float, b: float, s: float) -> Vector3:
	var r := Vector2(p.x, p.z).length()
	if r < 0.00001:
		return Vector3(0, p.y * s, 0)
	var c := p.x / r
	var sn := p.z / r
	var on := pow(pow(absf(c) / a, 3.0) + pow(absf(sn) / b, 3.0), -1.0 / 3.0)   # the handle's edge that way
	var nr := on * r / R0 if r < R0 else on + (r - R0) * s
	return Vector3(c * nr, p.y * s, sn * nr)

## the hand. a, b: the handle's half-depth and half-width (0: the bat's own handle); s: its size; wrap: how far
## round the fingers go at most (degrees); along: the thumb lies along the handle (not across the fingers);
## left: the left hand (the mirror image); pistol: the pistols' hold. Returns [mesh, where the wrist is]
static func _glove(a: float, b: float, s: float, wrap: float, along: bool, left: bool, pistol := false) -> Array:
	var key := "%.4f|%.4f|%.3f|%.0f|%s|%s|%s" % [a, b, s, wrap, along, left, pistol]
	if _meshes.has(key):
		return _meshes[key]
	# the hand as modelled, before it is fitted to this handle: made once for each way of holding and kept
	var bkey := "base|%s|%.0f|%s|%s" % [a <= 0.0, wrap, along, pistol]
	if not _meshes.has(bkey):
		_meshes[bkey] = _model(a <= 0.0, wrap, along, pistol)
	var g := Geo.new()
	g.v = (_meshes[bkey] as Geo).v.duplicate()   # (packed arrays are shared unless copied)
	g.n = (_meshes[bkey] as Geo).n.duplicate()
	g.i = (_meshes[bkey] as Geo).i.duplicate()
	var wrist := WRIST
	if a > 0.0:   # onto this handle: every point moved, and its normal turned with the surface there
		var a3 := a * a * a
		var b3 := b * b * b
		for k in g.v.size():
			var p := g.v[k]
			var r := sqrt(p.x * p.x + p.z * p.z)
			if r < 0.00001:
				g.v[k] = Vector3(0, p.y * s, 0)
				continue
			var c := p.x / r
			var sn := p.z / r
			var f3 := absf(c * c * c) / a3 + absf(sn * sn * sn) / b3
			var on := pow(f3, -1.0 / 3.0)                      # the handle's edge that way
			var don := -on / f3 * (sn * absf(sn) * c / b3 - c * absf(c) * sn / a3)   # and how it changes round the handle
			var inside := r < R0
			var nr := on * r / R0 if inside else on + (r - R0) * s
			var kr := on / R0 if inside else s
			var gr := don * (r / R0 if inside else 1.0)
			g.v[k] = Vector3(c * nr, p.y * s, sn * nr)
			# the normal, by how the surface there was stretched: out from the handle, round it, and up it
			var nn := g.n[k]
			var n_out := (nn.x * c + nn.z * sn) / kr
			var n_round := (-nn.x * sn + nn.z * c) * r / nr - gr * n_out / nr
			g.n[k] = Vector3(c * n_out - sn * n_round, nn.y / s, sn * n_out + c * n_round).normalized()
		wrist = _fit(WRIST, a, b, s)
	# the wrist: a ball, so the cuff meets it in a clean ring whichever way the arm is turned
	_blob(g, wrist, Basis.from_scale(Vector3.ONE * (0.036 if pistol else 0.041) * s), 1.0, 10, 18)
	if left:
		for k in g.v.size():
			g.v[k].z = -g.v[k].z
			g.n[k].z = -g.n[k].z
		for k in range(0, g.i.size(), 3):
			var tmp := g.i[k + 1]
			g.i[k + 1] = g.i[k + 2]
			g.i[k + 2] = tmp
		wrist.z = -wrist.z
	_meshes[key] = [g.mesh(), wrist]
	return _meshes[key]

## the modelled hand on the R0 handle (bat: on the bat's own, which thickens up its length)
static func _model(bat: bool, wrap: float, along: bool, pistol := false) -> Geo:
	var g := Geo.new()
	# the four fingers: each starts in the back of the hand behind the handle, comes round the far side and curls
	# back over the front, standing a little proud at each knuckle
	for f in (PISTOL_FINGERS if pistol else FINGERS):
		var y: float = f[0]
		var rf: float = f[1]
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var steps := 30
		var to := minf(float(f[2]), wrap)
		for k in steps + 1:
			var u := float(k) / steps
			var ps := lerpf(96.0, to, u)
			var knuckle := 0.0
			for jt in JOINTS:
				knuckle += exp(-pow((ps - float(jt)) / 13.0, 2.0))
			var rho := ((_handle(y) if bat else R0) + rf * 0.9) * (1.0 + 0.12 * knuckle)
			pts.append(Vector3(cos(deg_to_rad(ps)) * rho, y, -sin(deg_to_rad(ps)) * rho))
			rad.append(rf * (1.0 + 0.05 * knuckle) * (1.0 - 0.14 * smoothstep(0.78, 1.0, u)))
		_tube(g, pts, rad)
	if pistol:
		_pistol_parts(g)
		return g
	# the back of the hand, behind the handle, from the knuckles to the wrist
	_blob(g, Vector3(0.030, 0.001, -0.052), Basis(Vector3(0.066, 0, 0), Vector3(0, 0.068, 0), Vector3(0, 0, 0.0215)), 0.6)
	# the palm against the handle: one pad from the ball of the thumb down to the heel, and the ball itself
	_blob(g, Vector3(0.060, 0.000, -0.006), Basis(Vector3(0.034, 0, 0), Vector3(0, 0.066, 0), Vector3(0, 0, 0.038)), 0.78)
	_blob(g, Vector3(0.054, 0.036, 0.012), Basis(Vector3(0.029, 0, 0), Vector3(0, 0.034, 0), Vector3(0, 0, 0.030)))
	# the thumb, from its ball: up over the fingertips and down across the first two fingers, pressed onto them;
	# or (along) lying forward along the side of the handle
	var tp := _spline([Vector3(0.062, 0.040, 0.006), Vector3(0.046, 0.059, 0.046), Vector3(0.016, 0.052, 0.070),
		Vector3(-0.012, 0.036, 0.071), Vector3(-0.030, 0.021, 0.064)], 6)
	if along:
		tp = _spline([Vector3(0.060, 0.038, 0.004), Vector3(0.054, 0.066, 0.022), Vector3(0.047, 0.088, 0.030), Vector3(0.042, 0.104, 0.032)], 6)
	var tr := PackedFloat32Array()
	for k in tp.size():
		var u := float(k) / (tp.size() - 1)
		tr.append(lerpf(0.0225, 0.0180, u) * (1.0 + 0.07 * exp(-pow((u - 0.55) / 0.12, 2.0))))
	_tube(g, tp, tr, 16)
	return g

## the rest of the hand in the pistols' hold (the three fingers on the grip are made already). The gun points down
## -X here, its right side is -Z and its left side +Z
static func _pistol_parts(g: Geo) -> void:
	# the index finger: from its knuckle forward along the right side, its tip curled in onto the trigger
	var iy := 0.0475
	var ip := _spline([Vector3(0.012, iy, -0.043), Vector3(-0.018, iy, -0.044), Vector3(-0.046, iy + 0.002, -0.041),
		Vector3(-0.068, iy + 0.003, -0.030), Vector3(-0.079, iy + 0.002, -0.013)], 6)
	var ir := PackedFloat32Array()
	for k in ip.size():
		var u := float(k) / (ip.size() - 1)
		ir.append(lerpf(0.0148, 0.0118, u) * (1.0 + 0.06 * exp(-pow((u - 0.42) / 0.09, 2.0)) + 0.05 * exp(-pow((u - 0.76) / 0.08, 2.0))))
	_tube(g, ip, ir)
	# the back of the hand on the right side, the heel of the palm behind the grip, and the ball of the thumb
	_blob(g, Vector3(0.030, 0.004, -0.045), Basis(Vector3(0.060, 0, 0), Vector3(0, 0.063, 0), Vector3(0, 0, 0.016)), 0.6)
	_blob(g, Vector3(0.058, -0.004, -0.006), Basis(Vector3(0.030, 0, 0), Vector3(0, 0.058, 0), Vector3(0, 0, 0.032)), 0.78)
	_blob(g, Vector3(0.052, 0.036, 0.010), Basis(Vector3(0.026, 0, 0), Vector3(0, 0.030, 0), Vector3(0, 0, 0.026)))
	# the thumb: from its ball up over the top of the grip and forward along the left side, high, under the slide
	var tp := _spline([Vector3(0.056, 0.040, 0.008), Vector3(0.036, 0.060, 0.030), Vector3(0.008, 0.068, 0.038),
		Vector3(-0.016, 0.069, 0.038), Vector3(-0.036, 0.067, 0.036)], 6)
	var tr := PackedFloat32Array()
	for k in tp.size():
		var u := float(k) / (tp.size() - 1)
		tr.append(lerpf(0.0190, 0.0142, u) * (1.0 + 0.07 * exp(-pow((u - 0.55) / 0.12, 2.0))))
	_tube(g, tp, tr, 16)

## Drawn in front of the world (Pete, 10 Dec: "when you're carrying a bat (possibly other weapons) they appear to
## disappear through walls, rocks and other solid objects when they shouldn't"). The first-person weapon and hands
## stand 0.3 to 1.2 m out from your eye, so up against a wall, a rock or a door most of the bat or the barrel was
## inside it and not drawn. Every material on them is its own copy with Godot's z clip scale on: the model is drawn
## where it is, in the same light and shadow, but its depth is squeezed to within 17 cm of the eye (the camera's
## 0.05 m near plane / (1 - FRONT)), nearer than anything solid can come to it (your body is 0.45 m round). One copy
## is kept per material, so a weapon switch makes none. The weapon other players see in your hand is left as it is.
const FRONT := 0.7
static var _front := {}   # a material's instance id -> [the material (held, so its id isn't used again), its copy]

## every mesh under a first-person weapon onto in-front copies of its materials; how many surfaces were set
static func in_front(root: Node3D) -> int:
	var n := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.material_override:
			mi.material_override = _front_of(mi.material_override)
			n += 1
		elif mi.mesh:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m:
					mi.set_surface_override_material(s, _front_of(m))
					n += 1
	return n

static func _front_of(m: Material) -> Material:
	var id := m.get_instance_id()
	if _front.has(id):
		return _front[id][1]
	var c: Material = m
	if m is BaseMaterial3D:
		var bm := m.duplicate() as BaseMaterial3D
		bm.use_z_clip_scale = true
		bm.z_clip_scale = FRONT
		c = bm
	elif m is ShaderMaterial and (m as ShaderMaterial).shader:
		# a drawn finish (the Gold skin's glitter): the same two lines Godot writes for its own materials, at the end
		# of the shader's vertex()
		var code: String = (m as ShaderMaterial).shader.code
		var lines := "\n\tPOSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);\n\tPOSITION.z = mix(POSITION.w, POSITION.z, %.2f);\n" % FRONT
		var at := code.find("void vertex()")
		if at < 0:
			code += "\nvoid vertex() {" + lines + "}\n"
		else:
			var i := code.find("{", at)
			var depth := 0
			while i >= 0 and i < code.length():
				if code[i] == "{":
					depth += 1
				elif code[i] == "}":
					depth -= 1
					if depth == 0:
						break
				i += 1
			code = code.substr(0, i) + lines + code.substr(i)
		var sh := Shader.new()
		sh.code = code
		var sm := m.duplicate() as ShaderMaterial
		sm.shader = sh
		c = sm
	_front[id] = [m, c]
	return c

static func _arm_meshes() -> void:
	if _meshes.has("cuff"):
		return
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
	_meshes["cuff"] = cuff.mesh()
	_meshes["sleeve"] = sleeve.mesh()

## one hand with its cuff and sleeve. shape: {"a", "b", "s", "wrap", "along", "left", "pistol"} (all optional: the right hand
## on the bat); elbow: where its sleeve goes to, in the camera's space
static func make(cols: Dictionary, elbow: Vector3, shape := {}) -> Node3D:
	var s := float(shape.get("s", 1.0))
	var gl := _glove(float(shape.get("a", 0.0)), float(shape.get("b", 0.0)), s, float(shape.get("wrap", 360.0)),
		bool(shape.get("along", false)), bool(shape.get("left", false)), bool(shape.get("pistol", false)))
	_arm_meshes()
	var hand := Node3D.new()
	hand.name = "HandL" if bool(shape.get("left", false)) else "Hand"
	hand.set_meta("wrist", gl[1])
	hand.set_meta("size", s)
	hand.set_meta("elbow", elbow)
	var arm := Node3D.new()
	arm.name = "Arm"
	hand.add_child(arm)
	var skin: Color = cols.get("skin", SKIN)
	var sleeve: Color = cols.get("sleeve", SLEEVE)
	for part in [["Glove", gl[0], hand, skin, 0.62], ["Cuff", _meshes["cuff"], arm, sleeve.darkened(0.3), 0.7], ["Sleeve", _meshes["sleeve"], arm, sleeve, 0.85]]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[3]
		mat.roughness = part[4]
		mat.metallic_specular = 0.3
		mat.use_z_clip_scale = true   # (drawn in front of the world, like the weapon it holds: in_front)
		mat.z_clip_scale = FRONT
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = part[1]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# (lit by the bounce light as a moving thing, like the characters: left as static, the house's baked light
		# washed a pale hand out to white)
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		(part[2] as Node3D).add_child(mi)
	return hand

## put the hands on a first-person weapon (weapon_model.gd's make(id, skin, true)); returns them, for aim()
static func add(view_model: Node3D, id: String, cols: Dictionary) -> Array:
	var out: Array = []
	if id == "bat":
		var bat := view_model.find_child("Bat", true, false) as Node3D
		if bat:
			var h := make(cols, Vector3(0.52, -0.62, -0.02))
			bat.add_child(h)
			out.append(h)
		return out
	if id == "binos":   # (Hide & Seek) a hand under each barrel, holding it as the guns' left hand holds a handguard
		var lb := Basis(Vector3(-cos(0.42), 0.0, sin(0.42)), Vector3(-sin(0.42), 0.0, -cos(0.42)), Vector3.ZERO)
		lb.z = lb.x.cross(lb.y)
		var mir := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
		for left in [true, false]:
			var h := make(cols, BINOS_ELBOW * Vector3(-1 if left else 1, 1, 1), {"a": BINOS_GRIP.x, "b": BINOS_GRIP.y, "s": BINOS_GRIP.z, "wrap": 222.0, "along": true, "left": left})
			var b: Basis = lb if left else mir * lb * mir
			h.transform = Transform3D(b, BINOS_HAND * Vector3(-1 if left else 1, 1, 1))
			view_model.add_child(h)
			out.append(h)
		return out
	if not GUNS.has(id):
		return out
	var d: Dictionary = GUNS[id]
	var r: Array = d.r
	var size := float(d.get("s", GUN_SIZE))
	var grip := {"a": float(r[3]), "b": float(r[4]), "s": size, "pistol": String(d.get("hold", "")) == "pistol"}
	var at := _on_grip(float(r[0]), float(r[1]), float(r[2]))
	var rh := make(cols, ELBOW_R, grip)
	rh.transform = at
	view_model.add_child(rh)
	out.append(rh)
	var l: Array = d.get("l", [])
	if l.is_empty():
		return out
	var lh: Node3D
	match String(l[0]):
		"grip":
			lh = make(cols, ELBOW_L, {"a": float(l[4]), "b": float(l[5]), "s": size, "left": true})
			lh.transform = _on_grip(float(l[1]), float(l[2]), float(l[3]))
		"cup":   # under the front end, turned a little so the wrist comes from the left and behind
			lh = make(cols, ELBOW_L, {"a": float(l[3]) * 1.08, "b": float(l[4]), "s": size, "wrap": 222.0, "along": true, "left": true})
			var x := Vector3(-cos(0.42), 0.0, sin(0.42))
			var y := Vector3(-sin(0.42), 0.0, -cos(0.42))
			lh.transform = Transform3D(Basis(x, y, x.cross(y)), Vector3(0.0, float(l[1]), float(l[2])))
	if lh:
		view_model.add_child(lh)
		out.append(lh)
	return out

## a hand on an upright grip: the thumb side up the grip, the wrist behind it, the palm to the left
static func _on_grip(y: float, z: float, rake: float) -> Transform3D:
	var k := deg_to_rad(rake)
	return Transform3D(Basis(Vector3(0, sin(k), cos(k)), Vector3(0, cos(k), -sin(k)), Vector3(-1, 0, 0)), Vector3(0.0, y, z))

## turn a hand's sleeve from its wrist to its elbow. view_model: the weapon on the camera the hand is on (or under);
## zoom: the view model's own push-out when the view zooms
static func aim(hand: Node3D, view_model: Node3D, zoom: float) -> void:
	var arm := hand.get_node_or_null("Arm") as Node3D
	if arm == null:
		return
	var in_view := hand.transform
	var n := hand.get_parent() as Node3D
	while n != null and n != view_model:
		in_view = n.transform * in_view
		n = n.get_parent() as Node3D
	in_view = view_model.transform * in_view
	var wrist: Vector3 = hand.get_meta("wrist")
	var elbow: Vector3 = hand.get_meta("elbow")
	var d := (in_view.affine_inverse() * (elbow * zoom) - wrist).normalized()
	var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	arm.transform = Transform3D(Basis(x, d, x.cross(d)).scaled(Vector3.ONE * float(hand.get_meta("size"))), wrist)

## The bat in first person, in the camera's space: {"basis": the "Bat" node's (its handle up +Y, the hand's wrist
## out at +X), "pos": the handle, "elbow"}. u: how far through a swing (0..1), under 0 when not swinging; back: how
## far back to rest after one (0..1; 1 at rest).
## The swing is right-handed, from the right across to the left (Pete, 7 Dec: "if it's in the right hand it should
## be a swing from right to left"), with the wrist locked (Pete, 8 Dec: "wrists rotate when they should stay fixed,
## swinging a bat should be a straighter motion"): the bat, the hand and the forearm keep the one shape they have at
## rest and the arm carries them round: BAT_DRAW back to the right, then BAT_SWEEP across to the left about one
## axis (BAT_AXIS: upright, leant a little left, so the sweep runs from high on the right to lower on the left)
## while the hand goes across in front of you to the bottom left. The hand leads and the bat trails it, side-on
## across the middle of the screen (in step, the bat pointed away from you there and read as a poke). Then the arm
## tips down out of sight and comes back up on the right.
const BAT_AZ := 38.5       # at rest: degrees round from straight ahead, to the right
const BAT_EL := 28.7       # and degrees up
const BAT_FORE := Vector3(0.36, -0.57, 0.74)   # from the hand to the elbow at rest: down, back and a little out to the right
const BAT_DRAW := 38.0     # degrees the arm turns back to the right before a swing
const BAT_SWEEP := 95.0    # and round to the left from rest by the end of it
const BAT_AXIS := Vector3(-0.208, 0.978, 0.0)  # what the arm turns about (12 degrees left of upright)
static func bat_pose(u: float, back: float) -> Dictionary:
	var turn := 0.0                  # degrees the arm has turned to the left from rest
	var tip := 0.0                   # degrees it is tipped down (coming back)
	var at := Vector3(32.55, 0.558, BAT_REST.y)   # the hand: degrees round to the right, how far out, how high
	var drop := 0.0
	if u >= 0.0:
		var k := smoothstep(0.0, 0.16, u)                  # the draw back
		var w := smoothstep(0.16, 0.80, u)                 # the hand goes across first
		turn = lerpf(-BAT_DRAW * k, BAT_SWEEP, smoothstep(0.34, 0.96, u))   # and the arm brings the bat round after it
		at = Vector3(lerpf(lerpf(at.x, 40.0, k), -36.0, w), at.y + 0.05 * sin(w * PI), lerpf(lerpf(at.z, -0.22, k), -0.40, w))
	elif back < 1.0:
		var b := smoothstep(0.0, 1.0, back)
		turn = lerpf(BAT_SWEEP, 0.0, b)
		tip = 55.0 * sin(b * PI)
		at = Vector3(lerpf(-36.0, at.x, b), at.y, lerpf(-0.40, at.z, b))
		drop = 0.30 * sin(b * PI)
	var a := deg_to_rad(BAT_AZ)
	var e := deg_to_rad(BAT_EL)
	var y := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))
	var x := (BAT_FORE - y * BAT_FORE.dot(y)).normalized()
	var rot := Basis(Vector3.RIGHT, deg_to_rad(-tip)) * Basis(BAT_AXIS.normalized(), deg_to_rad(turn))
	var h := deg_to_rad(at.x)
	var pos := Vector3(sin(h) * at.y, at.z - drop, -cos(h) * at.y)
	return {"basis": rot * Basis(x, y, x.cross(y)), "pos": pos, "elbow": pos + rot * BAT_FORE.normalized() * 0.72}

## a character's own hand and sleeve colours, read off its model: the colour of its texture on the right hand and
## on the right forearm (the middle value of each; about 15 ms, once per character). model: its character_model.gd
static func colours(model: Node3D) -> Dictionary:
	if model == null:
		return {"skin": SKIN, "sleeve": SLEEVE}
	var look: Dictionary = (model.get("meta") as Dictionary).get("_look", {})
	var cid := "%s:%d" % [String(model.get("id")), look.hash()]
	if _colours.has(cid):
		return _colours[cid]
	var got := {"RightHand": [], "RightForeArm": []}
	var skel := model.get("skel") as Skeleton3D
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null or mi.mesh == null or skel == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var img := mat.albedo_texture.get_image()
			if img == null or img.is_empty():
				continue
			if img.is_compressed() and img.decompress() != OK:
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			if arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null or arr[Mesh.ARRAY_TEX_UV] == null:
				continue
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			if uv.is_empty():
				continue
			var per := bones.size() / uv.size()
			var names := {}
			for v in uv.size():
				for k in per:
					if wts[v * per + k] > 0.7:
						var bi := bones[v * per + k]
						if not names.has(bi):
							var nm := String(mi.skin.get_bind_name(bi))
							names[bi] = nm if nm != "" else skel.get_bone_name(mi.skin.get_bind_bone(bi))
						if got.has(names[bi]):
							var c := img.get_pixel(clampi(int(fposmod(uv[v].x, 1.0) * img.get_width()), 0, img.get_width() - 1),
								clampi(int(fposmod(uv[v].y, 1.0) * img.get_height()), 0, img.get_height() - 1))
							(got[names[bi]] as Array).append(c * mat.albedo_color)
	var skin := _middle(got.RightHand, SKIN)
	skin = Color.from_hsv(skin.h, minf(1.0, skin.s * 1.15), skin.v)   # (a flat colour reads paler than the painted hand)
	_colours[cid] = {"skin": skin, "sleeve": _middle(got.RightForeArm, SLEEVE)}
	return _colours[cid]

static func _middle(cols: Array, or_else: Color) -> Color:
	if cols.size() < 8:
		return or_else
	var ch := [[], [], []]
	for c in cols:
		(ch[0] as Array).append(c.r)
		(ch[1] as Array).append(c.g)
		(ch[2] as Array).append(c.b)
	for a in ch:
		(a as Array).sort()
	var m := cols.size() / 2
	return Color(ch[0][m], ch[1][m], ch[2][m])
