extends Node3D
## Splat Snipers' paint (Pete, 11 Dec: "paintball sniper so each fires tiny colourful balls that splat everywhere and
## if you hit someone it oozes all over them and they stay painted until death"; his extras the same day: painted
## footprints, goggle splat, scope glint). Every player has their own colour (colour_of). A shot still hits at once;
## a small glossy ball in the shooter's colour is seen flying down the line (BALL_SPEED), and where it lands:
## - on the level, a splat that stays for the match (decals on render layer 1, the oldest reused past WORLD_MAX), with
##   drops flying off it;
## - on a player, paint oozing over them: a splat on the bone it struck (so it moves with them) that spreads for a
##   moment, and a drip running down, layer on layer in each shooter's colour, until they're eliminated (decals on
##   PEOPLE_LAYER, which the characters' meshes carry while the mode is on). For WET_SECS after, they leave footprints
##   in it. On your own screen, the shooter's paint splats across it and runs off (goggle splat).
## A scoped sniper shows a glint at the front of its scope to anyone it points at (within GLINT_DEG).
## game/modes/splat_mode.gd makes one and turns it on; fighter.gd hands it each shot (shot()). Its pictures are
## paint/tex/, made by tools/paint_tex/make_paint.gd.

const Effects := preload("res://weapons/effects.gd")
const Sfx := preload("res://audio/sfx.gd")
const Weapons := preload("res://weapons/weapons.gd")

const TEX := "res://paint/tex/"
const SPLATS := 4
const PEOPLE_LAYER := 1 << 11     # render layer 12: what paint on people falls on
## the eight players' colours, in the order of game.fighters (you are the first)
const COLOURS: Array[Color] = [Color("#ff2e88"), Color("#ffd400"), Color("#00c2ff"), Color("#62e000"),
	Color("#ff7a00"), Color("#a646ff"), Color("#ff3b30"), Color("#00e0b0")]
const BALL_SPEED := 240.0         # m/s, how fast the ball is seen to fly (the hit itself is at once)
const WORLD_MAX := 240            # splats kept on the level (DESIGN §13)
const ON_BODY := 12               # splats kept on one player (each with its drip)
const WET_SECS := 8.0             # footprints for this long after a hit
const STRIDE := 0.72              # a print every this far
const PRINTS := 72
const PRINT_LIFE := 10.0
const GLINT_DEG := 25.0
## (Pete, 11 Dec: "Add a visual trail of tiny paint specs as you fire the sniper in Sniper Splat!") tiny round drops of
## the shot's paint left hanging behind the ball as it passes; they drift on a little, fall and shrink away. All shots'
## drops are one MultiMesh, so a match full of snipers costs one draw.
const SPECKS := 900               # drops in the air at once, every shot together
const SPECK_GAP := 0.3            # a drop every this far along the shot ...
const SPECK_MAX := 44             # ... up to this many a shot
const SPECK_NEAR := 4.0           # about half of them in this first stretch from the muzzle, where the shooter sees them
const SPECK_LIFE := Vector2(0.6, 1.2)     # seconds each hangs in the air
const SPECK_SIZE := Vector2(0.026, 0.05)  # across, in metres (a little bigger further down the line, to still read)
const SPECK_FALL := 5.5           # m/s²: lighter than real, they drift down

var game: Node = null
var on := false
## (the checks) counts
var balls := 0
var world_splats := 0
var body_splats := 0
var prints_made := 0
var goggles := 0
var glints_seen := 0
var specks := 0       # drops left along shots
var splat_sounds := 0 # landings heard (the checks)

var _speck_mm: MultiMesh
var _sp_pos := PackedVector3Array()
var _sp_vel := PackedVector3Array()
var _sp_t := PackedFloat32Array()      # seconds out (below 0: the ball hasn't passed it yet)
var _sp_life := PackedFloat32Array()
var _sp_size := PackedFloat32Array()
var _sp_on := PackedByteArray()
var _sp_live: Array[int] = []
var _sp_i := -1
var _hidden := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var _splat: Array[Texture2D] = []
var _splat_n: Array[Texture2D] = []
var _drip: Texture2D
var _print: Texture2D
var _orm: Texture2D
var _ball_mesh: SphereMesh
var _ball_mats := {}
var _world: Array[Decal] = []
var _world_i := -1
var _body := {}       # fighter id -> Array of [splat Decal, drip Decal]
var _bones := {}      # fighter id -> {bone -> BoneAttachment3D}
var _wet := {}        # fighter id -> {f, t, col, d, left}
var _prints: Array[Decal] = []
var _print_t: Array[float] = []
var _print_i := -1
var _glint_mat: StandardMaterial3D
var _glints := {}     # fighter id -> MeshInstance3D
var _hooked := {}
var _goggle_layer: CanvasLayer
var _goggle: Array[TextureRect] = []
var _goggle_drip: Array[TextureRect] = []
var _goggle_i := 0

func setup(g: Node) -> void:
	game = g
	name = "Paint"
	for k in SPLATS:
		var t: Texture2D = load(TEX + "splat_%d.png" % k)
		_splat.append(t)
		_splat_n.append(_normal_from_alpha(t.get_image()))
	_drip = load(TEX + "drip.png")
	_print = load(TEX + "print.png")
	var orm := Image.create(4, 4, false, Image.FORMAT_RGB8)
	orm.fill(Color(1.0, 0.16, 0.0))   # no occlusion, glossy, not metal: wet paint
	_orm = ImageTexture.create_from_image(orm)
	_ball_mesh = SphereMesh.new()
	_ball_mesh.radius = 0.03
	_ball_mesh.height = 0.06
	_ball_mesh.radial_segments = 10
	_ball_mesh.rings = 5
	_glint_mat = StandardMaterial3D.new()
	_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glint_mat.billboard_keep_scale = true
	_glint_mat.albedo_texture = load(TEX + "glint.png")
	_glint_mat.albedo_color = Color(2.4, 2.3, 2.0)   # (over 1: it blooms, bright even against the sky)
	_glint_mat.disable_receive_shadows = true
	_setup_specks()
	_goggle_layer = CanvasLayer.new()
	_goggle_layer.layer = 3
	add_child(_goggle_layer)
	for i in 4:
		var drip := TextureRect.new()
		drip.texture = _drip
		drip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		drip.stretch_mode = TextureRect.STRETCH_SCALE
		drip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drip.visible = false
		_goggle_layer.add_child(drip)
		_goggle_drip.append(drip)
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.visible = false
		_goggle_layer.add_child(tr)
		_goggle.append(tr)
	set_on(false)

## a raised edge for the paint: the alpha, blurred a little, read as height (on a 64 px copy: it's only the rim)
static func _normal_from_alpha(img: Image) -> Texture2D:
	var src := img.duplicate() as Image
	if src.is_compressed():
		src.decompress()
	src.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	var n := 64
	var h := PackedFloat32Array()
	h.resize(n * n)
	for y in n:
		for x in n:
			h[y * n + x] = src.get_pixel(x, y).a
	var out := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var l := h[y * n + maxi(x - 1, 0)]
			var r := h[y * n + mini(x + 1, n - 1)]
			var u := h[maxi(y - 1, 0) * n + x]
			var d := h[mini(y + 1, n - 1) * n + x]
			var nv := Vector3((l - r) * 2.2, (u - d) * 2.2, 1.0).normalized()
			out.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(out)

func set_on(v: bool) -> void:
	on = v
	visible = v
	set_process(v)
	set_physics_process(v)
	_goggle_layer.visible = v
	if game == null:
		return
	for f in game.fighters:
		_people_layer(f, v)
		if v and not _hooked.has(f.get_instance_id()):
			_hooked[f.get_instance_id()] = true
			f.died.connect(_on_died.bind(f))
			# (16 Dec) a character picked on the start screen is a new body, built without the layer the paint lands on:
			# the paint on you, and on the bot that had that character, went unseen all match
			f.model_changed.connect(func() -> void: _people_layer(f, on))
	if not v:
		clear()

## everything off the map and off everyone
func clear() -> void:
	for d in _world:
		d.visible = false
	if game:
		for f in game.fighters:
			_clean(f)
	for d in _prints:
		d.visible = false
	_print_t.fill(0.0)
	for gl in _glints.values():
		(gl as Node3D).visible = false
	for i in _sp_live:
		_sp_on[i] = 0
		_speck_mm.set_instance_transform(i, _hidden)
	_sp_live.clear()

func _people_layer(f: Node, add: bool) -> void:
	var m: Node = f.get("model")
	if m == null:
		return
	for gi in m.find_children("*", "GeometryInstance3D", true, false):
		if add:
			(gi as GeometryInstance3D).layers |= PEOPLE_LAYER
		else:
			(gi as GeometryInstance3D).layers &= ~PEOPLE_LAYER

func colour_of(f: Node) -> Color:
	if game == null:
		return Color.WHITE
	var i: int = game.fighters.find(f)
	return COLOURS[i % COLOURS.size()] if i >= 0 else Color.WHITE

## a shot from `f`: the ball flies from `from` to `to` and lands there. `normal` is the surface's (zero for nothing hit);
## `foe` whoever it struck, if anyone. `rainbow`: the rainbow sniper's ball, a new colour each shot
func shot(f: Node, from: Vector3, to: Vector3, normal: Vector3, foe: Node, head: bool, rainbow := false) -> void:
	if not on:
		return
	var col := colour_of(f)
	if rainbow:
		col = Color.from_hsv(float(randi() % 12) / 12.0, 0.85, 1.0)
	balls += 1
	var ball := MeshInstance3D.new()
	ball.mesh = _ball_mesh
	ball.material_override = _ball_mat(col)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.global_position = from
	var L := from.distance_to(to)
	var dir := (to - from) / L if L > 0.01 else Vector3.FORWARD
	Effects.tracer(self, from, to, Color(col.r, col.g, col.b, 0.8), 0.011)
	_trail(from, dir, L, col)
	var tw := ball.create_tween()
	tw.tween_property(ball, "global_position", to, clampf(L / BALL_SPEED, 0.02, 0.4))
	tw.tween_callback(_land.bind(ball, to, normal, foe, head, col, dir))

# ---------------------------------------------------------------- the trail of specks

func _setup_specks() -> void:
	var sm := SphereMesh.new()   # (round drops: never square)
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 8
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # (bright pops of paint, even in the shade)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true   # (the players' own colours, not washed out)
	mat.disable_receive_shadows = true
	sm.material = mat
	_speck_mm = MultiMesh.new()
	_speck_mm.transform_format = MultiMesh.TRANSFORM_3D
	_speck_mm.use_colors = true
	_speck_mm.mesh = sm
	_speck_mm.instance_count = SPECKS
	_sp_pos.resize(SPECKS)   # (one by one: a packed array in a loop is a copy)
	_sp_vel.resize(SPECKS)
	_sp_t.resize(SPECKS)
	_sp_life.resize(SPECKS)
	_sp_size.resize(SPECKS)
	_sp_on.resize(SPECKS)
	for i in SPECKS:
		_speck_mm.set_instance_transform(i, _hidden)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PaintSpecks"
	mmi.multimesh = _speck_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))   # (never culled: they're everywhere)
	add_child(mmi)

## the drops along one shot, from the muzzle down `dir` for L metres, each let out as the ball passes it
func _trail(from: Vector3, dir: Vector3, L: float, col: Color) -> void:
	var n := clampi(int(L / SPECK_GAP), 4, SPECK_MAX)
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var near := minf(SPECK_NEAR, L)
	for k in n:
		var d: float
		if k % 2 == 0 or L <= near:   # (half in the first few metres, the rest spread down the line)
			d = randf_range(minf(0.25, near), near)
		else:
			d = randf_range(near, L)
		_sp_i = (_sp_i + 1) % SPECKS
		var i := _sp_i
		var spray := 1.0 if d < near else 0.6   # (the near ones spray out more: you see them fan from the barrel)
		_sp_pos[i] = from + dir * d + (side * randf_range(-1.0, 1.0) + up * randf_range(-1.0, 1.0)) * 0.03
		_sp_vel[i] = dir * randf_range(0.8, 3.5) + (side * randf_range(-1.0, 1.0) + up * randf_range(-0.4, 1.0)) * randf_range(0.3, 1.1) * spray
		_sp_t[i] = -d / BALL_SPEED
		_sp_life[i] = randf_range(SPECK_LIFE.x, SPECK_LIFE.y)
		_sp_size[i] = randf_range(SPECK_SIZE.x, SPECK_SIZE.y) * (1.0 + minf(d, 40.0) * 0.025)
		_speck_mm.set_instance_color(i, col.lightened(randf_range(0.0, 0.2)))
		_speck_mm.set_instance_transform(i, _hidden)   # (till the ball passes; a reused drop mustn't hang where it was)
		if _sp_on[i] == 0:
			_sp_on[i] = 1
			_sp_live.append(i)
		specks += 1

func _specks_step(dt: float) -> void:
	if _sp_live.is_empty():
		return
	var keep: Array[int] = []
	for i in _sp_live:
		var t := _sp_t[i] + dt
		_sp_t[i] = t
		if t < 0.0:
			keep.append(i)
			continue
		var life := _sp_life[i]
		if t >= life:
			_sp_on[i] = 0
			_speck_mm.set_instance_transform(i, _hidden)
			continue
		var v := _sp_vel[i]
		v.y -= SPECK_FALL * dt
		v *= 1.0 - minf(2.4 * dt, 0.5)   # (air: they slow quickly)
		_sp_vel[i] = v
		_sp_pos[i] += v * dt
		var k := t / life
		var s := _sp_size[i] * minf(1.0, 0.35 + t * 25.0) * (1.0 if k < 0.55 else 1.0 - (k - 0.55) / 0.45)
		_speck_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), _sp_pos[i]))
		keep.append(i)
	_sp_live = keep

func _ball_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html(false)
	if _ball_mats.has(key):
		return _ball_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.45
	_ball_mats[key] = m
	return m

func _land(ball: Node3D, at: Vector3, normal: Vector3, foe: Node, head: bool, col: Color, dir: Vector3) -> void:
	ball.queue_free()
	if not on:
		return
	var out := normal if normal.length() > 0.1 else -dir
	# (18 Dec, the review's S4: paint landed without a sound) a wet splat, higher and shorter than a splash in water;
	# fuller on a body, and on your own goggles right in your ears
	if foe != null and is_instance_valid(foe) and foe.alive:
		_paint_body(foe, at, dir, col, head)
		if foe.is_player:
			goggle_splat(col, head)
			Sfx.play_ui(self, "paint_splat", -7.0 if head else -10.0, randf_range(1.55, 1.7))
		else:
			Sfx.play(self, "paint_splat", at, -9.0, 1.75, 24.0, 0.12)
	elif normal.length() > 0.1:
		_splat_world(at, normal, col)
		Sfx.play(self, "paint_splat", at, -13.0, 2.05, 20.0, 0.15)
	splat_sounds += 1
	# drops of it flying off (round drops in one colour: no confetti)
	Effects._burst(self, at + out * 0.03, Effects._drop_mesh(0.02, col), 9 if foe else 7, 0.45, Vector2(1.4, 3.6), 12.0, out, 65.0, Vector2(0.6, 1.4))

static func _facing(at: Vector3, up: Vector3, spin := true) -> Transform3D:
	var y := up.normalized()
	var ref := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y)
	var b := Basis(x, y, z)
	if spin:
		b = b.rotated(y, randf() * TAU)
	return Transform3D(b, at)

func _splat_world(at: Vector3, n: Vector3, col: Color) -> void:
	var d: Decal
	if _world.size() < WORLD_MAX:
		d = Decal.new()
		d.cull_mask = 1
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.normal_fade = 0.4
		d.texture_orm = _orm
		add_child(d)
		_world.append(d)
		_world_i = _world.size() - 1
	else:
		_world_i = (_world_i + 1) % WORLD_MAX
		d = _world[_world_i]
	var k := randi() % SPLATS
	d.texture_albedo = _splat[k]
	d.texture_normal = _splat_n[k]
	var s := randf_range(0.8, 1.15)   # (0.42-0.66 read as a dot a few metres off, played 11 Dec)
	d.size = Vector3(s, 0.3, s)
	d.modulate = col
	d.visible = true
	d.global_transform = _facing(at, n)
	world_splats += 1

func _paint_body(f: Node, at: Vector3, dir: Vector3, col: Color, head: bool) -> void:
	var m: Node = f.get("model")
	var sk: Skeleton3D = m.get("skel") if m else null
	if sk == null:
		return
	var best := 0
	var bd := INF
	for i in sk.get_bone_count():
		var p := sk.global_transform * sk.get_bone_global_pose(i).origin
		var dd := p.distance_squared_to(at)
		if dd < bd:
			bd = dd
			best = i
	var att := _attachment(f, sk, best)
	var k := randi() % SPLATS
	var d := Decal.new()
	d.cull_mask = PEOPLE_LAYER
	d.texture_albedo = _splat[k]
	d.texture_normal = _splat_n[k]
	d.texture_orm = _orm
	d.modulate = col
	d.normal_fade = 0.3
	d.upper_fade = 0.15
	d.lower_fade = 0.15
	att.add_child(d)
	var s := (1.0 if head else 0.85) * randf_range(0.85, 1.15)   # (0.3, then 0.58, read as dabs on a body, played 11 Dec)
	d.size = Vector3(s * 0.35, 0.4, s * 0.35)
	d.global_transform = _facing(at, -dir)
	# it oozes: spreading out over a moment
	var tw := d.create_tween()
	tw.tween_property(d, "size", Vector3(s, 0.4, s), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# and a drip running down from it
	var dr := Decal.new()
	dr.cull_mask = PEOPLE_LAYER
	dr.texture_albedo = _drip
	dr.texture_orm = _orm
	dr.modulate = col
	dr.normal_fade = 0.3
	att.add_child(dr)
	var y := -dir
	var z := Vector3.DOWN - y * y.dot(Vector3.DOWN)
	z = z.normalized() if z.length() > 0.2 else y.cross(Vector3.RIGHT).normalized()
	var x := y.cross(z).normalized()
	var w := randf_range(0.075, 0.11)
	var top := at + z * s * 0.1
	dr.global_transform = Transform3D(Basis(x, y, z), top)
	var start := dr.position
	var down := dr.basis.z.normalized()
	var run := randf_range(0.34, 0.55)
	var grow := func(t: float) -> void:
		if is_instance_valid(dr):
			var len := maxf(0.02, run * t)
			dr.size = Vector3(w, 0.4, len)
			dr.position = start + down * len * 0.5
	grow.call(0.0)
	tw.tween_method(grow, 0.0, 1.0, 1.6).set_ease(Tween.EASE_OUT)
	var list: Array = _body.get(f.get_instance_id(), [])
	list.append([d, dr])
	while list.size() > ON_BODY:
		var old: Array = list.pop_front()
		for o in old:
			if is_instance_valid(o):
				(o as Node).queue_free()
	_body[f.get_instance_id()] = list
	body_splats += 1
	_wet[f.get_instance_id()] = {"f": f, "t": WET_SECS, "col": col, "d": 0.0, "left": false}

func _attachment(f: Node, sk: Skeleton3D, bone: int) -> BoneAttachment3D:
	var per: Dictionary = _bones.get(f.get_instance_id(), {})
	var att: BoneAttachment3D = per.get(bone)
	if att == null or not is_instance_valid(att):
		att = BoneAttachment3D.new()
		att.bone_idx = bone
		sk.add_child(att)
		per[bone] = att
		_bones[f.get_instance_id()] = per
	return att

## how many splats are on someone (the checks)
func paint_on(f: Node) -> int:
	return (_body.get(f.get_instance_id(), []) as Array).size()

func _clean(f: Node) -> void:
	for pair: Array in _body.get(f.get_instance_id(), []):
		for o in pair:
			if is_instance_valid(o):
				(o as Node).queue_free()
	_body.erase(f.get_instance_id())
	_wet.erase(f.get_instance_id())

func _on_died(_src: Node, f: Node) -> void:
	_clean(f)

# ---------------------------------------------------------------- footprints

func _physics_process(dt: float) -> void:
	for id in _wet.keys():
		var w: Dictionary = _wet[id]
		var f: Node = w.f
		if not is_instance_valid(f) or not f.alive:
			_wet.erase(id)
			continue
		w.t = float(w.t) - dt
		if float(w.t) <= 0.0:
			_wet.erase(id)
			continue
		if not f.is_on_floor():
			continue
		var v := Vector2(f.velocity.x, f.velocity.z)
		var sp := v.length()
		if sp < 0.8:
			continue
		w.d = float(w.d) + sp * dt
		if float(w.d) < STRIDE:
			continue
		w.d = 0.0
		w.left = not bool(w.left)
		var fwd := Vector3(v.x, 0.0, v.y) / sp
		var side := fwd.cross(Vector3.UP) * (-0.11 if bool(w.left) else 0.11)
		_footprint(f.global_position + side, fwd, w.col, float(w.t) / WET_SECS)
	for i in _prints.size():
		if _print_t[i] <= 0.0:
			continue
		_print_t[i] -= dt
		var d := _prints[i]
		if _print_t[i] <= 0.0:
			d.visible = false
		elif _print_t[i] < 3.0:
			d.modulate.a = float(d.get_meta("a", 0.9)) * _print_t[i] / 3.0

func _footprint(at: Vector3, fwd: Vector3, col: Color, fresh: float) -> void:
	var d: Decal
	if _prints.size() < PRINTS:
		d = Decal.new()
		d.cull_mask = 1
		d.texture_albedo = _print
		d.texture_orm = _orm
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.normal_fade = 0.5
		add_child(d)
		_prints.append(d)
		_print_t.append(0.0)
		_print_i = _prints.size() - 1
	else:
		_print_i = (_print_i + 1) % PRINTS
		d = _prints[_print_i]
	d.size = Vector3(0.12, 0.4, 0.27)
	var a := lerpf(0.45, 0.92, fresh)   # the paint wearing off the soles
	d.set_meta("a", a)
	d.modulate = Color(col.r, col.g, col.b, a)
	d.visible = true
	var y := Vector3.UP
	var z := -fwd
	d.global_transform = Transform3D(Basis(y.cross(z), y, z), at)
	_print_t[_print_i] = PRINT_LIFE
	prints_made += 1

# ---------------------------------------------------------------- goggle splat

## the shooter's paint across your screen, sliding and fading off over about a second; more of it for a head shot
func goggle_splat(col: Color, head := false) -> void:
	var vp := get_viewport().get_visible_rect().size
	var tr := _goggle[_goggle_i]
	var drip := _goggle_drip[_goggle_i]
	_goggle_i = (_goggle_i + 1) % _goggle.size()
	var s := vp.y * (0.8 if head else 0.5) * randf_range(0.9, 1.1)
	tr.texture = _splat[randi() % SPLATS]
	tr.size = Vector2(s, s)
	tr.pivot_offset = tr.size * 0.5
	var c := vp * 0.5 + Vector2(randf_range(-0.22, 0.22) * vp.x, randf_range(-0.16, 0.12) * vp.y)
	tr.position = c - tr.size * 0.5
	tr.rotation = randf() * TAU
	tr.modulate = Color(col.r, col.g, col.b, 0.94)
	tr.scale = Vector2.ONE * 0.55
	tr.visible = true
	var dw := s * 0.09
	drip.size = Vector2(dw, 1.0)
	drip.position = c + Vector2(randf_range(-0.12, 0.12) * s - dw * 0.5, s * 0.05)
	drip.modulate = Color(col.r, col.g, col.b, 0.9)
	drip.visible = true
	goggles += 1
	var tw := tr.create_tween()
	tw.tween_property(tr, "scale", Vector2.ONE, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.3)
	tw.set_parallel(true)
	tw.tween_property(tr, "position:y", tr.position.y + s * 0.22, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_property(tr, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_property(drip, "size:y", s * 0.75, 0.9)
	tw.tween_property(drip, "modulate:a", 0.0, 0.95).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void:
		tr.visible = false
		drip.visible = false)

# ---------------------------------------------------------------- scope glint

func _process(dt: float) -> void:
	_specks_step(dt)
	if game == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for f in game.fighters:
		var id: int = f.get_instance_id()
		var show := false
		var at := Vector3.ZERO
		var k := 0.0
		if f.alive and not f.downed and not f.is_player and float(f.ads_k) > 0.85 \
				and String(Weapons.ads(f.current_weapon()).get("sight", "")) == "scope":
			var aim: Vector3 = f.aim_forward()
			at = f.eye_pos() + aim * 0.35 + Vector3.UP * 0.02
			var to_cam := cam.global_position - at
			var dist := to_cam.length()
			if dist > 1.5:
				var ang := rad_to_deg(acos(clampf(aim.dot(to_cam / dist), -1.0, 1.0)))
				k = clampf(1.0 - ang / GLINT_DEG, 0.0, 1.0)
				show = k > 0.0
				if show:
					var gl := _glint(id)
					gl.global_position = at
					# the same size on screen near or far, about 45 px at 1080p (0.024 a metre was 12 px at 13 m, played 11 Dec)
					gl.scale = Vector3.ONE * clampf(dist * 0.18, 0.5, 40.0) * (0.55 + 0.45 * k) * randf_range(0.92, 1.08)
					glints_seen += 1
		if not show and _glints.has(id):
			(_glints[id] as Node3D).visible = false
		elif show:
			(_glints[id] as Node3D).visible = true

func _glint(id: int) -> MeshInstance3D:
	if _glints.has(id):
		return _glints[id]
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	mi.material_override = _glint_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_glints[id] = mi
	return mi
