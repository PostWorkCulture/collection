extends Node3D
## The Mansion's moving parts and toys (DESIGN §9), ported from the web game's mansion() (1v1 collection-v1):
## - fireman's pole (games room ↔ playroom): stand on the yellow ring to whizz up, drop into the hole upstairs to slide down
## - 2 lifts (ballroom → kids' room, pool → guest room): the cars follow whoever rides them (riding is in fighter.gd)
## - gym trampoline: the launch one that throws you up through the ceiling into the trophy room (the blue and red
##   bouncy ones are taken out, Pete 3 Dec: mansion_edits.gd)
## - 2 portal pairs linking opposite corners (bar ↔ conservatory, panic room ↔ observatory), swirls turning
## - indoor pool: wade through it 20% slower; the springboard bounces you out into the water
## - playroom ball pit: balls scatter when you walk through and burst out all over the room when you land in it
## - ballroom: dance floor patterns, turning disco ball, moving-head beams kept inside the room, its own music
## - hot tubs (spa and roof terrace): jets streaming in from the rim, the water moving, a splash and a ring on the water
##   when you get in, wading sounds as you move about (DESIGN §9: jets only, no ducks)
## Every fighter (you and the bots) gets the same treatment.

const WATER_SHADER := preload("res://level/water.gdshader")
const CAUSTICS_SHADER := preload("res://level/caustics.gdshader")
const Sfx := preload("res://audio/sfx.gd")
const MansionEdits := preload("res://level/mansion_edits.gd")
const Materials := preload("res://level/materials.gd")
const UF := 5.8                      # upstairs floor height
const GRAV := 36.0
const JUMP := 12.0

var game: Node
var level: Node

var _t := 0.0
var uses := {"pole up": 0, "pole down": 0, "launch": 0, "trampoline": 0, "portal": 0, "springboard": 0}
var _st := {}                        # per fighter: pole arm, trampoline / springboard / portal timers, ball pit landing

# ---- pole
const POLE := Vector2(-32, 0)
var _pole := -1                      # its index in level.lifts

# ---- trampolines: x, z, radius, launch
const TRAMPS := [[32.0, 0.0, 1.4, true]]   # (the blue and red bouncy ones: mansion_edits.gd GONE_TRAMPS)
var TRV := sqrt(2.0 * (JUMP * JUMP + pow(JUMP * 1.05, 2)))   # twice a double jump's height
var LV := sqrt(2.0 * GRAV * 7.2)
var _tr_t := [9.0]
var _tr_mats := [null]
var _arrow: Node3D

# ---- portals: [A, A.nx, B, B.nx]
const PORTALS := [[Vector3(-39.75, 0, 18), 1.0, Vector3(39.75, 0, -18), -1.0],
		[Vector3(-39.75, UF, 18), 1.0, Vector3(39.75, UF, -18), -1.0]]
const PORTAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
// A tunnel behind the wall: the view ray is followed into a box-shaped passage the size of the doorway, so the
// portal has real depth from every angle. Soft bands drift slowly inward and fade into a dim glow at the far end.
uniform vec3 rim : source_color = vec3(0.85, 0.62, 0.4);
uniform vec3 deep : source_color = vec3(0.05, 0.04, 0.035);
uniform float hx = 0.95;
uniform float hy = 1.45;
varying vec3 o_pos;
varying vec3 o_cam;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	o_pos = VERTEX;
	o_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	vec3 rd = normalize(o_pos - o_cam);
	vec3 ro = o_pos;
	float t = 1e4;
	if (abs(rd.x) > 1e-4) t = min(t, ((rd.x > 0.0 ? hx : -hx) - ro.x) / rd.x);
	if (abs(rd.y) > 1e-4) t = min(t, ((rd.y > 0.0 ? hy : -hy) - ro.y) / rd.y);
	t = max(t, 0.0);
	vec3 h = ro + rd * t;
	float depth = min(-h.z, 40.0);
	// where on the tunnel wall: round the outline (0..1) and along the depth
	float around = atan(h.y / hy, h.x / hx) / 6.2831853 + 0.5;
	float flow = depth * 0.55 - TIME * 0.28;
	float bands = smoothstep(0.35, 0.5, abs(fract(flow) - 0.5)) * 0.55 + 0.15;
	float mist = noise(vec2(around * 9.0, flow * 1.6)) * 0.5 + noise(vec2(around * 23.0 + 3.0, flow * 3.1)) * 0.25;
	float fade = exp(-depth * 0.32);
	vec3 col = mix(deep, rim, (bands * 0.65 + mist * 0.45) * fade);
	// the far end: a soft glow, brighter at the centre, breathing slowly
	float endg = (1.0 - fade) * 0.35 * (0.85 + 0.15 * sin(TIME * 1.3));
	col += rim * endg * smoothstep(1.2, 0.0, length(vec2(h.x / hx, h.y / hy)));
	// a faint sheen right at the opening
	vec2 uv2 = UV * 2.0 - 1.0;
	float edge = pow(max(abs(uv2.x), abs(uv2.y)), 10.0);
	col += rim * edge * 0.25;
	ALBEDO = col;
}
"""

# ---- pool
const POOL_IN := Rect2(11.4, -4.6, 9.2, 9.2)
const WATER_Y := -0.3
var _water: Array = []
## the diving board (Pete, 8 Dec: "make it into a white diving board in the pool instead of the lounger that hangs over
## the edge"): the web's springboard was a blue cushioned block with a white end, 2.6 m long and 0.42 m tall, standing
## 0.6 m out over the shallow end, so it read as a sun lounger. Now a white board on a back stand and a fulcrum, its
## top where the old block's was (0.42 m), reaching 1.2 m out over the water; walk out to its end and it throws you in
## (the old springboard's 13 m/s), dipping and wobbling as you go.
const SPRING_FROM := Vector3(10.7, 0.21, -3.0)   # the old block's centre (found by where it stands)
const BOARD_X := Vector2(9.3, 12.6)              # back end, tip
const BOARD_Z := -3.0
const BOARD_W := 0.6
const BOARD_T := 0.08
const BOARD_TOP := 0.42
const BOARD_TIP := 11.55                         # walk past this (over the water) and it throws you
var _board: Node3D                               # pivots at the back stand: dips and wobbles on a throw
var _board_tw: Tween
## splashes (Pete, 8 Dec: "You should also smash when you jump in the pool (like you do in valley)"): the Valley's own
## splash and wading code (valley_spray.gd) on the pool, fed by a stand-in for the Valley's water that knows only the
## pool's level and edges (no flow map, so no shore spray)
const ValleySpray := preload("res://level/valley_spray.gd")
var spray: Node3D
var _pool_w: PoolWater

class PoolWater extends Node3D:
	var surface: Variant = null      # (the spray only checks there is one)
	var level_y := WATER_Y
	var clock := 0.0
	var cells := PackedFloat32Array()   # (no flow map: no banks to throw spray up)
	var nx := 0
	var nz := 0
	var cell := 1.0
	var x0 := 0.0
	var z0 := 0.0
	## like valley_water.gd at(): z is the depth, more than 0 in the water
	func at(x: float, z: float) -> Vector3:
		return Vector3(0, 0, 0.5 if POOL_IN.has_point(Vector2(x, z)) else 0.0)

# ---- ball pit (playroom, upstairs)
const BR := 0.17
const PIT_WALLS := [[-36.0, 2.4, 5.0, 0.3], [-36.0, 7.6, 5.0, 0.3], [-38.5, 5.0, 0.3, 5.5], [-33.5, 4.0, 0.3, 3.5]]
const ROOM := Rect2(-39.6 + BR, -8.6 + BR, 15.2 - 2.0 * BR, 17.2 - 2.0 * BR)
const BALL_COLS := ["#e8463a", "#f4c22b", "#2f7fe0", "#3bb54a", "#ff8fab", "#a05ad6"]
var _home: PackedVector3Array = []
var _pos: PackedVector3Array = []
var _prev: PackedVector3Array = []   # where each ball was a tick ago: a moving ball is drawn between the two
var _shown: PackedByteArray = []     # 1: the ball moved this tick
var _moving := 0
var _vel: PackedVector3Array = []
var _awake: PackedByteArray = []
var _cd: PackedFloat32Array = []
var _balls: MultiMeshInstance3D
var _pit_snd := 0.0

# ---- ballroom
const DISCO := Vector3(-16, 0, 17)
const DISCO_COLS := ["#ff2aa0", "#2affd0", "#ffd23f", "#7a5cff", "#ff6a2a", "#3aa8ff"]
var _df_img: Image
var _df_tex: ImageTexture
var _df_last := -1
var _beams: Array = []               # [node, [materials]]
var _disco_light: OmniLight3D

var _cars: Array = []                # [node, lift index]

# ---- hot tubs: x, z (both on the upstairs floor, deck 0.3 m, water 0.42 m above it)
## the spa's and the roof terrace's (moved into the corner and 25% bigger since 26 Nov: level/mansion_edits.gd)
const TUBS := [[Vector2(-16, 4), 1.5], [Vector2(MansionEdits.TUB_TO.x, MansionEdits.TUB_TO.z), 1.5 * MansionEdits.TUB_SCALE]]
var _tubs: Array = []                # {c, wy, water, base, burst, rings: [[mesh, t, s]], ri, inside: {}}

func setup(g: Node, lv: Node) -> void:
	game = g
	level = lv
	for i in level.lifts.size():
		var c: Vector3 = (level.lifts[i].box as AABB).get_center()
		if Vector2(c.x, c.z).distance_to(POLE) < 1.5:
			_pole = i
			level.lifts[i]["pole"] = true   # (fighter.start_ride: the pole's whizz, not a lift's whirr and ding)
	_pole_beam()
	_diving_board()
	var parts: Dictionary = level.parts
	for car in parts.get("lift_car", []):
		var best := -1
		var bd := 3.0
		for i in level.lifts.size():
			var c: Vector3 = (level.lifts[i].box as AABB).get_center()
			var d := Vector2(c.x, c.z).distance_to(Vector2(car.position.x, car.position.z))
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			_cars.append([car, best])
	for m in parts.get("tramp_mat", []):
		for i in TRAMPS.size():
			if Vector2(m.position.x, m.position.z).distance_to(Vector2(TRAMPS[i][0], TRAMPS[i][1])) < 0.5:
				_tr_mats[i] = m
	if parts.has("tramp_arrow"):
		_arrow = parts.tramp_arrow[0]
	for w in parts.get("pool_water", []):
		var mi := w as MeshInstance3D
		if mi == null:
			continue
		mi.material_override = _water_mat(false)
		_water.append(mi)
	if not _water.is_empty():
		_add_caustics()
		_pool_w = PoolWater.new()
		_pool_w.name = "PoolWater"
		_pool_w.surface = _water[0]
		add_child(_pool_w)
		spray = ValleySpray.new()
		add_child(spray)
		spray.build(null, _pool_w)
	_build_portals()
	_setup_disco(parts)
	_setup_ball_pit()
	_setup_tubs()
	_setup_hall_of_fame()
	_setup_star_ceiling()
	_scope = level.edits.get("scope") as Node3D
	if _scope:   # (5 Dec) it spins at the physics tick: drawn between ticks
		_scope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		_scope.reset_physics_interpolation()
	if game.has_signal("state_changed"):
		game.state_changed.connect(func(s: String) -> void:
			if s == "countdown":
				_pit_home())

func _fs(f: Node) -> Dictionary:
	var k := f.get_instance_id()
	if not _st.has(k):
		_st[k] = {"arm": true, "tr": -9.0, "trl": false, "dv": -9.0, "pt": -9.0, "air": false, "vy": 0.0}
	return _st[k]

func _physics_process(dt: float) -> void:
	if game == null:
		return
	_t += dt
	for f in game.fighters:
		if not is_instance_valid(f) or not f.alive:
			continue
		var s := _fs(f)
		_pole_step(f, s)
		_tramp_step(f, s, dt)
		_portal_step(f, s)
		_pool_step(f, s, dt)
		_window_step(f)
		_tub_step(f, s)
		_scope_step(f, s)
	_ball_pit(dt)
	if spray:
		_pool_w.clock = _t
		spray.tick(dt, game.fighters)
	if _scope:   # the telescope spins down slowly
		_scope.rotation.y += _scope_v * dt
		_scope_v *= exp(-dt * 0.7)

func _process(dt: float) -> void:
	_animate(dt)
	_pit_draw()

# ---------------------------------------------------------------- pole
## the pole's top stopped in mid air in the playroom's skylight well, 0.4 m under the glass (visual review 3 Dec): a
## steel beam now runs across the well under the skylight's middle bar, and the pole meets it
func _pole_beam() -> void:
	if level.dressing == null:
		return
	for n in level.dressing.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var c := ab.get_center()
		if ab.size.x > 0.2 or ab.size.y < 9.0 or Vector2(c.x, c.z).distance_to(POLE) > 0.5:
			continue
		var top := ab.end.y
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.14, 7.6)      # the skylight's z span (-3.8 to 3.8), under its middle bar
		beam.mesh = bm
		beam.material_override = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
		beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		level.add_child(beam)
		beam.global_position = Vector3(ab.get_center().x, top + 0.07, 0.0)
		return

func _pole_step(f: Node, s: Dictionary) -> void:
	if _pole < 0 or f.downed or f.ride >= 0 or f.clock < f.ride_cd:
		return
	var p: Vector3 = f.global_position
	var d := Vector2(p.x, p.z).distance_to(POLE)
	if d > 1.3:
		s.arm = true
	if f.is_on_floor() and p.y < 0.2 and d < 0.9 and s.arm:
		f.start_ride(_pole, 1)
		s.arm = false
		uses["pole up"] += 1
	elif not f.is_on_floor() and p.y > UF - 1.2 and p.y < UF + 0.4 and d < 1.15 and f.velocity.y <= 0.0:
		f.start_ride(_pole, -1)
		s.arm = false
		uses["pole down"] += 1

# ---------------------------------------------------------------- trampolines

func _tramp_step(f: Node, s: Dictionary, dt: float) -> void:
	var p: Vector3 = f.global_position
	# the launch carries you east over the edge of the hole so you land on the trophy-room floor
	if s.trl and not f.is_on_floor() and f.clock - float(s.tr) < 1.6 and p.y > UF + 0.2 and p.x < 35.4:
		p.x = minf(35.4, p.x + 6.0 * dt)
		f.global_position = p
		if f.velocity.x < 0.0:
			f.velocity.x = 0.0
	if f.downed or not f.is_on_floor() or p.y > 0.1 or f.clock - float(s.tr) < 0.25:
		return
	for i in TRAMPS.size():
		var T: Array = TRAMPS[i]
		if Vector2(p.x - T[0], p.z - T[1]).length() < T[2]:
			var launch: bool = T[3]
			f.velocity.y = LV if launch else TRV
			if launch:
				f.velocity.x = 3.4
				f.velocity.z *= 0.3
			s.trl = launch
			uses["launch" if launch else "trampoline"] += 1
			f.air_jumps = 1
			s.tr = f.clock
			_tr_t[i] = 0.0
			# (Pete, 10 Dec: "a better boing sound for jumping on a jump pad") the spring, a touch higher on the trampolines
			Sfx.play(self, "pad_boing", p, -1.0, 1.0 if launch else 1.15, 20.0, 0.04)
			break

# ---------------------------------------------------------------- portals

func _portal_step(f: Node, s: Dictionary) -> void:
	if f.downed or f.clock - float(s.pt) < 1.0:
		return
	var p: Vector3 = f.global_position
	for pair in PORTALS:
		for i in 2:
			var A: Vector3 = pair[i * 2]
			var anx: float = pair[i * 2 + 1]
			var O: Vector3 = pair[(1 - i) * 2]
			var onx: float = pair[(1 - i) * 2 + 1]
			if absf(p.y - A.y) > 1.2 or absf(p.z - A.z) > 0.85 or (p.x - A.x) * anx > 0.7 or (p.x - A.x) * anx < -0.2:
				continue
			var sp := maxf(4.0, Vector2(f.velocity.x, f.velocity.z).length())
			f.global_position = Vector3(O.x + onx * 1.1, O.y + (p.y - A.y), O.z)
			f.velocity = Vector3(onx * sp, f.velocity.y, 0)
			f.yaw = PI / 2 if onx > 0 else -PI / 2
			f.teleported()
			s.pt = f.clock
			uses["portal"] += 1
			Sfx.play(self, "blink", f.global_position, -4.0, 1.0, 16.0)
			return

# ---------------------------------------------------------------- pool

## the diving board: the export's block and its white end hidden where they are (moved, the baked lightmap would lose
## them), the block's collider swapped for the board's, and the board built here
func _diving_board() -> void:
	for i in level.built_boxes.size():
		var b: Variant = level.built_boxes[i]
		if b == null or MansionEdits.box_centre(b).distance_to(SPRING_FROM) > 0.3:
			continue
		var old: Variant = level.bodies.get(i)
		if old:
			(old as Node).queue_free()
		var look: Variant = level.box_nodes.get(i)
		if look:
			(look as Node3D).visible = false
	if level.dressing:   # the white end (0.3 m deep, 0.6 m tall) at the back of the old block
		for n in level.dressing.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var ab: AABB = mi.global_transform * mi.get_aabb()
			if ab.size.x < 0.4 and absf(ab.size.y - 0.6) < 0.05 and Vector2(ab.get_center().x - 9.5, ab.get_center().z - BOARD_Z).length() < 0.3:
				mi.visible = false
	var white := Materials.kit("paint").duplicate() as StandardMaterial3D   # glossy, like a fibreglass board
	white.roughness = 0.3
	var tread := Materials.kit("paint").duplicate() as StandardMaterial3D   # the non-slip top: a touch greyer, matte
	tread.albedo_color = tread.albedo_color.darkened(0.12)
	tread.roughness = 0.95
	var steel := Materials.kit("metal")
	var root := StaticBody3D.new()
	root.name = "DivingBoard"
	level.add_child(root)
	var blen := BOARD_X.y - BOARD_X.x
	var y0 := BOARD_TOP - BOARD_T
	# the back stand, bolted to the deck, and the fulcrum under the board's middle with its roller
	var back := Vector3(9.75, y0 * 0.5, BOARD_Z)
	var fulcrum := Vector3(11.0, (y0 - 0.05) * 0.5, BOARD_Z)
	_board_part(root, BoxMesh.new(), Vector3(0.8, y0, 0.7), back, white, true)
	_board_part(root, BoxMesh.new(), Vector3(0.28, y0 - 0.05, 0.56), fulcrum, white, true)
	var roller := CylinderMesh.new()
	roller.top_radius = 0.05
	roller.bottom_radius = 0.05
	roller.height = BOARD_W + 0.08
	var rl := _board_part(root, roller, Vector3.ONE, Vector3(11.0, y0 - 0.05, BOARD_Z), steel, false)
	rl.rotation.x = PI / 2
	# the board: pivots at the back stand, so it can dip at the tip
	_board = Node3D.new()
	_board.name = "Board"
	root.add_child(_board)
	_board.position = Vector3(back.x, BOARD_TOP, BOARD_Z)
	_board_part(_board, BoxMesh.new(), Vector3(blen - BOARD_W * 0.5, BOARD_T, BOARD_W), Vector3((BOARD_X.x + BOARD_X.y - BOARD_W * 0.5) * 0.5 - back.x, -BOARD_T * 0.5, 0), white, false)
	var tip := CylinderMesh.new()   # a rounded tip
	tip.top_radius = BOARD_W * 0.5
	tip.bottom_radius = BOARD_W * 0.5
	tip.height = BOARD_T
	tip.radial_segments = 24
	_board_part(_board, tip, Vector3.ONE, Vector3(BOARD_X.y - BOARD_W * 0.5 - back.x, -BOARD_T * 0.5, 0), white, false)
	_board_part(_board, BoxMesh.new(), Vector3(blen - BOARD_W * 0.5 - 0.3, 0.006, BOARD_W - 0.1), Vector3((BOARD_X.x + BOARD_X.y - BOARD_W * 0.5) * 0.5 - back.x + 0.05, 0.003, 0), tread, false)
	# its collider stays still (a dip of a few degrees isn't worth moving the floor under your feet)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(blen, BOARD_T, BOARD_W)
	cs.shape = bs
	cs.position = Vector3((BOARD_X.x + BOARD_X.y) * 0.5, BOARD_TOP - BOARD_T * 0.5, BOARD_Z)
	root.add_child(cs)

## one piece of the diving board: its look, and (solid) a collider the same size
func _board_part(parent: Node3D, mesh: PrimitiveMesh, size: Vector3, at: Vector3, mat: Material, solid: bool) -> MeshInstance3D:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # (lit live: it isn't in the house's baked lighting)
	parent.add_child(mi)
	mi.position = at
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = at
		parent.add_child(cs)
	return mi

## the board dips under a throw and wobbles back
func _flex_board() -> void:
	if _board == null:
		return
	if _board_tw:
		_board_tw.kill()
	_board_tw = create_tween()
	_board_tw.tween_property(_board, "rotation:z", deg_to_rad(-5.0), 0.07).set_ease(Tween.EASE_OUT)
	_board_tw.tween_property(_board, "rotation:z", 0.0, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _pool_step(f: Node, s: Dictionary, dt: float) -> void:
	var p: Vector3 = f.global_position
	f.wading = POOL_IN.has_point(Vector2(p.x, p.z))
	# the diving board at the shallow end: walk out to its end and it throws you up and out into the pool
	if f.is_on_floor() and p.x > BOARD_TIP and p.x < BOARD_X.y + 0.1 and absf(p.z - BOARD_Z) < 0.5 and absf(p.y - BOARD_TOP) < 0.15 and f.clock - float(s.dv) > 0.6:
		f.velocity.y = 13.0
		s.dv = f.clock
		uses["springboard"] += 1
		Sfx.play(self, "bounce1", p, -2.0, 1.0, 16.0)
		_flex_board()
	elif f.clock - float(s.dv) < 0.9 and not f.is_on_floor() and p.x < 17.0:
		p.x += maxf(0.0, 5.0 - f.velocity.x) * dt   # tops you up to 5 m/s out over the water, not on top of your run
		f.global_position = p

# ---------------------------------------------------------------- windows

## jump at a window and you crash straight through the glass (as on the web); once it's open you step over the 0.45 m
## sill, or climb a higher one just by walking into it (Pete, 24 Nov: windows bigger and easier, break when you jump in)
func _window_step(f: Node) -> void:
	if f.downed or f.ride >= 0:
		return
	var p: Vector3 = f.global_position
	var wish: Vector3 = f.forward() * f.in_move.y + f.right() * f.in_move.x
	for w in level.windows:
		var ax: bool = w.ax
		var d: float = (p.z if ax else p.x) - float(w.at)
		var u: float = p.x if ax else p.z
		if absf(d) > 1.0 or u < float(w.a) + 0.15 or u > float(w.b) - 0.15:
			continue
		var s0: float = w.s0
		var s1: float = w.s1
		if p.y + 1.6 < s0 or p.y > s1 - 0.3:
			continue
		var into: float = -signf(d) * (wish.z if ax else wish.x)   # pushing towards the pane
		var v: float = -signf(d) * (f.velocity.z if ax else f.velocity.x)
		if w.body != null and game.glass_whole(w.body):   # (12 Dec: a broken pane is kept, switched off)
			# jumped at, or run into on foot (Pete, 10 Dec: "smashed with single bullet/hit or running through")
			if absf(d) < 0.95 and ((not f.is_on_floor() and (into > 0.1 or v > 0.5)) or (into > 0.3 and absf(d) < 0.75)):
				game.break_glass(w.body, Vector3(p.x, p.y + 1.2, p.z))
			continue
		# open: step up onto the sill when walking into it from below
		if into > 0.3 and absf(d) < 0.8 and p.y < s0 - 0.05 and p.y > s0 - 1.2:
			var lift := s0 + 0.03 - p.y
			f.global_position = p + Vector3(0, lift, 0) + Vector3(0, 0, -signf(d) * 0.08) * (1.0 if ax else 0.0) \
					+ Vector3(-signf(d) * 0.08, 0, 0) * (0.0 if ax else 1.0)
			f._step_dy = clampf(f._step_dy - lift, -1.2, 0.0)
			if f.velocity.y < 0.0:
				f.velocity.y = 0.0
		return

# ---------------------------------------------------------------- ball pit

func _setup_ball_pit() -> void:
	var x := -38.35 + BR
	while x <= -33.65 - BR + 1e-6:
		var z := 2.55 + BR
		while z <= 7.45 - BR + 1e-6:
			_home.append(Vector3(x + randf_range(-0.015, 0.015), UF + BR, z + randf_range(-0.015, 0.015)))
			z += BR * 2.0
		x += BR * 2.0
	var n := _home.size()
	_pos.resize(n)
	_vel.resize(n)
	_awake.resize(n)
	_cd.resize(n)
	_prev.resize(n)
	_shown.resize(n)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sm := SphereMesh.new()
	sm.radius = BR
	sm.height = BR * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.35
	mat.clearcoat_enabled = true
	sm.material = mat
	mm.mesh = sm
	mm.instance_count = n
	for i in n:
		mm.set_instance_color(i, Color.html(BALL_COLS[randi() % BALL_COLS.size()]))
	_balls = MultiMeshInstance3D.new()
	_balls.multimesh = mm
	_balls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_balls.custom_aabb = AABB(Vector3(-40, UF - 1, -9), Vector3(16, 7, 18))
	# (5 Dec) the balls move at the tick and are drawn between ticks. (8 Dec) _pit_draw does that by hand: Godot's own
	# smoothing of a MultiMesh writes to the graphics card from the main thread, which fails once drawing has a thread
	# of its own ("buffer_update can only be called from the render thread", twice a frame)
	_balls.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_balls)
	_pit_home()

func _pit_home() -> void:
	for i in _home.size():
		_pos[i] = _home[i]
		_vel[i] = Vector3.ZERO
		_awake[i] = 0
		_cd[i] = 0.0
		_prev[i] = _pos[i]
		_shown[i] = 0
		_balls.multimesh.set_instance_transform(i, Transform3D(Basis(), _pos[i]))
	_moving = 0

func _ball_pit(dt: float) -> void:
	if _balls == null:
		return
	dt = minf(dt, 0.05)
	var U := UF
	for f in game.fighters:
		if not is_instance_valid(f) or not f.alive:
			continue
		var s := _fs(f)
		var p: Vector3 = f.global_position
		if p.x < -40 or p.x > -24 or p.z < -9 or p.z > 9 or p.y < U - 0.3 or p.y > U + 1.6:
			s.air = false
			continue
		var v: Vector3 = f.velocity
		var hv := Vector2(v.x, v.z).length()
		var air: bool = not f.is_on_floor()
		var land := 0.0
		if not air and s.air:
			land = clampf(-float(s.vy) / 12.0, 0.4, 1.4)
		s.air = air
		s.vy = v.y
		if land == 0.0 and hv < 0.3 and not (air and v.y < 0.0):
			continue
		var gentle := land == 0.0 and hv < 1.2 and not air   # wading slowly: balls roll out of your way
		var rr := 1.5 if land > 0.0 else (0.45 if gentle else 0.62)
		var hits := 0
		for i in _pos.size():
			var b := _pos[i]
			var dx := b.x - p.x
			var dz := b.z - p.z
			var d2 := dx * dx + dz * dz
			if d2 > rr * rr or b.y > p.y + 0.7 or b.y < p.y - 0.5 or _cd[i] > _t:
				continue
			var d := maxf(sqrt(d2), 0.01)
			if gentle:
				_vel[i] = Vector3(dx / d * (1.0 + hv), randf_range(0.3, 0.9), dz / d * (1.0 + hv))
				_awake[i] = 1
				_cd[i] = _t + 0.12
				continue
			var sp := (2.2 + hv * 0.9) * randf_range(0.6, 1.25) + land * randf_range(3, 7)
			_vel[i] = Vector3(dx / d * sp + v.x * 0.45 + randf_range(-0.6, 0.6), randf_range(2, 4.2) + hv * 0.45 + land * randf_range(4, 9),
					dz / d * sp + v.z * 0.45 + randf_range(-0.6, 0.6))
			_awake[i] = 1
			_cd[i] = _t + 0.18
			hits += 1
		if hits > 0 and _t > _pit_snd:
			_pit_snd = _t + 0.25
			Sfx.play(self, "bounce1", p, linear_to_db(minf(0.8, 0.25 + hits * 0.03 + land * 0.3)), 1.6 + randf() * 0.4, 14.0)
	var mm := _balls.multimesh
	_moving = 0
	for i in _pos.size():
		if _awake[i] == 0:
			if _shown[i] == 1:   # it came to rest last tick: drawn where it stopped
				_shown[i] = 0
				mm.set_instance_transform(i, Transform3D(Basis(), _pos[i]))
			continue
		var b := _pos[i]
		_prev[i] = b
		_shown[i] = 1
		_moving += 1
		var v := _vel[i]
		v.y -= 24.0 * dt
		b += v * dt
		if b.x < ROOM.position.x:
			b.x = ROOM.position.x; v.x = absf(v.x) * 0.5
		elif b.x > ROOM.end.x:
			b.x = ROOM.end.x; v.x = -absf(v.x) * 0.5
		if b.z < ROOM.position.y:
			b.z = ROOM.position.y; v.z = absf(v.z) * 0.5
		elif b.z > ROOM.end.y:
			b.z = ROOM.end.y; v.z = -absf(v.z) * 0.5
		if b.y > U + 5.2 - BR:
			b.y = U + 5.2 - BR; v.y = -absf(v.y) * 0.3
		for w in PIT_WALLS:
			if b.y > U + 0.7 + BR:
				continue
			var ex: float = w[2] * 0.5 + BR - absf(b.x - w[0])
			var ez: float = w[3] * 0.5 + BR - absf(b.z - w[1])
			if ex > 0.0 and ez > 0.0:
				if b.y > U + 0.65 and v.y < 0.0:
					b.y = U + 0.7 + BR; v.y *= -0.35
				elif ex < ez:
					b.x += signf(b.x - w[0] if b.x != w[0] else 1.0) * ex; v.x *= -0.5
				else:
					b.z += signf(b.z - w[1] if b.z != w[1] else 1.0) * ez; v.z *= -0.5
		if b.y < U + BR:
			b.y = U + BR
			if v.y < 0.0:
				v.y *= -0.38
			v.x *= 0.78
			v.z *= 0.78
			if absf(v.y) < 0.7:
				v.y = 0.0
			if v.y == 0.0 and Vector2(v.x, v.z).length() < 0.25:
				_awake[i] = 0
		_pos[i] = b
		_vel[i] = v

## every frame: each ball that moved this tick is drawn between where it was and where it is
func _pit_draw() -> void:
	if _balls == null or _moving == 0:
		return
	var k := Engine.get_physics_interpolation_fraction()
	var mm := _balls.multimesh
	for i in _pos.size():
		if _shown[i] == 1:
			mm.set_instance_transform(i, Transform3D(Basis(), _prev[i].lerp(_pos[i], k)))

# ---------------------------------------------------------------- ballroom

func _setup_disco(parts: Dictionary) -> void:
	_df_img = Image.create(128, 128, false, Image.FORMAT_RGB8)
	_df_tex = ImageTexture.create_from_image(_df_img)
	for fl in parts.get("disco_floor", []):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = _df_tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		(fl as MeshInstance3D).material_override = mat
	for b in parts.get("disco_beam", []):
		var mats: Array = []
		for c in (b as Node).get_children():
			var mi := c as MeshInstance3D
			if mi == null:
				continue
			var m := mi.get_active_material(0)
			if m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				m = m.duplicate()
				mi.material_override = m
				mats.append(m)
		_beams.append([b, mats])
	if parts.has("disco_ball"):
		_beams_ball = parts.disco_ball[0]
	_disco_light = OmniLight3D.new()
	_disco_light.position = DISCO + Vector3(0, 3.6, 0)
	_disco_light.omni_range = 7.5
	_disco_light.light_energy = 1.6
	_disco_light.shadow_enabled = true   # the disco light stays inside the ballroom (Pete)
	add_child(_disco_light)
	_paint_floor(0.0)
	# the ballroom's own music, heard through its doors
	var path := "res://audio/music/disco.wav"
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		st = load(path)
	elif FileAccess.file_exists(path):
		st = AudioStreamWAV.load_from_file(path)
	if st:
		if st is AudioStreamWAV:
			(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(st as AudioStreamWAV).loop_end = int((st as AudioStreamWAV).get_length() * (st as AudioStreamWAV).mix_rate)
		var pl := AudioStreamPlayer3D.new()
		pl.stream = st
		pl.bus = "Music"
		pl.volume_db = -6.0
		pl.max_distance = 18.0
		pl.unit_size = 4.0
		pl.area_mask = Sfx.AREA_LAYER
		pl.position = DISCO + Vector3(0, 2.5, 8.5)
		pl.autoplay = true
		add_child(pl)

var _beams_ball: Node3D

func _paint_floor(t: float) -> void:
	var k := int(floor(t * 8.0))
	if k == _df_last:
		return
	_df_last = k
	var mode := int(floor(t / 5.0)) % 4
	var nc := DISCO_COLS.size()
	for i in 8:
		for j in 8:
			var c := Color.html(DISCO_COLS[0])
			var on := 1.0
			if mode == 0:
				c = Color.html(DISCO_COLS[(i + j + k) % nc])
			elif mode == 1:
				var r := int(round(Vector2(i - 3.5, j - 3.5).length()))
				c = Color.html(DISCO_COLS[(r - k + 60) % nc])
			elif mode == 2:
				c = Color.html(DISCO_COLS[(k / 4) % nc])
				on = 1.0 if (i + k) % 4 < 2 else 0.15
			else:
				c = Color.html(DISCO_COLS[(i * 3 + j * 5 + k) % nc])
				on = 1.0 if randf() < 0.45 else 0.12
			var col := Color(0.02, 0.01, 0.04).lerp(c, on)
			_df_img.fill_rect(Rect2i(i * 16, j * 16, 16, 16), col)
			var edge := col.darkened(0.4)
			_df_img.fill_rect(Rect2i(i * 16, j * 16, 16, 1), edge)
			_df_img.fill_rect(Rect2i(i * 16, j * 16, 1, 16), edge)
	_df_tex.update(_df_img)
	_disco_light.light_color = Color.html(DISCO_COLS[k % nc])

# ---------------------------------------------------------------- animation

func _animate(dt: float) -> void:
	var t := _t
	for cr in _cars:
		var car: Node3D = cr[0]
		var y := -1.0
		for f in game.fighters:
			if is_instance_valid(f) and f.ride == cr[1]:
				# (5 Dec) where the rider is drawn (between physics ticks), not their last tick: the car stepped under them
				y = (f as Node3D).get_global_transform_interpolated().origin.y
				break
		car.position.y = maxf(0.0, y - 0.18) if y >= 0.0 else maxf(0.0, car.position.y - dt * 10.0)
	for i in TRAMPS.size():
		_tr_t[i] += dt
		var m: Node3D = _tr_mats[i]
		if m:
			m.position.y = 0.014 - (sin(_tr_t[i] / 0.4 * PI) * 0.18 if _tr_t[i] < 0.4 else 0.0)
	if _arrow:
		_arrow.position.y = 4.4 + sin(t * 3.0) * 0.25
		_arrow.rotation.y = t
	for w in _water:
		(w as Node3D).position.y = WATER_Y + sin(t * 1.3) * 0.012   # the ripples themselves move in the water shader
	for tb in _tubs:
		if tb.water:
			(tb.water as Node3D).position.y = float(tb.wy) + sin(t * 2.3) * 0.012
		for r in tb.rings:
			if r[1] > 1.2:
				continue
			r[1] += dt
			var rm: MeshInstance3D = r[0]
			rm.visible = r[1] < 1.2
			var kk: float = r[1] / 1.2
			var sc: float = 0.15 + float(r[2]) * 1.3 * sqrt(kk)
			rm.scale = Vector3(sc, 0.02, sc)
			(rm.material_override as StandardMaterial3D).albedo_color.a = 0.6 * (1.0 - kk) * (1.0 - kk)
	_paint_floor(t)
	if _beams_ball:
		_beams_ball.rotation.y = t * 0.8
	for bi in _beams.size():
		var b: Node3D = _beams[bi][0]
		var ph := t * (0.7 + bi * 0.07) + bi
		b.rotation = Vector3(sin(ph) * 0.42, 0, cos(ph * 1.3) * 0.42)
		var c := Color.html(DISCO_COLS[(bi + int(floor(t * 1.5))) % DISCO_COLS.size()])
		for m in _beams[bi][1]:
			var sm := m as StandardMaterial3D
			sm.albedo_color = Color(c.r, c.g, c.b, sm.albedo_color.a)

# ---------------------------------------------------------------- hot tubs

func _setup_tubs() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.92, 0.98, 1.0, 0.75)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.05
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	var ring := TorusMesh.new()
	ring.inner_radius = 0.86
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 4
	for tub in TUBS:
		var c: Vector2 = tub[0]
		var tub_r: float = tub[1]
		var wy := UF + 0.3 + 0.42
		var t := {"c": c, "r": tub_r, "wy": wy, "rings": [], "ri": 0, "inside": {}, "water": null}
		# the jets: six, streaming in from the rim just under the surface
		for i in 6:
			var a := float(i) / 6.0 * TAU + 0.3
			var jet := GPUParticles3D.new()
			var pm := ParticleProcessMaterial.new()
			pm.direction = Vector3(-cos(a), 0.12, -sin(a))
			pm.spread = 9.0
			pm.initial_velocity_min = 2.0
			pm.initial_velocity_max = 3.0
			pm.gravity = Vector3(0, -3, 0)
			pm.scale_min = 0.6
			pm.scale_max = 1.2
			jet.process_material = pm
			jet.draw_pass_1 = drop
			jet.amount = 14
			jet.lifetime = 0.35
			jet.local_coords = false
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			jet.position = Vector3(c.x + cos(a) * (tub_r - 0.1), wy - 0.06, c.y + sin(a) * (tub_r - 0.1))
			jet.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 2, 4))
			add_child(jet)
		# a burst of spray for getting in
		var b := GPUParticles3D.new()
		var bp := ParticleProcessMaterial.new()
		bp.direction = Vector3.UP
		bp.spread = 55.0
		bp.initial_velocity_min = 2.0
		bp.initial_velocity_max = 4.5
		bp.gravity = Vector3(0, -15, 0)
		bp.scale_min = 0.9
		bp.scale_max = 1.8
		b.process_material = bp
		b.draw_pass_1 = drop
		b.amount = 24
		b.lifetime = 0.7
		b.one_shot = true
		b.explosiveness = 0.95
		b.emitting = false
		b.local_coords = false
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
		add_child(b)
		t.burst = b
		for i in 4:
			var rm := MeshInstance3D.new()
			rm.mesh = ring
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1, 1, 1, 0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rm.material_override = m
			rm.scale = Vector3(1, 0.02, 1)
			rm.visible = false
			rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(rm)
			t.rings.append([rm, 9.0, 1.0])
		_tubs.append(t)
	if level.dressing:
		_find_tub_water(level)   # (the dressing, and the terrace tub moved out of it by mansion_edits.gd)

## the moving net of light on the pool floor (level/caustics.gdshader), on a sheet just above the tiles
func _add_caustics() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(9.2, 9.2)
	mi.mesh = pm
	mi.position = Vector3(16.0, -0.79, 0.0)   # the pool: x 11..21, z -5..5, floor at -0.8
	var m := ShaderMaterial.new()
	m.shader = CAUSTICS_SHADER
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## clear water you see the tiles through (level/water.gdshader); the tubs are smaller, livelier and a touch greener
func _water_mat(tub: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	if tub:
		m.set_shader_parameter("wave_scale", 1.4)
		m.set_shader_parameter("speed", 2.6)
		m.set_shader_parameter("chop", 0.45)
		m.set_shader_parameter("tint", Color(0.42, 0.82, 0.82))
		m.set_shader_parameter("deep", Color(0.05, 0.3, 0.32))
		m.set_shader_parameter("absorb", 1.1)
	return m

func _find_tub_water(n: Node) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi:
			for t in _tubs:
				var p := mi.global_position
				if t.water == null and absf(p.y - float(t.wy)) < 0.05 and Vector2(p.x, p.z).distance_to(t.c) < 0.1:
					mi.material_override = _water_mat(true)
					t.water = mi
		_find_tub_water(c)

func _tub_splash(t: Dictionary, at: Vector3, size: float) -> void:
	var r: Array = t.rings[int(t.ri)]
	t.ri = (int(t.ri) + 1) % (t.rings as Array).size()
	r[1] = 0.0
	r[2] = size
	(r[0] as Node3D).position = Vector3(at.x, float(t.wy) + 0.02, at.z)
	if size > 0.5:
		var b: GPUParticles3D = t.burst
		b.global_position = Vector3(at.x, float(t.wy) + 0.05, at.z)
		b.amount_ratio = clampf(size / 1.6, 0.3, 1.0)
		b.restart()

func _tub_step(f: Node, s: Dictionary) -> void:
	var p: Vector3 = f.global_position
	var k := f.get_instance_id()
	for t in _tubs:
		var c: Vector2 = t.c
		var wy: float = t.wy
		var inn: bool = Vector2(p.x - c.x, p.z - c.y).length() < float(t.r) + 0.05 and p.y < wy + 0.6 and p.y > wy - 0.75
		var was: bool = t.inside.get(k, false)
		if inn and not was:
			var size := minf(1.6, 0.6 + maxf(0.0, -float(s.vy if s.has("vy") else 0.0)) / 9.0)
			size = minf(1.6, 0.6 + maxf(0.0, -f.velocity.y) / 9.0) if f.velocity.y < 0.0 else size
			_tub_splash(t, p, size)
			Sfx.play(self, "splash", p, linear_to_db(minf(1.0, 0.45 + size * 0.35)), 1.0, 18.0)
		elif inn and Vector2(f.velocity.x, f.velocity.z).length() > 1.5 and f.clock > float(s.get("tw", 0.0)):
			s.tw = f.clock + 0.32
			_tub_splash(t, p + f.velocity * 0.06, 0.4)
			Sfx.play(self, "wade1" if randf() < 0.5 else "wade2", p, linear_to_db(0.3), 1.0, 12.0, 0.1)
		t.inside[k] = inn

# ---------------------------------------------------------------- portals (look)

## The web's portals (bright swirl posters in neon frames) are replaced with a doorway that has depth: a tunnel that
## drifts away into the wall, a thin gunmetal frame and a soft spill of light on the floor. Each pair shares one muted
## colour so you can tell which corners are linked: warm copper downstairs, sea-glass teal upstairs (Pete, 25 Nov).
const PORTAL_COLS := [[Color("#c9925f"), Color("#120d0a")], [Color("#79b4ab"), Color("#081211")]]
const PW := 1.9
const PH := 2.9
const FT := 0.09

func _build_portals() -> void:
	if level.dressing:
		_hide_old_portals(level.dressing)
	var sh := Shader.new()
	sh.code = PORTAL_SHADER
	var frame := Materials.kit("metal")   # (the shared kit's dark metal)
	for k in PORTALS.size():
		var pair: Array = PORTALS[k]
		var cols: Array = PORTAL_COLS[k]
		for i in 2:
			var at: Vector3 = pair[i * 2]
			var nx: float = pair[i * 2 + 1]
			var g := Node3D.new()
			g.position = Vector3(at.x, at.y, at.z)
			g.rotation.y = PI / 2 if nx > 0.0 else -PI / 2
			add_child(g)
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(PW, PH)
			q.mesh = qm
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("rim", cols[0])
			m.set_shader_parameter("deep", cols[1])
			m.set_shader_parameter("hx", PW * 0.5)
			m.set_shader_parameter("hy", PH * 0.5)
			q.material_override = m
			q.position = Vector3(0, FT + PH * 0.5, 0.02)
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(q)
			# thin gunmetal frame standing slightly proud of the wall
			for b in [[PW + 2 * FT, FT, 0.0, FT + PH + FT * 0.5], [PW + 2 * FT, FT, 0.0, FT * 0.5],
					[FT, PH + 2 * FT, -(PW + FT) * 0.5, (PH + 2 * FT) * 0.5], [FT, PH + 2 * FT, (PW + FT) * 0.5, (PH + 2 * FT) * 0.5]]:
				var bar := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(b[0], b[1], 0.16)
				bar.mesh = bm
				bar.material_override = frame
				bar.position = Vector3(b[2], b[3], 0.06)
				g.add_child(bar)
			var l := OmniLight3D.new()
			l.light_color = cols[0]
			l.light_energy = 0.55
			l.omni_range = 3.6
			l.omni_attenuation = 1.6
			l.position = Vector3(0, 1.3, 0.7)
			g.add_child(l)

## the web's portal pieces (black recess, swirl poster, neon frame) sit within half a metre of each portal's wall face
func _hide_old_portals(n: Node) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi and mi.mesh:
			var cp := mi.global_transform * mi.mesh.get_aabb().get_center()
			for pair in PORTALS:
				for i in 2:
					var at: Vector3 = pair[i * 2]
					if absf(cp.x - at.x) < 0.6 and absf(cp.z - at.z) < 1.3 and cp.y > at.y - 0.1 and cp.y < at.y + 3.3:
						mi.visible = false
						for fl in level.floor_things:   # so hiding/showing a floor never brings them back
							(fl as Array).erase(mi)
		_hide_old_portals(c)

# ---------------------------------------------------------------- Hall of Fame (the trophy room, Pete 26 Nov)

## rock singers and guitarists as gig posters (level/hall_of_fame, made by tools/hall_of_fame/make_posters.py) in
## glittery gold frames, round the walls above the trophy cases: [name, centre on the wall, the way it faces]
const FAME_Y := UF + 3.2
const FAME := [
	["freddie_mercury", Vector3(24.23, FAME_Y, -7.6), Vector3.RIGHT], ["brian_may", Vector3(24.23, FAME_Y, -5.4), Vector3.RIGHT],
	["slash", Vector3(24.23, FAME_Y, -1.8), Vector3.RIGHT], ["axl_rose", Vector3(24.23, FAME_Y, 5.6), Vector3.RIGHT],
	["jimi_hendrix", Vector3(24.23, FAME_Y, 7.7), Vector3.RIGHT],
	["robert_plant", Vector3(33.5, FAME_Y, 8.77), Vector3.FORWARD], ["jimmy_page", Vector3(35.8, FAME_Y, 8.77), Vector3.FORWARD],
	["mick_jagger", Vector3(38.1, FAME_Y, 8.77), Vector3.FORWARD],
	["eddie_van_halen", Vector3(36.4, FAME_Y, -8.77), Vector3.BACK], ["kurt_cobain", Vector3(38.7, FAME_Y, -8.77), Vector3.BACK],
]
const POSTER := Vector2(1.0, 1.267)   # the 600 x 760 art
const GLITTER := """shader_type spatial;
// gold leaf with glitter: tiny flakes that catch the light and twinkle as you move past
render_mode specular_schlick_ggx;
varying vec3 wp;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 cell = floor(wp * 160.0);
	float h = hash(cell);
	float flake = step(0.82, h);
	float tw = pow(max(0.0, sin(TIME * 2.5 + h * 60.0 + dot(VIEW, vec3(9.0, 7.0, 5.0)))), 16.0);
	ALBEDO = mix(vec3(0.86, 0.62, 0.24), vec3(1.0, 0.86, 0.5), flake * 0.6);
	METALLIC = 1.0;
	ROUGHNESS = mix(0.32, 0.12, flake);
	EMISSION = vec3(1.0, 0.9, 0.65) * flake * tw * 2.9;   // (2.2 till the glow started at 1.8: G1)
}"""

func _setup_hall_of_fame() -> void:
	var gm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GLITTER
	gm.shader = sh
	for e in FAME:
		var tex := load("res://level/hall_of_fame/%s.jpg" % e[0]) as Texture2D
		if tex == null:
			continue
		var n: Vector3 = e[2]
		var root := Node3D.new()
		add_child(root)
		root.global_position = e[1] + n * 0.02
		root.global_basis = Basis.looking_at(-n, Vector3.UP)   # +Z of the frame faces out of the wall
		var pic := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = POSTER
		pic.mesh = q
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = tex
		pm.roughness = 0.45
		pm.emission_enabled = true   # (a touch of its own light, so it reads like a lit print behind glass)
		pm.emission_texture = tex
		pm.emission_energy_multiplier = 0.18
		pic.material_override = pm
		pic.position.z = 0.035
		root.add_child(pic)
		var fw := 0.11   # the frame: four bars round it, standing proud of the picture
		for bar in [[Vector3(0, POSTER.y * 0.5 + fw * 0.5, 0), Vector3(POSTER.x + fw * 2.0, fw, 0.08)],
				[Vector3(0, -POSTER.y * 0.5 - fw * 0.5, 0), Vector3(POSTER.x + fw * 2.0, fw, 0.08)],
				[Vector3(-POSTER.x * 0.5 - fw * 0.5, 0, 0), Vector3(fw, POSTER.y, 0.08)],
				[Vector3(POSTER.x * 0.5 + fw * 0.5, 0, 0), Vector3(fw, POSTER.y, 0.08)]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = bar[1]
			mi.mesh = bm
			mi.material_override = gm
			mi.position = bar[0] + Vector3(0, 0, 0.04)
			root.add_child(mi)

# ---------------------------------------------------------------- the observatory (the space room, Pete 26 Nov)

## a ceiling full of stars: thousands of points that twinkle, a faint band of the Milky Way and a little nebula colour
const STARS_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float stars(vec2 uv, float scale, float thresh, float t) {
	vec2 g = uv * scale; vec2 c = floor(g); vec2 f = fract(g) - 0.5;
	float h = hash(c);
	vec2 o = vec2(hash(c + 3.1), hash(c + 7.7)) - 0.5;
	float d = length(f - o * 0.7);
	float s = smoothstep(0.08, 0.0, d) * step(thresh, h);
	return s * (0.6 + 0.4 * sin(t * (1.0 + h * 3.0) + h * 40.0));
}
void fragment() {
	vec2 uv = UV * vec2(1.0, 1.15);
	float band = exp(-pow((uv.x + uv.y * 0.6 - 0.85) * 3.2, 2.0));
	float neb = noise(uv * 4.0) * noise(uv * 9.0 + 2.0);
	vec3 col = vec3(0.012, 0.016, 0.04) + band * vec3(0.06, 0.06, 0.1) * (0.5 + neb)
		+ vec3(0.12, 0.03, 0.16) * smoothstep(0.35, 0.8, neb) * 0.5;
	float s = stars(uv, 90.0, 0.86, TIME) + stars(uv, 45.0, 0.9, TIME * 0.7) * 1.6 + stars(uv, 160.0, 0.8, TIME * 1.3) * 0.6 * (0.4 + band);
	col += vec3(1.0, 0.97, 0.9) * s;
	ALBEDO = col;
}"""

func _setup_star_ceiling() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(15.6, 17.6)   # the room: x 24..40, z -27..-9, ceiling at 11
	pm.flip_faces = true            # seen from below
	mi.mesh = pm
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = STARS_SHADER
	m.shader = sh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(32.0, 10.95, -18.0)

## walk up to the telescope and it spins round (each time someone comes up to it)
var _scope: Node3D
var _scope_v := 0.0
const SCOPE_NEAR := 2.6
func _scope_step(f: Node, s: Dictionary) -> void:
	if _scope == null:
		return
	var d: Vector3 = f.global_position - _scope.global_position
	var near := Vector2(d.x, d.z).length() < SCOPE_NEAR and absf(d.y) < 2.0
	if near and not s.get("scope", false):
		if absf(_scope_v) < 1.0:
			_scope_v = 7.0 if randf() < 0.5 else -7.0   # off it goes, one way or the other
		else:
			_scope_v += signf(_scope_v) * 4.0          # already turning: faster
		Sfx.play(self, "fistwhoosh", _scope.global_position + Vector3.UP * 2.0, -6.0, 0.6, 12.0)
	s["scope"] = near
