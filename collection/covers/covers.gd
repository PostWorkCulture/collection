extends Node3D
## Hide & Seek's sheets and covers (Pete, 11 Dec: "in hide and seek mode create a sheet/cover than be use for some
## windows/buildings/structures to create great hiding spots"). hide_mode.gd makes one of these the first time the
## mode is on and shows it only while it is. The same ones on a map every match (picked with a fixed seed per map, so
## the spots Pete passed are the spots that play; Pete, 11 Dec: "Show me all the different hiding spots before publish
## on all maps"; main.gd "covers_tour" photographs them):
## - drapes (sheet.gd "drape") across some of the Mansion's windows, a step into the room, to the floor: up to
##   DRAPES_N, half on each floor, 12 m apart, only where the nook behind is clear of furniture;
## - lean-tos (sheet.gd "tent") against walls out in the open on any map: house walls, barns and huts, the Fort,
##   cliffs and rocks, wherever 3.4 m of upright wall stands on level, clear ground under the sky: TENTS_N (Pete,
##   11 Dec: 6 on every map), 14 m apart (9 m where a map hasn't six walls that far apart) and 12 m from the pen.
##   Never within 4 m of a ladder's foot (the Valley's perches' rope ladders hang down a wall).
## - cabanas (sheet.gd "cabana") on the Mansion's roof (Pete, 13 Dec: "There are no hiding spots on top of mansion when
##   there should be at least 2"; its flat roof has no wall a lean-to fits on): ROOF_N, ROOF_GAP apart, ROOF_EDGE in
##   from the parapet, on level roof (not a skylight) with room all round, clear of the zips' cables and the roof zips'
##   landings. Seeded on their own and placed first, so the drapes and lean-tos Pete passed don't move.
## Bot hiders hide in them (bot_brain.gd _pick_hide_spot), bot seekers look in them now and then, and no bot sees
## through them (sheet.gd LAYER).
## Built BUDGET_MS a frame (all of it took up to half a second in one go, a stall on the start screen as the mode was
## picked): every spot to try is listed first, in the seeded order, and tried a few at a time; `done` once they're all
## placed. The cloth shares one material (sheet.gd warm()), made while the map loads.

const Sheet := preload("res://covers/sheet.gd")

const DRAPES_N := 8
const TENTS_N := 6
const ROOF_N := 3            # (Pete, 13 Dec: "at least 2")
const ROOF_GAP := 16.0
const ROOF_EDGE := 4.5
const CABANA_W := 2.6
const WORLD := 1

var sheets: Array = []
var built := false
var done := false            # every cover placed (built BUDGET_MS a frame, so picking the mode never stalls the start screen)
var rng := RandomNumberGenerator.new()   # (seeded by the map: the same covers every match)
# (the checks)
var drapes := 0
var tents := 0
var cabanas := 0
var _roof_rng := RandomNumberGenerator.new()   # (the roof's own, so the drapes' and lean-tos' draws are as they were)
var _roof_at: Array = []
var build_ms := 0.0          # all the frames' building together
var worst_ms := 0.0          # the most in one frame
var why := {}   # (how many spots each test turned down)

const BUDGET_MS := 4.0
var _work: Array = []        # what's left to try, from the back: ["drape", window] or ["tent", floor spot, gap]
var _game: Node
var _pen := Vector3.ZERO
var _drape_at: Array = []    # the drapes' windows
var _per_floor := {}         # drapes on each floor
var _placed: Array = []      # every cover's middle

func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state

## starts placing this match's covers (hs: hide_mode.gd, for the pen and the floor spots); done a few ms a frame after
func build(hs: Node) -> void:
	built = true
	_game = hs.game
	_pen = hs.pen
	var lv: Node = _game.level
	rng.seed = hash("covers " + String(lv.map))
	if lv.site == null:
		# the roof's cabanas first (their own draw: nothing after them changes)
		_roof_rng.seed = hash("roof covers " + String(lv.map))
		var roof: Array = _game.cand_roof.duplicate()
		for i in range(roof.size() - 1, 0, -1):
			var j := _roof_rng.randi_range(0, i)
			var t: Variant = roof[i]
			roof[i] = roof[j]
			roof[j] = t
		for c in roof:
			_work.append(["cabana", c])
		for w in _shuffled(lv.layout.get("windows", [])):
			_work.append(["drape", w])
	# every floor spot once (the Valley and the Cove list some twice or more); most stand nowhere near a wall, so all
	# are tried: 14 m apart, and a map that hasn't TENTS_N walls that far apart (the Valley: its huts' walls are mostly
	# window and door) goes round again at 9 m, which lets a building have one on a second side
	var seen := {}
	var cands: Array = []
	for c in _game.cand_out + _game.cand_in:
		var key := Vector3i((c as Vector3).round())
		if not seen.has(key):
			seen[key] = true
			cands.append(c)
	cands = _shuffled(cands)
	for gap in [14.0, 9.0]:
		for c in cands:
			_work.append(["tent", c, gap])
	_work.reverse()
	process_mode = Node.PROCESS_MODE_ALWAYS   # (built even while the start screen has the game paused)

func _process(_dt: float) -> void:
	if done or not built:
		return
	var t0 := Time.get_ticks_usec()
	while not _work.is_empty() and float(Time.get_ticks_usec() - t0) < BUDGET_MS * 1000.0:
		var w: Array = _work.pop_back()
		if w[0] == "drape":
			_try_drape(w[1])
		elif w[0] == "cabana":
			_try_cabana(w[1])
		else:
			_try_tent(w[1], float(w[2]))
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	build_ms += ms
	worst_ms = maxf(worst_ms, ms)
	done = _work.is_empty()

func set_on(on: bool) -> void:
	visible = on
	for s in sheets:
		s.set_on(on)

func _add(s: Node3D) -> void:
	sheets.append(s)
	_placed.append(s.middle)
	s.set_on(visible)

## a shuffle by this map's own seed
func _shuffled(a: Array) -> Array:
	var b := a.duplicate()
	for i in range(b.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = b[i]
		b[i] = b[j]
		b[j] = t
	return b

## the hiding spots in them, for the bots
func spots() -> Array:
	return sheets.map(func(s): return s.spot)

func _physics_process(_dt: float) -> void:
	if not visible or sheets.is_empty():
		return
	var game: Node = get_parent().game if get_parent() else null
	if game == null:
		return
	for s in sheets:
		var near: Array = []
		for f in game.fighters:
			if f.alive and (f.global_position as Vector3).distance_to(s.middle) < Sheet.PUSH_R:
				near.append(f)
		s.press(near)

# ---------------------------------------------------------------- the Mansion's windows

func _try_drape(w: Dictionary) -> void:
	if drapes >= DRAPES_N:
		return
	var ax: bool = bool(w.get("ax", true))
	var at: float = float(w.at)
	var a: float = float(w.a)
	var b: float = float(w.b)
	var floor_y: float = float(w.s0) - 0.45
	var fl := roundi(floor_y)
	if int(_per_floor.get(fl, 0)) >= DRAPES_N / 2:
		return
	var mid := (a + b) * 0.5
	var inward := Vector3(0, 0, -signf(at)) if ax else Vector3(-signf(at), 0, 0)
	var on_wall := Vector3(mid, floor_y, at) if ax else Vector3(at, floor_y, mid)
	if _crowded(on_wall, _drape_at, 12.0):
		return
	# the wall's inner face, under the sill
	var from := on_wall + inward * 3.0 + Vector3.UP * 0.25
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, from - inward * 4.0, WORLD))
	if hit.is_empty() or absf((hit.position - on_wall).dot(inward)) > 0.6:
		return
	var face: Vector3 = hit.position
	var floor_hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(face + inward * 0.5 + Vector3.UP * 1.0, face + inward * 0.5 + Vector3.DOWN * 1.0, WORLD))
	if floor_hit.is_empty():
		return
	var base := Vector3(face.x, (floor_hit.position as Vector3).y, face.z)
	var width := absf(b - a)
	var top := float(w.s1) - floor_y + 0.3
	# the nook and the sheet's line clear of furniture, and room over the pole
	if not _clear(base + inward * 0.5 + Vector3.UP * 1.3, Vector3(width + 0.6, 2.2, 0.8), inward):
		return
	if not _clear(base + inward * 0.88 + Vector3.UP * (top * 0.5 + 0.1), Vector3(width + 1.0, top - 0.1, 0.12), inward):
		return
	var s := Sheet.new()
	add_child(s)
	s.drape(base + inward * 0.02, inward, width, top, drapes, 0.3)   # (each the next fabric along)
	_add(s)
	_drape_at.append(on_wall)
	_per_floor[fl] = int(_per_floor.get(fl, 0)) + 1
	drapes += 1

# ---------------------------------------------------------------- cabanas on the Mansion's roof

func _try_cabana(p: Vector3) -> void:
	if cabanas >= ROOF_N:
		return
	var h: Dictionary = _game.level.house
	var hx: float = h.get("x", 40.0)
	var hz: float = h.get("z", 27.0)
	if absf(p.x) > hx - ROOF_EDGE or absf(p.z) > hz - ROOF_EDGE:
		_no("roof edge")
		return
	if _crowded(p, _roof_at, ROOF_GAP):
		_no("crowded")
		return
	var sp := _space()
	# level roof under all of it and a little round it, none of it a skylight
	var half := CABANA_W * 0.5 + 0.4
	var gy := p.y
	for i in 3:
		for j in 3:
			var o := p + Vector3((i - 1) * half, 1.5, (j - 1) * half)
			var g := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 3.0, WORLD))
			if g.is_empty() or (g.normal as Vector3).y < 0.95 or absf((g.position as Vector3).y - p.y) > 0.12 \
					or (g.collider as Node).has_meta("glass"):
				_no("roof not level")
				return
			gy = maxf(gy, (g.position as Vector3).y)
	var foot := Vector3(p.x, gy, p.z)
	# room for it and to walk round it: nothing solid there (the davits, the telescope, the zips' blocks)
	if not _clear(foot + Vector3.UP * 1.8, Vector3(CABANA_W + 0.8, 3.4, CABANA_W + 0.8), Vector3.FORWARD):
		_no("not clear")
		return
	if _by_zip(foot):
		_no("zip")
		return
	var s := Sheet.new()
	add_child(s)
	s.cabana(foot, CABANA_W, cabanas, -Vector3(foot.x, 0, foot.z))
	sheets.append(s)   # (not in _placed: the lean-tos' spacing is as it was)
	s.set_on(visible)
	_roof_at.append(foot)
	cabanas += 1

## near a zip: its cable or its rider's body passing through where the cabana would stand (the hall's two lines come up
## through the skylights onto the roof), or a roof zip's landing
func _by_zip(foot: Vector3) -> bool:
	var zips: Node = _game.get_parent().get_node_or_null("Ziplines") if _game.get_parent() else null
	if zips == null:
		return false
	var reach := CABANA_W * 0.5 + 1.5
	for line in zips.lines:
		var a: Vector3 = line.a
		var b: Vector3 = line.b
		for k in 41:
			var q := a.lerp(b, k / 40.0)
			for y in [q.y, q.y - 2.15]:   # (the handle, and the rider's feet under it)
				if absf(q.x - foot.x) < reach and absf(q.z - foot.z) < reach and y > foot.y - 0.5 and y < foot.y + 4.0:
					return true
		var over: Variant = line.get("over")
		if over != null and Vector2((over as Vector3).x - foot.x, (over as Vector3).z - foot.z).length() < 6.0 \
				and absf((over as Vector3).y - foot.y) < 3.0:
			return true
	return false

# ---------------------------------------------------------------- lean-tos against walls in the open

const TENT_W := 3.4
func _try_tent(p: Vector3, gap: float) -> void:
	if tents >= TENTS_N:
		_work.clear()
		return
	if p.distance_to(_pen) < 12.0:
		_no("pen")
		return
	if _crowded(p, _placed, gap):
		_no("crowded")
		return
	var found: Variant = _wall_near(p)
	if found == null:
		return
	var base: Vector3 = found[0]
	var out: Vector3 = found[1]
	if _crowded(base, _placed, 8.0):
		_no("crowded")
		return
	if _by_ladder(base, _game.level.ladders):
		_no("ladder")
		return
	var s := Sheet.new()
	add_child(s)
	s.tent(base + out * 0.03, out, TENT_W, tents)
	_add(s)
	tents += 1

## within 4 m of the foot of a ladder (the Valley's perches' rope ladders hang down a wall: not behind the cloth)
func _by_ladder(p: Vector3, ladders: Array) -> bool:
	for b in ladders:   # (level_builder.gd's ladders: every map's climbable boxes)
		var box: AABB = b
		var c := box.get_center()
		if Vector2(p.x, p.z).distance_to(Vector2(c.x, c.z)) < 4.0 and p.y > box.position.y - 2.0 and p.y < box.end.y:
			return true
	return false

func _crowded(p: Vector3, placed: Array, gap: float) -> bool:
	for q in placed:
		if (q as Vector3).distance_to(p) < gap:
			return true
	return false

## a wall near p a lean-to fits on: [its foot on the ground, out from it], or null
func _wall_near(p: Vector3) -> Variant:
	var sp := _space()
	var k0 := rng.randi() % 8
	for k in 8:
		var ang := float((k + k0) % 8) * TAU / 8.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var eye := p + Vector3.UP * 1.2
		var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * 3.5, WORLD))
		if hit.is_empty():
			_no("no wall")
			continue
		var n: Vector3 = hit.normal
		if absf(n.y) > 0.15:
			_no("slope")
			continue
		var out := Vector3(n.x, 0, n.z).normalized()
		var along := Vector3.UP.cross(out)
		var hit_at := Vector3((hit.position as Vector3).x, p.y, (hit.position as Vector3).z)
		# upright and unbroken (no window or door) across its width, 0.3–2.95 m up (the batten's at 2.85); slid along
		# the wall up to 4.5 m each way when the spot is near a corner or an opening
		var foot := hit_at
		var ok := false
		for slide in [0.0, -1.5, 1.5, -3.0, 3.0, -4.5, 4.5]:
			foot = hit_at + along * float(slide)
			if _wall_ok(sp, foot, out, along):
				ok = true
				break
		if not ok:
			_no("wall broken")
			continue
		# level ground under all of it
		var ground := []
		for s in [-0.5, 0.5]:
			for d in [0.3, 1.8]:
				var o: Vector3 = foot + along * (s * TENT_W) + out * d + Vector3.UP * 1.0
				var g := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 2.5, WORLD))
				if g.is_empty() or (g.normal as Vector3).y < 0.85 or absf((g.position as Vector3).y - p.y) > 0.3:
					ok = false
					break
				ground.append((g.position as Vector3).y)
			if not ok:
				break
		if not ok:
			_no("ground")
			continue
		var gy: float = ground.max()
		foot.y = gy
		# room for it, guy ropes and all, and the sky over it (out in the open, not under a roof or a bridge)
		if not _clear(foot + out * 1.25 + Vector3.UP * 1.6, Vector3(TENT_W + 0.4, 2.8, 2.3), out):
			_no("not clear")
			continue
		var sky := foot + out * 1.0 + Vector3.UP * 3.2
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(sky, sky + Vector3.UP * 30.0, WORLD)).is_empty():
			_no("roofed")
			continue
		return [foot, out]
	return null

## a flat, upright face TENT_W across (and a little), 0.3–2.95 m up, foot the middle of its foot, out away from it
func _wall_ok(sp: PhysicsDirectSpaceState3D, foot: Vector3, out: Vector3, along: Vector3) -> bool:
	for s in [-0.5, 0.0, 0.5]:
		for y in [0.3, 1.2, 2.1, 2.95]:
			var o: Vector3 = foot + along * (float(s) * (TENT_W + 0.2)) + out * 1.0 + Vector3.UP * float(y)
			var h2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - out * 1.6, WORLD))
			if h2.is_empty() or (h2.normal as Vector3).dot(out) < 0.85 or absf((h2.position - o).dot(out) + 1.0) > 0.15:
				return false
	return true

func _no(what: String) -> void:
	why[what] = int(why.get(what, 0)) + 1

## nothing solid in a box: centre c, size (across, high, deep), its depth along `facing`
func _clear(c: Vector3, size: Vector3, facing: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = size
	q.shape = b
	q.collision_mask = WORLD
	var z := Vector3(facing.x, 0, facing.z).normalized()
	q.transform = Transform3D(Basis.looking_at(-z, Vector3.UP), c)
	return _space().intersect_shape(q, 1).is_empty()
