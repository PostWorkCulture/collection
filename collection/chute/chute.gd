extends Node3D
## The parachute's canopy (Pete, 18 Dec: "Create a parachute that auto activates when you jump off tall buildings so
## you can glide to where you want smoothly"; one day a battle royale's jump from a plane: fighter.gd open_chute()).
## fighter.gd flies you under it (chute_*); this is what you hang from:
## - a ram-air wing built in code: nine pillowed cells in the title's pink, sun and cyan, arched down to its tips,
##   thick at the front with the cells' mouths open, thin at the back; the fine square weave of ripstop up close
## - its lines from the underside down to two risers, which your hands hold (fighter.gd _hold_now)
## - opening: shot up out of the pack behind you, it snaps out wide with a bounce and surges over you as it fills
## - flying: it banks into your turns, its back edge flutters, faster the faster you go
## - folding (you land, go into water, grab a ladder or a zip, are knocked down, cut it away or are eliminated): it is
##   left where it was, sinks back and down, crumples and is gone
## One per fighter, made the first time it opens (top level: it's placed in the world each frame). One mesh and one
## material for everyone.

const PINK := Color("#ff3fa4")   # (the title's colours, ui/mode_marks.gd)
const SUN := Color("#ffd23f")
const CYAN := Color("#2ee6f0")
const COLS := [CYAN, PINK, SUN, CYAN, PINK, CYAN, SUN, PINK, CYAN]   # the cells, left to right
const LINE_COL := Color(0.93, 0.93, 0.95)

const SPAN_R := 4.6      # m: the radius of the arch across the wing
const ARC := 0.62        # rad either side of the middle: 5.3 m tip to tip, the tips 0.86 m lower
const CHORD := 2.0       # m front to back
const THICK := 0.36      # m at its thickest, a third of the way back
const UP := 3.1          # m from the risers up to the middle of the wing's mean line
const CELLS := 9
const SEG_U := 6         # mesh steps across each cell
const SEG_V := 14        # and front to back
const MOUTH := 0.15      # the underside starts this far back (of the chord): the cells' open mouths
const RISER := 0.27      # m either side of the middle: your hands
const LINE_R := 0.011    # m: the lines' thickness (a radius)
const LINE_V := [0.1, 0.45, 0.8]   # where along the chord they're tied
const LINE_RIBS := [0, 2, 4, 5, 7, 9]   # which ribs (of 0..CELLS)

const OPEN_T := 0.55     # s to open
const FOLD_T := 0.65     # s to fold and be gone

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial

var fighter: Node3D
var _mi: MeshInstance3D
var _open := 0.0          # 0..1 through the opening
var _fold := -1.0         # 0..1 through the fold; -1 not folding
var _fold_xf := Transform3D.IDENTITY
var _surge := 0.0         # the canopy's swing forward and back over you (rad), a spring
var _surge_v := 0.0
var _bank := 0.0
var _flap := 1.0
var risers: Array = [Vector3.ZERO, Vector3.ZERO]   # where your hands go (right, left), in the world

func _init() -> void:
	top_level = true
	visible = false
	_mi = MeshInstance3D.new()
	_mi.mesh = _shared_mesh()
	_mi.material_override = _shared_mat()
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mi)

## open from the pack at `xf` (the riser point, facing the way you're going)
func opened(xf: Transform3D) -> void:
	_open = 0.0
	_fold = -1.0
	_surge = -1.15        # (out behind you and low, swinging up over you)
	_surge_v = 0.0
	_bank = 0.0
	global_transform = xf
	visible = true

## let go of it where it is: it folds away on its own
func fold() -> void:
	if not visible or _fold >= 0.0:
		return
	_fold = 0.0
	_fold_xf = global_transform

## gone at once (a respawn, a reset, a new match)
func drop() -> void:
	visible = false
	_fold = -1.0

func folding() -> bool:
	return _fold >= 0.0

## how far open it is, 0..1 (the tug on the fall grows with it)
func open_k() -> float:
	return 0.0 if not visible or _fold >= 0.0 else minf(1.0, _open)

## flying: under `pivot` (the riser point), heading `yaw`, banked `bank` (rad), going `speed` m/s
func fly(dt: float, pivot: Vector3, yaw: float, bank: float, speed: float) -> void:
	if not visible or _fold >= 0.0:
		return
	_open = minf(1.0, _open + dt / OPEN_T)
	# the swing over you: a spring that settles a little forward of straight up, more the faster you go
	var rest := 0.04 + 0.05 * clampf(speed / 9.0, 0.0, 1.0)
	_surge_v += ((rest - _surge) * 38.0 - _surge_v * 5.5) * dt
	_surge += _surge_v * dt
	_bank = lerpf(_bank, bank, minf(1.0, dt * 6.0))
	_flap = lerpf(_flap, 0.5 + 0.9 * clampf(speed / 9.0, 0.0, 1.0), minf(1.0, dt * 3.0))
	var b := Basis.from_euler(Vector3(_surge, yaw, _bank))
	var e := _open
	var wide := _back_out(clampf(e * 1.15, 0.0, 1.0), 2.0)      # snaps out wide with a bounce
	var tall := _back_out(clampf(e * 1.6, 0.0, 1.0), 1.2)       # up out of the pack first
	var deep := lerpf(0.35, 1.0, _smooth(clampf(e * 1.3, 0.0, 1.0)))
	var breathe := 1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.0042)
	var s := Vector3(lerpf(0.12, 1.0, wide) * breathe, lerpf(0.3, 1.0, tall), deep)
	global_transform = Transform3D(b.scaled_local(s), pivot)
	_mi.set_instance_shader_parameter("flap", _flap * e)
	risers = [pivot + b * Vector3(-RISER, 0.0, 0.0), pivot + b * Vector3(RISER, 0.0, 0.0)]

func _physics_process(dt: float) -> void:
	if not visible:
		return
	if fighter != null and is_instance_valid(fighter) and not bool(fighter.get("alive")) and _fold < 0.0:
		fold()   # (eliminated under it: it's let go)
	if _fold < 0.0:
		return
	_fold = minf(1.0, _fold + dt / FOLD_T)
	var e := _smooth(_fold)
	# left where it was: it sinks back and down, flattens, crumples and is gone
	var b := _fold_xf.basis.orthonormalized() * Basis.from_euler(Vector3(-1.25 * e, 0.0, 0.25 * e * sin(e * 5.0)))
	var gone := 1.0 - e * e
	var s := Vector3(lerpf(1.0, 0.55, e), lerpf(1.0, 0.25, e), 1.0) * maxf(gone, 0.001)
	global_transform = Transform3D(b.scaled_local(s), _fold_xf.origin + Vector3.DOWN * 1.6 * e)
	_mi.set_instance_shader_parameter("flap", 1.6 * (1.0 - e))
	if _fold >= 1.0:
		visible = false
		_fold = -1.0

static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

## 0 -> 1, past 1 by a little and back (an overshoot of about 10% per 1.0 of k)
static func _back_out(t: float, k: float) -> float:
	var c1 := 1.70158 * k * 0.6
	var c3 := c1 + 1.0
	var u := t - 1.0
	return 1.0 + c3 * u * u * u + c1 * u * u

# ---------------------------------------------------------------- the mesh

static func _shared_mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://chute/chute.gdshader")
	return _mat

## a point on the wing: u -1..1 tip to tip, v 0 (front) .. 1 (back), top true for the upper skin; cu 0..1 across its cell
static func _point(u: float, v: float, top: bool, cu: float) -> Vector3:
	var th := u * ARC
	var out := Vector3(-sin(th), cos(th), 0.0)   # out from the arch (local -x is the wing's right, as for the body)
	var mid := Vector3(-SPAN_R * sin(th), UP + SPAN_R * (cos(th) - 1.0), CHORD * 0.42 - v * CHORD)   # (the front is +z)
	var t := THICK * 2.6 * sqrt(v) * pow(1.0 - v, 1.1)           # thickest a third back, a fine back edge
	var along := sin(clampf(v, 0.0, 0.92) / 0.92 * PI)
	var puff := sin(cu * PI) * (0.1 if top else 0.05) * (0.35 + 0.65 * along)   # each cell pillows out between its ribs
	var camber := 0.07 * sin(v * PI)
	return mid + out * (camber + (0.62 * t + puff if top else -0.38 * t - puff))

static func _shared_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for c in CELLS:
		var col: Color = COLS[c]
		for skin in 2:
			var top := skin == 0
			var tint: Color = col if top else col.darkened(0.08)
			var v0 := 0.0 if top else MOUTH
			for j in SEG_V + 1:
				var v := lerpf(v0, 1.0, float(j) / SEG_V)
				v = v0 + (1.0 - v0) * (1.0 - cos(float(j) / SEG_V * PI * 0.5)) if top else v   # (finer at the nose)
				for i in SEG_U + 1:
					var cu := float(i) / SEG_U
					var u := -1.0 + 2.0 * (c + cu) / CELLS
					st.set_color(tint.srgb_to_linear())
					st.set_uv(Vector2((u + 1.0) * SPAN_R * ARC, v * CHORD))   # (metres over the cloth: the weave)
					st.set_uv2(Vector2(u, v))
					st.add_vertex(_point(u, v, top, cu))
			for j in SEG_V:
				for i in SEG_U:
					var a := base + j * (SEG_U + 1) + i
					var b2 := a + SEG_U + 1
					if top:
						st.add_index(a); st.add_index(b2); st.add_index(a + 1)
						st.add_index(a + 1); st.add_index(b2); st.add_index(b2 + 1)
					else:
						st.add_index(a); st.add_index(a + 1); st.add_index(b2)
						st.add_index(a + 1); st.add_index(b2 + 1); st.add_index(b2)
			base += (SEG_V + 1) * (SEG_U + 1)
		# the cell's mouth: from the nose under to where the underside starts, dark inside
		var inside := col.darkened(0.62).srgb_to_linear()
		for i in SEG_U + 1:
			var cu := float(i) / SEG_U
			var u := -1.0 + 2.0 * (c + cu) / CELLS
			for k in 2:
				st.set_color(inside)
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2(u, 0.0))
				var p := _point(u, 0.0, true, cu) if k == 0 else _point(u, MOUTH, false, cu)
				st.add_vertex(p + (Vector3(0, 0, -0.06) if k == 1 else Vector3.ZERO))
		for i in SEG_U:
			var a := base + i * 2
			st.add_index(a); st.add_index(a + 2); st.add_index(a + 1)
			st.add_index(a + 1); st.add_index(a + 2); st.add_index(a + 3)
		base += (SEG_U + 1) * 2
	# the tips: closed end ribs
	for side in [-1.0, 1.0]:
		var c: int = 0 if side < 0.0 else CELLS - 1
		var tint := (COLS[c] as Color).darkened(0.28).srgb_to_linear()
		for j in SEG_V + 1:
			var v := lerpf(MOUTH, 1.0, float(j) / SEG_V)
			for k in 2:
				st.set_color(tint)
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2(side, v))
				st.add_vertex(_point(side, v, k == 0, 0.0))
		for j in SEG_V:
			var a := base + j * 2
			st.add_index(a); st.add_index(a + 1); st.add_index(a + 2)
			st.add_index(a + 1); st.add_index(a + 3); st.add_index(a + 2)
		base += (SEG_V + 1) * 2
	# the lines: thin three-sided rods from the underside's ribs to the risers
	for r in LINE_RIBS:
		var u := -1.0 + 2.0 * float(r) / CELLS
		var hand := Vector3(-RISER if u < 0.0 else RISER, 0.0, 0.0)   # (right ribs to the right hand)
		for v in LINE_V:
			base = _rod(st, base, _point(u, v, false, 0.0), hand)
	st.generate_normals()
	_mesh = st.commit()
	return _mesh

static func _rod(st: SurfaceTool, base: int, a: Vector3, b: Vector3) -> int:
	var d := (b - a).normalized()
	var s1 := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := d.cross(s1)
	for end in [a, b]:
		for k in 3:
			var ang := TAU * k / 3.0
			st.set_color(LINE_COL.srgb_to_linear())
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2.ZERO)
			st.add_vertex((end as Vector3) + (s1 * cos(ang) + s2 * sin(ang)) * LINE_R)
	for k in 3:
		var k2 := (k + 1) % 3
		st.add_index(base + k); st.add_index(base + 3 + k); st.add_index(base + k2)
		st.add_index(base + k2); st.add_index(base + 3 + k); st.add_index(base + 3 + k2)
	return base + 6
