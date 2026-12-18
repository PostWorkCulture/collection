extends Node3D
## Lighthouse Cove, the third map (DESIGN.md §9c, docs/collection/plan_lighthouse_cove.md). A fishing village wrapped
## round a horseshoe bay: the village climbs the west cliff in three terraces, a stone harbour wall and a wooden pier
## reach into the bay, a beach and sea caves sit under the north cliff with the clifftop meadow above, an old wreck lies
## in the cove under the headland, and the lighthouse stands on the rocky east point.
## Phase 2, the grey box: the ground, cliffs and caves, the buildings as plain blocks with their doors, windows and
## roofs (level/cove_kit.gd), every way up, the spawns, star spots, shops, the crown's stand and the pen.
## Phase 3, the tide (§9c): the sea rises 1.4 m and falls again every 4 minutes; at high tide the sea caves and the
## wreck's hold flood and push you back out, the bots switch to a second navigation mesh, a foghorn sounds as it turns.
## x runs west to east, z north (inland) to south (the open sea); low water is at y 0.

const Kit := preload("res://level/cove_kit.gd")
const JumpPad := preload("res://jump_pad/jump_pad.gd")
const Sfx := preload("res://audio/sfx.gd")
const CoveLook := preload("res://level/cove_look.gd")
const CoveReef := preload("res://level/cove_reef.gd")
const MinimapPlan := preload("res://ui/minimap_plan.gd")
const CoveWreck := preload("res://level/cove_wreck.gd")
const Boat := preload("res://boats/boat.gd")
const CoveLife := preload("res://level/cove_life.gd")
const Ambient := preload("res://level/ambient.gd")

const HX := 75.0             # half the playable ground: 150 x 130 m (§9c)
const HZ := 65.0
const SEA := 0.0             # low water (the ground's shapes are made from it)
const DEEP := 1.15           # water deeper than this holds you up at its surface: you paddle slowly, or let go and it drifts you to the nearest way out
# the tide (§9c, Pete): 1.4 m, 60 s low, 20 s rising, 20 s high, 20 s falling, every 2 minutes (Pete, 12 Dec: "more
# opportunities to get in and out"; it was 90 / 30 / 90 / 30, every 4 minutes)
const TIDE := 1.4
const T_LOW := 60.0
const T_RISE := 20.0
const T_HIGH := 20.0
const T_FALL := 20.0
const CAVE_PUSH := 0.7       # in a cave, water deeper than this pushes you out towards its mouth
const PUSH := 2.6            # how fast (m/s)
const RUN := 8.6             # (fighter.gd RUN)
# the ground's grid: 1 m squares, wider than the playable ground so the cliffs and hills run on past it
const GX0 := -115
const GZ0 := -105
const GN := 231
const COLLIDE := 4.0         # the ground's collider reaches this far past the bounds
# the village's three levels (west), the quay's edge and the headland's (east)
const H1 := 1.5              # the harbour: the quay, the harbour green, the lower lane
const H2 := 6.5              # the middle terrace
const H3 := 12.0             # the upper terrace
const TOP := 16.0            # the clifftop meadow
const QX := -26.0            # the quay's edge over the water
const T2X := -46.0           # the harbour's back wall up to the middle terrace
const T3X := -58.0           # the middle terrace's back wall up to the upper
## (the third review, 11 Dec: the quay and the terraces were ruled lines) where each wall bends out or in from its line:
## [z of the middle, half its length, metres out (+x, towards the bay) or in]. Each is a smooth swell, nothing at its
## ends, so every stair, bridge, zip and door step on these walls stays where it was (they're all in the straight runs)
const QUAY_BUMPS := [[-15.0, 5.5, 3.2], [13.5, 5.0, 2.6], [31.0, 3.0, 1.6]]   # bastions out into the harbour
const T2_BUMPS := [[-31.0, 4.0, -1.5], [18.5, 7.0, -3.0], [34.0, 6.0, 2.0]]
const T3_BUMPS := [[-42.0, 5.0, -2.5], [19.0, 6.0, 3.0], [44.0, 4.0, 2.5]]
const LIGHT := Vector3(62.0, 8.0, 44.0)   # the lighthouse: the middle of its foot
const TOWER := 4.6           # (its gallery's reach, as when it was square: the zip and the checks round it)
const TOWER_H := 22.0        # its foot to the gallery (§9c: the gallery at about 30 m)
const GALLERY := 2.2         # the gallery's width round the tower
const BANDSTAND := Vector3(-36.0, H1, 21.0)
const PIER_A := Vector2(4.0, 40.0)    # where the pier leaves the harbour wall
const PIER_B := Vector2(14.0, 17.0)   # its end: the platform and the shelter
const PIER_Y := 2.3
const JETTY_W := 4.2     # (Pete, 11 Dec: "not too thin with ample room for multiple people"; it was 1.8)
const PIER_W := 4.0      # (the pier's deck: it was 3.2)
const JETTY_A := Vector3(PIER_B.x + 4.0, PIER_Y, PIER_B.y - 1.5)   # the old jetty: from the pier's end platform
const JETTY_B := Vector3(38.6, PIER_Y, 20.0)                        # to the headland's rock steps
const MOLE_Y := 1.9
const WRECK := Vector3(35.0, -0.4, -22.0)
## (the second review, 10 Dec: the bay's middle was open water with one bare crossing) the islet in the west bay: a
## rocky knoll above the highest tide, joined to the beach's west groyne and to the quay by causeways of shingle that
## stand out of the water at low tide and lie a metre under it at high (you wade across, slowed)
const ISLET := Vector2(-9.0, -4.0)
const CAUSE_Y := 0.35          # the causeways' crest
const CAUSEWAYS := [[Vector2(-9.5, -26.0), ISLET], [ISLET, Vector2(QX + 3.4, -3.5)]]

var level: Node3D
var kit                       # cove_kit.gd
var _g := PackedFloat32Array()   # the ground's heights, GN x GN from (GX0, GZ0)
var _raw_g := PackedFloat32Array()   # (before the caves and tunnels were cut in)
var spawns: Array = []
var shops: Array = []
var ground_spots: Array[Vector3] = []
var spot_counts: Array = []   # (the checks) open ground spots by cover, bare, bare kept
var inside_spots: Array[Vector3] = []
var top_spots: Array[Vector3] = []
var zips: Array = []          # the vertical zips: {box, n, over, edge} (level.roof_zips too)
var lifts: Array = []         # the cliff lift (level.lifts): {box, nx, nz, rung}
var pads: Array = []          # jump pads: the launch pads and the buoy stack
var _warps: Array = []        # one-way bot links: {a, b, t, c}
var places := {}              # name -> where you stand at it (the checks' routes)
var perches := {}             # name -> an eye (the checks' sight lines)
var exits: Array = []         # the ways out of deep water: [under the water, up on dry ground] (exit_at)
var cuts: Array = []          # the caves, the tunnel and the cellar (_cuts)
var clear_links := true       # (collection_game.gd) no bot links through the rock over the caves
var chunks := 0
var tris := 0
var floats := 0               # (the checks) times someone was lifted out of deep water
var pushes := 0               # (the checks) frames someone was pushed out of a flooding cave
var floated_stars := 0        # (the checks) stars the tide carried out of a cave or the hold
var water: MeshInstance3D
var level_y := SEA            # the water's height now
var tide_t := 0.0             # seconds into the tide's cycle (every match starts at low water: a random start was tried, 10 Dec, and fewer matches were won)
var _boats_made: Array = []   # the boats, made while loading, not yet in the map

func _exit_tree() -> void:   # (left before the boats went in: free them, they're in no tree)
	for b in _boats_made:
		if is_instance_valid(b) and not (b as Node).is_inside_tree():
			(b as Node).queue_free()
var tide_state := "low"       # low, rising, high, falling
var _nav_high := false
var _star_check := 0.0
var _roof_cells := {}         # Vector2i (the 1 m square's west-north corner) -> true where rock roofs a cave (_cave_roofs)
var _lid_fill := PackedVector3Array()   # nav-only layers inside the rock over the caves (see kit.stair_fill)

func build(lv: Node3D) -> void:
	level = lv
	name = "Cove"
	kit = Kit.new(self)
	_cuts()
	_heights()
	_ground_look()
	_ground_collider()
	_water()
	_splashes()
	_sea_sounds()
	_edge_wall()
	reef = CoveReef.new()
	add_child(reef)
	reef.build(SEA)
	await lv.breathe("ground, water")
	_village()
	_harbour()
	_bay_crossings()
	await lv.breathe("village, harbour")
	_beach_and_caves()
	_headland()
	_shop_pockets()
	_lighthouse()
	await lv.breathe("beach, caves, headland, lighthouse")
	_ways_up()
	_edge_hedges()
	_field_hedges()
	# (phase 4) the rock and the clifftop over the caves in the ground's looks, not plain colours
	kit.looks["rock"] = CoveLook.turf()   # (grass on its flat tops, rock on its faces and under the caves' roofs)
	kit.looks["turf"] = CoveLook.turf()
	kit.commit()
	_spawns_and_shops()
	_find_spots()
	crabs.meadow(kit.aabbs, shops, LIGHT, HX, HZ)
	# (the review, 10 Dec) a wisp of smoke from one pot of every other chimney: someone's home
	for k in range(0, kit.chimneys.size(), 4):
		var w := Ambient.wisps(10, 0.06, 3.2, 0.65, 5.5, Color(0.93, 0.93, 0.96, 0.32))
		w.name = "ChimneySmoke"
		add_child(w)
		w.position = kit.chimneys[k]
	for r in BOAT_ROUTES:   # (the boats' meshes made now, while loading; they go in once the bots' map is baked: _tide)
		_boats_made.append(Boat.make(r[0]))
	await lv.breathe("ways up, spots, meadow")

# ---------------------------------------------------------------- the ground

## the clifftop's edge along the north (it wanders a little)
static func edge_z(x: float) -> float:
	# (the fourth review, 11 Dec: the north cliff was one ruled wall) two coves bitten back into it, west and east of
	# the caves, and ribs and buttresses along its face away from the caves and the lift (their mouths need the line)
	var ribs := (0.55 * sin(x * 0.83 + 0.6) + 0.35 * sin(x * 1.9 + 1.0)) * clampf((absf(x - 6.0) - 14.0) / 3.0, 0.0, 1.0)
	return _edge_base(x) - _bumps(x, CLIFF_COVES) + ribs

## the cliff's line before the coves: the beach's slope is measured from it (so a cove's floor is level sand at the
## beach's top, and the beach and the low-water line in front stay where they were)
static func _edge_base(x: float) -> float:
	return -46.0 + 1.5 * sin(x * 0.11)

## [x of the middle, half its width, metres back into the cliff]: the west one over the smugglers' tunnel (no deeper,
## or its roof would show), the east one over open rock
const CLIFF_COVES := [[-17.0, 7.0, 4.5], [27.5, 7.5, 6.5]]

## (the fourth review, 11 Dec: the gullies from the caves were straight trenches) each gully's middle at z: it leaves its
## cave's mouth straight, then wanders down the beach, the two bending opposite ways
static func gully_x(cx: float, z: float) -> float:
	var s := -1.0 if cx > 10.0 else 1.0
	return cx + s * 2.4 * sin((z + 40.0) * 0.17) * clampf((z + 41.0) / 3.0, 0.0, 1.0)

## the ground's height before anything is cut into it
func _raw(x: float, z: float) -> float:
	var h := -6.0   # the bay's floor
	# north: the clifftop, the cliff, and the beach running down into the bay
	var ez := edge_z(x)
	var north: float
	if z <= ez:
		north = TOP + maxf(0.0, (_edge_base(x) - z) - 25.0) * 0.4   # (rising into hills past the bounds)
	else:
		var t := (z - ez) / 3.5
		if t < 1.0:
			north = lerpf(TOP, 2.2, t * t * (3.0 - 2.0 * t))
		else:
			var bh := 2.2 - maxf(0.0, z - _edge_base(x) - 3.5) * 0.12   # (level in a cove, then down the beach)
			if bh < -0.4:
				bh = -0.4 - (-0.4 - bh) * 2.5   # (past the low-water line the sand shelves away)
			north = bh
	# the gullies the tide runs up into the sea caves: from each cave's mouth down across the beach to the sea
	if z > -43.5 and z < -14.0:
		for cx in [-4.0, 16.0]:
			var gw := 3.0 + 0.7 * sin(z * 0.37 + cx)
			north = minf(north, lerpf(0.2, -0.6, (z + 43.0) / 29.0) + maxf(0.0, absf(x - gully_x(cx, z)) - gw) * 0.9)
	h = maxf(h, north)
	# west: the village's three levels, with the quay's wall into the harbour
	var qx := quay_x(z)
	var t2 := t2_x(z)
	var t3 := t3_x(z)
	if x < qx + 1.0:
		# (each wall a metre's face from its top edge down, so where it bends the ground's grid follows it smoothly; on a
		# straight run the same heights as the old cut at whole metres)
		var up2 := clampf(t2 + 1.0 - x, 0.0, 1.0)
		var up3 := clampf(t3 + 1.0 - x, 0.0, 1.0)
		var v := H1 + (H2 - H1) * up2 + (H3 - H2) * up3 + maxf(0.0, -x - 82.0) * 0.5 * up3
		if x > qx:
			v = lerpf(H1, -4.0, x - qx)
		# its south end: a cliff down to the sea, its line wandering out past the village's end (so the coast isn't ruled)
		var cw := ((1.0 + sin(x * 0.17)) * 1.2 + (1.0 + sin(x * 0.067 + 1.0)) * 1.3) * clampf((-36.0 - x) / 10.0, 0.0, 1.0)
		if z > 50.0 + cw:
			v = maxf(-5.0, v - (z - 50.0 - cw) * 3.0)
		h = maxf(h, v)
	# the harbour basin, inside the harbour wall (eased in over 5 m: through the clear water its edge showed as a ruled line)
	var br := pow(pow(absf(x + 11.0) / 15.0, 4.0) + pow(absf(z - 40.0) / 10.0, 4.0), 0.25)   # (round-cornered: it was a rectangle)
	var hb := clampf(minf(x - qx, (1.0 - br) * 12.0) / 5.0, 0.0, 1.0)
	if hb > 0.0:
		h = maxf(h, lerpf(-6.0, -3.0, hb * hb * (3.0 - 2.0 * hb)))
	# east: the headland, from the cove under it up to the top, the lighthouse's shelf on its point
	if x > 36.0:
		var e: float
		# its face out of the water, wandering up to 2 m in so it isn't ruled (straight where the jetty lands on it)
		var fw := ((1.0 + sin(z * 0.23 + 0.5)) * 0.6 + (1.0 + sin(z * 0.11 + 2.0)) * 0.4) * clampf((absf(z - 20.0) - 6.0) / 4.0, 0.0, 1.0)
		# (the fourth review, 11 Dec: the lower rock and the top were flat strips) the lower rock's back wall wanders (only
		# ever back, widening it; straight at the zip up it and under the top's perch), and both roll gently, level only
		# round what stands at a fixed height (the zip's ends, the launch pad's landing, the steps up from the jetty)
		var bw := 2.4 * (0.5 + 0.5 * sin(z * 0.21 + 1.3)) * clampf((absf(z + 6.0) - 4.0) / 4.0, 0.0, 1.0) * clampf((absf(z - 8.0) - 3.0) / 3.0, 0.0, 1.0)
		var rl := _head_roll(x, z, 0.5, [Vector2(53.2, -6.0), Vector2(49.0, -12.0), Vector2(45.8, 20.0)])
		var rt := _head_roll(x + 31.0, z - 17.0, 1.1, [Vector2(57.6, -6.0), Vector2(57.5, 8.0)], x, z)
		if x < 45.0 + fw:
			e = lerpf(-5.0, 6.0 + rl, clampf((x - 41.0 - fw) / 4.0, 0.0, 1.0))
		elif x < 54.0 + bw:
			e = 6.0 + rl                                                  # the lower rock
		else:
			e = lerpf(6.0 + rl, 14.0 + rt, clampf((x - 54.0 - bw) / 2.0, 0.0, 1.0)) + maxf(0.0, x - 82.0) * 0.5   # the top
		# the path up from the beach's end: one broad slope from the sand to the top
		var path := clampf((x - 34.0) * 0.5, -1.0, 14.0)
		if z < -28.0:
			e = path
		elif z < -24.0:
			e = lerpf(path, e, (z + 28.0) / 4.0)
		# the point: the top steps down to the lighthouse's shelf (a walkable slope in the middle), then into the sea
		if z > 28.0 and x > 50.0:
			var slope_down := x > 56.0 and x < 68.0
			var cap := lerpf(14.0, 8.0, clampf((z - 28.0) / 10.0, 0.0, 1.0)) if slope_down else lerpf(14.0, 8.0, clampf((z - 30.0) / 3.0, 0.0, 1.0))
			e = minf(e, cap)
		var ew := ((1.0 + sin(x * 0.19 + 2.0)) * 1.4 + (1.0 + sin(x * 0.073)) * 1.5) * clampf((x - 72.0) / 8.0, 0.0, 1.0)
		if z > 54.0 + ew:
			e -= (z - 54.0 - ew) * 3.0
		h = maxf(h, e)
	# the sandbar the wreck lies on, in the cove under the headland
	# (eased in over 3 m all round: no step in the ground at its edges)
	var sb := clampf(minf(minf(x - 28.0, 41.0 - x), minf(z + 31.0, -12.0 - z)) / 3.0, 0.0, 1.0)
	if sb > 0.0:
		h = lerpf(h, clampf(h, -0.6, -0.25), sb * sb * (3.0 - 2.0 * sb))
	# (the sand silted up round the wreck, to its hold's floor: you walk in dry at low tide)
	var wd := Vector2((x - 35.5) / 7.5, (z + 22.0) / 10.5).length() + 0.08 * sin(x * 0.9 + z * 0.4)   # (a rounded bank)
	var wm := clampf((1.0 - wd) / 0.35, 0.0, 1.0)
	if wm > 0.0:
		h = maxf(h, lerpf(-0.25, 0.3, wm * wm * (3.0 - 2.0 * wm)))
	# (the fourth review, 11 Dec: at high water the beach huts' shop stood in wading water) a rise in the sand under it,
	# its top half a metre over high water, its sides a gentle slope
	var sd := Vector2(x - 9.0, z + 34.0).length()
	var sv := SEA + TIDE + 0.5 - 0.2 * maxf(0.0, sd - 3.5)
	if sv > h and sd < 12.0:
		h = lerpf(h, sv, clampf((12.0 - sd) / 3.0, 0.0, 1.0))
	# the islet: a knoll with a flat top, its foot wandering, and its causeways
	var iv := Vector2(x, z) - ISLET
	var idist := iv.length() * (1.0 + 0.09 * sin(atan2(iv.y, iv.x) * 3.0 + 1.0) + 0.05 * sin(atan2(iv.y, iv.x) * 5.0))
	h = maxf(h, 2.6 - 0.1 * maxf(0.0, idist - 2.0) - 0.7 * maxf(0.0, idist - 5.2) - 1.2 * maxf(0.0, idist - 8.0))   # (a walkable slope down to the causeways, steep under the water)
	for cw in CAUSEWAYS:
		var ca: Vector2 = cw[0]
		var cb: Vector2 = cw[1]
		var cd := Geometry2D.get_closest_point_to_segment(Vector2(x, z), ca, cb).distance_to(Vector2(x, z))
		h = maxf(h, CAUSE_Y - 0.06 * sin(x * 0.7 + z * 0.4) - maxf(0.0, cd - 1.6) * 0.9)
	# (the review, 10 Dec) the land's outer edge: past the playable ground the hills round over and fall into the sea in
	# a wandering horseshoe open to the south, short of the grid's edge (they ran on to it and stopped there, a square
	# block of land standing in the sea)
	return lerpf(h, -7.0, _shore(x, z))

static func _bumps(z: float, b: Array) -> float:
	var o := 0.0
	for e in b:
		var d := absf(z - float(e[0]))
		if d < float(e[1]):
			o += float(e[2]) * 0.5 * (1.0 + cos(PI * d / float(e[1])))
	return o

## (the fourth review, 11 Dec) the headland's gentle roll at x, z: up to `amp` metres up or down in long swells, level
## within 3 m of each fixed spot and eased in over the next 3 (`kx`, `kz`: where to measure them from, if not x, z)
static func _head_roll(x: float, z: float, amp: float, keep: Array, kx := INF, kz := INF) -> float:
	var v := sin(x * 0.23 + z * 0.11) * 0.55 + sin(z * 0.19 - x * 0.07 + 1.0) * 0.45 + sin(x * 0.5 + z * 0.43) * 0.12
	var p := Vector2(x if kx == INF else kx, z if kz == INF else kz)
	var m := 1.0
	for k in keep:
		m = minf(m, clampf((p.distance_to(k) - 3.0) / 3.0, 0.0, 1.0))
	return v * amp * m * m * (3.0 - 2.0 * m)

## the quay's edge over the water (x) at z, and the two terrace walls' top edges
static func quay_x(z: float) -> float:
	return QX + _bumps(z, QUAY_BUMPS)

static func t2_x(z: float) -> float:
	return T2X + _bumps(z, T2_BUMPS)

static func t3_x(z: float) -> float:
	return T3X + _bumps(z, T3_BUMPS)

## 0 inside the land's outer edge, rising to 1 where it has fallen into the sea (_raw); the playable ground is all 0
static func _shore(x: float, z: float) -> float:
	var a := atan2(z, x)
	var wob := 1.0 + 0.035 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 7.0 + 0.4) + 0.012 * sin(a * 13.0)
	var s := pow(pow(absf(x) / 106.0, 6.0) + pow(maxf(0.0, -z) / 98.0, 6.0), 1.0 / 6.0) / wob
	var t := clampf((s - 0.84) / 0.16, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## the caves, the smugglers' tunnel, the cellar and the cliff lift's slot:
## [x0, z0, x1, z1, floor far, floor near, axis, ceiling (above the floor; INF: open), kind]
## (axis "z": the floor runs from `far` at z0 to `near` at z1; "x": from `far` at x0 to `near` at x1; "": level)
## kind "cave": the sea comes in at high tide; "dry": sealed from it (the tunnel climbs over a sill on its way in)
## The caves' floors fall gently to their mouths, which open onto gullies across the beach (_raw): at low tide you
## walk in under a low lintel; at high tide the sea fills them and pushes you back out.
func _cuts() -> void:
	cuts = [
		[-7.0, -59.0, -1.0, -43.0, 0.6, 0.2, "z", 3.6, "cave"],     # cave A, under the café
		[-7.0, -45.0, -1.0, -43.0, 0.25, 0.2, "z", 2.7, "cave"],    # (its mouth, under a lintel: room to stand, 2.25 m, and a little)
		[13.0, -57.0, 19.0, -43.0, 0.6, 0.2, "z", 3.6, "cave"],     # cave B
		[13.0, -45.0, 19.0, -43.0, 0.25, 0.2, "z", 2.7, "cave"],
		[-1.0, -56.0, 13.0, -52.0, 0.6, 0.6, "", 3.2, "cave"],      # the passage between them
		[-12.0, -56.0, -7.0, -52.0, 1.8, 0.5, "x", 3.2, "cave"],    # the smugglers' tunnel: up from cave A over a sill ...
		[-38.0, -56.0, -12.0, -52.0, -1.0, 1.8, "x", 3.2, "dry"],   # ... down west under the cliff ...
		[-38.5, -56.0, -35.5, -33.0, -1.0, -1.5, "z", 2.6, "dry"],  # ... and south to the pub's cellar
		[-42.0, -33.0, -34.0, -21.0, -1.5, -1.5, "", INF, "dry"],   # the pub's cellar (the pub's floor is its roof)
		[4.5, -45.0, 7.5, -41.0, 2.2, 2.2, "", INF, "dry"],         # the cliff lift's slot
	]

func _cut_floor_of(c: Array, x: float, z: float) -> float:
	if c[6] == "z":
		return lerpf(float(c[4]), float(c[5]), (z - float(c[1])) / (float(c[3]) - float(c[1])))
	if c[6] == "x":
		return lerpf(float(c[4]), float(c[5]), (x - float(c[0])) / (float(c[2]) - float(c[0])))
	return float(c[4])

func _in_cut(c: Array, x: float, z: float) -> bool:
	return x >= float(c[0]) and x <= float(c[2]) and z >= float(c[1]) and z <= float(c[3])

## the floor of a cut here, or INF
func _cut_floor(x: float, z: float) -> float:
	var y := INF
	for c in cuts:
		if _in_cut(c, x, z):
			y = minf(y, _cut_floor_of(c, x, z))
	return y

## the rock's underside over a cut here (the lowest of the cuts it's in), or INF where it's open to the sky
func _cut_ceiling(x: float, z: float) -> float:
	var y := INF
	for c in cuts:
		if _in_cut(c, x, z) and float(c[7]) < INF:
			y = minf(y, _cut_floor_of(c, x, z) + float(c[7]))
	return y

## "cave" (the tide comes in), "dry" (sealed from it) or "" (not in a cut)
func cut_kind(x: float, z: float) -> String:
	var k := ""
	for c in cuts:
		if _in_cut(c, x, z):
			if c[8] == "dry":
				return "dry"
			k = c[8]
	return k

func _heights() -> void:
	_g.resize(GN * GN)
	_raw_g.resize(GN * GN)
	for j in GN:
		for i in GN:
			var x := float(GX0 + i)
			var z := float(GZ0 + j)
			var r := _raw(x, z)
			_raw_g[j * GN + i] = r
			_g[j * GN + i] = minf(r, _cut_floor(x, z))

func _sample(g: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf(x - GX0, 0.0, GN - 1.001)
	var fz := clampf(z - GZ0, 0.0, GN - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	# (the same split as the collider's and the look's triangles: a-b-c and b-d-c)
	var a := g[j * GN + i]
	var b := g[j * GN + i + 1]
	var c := g[(j + 1) * GN + i]
	var d := g[(j + 1) * GN + i + 1]
	if u + v <= 1.0:
		return a + (b - a) * u + (c - a) * v
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)

## the ground's height here (the floor of a cave or the tunnel where they're cut in)
func height(x: float, z: float) -> float:
	return _sample(_g, x, z)

## rock roofs a cave here (its top is height_raw, the cave's floor height)
func roofed_at(x: float, z: float) -> bool:
	return _roof_cells.has(Vector2i(floori(x), floori(z)))

## what you stand on here from above: the rock's top over a cave, or the ground
func top_y(x: float, z: float) -> float:
	return height_raw(x, z) if roofed_at(x, z) else height(x, z)

## the ground's height as if nothing were cut in (the top of the cliff over a cave)
func height_raw(x: float, z: float) -> float:
	return _sample(_raw_g, x, z)

func _vtx(i: int, j: int) -> Vector3:
	return Vector3(GX0 + i, _g[j * GN + i], GZ0 + j)

## what the open ground is at p, as weights (cove_look.gd kind: grass, sand, stone, the sea floor); the shader blends
## them where they meet and sharpens the blend into a wavy edge
func _ground_kind(p: Vector3) -> Color:
	var ck := cut_kind(p.x, p.z)
	if ck == "cave":
		return CoveLook.kind(0, 0.6, 0.2, 0.35)  # a sea cave's floor: wet sand and stones
	if ck == "dry":
		return CoveLook.kind(0, 0.25, 1, 0)      # the tunnel's floor: worn stone, a little sand
	if p.y < SEA - 0.05:
		return CoveLook.kind(0, 0.25, 0, 1)    # the sea floor (seen through the water)
	if p.x < quay_x(p.z) + 0.5 and p.x > t2_x(p.z) - 0.5 and absf(p.y - H1) < 0.25 and p.z > -36.0:
		return CoveLook.kind(0, 0, 1, 0)       # the quay's cobbles
	if absf(p.y - H2) < 0.25 or absf(p.y - H3) < 0.25:
		var a2 := t2_x(p.z)
		var a3 := t3_x(p.z)
		if (p.x > a3 + 0.5 and p.x < a3 + 5.0) or (p.x > a2 - 4.5 and p.x < a2 - 0.5) or (p.x > a3 - 4.5 and p.x < a3 - 0.5):
			return CoveLook.kind(0, 0, 1, 0)   # the lanes
	if p.y > 1.9 and Vector2(p.x, p.z).distance_to(ISLET) < 4.5:
		return CoveLook.kind(0.6, 0.4, 0, 0)     # (the islet's grassy top)
	if p.y < 3.2 and (p.z > edge_z(p.x) + 3.0 or p.x > 30.0):
		return CoveLook.kind(0, 1, 0, 0)       # sand
	if p.y < 4.5 and p.z > edge_z(p.x) + 1.5 and p.x > quay_x(p.z) + 2.0:
		return CoveLook.kind(0.55, 0.45, 0, 0)   # (the dunes' grassy tops)
	return CoveLook.kind(1, 0, 0, 0)           # grass

## the ground's normal at a grid point (smooth over the gentle ground; the steep stays faceted, with the rock look)
func _vnormal(i: int, j: int) -> Vector3:
	var i0 := maxi(i - 1, 0)
	var i1 := mini(i + 1, GN - 1)
	var j0 := maxi(j - 1, 0)
	var j1 := mini(j + 1, GN - 1)
	return Vector3((_g[j * GN + i0] - _g[j * GN + i1]) / float(i1 - i0), 1.0, (_g[j0 * GN + i] - _g[j1 * GN + i]) / float(j1 - j0)).normalized()

## the ground's look (phase 4): the open ground in cove_ground.gdshader (grass, sand that the tide wets, cobbles, the
## sea floor) and the rock of the cliffs, the terrace walls and the headland's faces, by the slope at each point
var _ground_mat: ShaderMaterial
var _sea_mat: ShaderMaterial
var _now := 0.0
var _wet_to := SEA   # the highest the water's been lately (the sand is dark and wet below it)
func _ground_look() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var nrm := PackedVector3Array()
	var kinds := PackedColorArray()
	var vtx := PackedVector3Array()
	nrm.resize(GN * GN)
	kinds.resize(GN * GN)
	vtx.resize(GN * GN)
	for j in GN:
		for i in GN:
			var v := _vtx(i, j)
			vtx[j * GN + i] = v
			nrm[j * GN + i] = _vnormal(i, j)
			kinds[j * GN + i] = _ground_kind(v)
	for j in GN - 1:
		for i in GN - 1:
			var ids := [[j * GN + i, j * GN + i + 1, (j + 1) * GN + i], [j * GN + i + 1, (j + 1) * GN + i + 1, (j + 1) * GN + i]]
			var vs := [vtx[j * GN + i], vtx[j * GN + i + 1], vtx[(j + 1) * GN + i], vtx[(j + 1) * GN + i + 1]]
			for t in [[0, 1, 2], [1, 3, 2]]:   # (clockwise seen from above: Godot's front)
				var p0: Vector3 = vs[t[0]]
				var p1: Vector3 = vs[t[1]]
				var p2: Vector3 = vs[t[2]]
				var fn: Vector3 = (p1 - p0).cross(p2 - p0).normalized()
				if fn.y < 0.0:
					fn = -fn
				var tid: Array = ids[0] if t[0] == 0 else ids[1]
				for k in 3:
					# (smooth over gentle ground and round the cliffs' curves; at a sharp break, the edge of a terrace
					# wall, the face's own, so its top stays crisp)
					var vn: Vector3 = nrm[int(tid[k])]
					st.set_custom(0, kinds[int(tid[k])])
					st.set_normal(vn if vn.dot(fn) > 0.85 else fn)
					st.set_uv(Vector2((vs[t[k]] as Vector3).x, (vs[t[k]] as Vector3).z))
					st.add_vertex(vs[t[k]])
	tris += (GN - 1) * (GN - 1) * 2
	var mi := MeshInstance3D.new()
	mi.name = "CoveGround"
	mi.mesh = st.commit()
	_ground_mat = CoveLook.ground()
	mi.material_override = _ground_mat
	add_child(mi)


## the ground's collider: the same triangles as the look, over the playable ground and a little past it, in chunks
func _ground_collider() -> void:
	var i0 := int(-HX - COLLIDE) - GX0
	var i1 := int(HX + COLLIDE) - GX0
	var j0 := int(-HZ - COLLIDE) - GZ0
	var j1 := int(HZ + COLLIDE) - GZ0
	var CH := 48
	var cj := j0
	while cj < j1:
		var ci := i0
		while ci < i1:
			var faces := PackedVector3Array()
			for j in range(cj, mini(cj + CH, j1)):
				for i in range(ci, mini(ci + CH, i1)):
					var a := _vtx(i, j)
					var b := _vtx(i + 1, j)
					var c := _vtx(i, j + 1)
					var d := _vtx(i + 1, j + 1)
					faces.append_array(PackedVector3Array([a, b, c, b, d, c]))
			var body := StaticBody3D.new()
			body.name = "GroundCollider"
			var cs := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(faces)
			sh.backface_collision = true
			cs.shape = sh
			body.add_child(cs)
			add_child(body)
			chunks += 1
			ci += CH
		cj += CH

## the sea's surface: wherever the tide can reach on the grid (in strips of 2 m), never over the sealed tunnel and
## cellar, and four wide sheets out to the horizon past the grid; moved up and down with the tide (tick)
func _water() -> void:
	water = MeshInstance3D.new()
	water.name = "Sea"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(x0: float, z0: float, x1: float, z1: float) -> void:
		for p in [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x0, 0, z1), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	var gx1 := float(GX0 + GN - 1)
	var gz1 := float(GZ0 + GN - 1)
	var z := float(GZ0)
	while z < gz1:
		var x := float(GX0)
		var run0 := INF
		while x <= gx1:
			var wet := false
			if x < gx1:
				for q in [Vector2(0, 0), Vector2(2, 0), Vector2(0, 2), Vector2(2, 2), Vector2(1, 1)]:
					var px: float = minf(x + q.x, gx1)
					var pz: float = minf(z + q.y, gz1)
					if height(px, pz) < SEA + TIDE + 0.2 and cut_kind(px, pz) != "dry":
						wet = true
						break
			if wet and run0 == INF:
				run0 = x
			elif not wet and run0 < INF:
				quad.call(run0, z, x, z + 2.0)
				run0 = INF
			x += 2.0
		z += 2.0
	var far := 1600.0
	quad.call(-far, -far, far, float(GZ0))
	quad.call(-far, gz1, far, far)
	quad.call(-far, float(GZ0), float(GX0), gz1)
	quad.call(gx1, float(GZ0), far, gz1)
	water.mesh = st.commit()
	# (phase 4) the sea's look: its depth from a map of the ground under it (cove_sea.gdshader)
	_sea_mat = CoveLook.sea(_g, GX0, GZ0, GN)
	_sea_mat.set_shader_parameter("mouths", Vector4(-4.0, -43.6, 16.0, -43.6))   # (the caves' mouths: white water churns there when the sea reaches them)
	water.material_override = _sea_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(0, SEA, 0)
	add_child(water)

## splashes and wading (Pete, 12 Dec: "there should be a splash, the splash sound and walking through water noise we have
## in Valley"): the Valley's own splash and wading code (valley_spray.gd), as the Mansion's pool has it, fed by a
## stand-in for the Valley's water that knows the sea's height now and how deep it is anywhere (no flow map, so no
## shore spray: the surf along the beach is the sea's own)
const ValleySpray := preload("res://level/valley_spray.gd")
var spray: Node3D = null
var _sea_w: SeaWater = null
var _spray_floor := INF

class SeaWater extends Node3D:
	var surface: Variant = null      # (the spray only checks there is one)
	var level_y := 0.0
	var clock := 0.0
	var cells := PackedFloat32Array()
	var nx := 0
	var nz := 0
	var cell := 1.0
	var x0 := 0.0
	var z0 := 0.0
	var site: Node = null
	## like valley_water.gd at(): z is the depth, more than 0 in the water (none in the sealed tunnel and cellar)
	func at(x: float, z: float) -> Vector3:
		if site.cut_kind(x, z) == "dry":
			return Vector3.ZERO
		return Vector3(0, 0, maxf(0.0, level_y - site.height(x, z)))

func _splashes() -> void:
	_sea_w = SeaWater.new()
	_sea_w.name = "SeaWater"
	_sea_w.site = self
	_sea_w.surface = water
	_sea_w.level_y = SEA
	add_child(_sea_w)
	spray = ValleySpray.new()
	add_child(spray)
	spray.build(null, _sea_w)

func _splash_tick(dt: float, fighters: Array) -> void:
	if spray == null:
		return
	_sea_w.level_y = level_y
	_sea_w.clock = _now
	# (the drops end at the water: it rises and falls with the tide)
	if absf(level_y - _spray_floor) > 0.02 and spray.drops != null:
		_spray_floor = level_y
		(spray.drops.process_material as ShaderMaterial).set_shader_parameter("floor_y", level_y - 0.02)
		(spray.lumps.process_material as ShaderMaterial).set_shader_parameter("floor_y", level_y - 0.3)
	spray.tick(dt, fighters)

## the sea's sound: waves breaking along the beach's edge (they follow the water up and down the sand), and water
## lapping at the harbour wall, the quay and the pier
var _surf: Array = []
var reef: CoveReef = null   # the reef and the buoys past the harbour mouth (cove_reef.gd)
func _sea_sounds() -> void:
	for x in [-14.0, 6.0, 26.0]:
		var p := Sfx.looping(self, "surf", -4.0, 45.0)
		if p:
			p.position = Vector3(x, SEA + 0.3, _shore_z(x, SEA))
			p.play(randf() * 7.0)
			_surf.append(p)
	for q in [Vector3(-16.0, MOLE_Y, 46.0), Vector3(PIER_B.x, PIER_Y - 1.0, PIER_B.y), Vector3(QX + 0.5, H1 - 1.0, 6.0), Vector3(35.0, PIER_Y - 1.0, 19.0)]:
		var p2 := Sfx.looping(self, "harbour_lap", -8.0, 22.0)
		if p2:
			p2.position = q
			p2.play(randf() * 4.0)

## where the water meets the beach at level y, along x (the beach's slope, from the cliff's foot)
func _shore_z(x: float, y: float) -> float:
	return _edge_base(x) + 3.5 + (2.2 - y) / 0.12

## invisible walls just past the edge of the playable ground
func _edge_wall() -> void:
	for s in [[Vector3(0, 30, -HZ - 1.5), Vector3(HX * 2 + 6, 80, 1)], [Vector3(0, 30, HZ + 1.5), Vector3(HX * 2 + 6, 80, 1)],
			[Vector3(-HX - 1.5, 30, 0), Vector3(1, 80, HZ * 2 + 6)], [Vector3(HX + 1.5, 30, 0), Vector3(1, 80, HZ * 2 + 6)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s[1]
		cs.shape = bs
		body.add_child(cs)
		body.position = s[0]
		add_child(body)

## (the third review, 11 Dec: where the land runs on past the playable ground the invisible wall stood in open grass)
## a Cornish hedge along those edges: a stone-faced bank with gorse along its top, too tall to jump, so the edge reads
## as one; where something stands on the line, or the ground there is sea, none
func _edge_hedges() -> void:
	var lines := [[Vector3(-HX - 0.4, 0, -HZ - 0.4), Vector3(HX + 0.4, 0, -HZ - 0.4)], [Vector3(-HX - 0.4, 0, -HZ - 0.4), Vector3(-HX - 0.4, 0, HZ)],
			[Vector3(HX + 0.4, 0, -HZ - 0.4), Vector3(HX + 0.4, 0, HZ)]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var others: Array = kit.aabbs.duplicate()   # (what stood there before: not the hedge's own last piece)
	for ln in lines:
		var a: Vector3 = ln[0]
		var b: Vector3 = ln[1]
		var n := int(a.distance_to(b) / 2.0)
		var d := (b - a).normalized()
		var bs := Basis(Vector3.UP, atan2(d.x, d.z))
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			var g0 := height(p.x - d.x, p.z - d.z)
			var g1 := height(p.x + d.x, p.z + d.z)
			var lo := minf(g0, g1)
			if lo < SEA + 0.6:
				continue
			var hit := false
			var me := AABB(Vector3(p.x - 1.2, lo, p.z - 1.2), Vector3(2.4, 2.0, 2.4))
			for ab in others:
				if (ab as AABB).intersects(me):
					hit = true
					break
			if hit:
				continue
			var hi := maxf(g0, g1) + 1.5
			kit.box(Vector3(p.x, (lo - 0.6 + hi) * 0.5, p.z), Vector3(1.3, hi - lo + 0.6, 2.04), "stone", bs)
			kit.box(Vector3(p.x, hi + 0.06, p.z), Vector3(1.05, 0.14, 2.04), "leaf", bs, false)
			for j in 2:
				var gp := Vector3(p.x, hi + 0.05, p.z) + d * (j - 0.5) * 1.0 + bs * Vector3(rng.randf_range(-0.2, 0.2), 0, 0)
				var r := rng.randf_range(0.45, 0.6)
				kit.lathe(gp, [Vector2(r * 0.8, 0.0), Vector2(r, r * 0.45), Vector2(r * 0.7, r * 1.05), Vector2(0.0, r * 1.25)], "leaf", 7)
				for f in 3:
					var fa := rng.randf() * TAU
					kit.box(gp + Vector3(cos(fa) * r * 0.75, r * rng.randf_range(0.5, 1.0), sin(fa) * r * 0.75), Vector3(0.12, 0.12, 0.12), "yellow", Basis(Vector3.UP, fa), false)
# ---------------------------------------------------------------- the village (west)

## a building's floor where it stands: level with the highest ground under it, with a stone plinth down to the lowest
func _floor_for(cx: float, cz: float, sx: float, sz: float) -> float:
	var hi := -INF
	var lo := INF
	for k in 9:
		var x := cx + (float(k % 3) - 1.0) * sx * 0.45
		var z := cz + (float(k / 3) - 1.0) * sz * 0.45
		hi = maxf(hi, height_raw(x, z))
		lo = minf(lo, height_raw(x, z))
	if hi - lo > 0.05:
		kit.box(Vector3(cx, (hi + lo) * 0.5 - 0.3, cz), Vector3(sx + 0.2, hi - lo + 0.4, sz + 0.2), "stone")
	return hi + 0.02

func _house(nm: String, cx: float, cz: float, sx: float, sz: float, spec: Dictionary, fy := INF) -> Dictionary:
	if fy == INF:
		fy = _floor_for(cx, cz, sx, sz)
	var b: Dictionary = kit.building(cx, cz, sx, sz, fy, spec)
	_door_steps(fy, b.openings)
	inside_spots.append_array(b.inside)
	if spec.get("top", true):
		top_spots.append_array(b.top)
	places[nm] = Vector3(cx, fy, cz)
	return b

## a step up to each ground-floor door that stands above the ground outside it (a building on a slope, on its plinth);
## from the building's own openings (13 Dec: a door slides along its wall to fit, Kit.building)
func _door_steps(fy: float, openings: Array) -> void:
	for op in openings:
		if not op.door or (op.at as Vector3).y > fy + 0.05:
			continue
		var out: Vector3 = op.n
		var at: Vector3 = op.at
		var g := height_raw(at.x + out.x * 1.5, at.z + out.z * 1.5)
		if fy - g < 0.25:
			continue
		var run := maxf(1.2, (fy - g) / tan(deg_to_rad(30.0)))
		var foot := at + out * (run + 0.1)
		foot.y = height_raw(foot.x, foot.z)
		kit.stair(Vector3(at.x, fy, at.z) + out * 0.05, foot, float(op.w) + 0.6, "stone", foot.y - 0.5)

const HARBOUR_ROW := 38.5   # the harbour cottages' middle (x), 7 m deep, their backs to the lane
const MIDDLE_ROW := -54.0   # (their backs against the upper terrace's wall: a metre's slot behind them trapped bots)
const UPPER_ROW := -65.0
var _cottages := {}         # name -> its building's result

func _village() -> void:
	# the Anchor (the pub): two floors and a cellar, a flat roof to snipe from (a zip up its quay side)
	var pub := _house("the pub", -38.0, -27.0, 8.0, 12.0, {"storeys": 2, "finish": "cream", "roof": "flat", "hatch": "e", "furnish": "pub",
			"cellar": 3.0, "stair_side": "s", "cellar_side": "e", "doors": [["e", 0.25], ["w", 0.3]],
			"windows": [["e", -0.22, 0], ["e", -0.22, 1], ["e", 0.25, 1], ["n", 0.0, 1], ["w", -0.25, 1]]}, H1)
	_cottages["pub"] = pub
	# the cellar's walls (the pub's floor is its ceiling) with a doorway north into the smugglers' tunnel
	var cy: float = pub.cellar_y
	for w in [[Vector3(-42, cy, -33), Vector3(-34, cy, -33), [[3.5, 6.5, 0.0, 2.5]]], [Vector3(-42, cy, -21), Vector3(-34, cy, -21), []],
			[Vector3(-42, cy, -33), Vector3(-42, cy, -21), []], [Vector3(-34, cy, -33), Vector3(-34, cy, -21), []]]:
		kit.wall(w[0], w[1], H1 - 0.3 - cy, w[2], "stone", 0.4)
	kit.box(Vector3(-38.0, cy - 0.1, -27.0), Vector3(8, 0.2, 12), "stone")   # (its floor)
	places["the cellar"] = Vector3(-37.0, cy, -27.0)
	# a flagstone pavement round the pub, flush with the street (13 Dec): the cellar's cut takes the ground's last row of
	# points under the pub's walls down with it, so the ground fell away into a metre-wide ditch all round outside them.
	# You strode over it; the bots' map broke there at both doors, and they came in the long way, up the smugglers' tunnel
	var pw := 1.1
	for s in [[-38.0, -33.0 - pw * 0.5, 8.0 + pw * 2.0, pw], [-38.0, -21.0 + pw * 0.5, 8.0 + pw * 2.0, pw],
			[-42.0 - pw * 0.5, -27.0, pw, 12.0], [-34.0 + pw * 0.5, -27.0, pw, 12.0]]:
		kit.box(Vector3(float(s[0]), H1 - 0.13, float(s[1])), Vector3(float(s[2]), 0.3, float(s[3])), "stone")
	# the net loft by the beach: a store below, the loft above, a flat roof (a zip up its quay side); 8 m deep, so the
	# stairs inside have room at their foot. No stars on its roof: the bots' map doesn't carry them up its zip (Known issues)
	# (13 Dec: its stairs up the east wall, were the west's: its west door opened onto their side)
	_cottages["loft"] = _house("the net loft", -30.0, -37.5, 6.0, 8.0, {"storeys": 2, "finish": "wood_dark", "roof": "flat", "hatch": "e", "top": false,
			"stair_side": "e", "doors": [["s", 0.0], ["w", 0.2]], "windows": [["s", 0.0, 1], ["n", 0.0, 1]]})
	# the harbour row: two cottages between the pub and the green, their fronts on the quay, their backs on the lane
	_cottages["h1a"] = _house("harbour cottage 1", -HARBOUR_ROW, -11.5, 7.0, 9.0, {"finish": "blue", "doors": [["e", -0.25], ["w", 0.25]], "windows": [["e", 0.2], ["s", 0.0]]}, H1)
	_cottages["h1b"] = _house("harbour cottage 2", -HARBOUR_ROW, 2.5, 7.0, 9.0, {"finish": "coral", "doors": [["e", -0.25], ["w", 0.2]], "windows": [["e", 0.2], ["n", 0.0]]}, H1)
	# the middle row: four cottages, fronts east onto the lane along the terrace's edge (the fifth went east: Pete, 10 Dec)
	var mids := [[-29.5, "mint"], [-15.5, "yellow"], [0.5, "cream"], [], [32.5, "coral"]]
	for k in mids.size():
		if (mids[k] as Array).is_empty():
			continue
		_cottages["m%d" % (k + 1)] = _house("middle cottage %d" % (k + 1), MIDDLE_ROW, float(mids[k][0]), 6.0, 9.0,
				{"finish": mids[k][1], "doors": [["e", -0.25 if k % 2 == 0 else 0.25]], "windows": [["e", 0.2 if k % 2 == 0 else -0.2], ["n" if k % 2 == 0 else "s", 0.0]]}, H2)
	# the upper row: three more, with long looks over the bay from their gardens (it had five: two went east to the
	# headland and the clifftop, so the buildings aren't all stacked on the west side; Pete, 10 Dec)
	var ups := [["u1", -25.5, "coral"], ["u3", 6.5, "yellow"], ["u5", 38.5, "cream"]]
	for u in ups:
		_cottages[u[0]] = _house("upper cottage %s" % String(u[0]).substr(1), UPPER_ROW, float(u[1]), 6.0, 9.0,
				{"finish": u[2], "top": u[0] == "u3", "doors": [["e", 0.25]], "windows": [["e", -0.2], ["s", 0.0]]}, H3)
	_quay_dressing()
	_copings()
	# stairways: up from the quay to the middle terrace (west, in the gaps either side of the harbour row) ...
	for z in [-18.5, 9.5]:
		kit.stair(Vector3(QX - 9.0, H1, z), Vector3(T2X - 0.6, H2, z), 2.6, "stone", H1 - 0.3)
		_rails_along(Vector3(QX - 9.0, H1, z), Vector3(T2X - 0.6, H2, z), 1.3)
	# ... from the middle terrace to the upper (in the gaps in the middle row) ...
	for z in [-22.5, 8.5]:
		kit.stair(Vector3(T2X - 2.0, H2, z), Vector3(T3X - 0.6, H3, z), 2.6, "stone", H2 - 0.3)
		_rails_along(Vector3(T2X - 2.0, H2, z), Vector3(T3X - 0.6, H3, z), 1.3)
	# ... and from the upper terrace's north end onto the clifftop
	kit.stair(Vector3(-70.0, H3, -36.7), Vector3(-70.0, TOP, -48.0), 3.0, "stone", H3 - 0.3)
	# and the middle terrace's north end down to the harbour's, past the pub (the village's back way to the beach)
	kit.stair(Vector3(T2X - 1.0, H2, -38.5), Vector3(T2X + 9.0, height(T2X + 9.0, -38.5), -38.5), 2.4, "stone", height(T2X + 9.0, -38.5) - 0.3)
	# two plank bridges from the middle terrace's edge onto the harbour cottages' roofs
	for k in ["h1a", "h1b"]:
		var c: Dictionary = _cottages[k]
		var r: Vector3 = c.ridge
		var a := Vector3(T2X - 0.8, H2, r.z)
		var b := Vector3(r.x - 0.6, r.y - 0.6 * tan(deg_to_rad(Kit.ROOF_PITCH)) - 0.02, r.z)
		kit.ramp(a, b, 1.4, 0.2, "wood")
		places["bridge to " + k] = (a + b) * 0.5
	places["the middle terrace"] = Vector3(-48.0, H2, -4.5)
	places["the upper terrace"] = Vector3(-60.0, H3, -2.0)

## (phase 5) the quay's dressing: painted iron lamp posts along its edge with lit lanterns, and bunting strung between
## them (the review, 10 Dec: round posts, and the flags flutter in the breeze, a mesh of their own; look only, the posts solid)
func _quay_dressing() -> void:
	var posts: Array[Vector3] = []
	for z in [-24.0, -12.0, -1.0, 15.0, 26.0]:
		posts.append(Vector3(QX - 1.1, H1, z))
	for p in posts:
		kit.lathe(p, [Vector2(0.26, 0.0), Vector2(0.26, 0.22), Vector2(0.17, 0.3), Vector2(0.12, 0.62), Vector2(0.085, 0.7), Vector2(0.0, 0.7)], "navy", 12)
		kit.rod(p + Vector3.UP * 0.6, p + Vector3.UP * 3.55, 0.075, "navy", true, 10)
		kit.lathe(p + Vector3.UP * 3.52, [Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.11, 0.06), Vector2(0.0, 0.14)], "navy", 10)
		kit.rod(p + Vector3(0.0, 3.46, 0), p + Vector3(0.6, 3.46, 0), 0.035, "navy", false, 6)
		kit.box(p + Vector3(0.55, 3.18, 0), Vector3(0.3, 0.36, 0.3), "lamp", Basis(), false)
		kit.lathe(p + Vector3(0.55, 3.36, 0), [Vector2(0.24, 0.0), Vector2(0.2, 0.06), Vector2(0.06, 0.2), Vector2(0.0, 0.24)], "navy", 8)
	var cols := ["coral", "yellow", "blue", "mint", "bloom", "white"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0
	for i in posts.size() - 1:
		var a: Vector3 = posts[i] + Vector3(0, 3.6, 0)
		var b: Vector3 = posts[i + 1] + Vector3(0, 3.6, 0)
		var d := b - a
		var n := int(d.length() / 0.7)
		var along := d.normalized()
		var prev := a
		for j in range(1, n + 1):
			var u := float(j) / n
			var q := a + d * u + Vector3.DOWN * 0.9 * 4.0 * u * (1.0 - u)   # (it sags in the middle)
			kit.rod(prev, q, 0.014, "wood_dark", false, 4)
			if j < n:
				var c := Color(String((Kit.FINISH[cols[k % cols.size()]] as Array)[0])).srgb_to_linear()
				k += 1
				# (UV.x how far the point hangs below the string, 0 to 1: how far it swings; UV.y each flag's own phase)
				var ph := float(k) * 0.37
				for v in [[q - along * 0.22, 0.0], [q + along * 0.22, 0.0], [q + Vector3.DOWN * 0.42, 1.0]]:
					st.set_color(c)
					st.set_uv(Vector2(float(v[1]), ph))
					st.set_normal(along.cross(Vector3.UP).normalized())
					st.add_vertex(v[0])
			prev = q
	var mi := MeshInstance3D.new()
	mi.name = "Bunting"
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley;\n" + \
		"// the bunting's flags flutter: each swings out of its plane from the string, more at its point, in gusts\n" + \
		"void vertex() {\n\tfloat g = 0.6 + 0.4 * sin(TIME * 0.7 + UV.y * 0.2);\n" + \
		"\tVERTEX += NORMAL * UV.x * g * (0.16 * sin(TIME * 4.2 + UV.y * 2.0) + 0.05 * sin(TIME * 9.0 + UV.y * 5.0));\n" + \
		"\tVERTEX.y += UV.x * 0.04 * g * sin(TIME * 3.1 + UV.y);\n}\n" + \
		"void fragment() {\n\tALBEDO = COLOR.rgb;\n\tROUGHNESS = 0.85;\n\tBACKLIGHT = COLOR.rgb * 0.35;\n}\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
## (the third review, 11 Dec) capping stones along the quay's edge and the terrace walls' tops, following their bends:
## a crisp line over the ground's metre grid (flush, look only); iron bollards on the quay's bastions (solid: cover)
func _copings() -> void:
	for w in [[0, H1, -36.0, 45.0, [-3.5, 1.4, 24.0, 1.5, 38.0, 2.3]], [1, H2, -45.0, 50.0, [-38.5, 1.5, -18.5, 1.6, -11.5, 1.0, -4.5, 0.7, 2.5, 1.0, 9.5, 1.6]],
			[2, H3, -50.0, 50.0, [-22.5, 1.6, 8.5, 1.6]]]:
		var lo: float = float(w[1]) - 2.0
		var z := float(w[2])
		var skips: Array = w[4]
		while z < float(w[3]):
			var dz := 1.0
			var z1 := z + dz
			var x0 := _wall_at(int(w[0]), z)
			var x1 := _wall_at(int(w[0]), z1)
			var mid := Vector2((x0 + x1) * 0.5, (z + z1) * 0.5)
			var skip := false
			for k in range(0, skips.size(), 2):
				if absf(mid.y - float(skips[k])) < float(skips[k + 1]):
					skip = true
			var top: float = w[1]
			if not skip and absf(height(mid.x - 0.5, mid.y) - top) < 0.2 and height(mid.x + 1.5, mid.y) < lo:
				var d := Vector2(x1 - x0, dz)
				kit.box(Vector3(mid.x - 0.12, top - 0.13, mid.y), Vector3(0.62, 0.34, d.length() + 0.04), "stone", Basis(Vector3.UP, atan2(d.x, d.y)), false)
			z = z1
	for b in QUAY_BUMPS:
		for e in [-0.35, 0.35]:
			var bz: float = float(b[0]) + float(b[1]) * e
			var bp := Vector3(quay_x(bz) - 0.75, H1, bz)
			kit.lathe(bp, [Vector2(0.24, 0.0), Vector2(0.2, 0.12), Vector2(0.17, 0.55), Vector2(0.26, 0.66), Vector2(0.24, 0.76), Vector2(0.0, 0.8)], "navy", 12, true)

func _wall_at(k: int, z: float) -> float:
	return quay_x(z) if k == 0 else (t2_x(z) if k == 1 else t3_x(z))

## low walls along both sides of a stairway (so it reads as one, and nobody walks off its edge by accident)
func _rails_along(a: Vector3, b: Vector3, half: float) -> void:
	var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side := Vector3(d.z, 0, -d.x)
	for s in [-1.0, 1.0]:
		var o: Vector3 = side * (half - 0.11) * s   # (standing on the stair's edge, not hanging off it)
		kit.ramp(a + o + Vector3.UP * 0.55, b + o + Vector3.UP * 0.55, 0.22, 0.75, "stone")

# ---------------------------------------------------------------- the harbour and the pier (south-west)

func _harbour() -> void:
	# the harbour wall: out along the south of the basin, then curving round to the north-east
	var mole := [Vector2(-27.0, 46.0), Vector2(-14.0, 47.5), Vector2(-5.0, 46.5), Vector2(1.0, 43.5), PIER_A]
	for k in mole.size() - 1:
		var a: Vector2 = mole[k]
		var b: Vector2 = mole[k + 1]
		var d := (b - a)
		var mid := (a + b) * 0.5
		var basis := Basis(Vector3.UP, atan2(d.x, d.y))
		kit.box(Vector3(mid.x, (MOLE_Y - 6.5) * 0.5, mid.y), Vector3(4.2, MOLE_Y + 6.5, d.length() + 1.6), "stone", basis)
		if k in [1, 2]:   # (a parapet on its sea side where it curves: cover from the bay and the lighthouse)
			kit.box(Vector3(mid.x, MOLE_Y + 0.45, mid.y) + basis * Vector3(-1.85, 0, 0), Vector3(0.5, 0.9, d.length() + 1.0), "stone", basis)
	places["the harbour wall"] = Vector3(-14.0, MOLE_Y, 47.0)
	# steps down its outer side into the sea (a way out for anyone knocked off it)
	kit.stair(Vector3(-20.0, MOLE_Y, 48.6), Vector3(-20.0, -1.4, 54.5), 2.2, "stone", -6.0)
	exits.append([Vector3(-20.0, -0.8, 53.4), Vector3(-20.0, MOLE_Y, 48.8), true])
	# the old jetty: planks on posts from the pier's end across to the headland, and steps up its rock to the lower rock
	# (the bay's crossing: the village, the harbour wall, the pier and the headland make a ring, 7 Dec... the Cove's own)
	var ja := JETTY_A
	var jb := JETTY_B
	kit.ramp(ja, jb, JETTY_W, 0.3, "wood")
	var jd := Vector3(jb.x - ja.x, 0, jb.z - ja.z)
	var jn := int(jd.length() / 3.5)
	var jbasis := Basis(Vector3.UP, atan2(jd.x, jd.z))
	for k in jn + 1:
		var q := ja.lerp(jb, float(k) / jn)
		for s in [-1.0, 1.0]:
			kit.box(Vector3(q.x, (PIER_Y - 0.3 - 6.0) * 0.5, q.z) + jbasis * Vector3((JETTY_W * 0.5 - 0.15) * s, 0, 0), Vector3(0.25, PIER_Y - 0.3 + 6.0, 0.25), "wood_dark", jbasis)
	kit.stair(Vector3(jb.x - 0.3, PIER_Y, jb.z), Vector3(45.8, 6.0, jb.z), JETTY_W - 0.4, "rock", -3.0)
	kit.ramp(Vector3(30.0, PIER_Y, 20.1), Vector3(30.0, -1.4, 25.8), 1.6, 0.4, "wood")   # (steps down off its side into the water)
	exits.append([Vector3(30.0, -0.8, 24.9), Vector3(30.0, PIER_Y, 20.2), true])
	places["the old jetty"] = (ja + jb) * 0.5
	# steps down into the water: off the quay, off the wall's harbour side and off the pier's end (the ways out of the sea)
	kit.stair(Vector3(QX + 0.2, H1, 24.0), Vector3(QX + 7.5, -1.4, 24.0), 2.4, "stone", -4.0)
	exits.append([Vector3(QX + 6.0, -0.8, 24.0), Vector3(QX + 0.3, H1, 24.0), true])
	kit.stair(Vector3(-12.0, MOLE_Y, 45.2), Vector3(-12.0, -1.4, 38.5), 2.2, "stone", -4.0)
	exits.append([Vector3(-12.0, -0.8, 39.3), Vector3(-12.0, MOLE_Y, 45.0), true])
	# the pier: a deck on posts from the harbour wall's end out to the middle of the bay
	var pd := PIER_B - PIER_A
	var pb := Basis(Vector3.UP, atan2(pd.x, pd.y))
	var pm := (PIER_A + PIER_B) * 0.5
	kit.box(Vector3(pm.x, PIER_Y - 0.2, pm.y), Vector3(PIER_W, 0.4, pd.length() + 1.0), "wood", pb)
	var posts := int(pd.length() / 4.0)
	for k in posts + 1:
		var q := PIER_A.lerp(PIER_B, float(k) / posts)
		for s in [-1.0, 1.0]:
			var o: Vector3 = pb * Vector3((PIER_W * 0.5 - 0.2) * s, 0, 0)
			kit.box(Vector3(q.x, (PIER_Y - 0.4 - 6.5) * 0.5, q.y) + o, Vector3(0.35, PIER_Y - 0.4 + 6.5, 0.35), "wood_dark", pb)
			kit.box(Vector3(q.x, PIER_Y + 0.5, q.y) + o * 1.07, Vector3(0.14, 1.0, 0.14), "wood_dark", pb)   # (its rail posts)
	# the platform at its end and the little shelter on it
	kit.box(Vector3(PIER_B.x, PIER_Y - 0.2, PIER_B.y - 2.0), Vector3(8.0, 0.4, 7.0), "wood")
	for c in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		kit.box(Vector3(PIER_B.x + c.x, PIER_Y + 1.6, PIER_B.y - 2.5 + c.y), Vector3(0.25, 3.2, 0.25), "white")
	kit.box(Vector3(PIER_B.x, PIER_Y + 3.35, PIER_B.y - 2.5), Vector3(4.8, 0.3, 4.8), "slate")
	kit.box(Vector3(PIER_B.x - 1.9, PIER_Y + 0.5, PIER_B.y - 2.5), Vector3(0.4, 1.0, 3.2), "wood_dark")   # (its bench: cover)
	places["the pier's end"] = Vector3(PIER_B.x, PIER_Y, PIER_B.y - 2.0)
	kit.ramp(Vector3(PIER_B.x + 2.2, PIER_Y, PIER_B.y + 1.4), Vector3(PIER_B.x + 2.2, -1.4, PIER_B.y + 7.0), 2.0, 0.5, "wood")
	exits.append([Vector3(PIER_B.x + 2.2, -0.8, PIER_B.y + 5.9), Vector3(PIER_B.x + 2.2, PIER_Y, PIER_B.y + 1.5), true])
	# the lifeboat station on the quay's south end, its big doors onto the slipway down into the basin
	_house("the lifeboat station", -31.0, 38.0, 10.0, 8.0, {"finish": "red", "roof": "flat", "top": false,
			"doors": [["e", 0.0, 0, 4.2, 3.6], ["w", 0.0], ["n", 0.3]], "windows": [["n", -0.2], ["s", 0.0]]}, H1)
	kit.stair(Vector3(QX + 0.1, H1, 38.0), Vector3(QX + 13.0, -2.6, 38.0), 4.0, "wood", -3.2, false)   # the slipway
	exits.append([Vector3(QX + 7.4, -0.8, 38.0), Vector3(QX + 0.3, H1, 38.0), true])
	places["the slipway"] = Vector3(QX + 1.0, H1, 38.0)
	# the harbour green and its bandstand (King of the Hill's stand, Hide & Seek's pen)
	_bandstand()
	places["the bandstand"] = BANDSTAND
	# quayside cover (the review, 10 Dec: real things, not blocks): crates, an upturned boat, barrels, lobster pots
	_crate(Vector3(-29.0, H1, -14.0), 1.3, 0.3)
	_crate(Vector3(-29.1, H1 + 1.3, -14.1), 0.9, 0.9)
	_upturned(Vector3(-29.6, H1, -6.0), 0.05)
	for b in [Vector2(-31.0, 5.0), Vector2(-30.2, 6.1), Vector2(-31.7, 6.2)]:
		kit.barrel(Vector3(b.x, H1, b.y), 1.25, 0.48)
	_crate(Vector3(-28.4, H1, 15.0), 1.35, -0.2)
	_crate(Vector3(-28.4, H1 + 1.35, 15.0), 1.1, 0.35)
	_upturned(Vector3(-29.8, H1, 28.5), -0.06)
	for p in [Vector3(-33.4, H1, 30.6), Vector3(-32.4, H1, 31.5), Vector3(-33.5, H1, 31.8), Vector3(-33.0, H1 + 0.62, 31.2)]:
		_pot(p)
	kit.barrel(Vector3(-31.5, H1, -19.0), 1.2, 0.5)   # (one: the way past it down to the beach stays wide)

## (the second review, 10 Dec) the bay's middle: the islet's rocks (cover on its top), the steps from its causeway up
## onto the quay, a landing halfway along the old jetty with crates and pots on it (cover on the bay's crossing)
func _bay_crossings() -> void:
	var ir: Array = []
	for q in [[-5.6, -2.8, 1.25, 1.7], [5.0, 2.8, 1.0, 1.3], [4.0, -4.8, 0.9, 1.0], [-4.6, 3.8, 0.8, 0.9], [5.8, -1.0, 0.8, 0.8]]:
		var qx: float = ISLET.x + float(q[0])
		var qz: float = ISLET.y + float(q[1])
		ir.append([Vector3(qx, height(qx, qz), qz), q[2], q[3]])
	# (the third review, 11 Dec: make the islet a place to fight over) an old stone net store on its top, doors towards
	# both causeways
	_house("the net store", ISLET.x, ISLET.y, 6.0, 5.2, {"finish": "stone", "top": false, "doors": [["n", 0.0], ["w", 0.0]], "windows": [["e", 0.0], ["s", 0.0]]})
	kit.aabbs.append_array(reef.boulders(ir, 93))
	places["the islet"] = Vector3(ISLET.x, height(ISLET.x, ISLET.y), ISLET.y)
	var qz := -3.5
	kit.stair(Vector3(QX + 3.3, CAUSE_Y, qz), Vector3(QX + 0.2, H1, qz), 2.2, "stone", -2.0)
	exits.append([Vector3(QX + 3.6, -0.8, qz), Vector3(QX + 0.3, H1, qz), true])
	for cw in CAUSEWAYS:   # (out of the sea onto a causeway, anywhere along it)
		var m: Vector2 = ((cw[0] as Vector2) + (cw[1] as Vector2)) * 0.5
		exits.append([Vector3(m.x, -0.8, m.y), Vector3(m.x, CAUSE_Y, m.y), false])
	exits.append([Vector3(ISLET.x + 6.0, -0.8, ISLET.y + 3.0), Vector3(ISLET.x + 2.0, height(ISLET.x + 2.0, ISLET.y + 1.0), ISLET.y + 1.0), false])
	# the jetty's middle bay, a third of the way out: a wide deck to fight from (Pete, 11 Dec: "cover in the middle section
	# to fight from"; and "remove some of the boxes ... add occasional fencing instead"): plank fences in the jetty's own
	# timber along both its sides and one down its middle, so the bay is two lanes with cover from the beach and the bay
	var ja := JETTY_A
	var jb := JETTY_B
	var jd := Vector3(jb.x - ja.x, 0, jb.z - ja.z)
	var jl := jd.length()
	var jdir := jd / jl
	var bs := Basis(Vector3.UP, atan2(jd.x, jd.z))
	var q := ja.lerp(jb, 0.36)
	kit.box(q + Vector3.DOWN * 0.15, Vector3(7.0, 0.3, 6.0), "wood", bs)
	kit.flat_tops.append(AABB(q + Vector3(-3.6, -0.3, -3.6), Vector3(7.2, 0.3, 7.2)))
	for k in [Vector2(-3.3, -2.8), Vector2(3.3, -2.8), Vector2(-3.3, 2.8), Vector2(3.3, 2.8)]:
		var pp := q + bs * Vector3(k.x, 0, k.y)
		kit.rod(Vector3(pp.x, -6.0, pp.z), Vector3(pp.x, PIER_Y - 0.25, pp.z), 0.17, "wood_dark", false, 8)
	_fence(q + bs * Vector3(0, 0, -1.3), q + bs * Vector3(0, 0, 1.3))   # (down the middle: two lanes)
	for sd in [-1.0, 1.0]:
		_fence(q + bs * Vector3(3.3 * sd, 0, -2.7), q + bs * Vector3(3.3 * sd, 0, -0.6))
		_fence(q + bs * Vector3(3.3 * sd, 0, 0.9), q + bs * Vector3(3.3 * sd, 0, 2.7))
	for k in [Vector3(-3.0, 0, 2.5), Vector3(-2.95, 0.62, 2.5)]:   # (a couple of lobster pots in a corner, out of the way)
		_pot(q + bs * k)
	places["the jetty's landing"] = q
	# (the fourth review, 11 Dec: the crossings were open to the gallery) a trawler moored along the bay's south side, its
	# deck level with the jetty's, a gangplank across through the fences' gap: more deck to fight on, and its wheelhouse
	# tall cover from the lighthouse and the harbour wall
	_trawler(q + bs * Vector3(-5.75, 0, 0.4), bs)
	kit.box(q + bs * Vector3(-3.95, 0.02, 0.15), Vector3(1.2, 0.1, 1.3), "wood_dark", bs)	# and now and then along the jetty, a fence on one side or the other (low cover, the walk past stays wide)
	for e in [[0.14, -1.0], [0.62, 1.0], [0.82, -1.0]]:
		var fq := ja.lerp(jb, e[0])
		var side := bs * Vector3((JETTY_W * 0.5 - 0.2) * float(e[1]), 0, 0)
		_fence(fq + side - jdir * 1.2, fq + side + jdir * 1.2)
	# the pier: no crates now (they were in the way), the same fences a third and two thirds of the way out, on
	# alternate sides
	var pd := PIER_B - PIER_A
	var pbs := Basis(Vector3.UP, atan2(pd.x, pd.y))
	var pdir := Vector3(pd.x, 0, pd.y).normalized()
	for e in [[0.3, 1.0], [0.64, -1.0]]:
		var pq := PIER_A.lerp(PIER_B, e[0])
		var base := Vector3(pq.x, PIER_Y, pq.y) + pbs * Vector3((PIER_W * 0.5 - 0.35) * float(e[1]), 0, 0)
		_fence(base - pdir * 1.3, base + pdir * 1.3)

## the moored trawler: a red hull with a white sheer, a pointed bow, a plank deck at the jetty's height, a white
## wheelhouse with a blue roof and windows aft, a mast with its boom forward; solid (the mast and rigging look only)
func _trawler(c: Vector3, bs: Basis) -> void:
	c.y = 0.0   # (heights below are from the sea's low water)
	var top := PIER_Y + 0.05
	var hb := 1.0 - 6.0   # (its keel, under the water at any tide)
	kit.box(c + Vector3.UP * (top + hb) * 0.5 + bs * Vector3(0, 0, -0.6), Vector3(3.6, top - hb, 7.2), "red", bs)
	for e in [-1.0, 1.0]:   # the bow: two sides meeting in a point, raked forward
		var bb := bs * Basis(Vector3.UP, -0.42 * e)
		kit.box(c + Vector3.UP * (top + hb) * 0.5 + bs * Vector3(0.82 * e, 0, 3.55), Vector3(0.6, top - hb, 3.2), "red", bb)
		kit.box(c + Vector3.UP * (top + 0.35) + bs * Vector3(0.82 * e, 0, 3.55), Vector3(0.62, 0.3, 3.24), "white", bb)
	kit.box(c + Vector3.UP * (top + 0.25) + bs * Vector3(0, 0, 2.6), Vector3(1.4, 0.5, 2.4), "red", bs)   # (its bow's deck, a step up)
	for e in [-1.0, 1.0]:   # its bulwarks: a white sheer strake along each side, low (you step aboard over it)
		kit.box(c + Vector3.UP * (top + 0.3) + bs * Vector3(1.72 * e, 0, -0.6), Vector3(0.16, 0.6, 7.2), "white", bs)
	kit.box(c + Vector3.UP * (top + 0.3) + bs * Vector3(0, 0, -4.15), Vector3(3.6, 0.6, 0.16), "white", bs)
	kit.box(c + Vector3.UP * (top - 0.05) + bs * Vector3(0, 0, -0.6), Vector3(3.3, 0.1, 7.0), "wood", bs, false)
	# the wheelhouse aft: 2.6 m tall, windows all round
	var wh := c + bs * Vector3(0, 0, -2.6)
	kit.box(wh + Vector3.UP * (top + 1.3), Vector3(2.4, 2.6, 2.2), "white", bs)
	kit.box(wh + Vector3.UP * (top + 2.68), Vector3(2.8, 0.16, 2.6), "blue", bs)
	for w in [[Vector3(0, 0, 1.11), Vector3(1.8, 0.7, 0.04)], [Vector3(1.21, 0, 0), Vector3(0.04, 0.7, 1.4)], [Vector3(-1.21, 0, 0), Vector3(0.04, 0.7, 1.4)]]:
		kit.box(wh + Vector3.UP * (top + 1.9) + bs * (w[0] as Vector3), w[1], "navy", bs, false)
	kit.rod(wh + Vector3.UP * (top + 2.76) + bs * Vector3(0.6, 0, 0.3), wh + Vector3.UP * (top + 3.5) + bs * Vector3(0.6, 0, 0.3), 0.05, "metal", false, 6)
	kit.rod(wh + Vector3.UP * (top + 2.76) + bs * Vector3(-0.5, 0, -0.4), wh + Vector3.UP * (top + 3.2) + bs * Vector3(-0.5, 0, -0.4), 0.11, "red", false, 10)   # (its funnel)
	# the mast forward, its boom swung out over the deck, a net hung from it
	var mf := c + bs * Vector3(0, 0, 1.1)
	kit.rod(mf + Vector3.UP * top, mf + Vector3.UP * (top + 6.5), 0.09, "wood_dark", true, 8)
	kit.rod(mf + Vector3.UP * (top + 1.6), mf + Vector3.UP * (top + 3.6) + bs * Vector3(1.3, 0, 2.2), 0.06, "wood_dark", false, 6)
	kit.rod(mf + Vector3.UP * (top + 6.3), wh + Vector3.UP * (top + 2.76), 0.015, "wood_dark", false, 4)
	kit.rod(mf + Vector3.UP * (top + 6.3), c + Vector3.UP * (top + 0.6) + bs * Vector3(0, 0, 5.1), 0.015, "wood_dark", false, 4)

## (the fourth review, 11 Dec: the clifftop and the headland's top were open grass) field hedges across them: a stone
## bank a metre high (cover to crouch behind, jumped over) with gorse on top, a gap through each, never on a building,
## a spawn or a way up
func _field_hedges() -> void:
	var others: Array = kit.aabbs.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for ln in [[Vector3(-22.0, 0, -63.5), Vector3(-22.0, 0, -48.5), 0.42, 0.6], [Vector3(28.0, 0, -63.5), Vector3(28.0, 0, -48.0), 0.45, 0.62],   # (clear of the caves under the clifftop)
			[Vector3(58.5, 0, -23.0), Vector3(73.5, 0, -23.0), 0.4, 0.58], [Vector3(-60.0, 0, -61.0), Vector3(-46.0, 0, -61.0), 0.4, 0.6]]:
		var a: Vector3 = ln[0]
		var b: Vector3 = ln[1]
		var d := (b - a).normalized()
		var n := int(a.distance_to(b) / 2.0)
		var bsis := Basis(Vector3.UP, atan2(d.x, d.z))
		for k in n:
			var u := (k + 0.5) / n
			if u > float(ln[2]) and u < float(ln[3]):
				continue
			var p := a.lerp(b, u)
			var g := height_raw(p.x, p.z)   # (the ground's top: some of these run over the caves)
			if g < TOP - 3.0 and g < H3 + 1.0:
				continue
			var me := AABB(Vector3(p.x - 1.3, g + 0.3, p.z - 1.3), Vector3(2.6, 2.0, 2.6))   # (above the ground: not the caves' boxes under it)
			var hit := false
			for ab in others:
				if (ab as AABB).intersects(me):
					hit = true
					break
			for sp in SPAWN_SPOTS:
				if Vector2(float(sp[0]) - p.x, float(sp[1]) - p.z).length() < 3.0:
					hit = true
			if hit:
				continue
			var lo := minf(height_raw(p.x - d.x, p.z - d.z), height_raw(p.x + d.x, p.z + d.z))
			var hi := maxf(height_raw(p.x - d.x, p.z - d.z), height_raw(p.x + d.x, p.z + d.z)) + 1.0
			kit.box(Vector3(p.x, (lo - 0.5 + hi) * 0.5, p.z), Vector3(1.1, hi - lo + 0.5, 2.04), "stone", bsis)
			kit.box(Vector3(p.x, hi + 0.06, p.z), Vector3(0.9, 0.14, 2.04), "leaf", bsis, false)
			var r := rng.randf_range(0.35, 0.5)
			var gp := Vector3(p.x, hi + 0.05, p.z) + d * rng.randf_range(-0.4, 0.4)
			kit.lathe(gp, [Vector2(r * 0.8, 0.0), Vector2(r, r * 0.45), Vector2(r * 0.7, r * 1.05), Vector2(0.0, r * 1.25)], "leaf", 7)
			for j in 2:
				var fa := rng.randf() * TAU
				kit.box(gp + Vector3(cos(fa) * r * 0.75, r * rng.randf_range(0.5, 1.0), sin(fa) * r * 0.75), Vector3(0.12, 0.12, 0.12), "yellow", Basis(Vector3.UP, fa), false)

## a plank fence from a to b (feet on the deck): dark posts, three planks and a capping rail, the walkways' own timber;
## solid, chest high (cover to crouch behind, and to shoot over standing)
func _fence(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var ln := Vector2(d.x, d.z).length()
	var fb := Basis(Vector3.UP, atan2(d.x, d.z))
	var m := (a + b) * 0.5
	var n := maxi(1, int(ceil(ln / 1.4)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		kit.box(p + Vector3.UP * 0.62, Vector3(0.14, 1.24, 0.14), "wood_dark", fb)
	for y in [0.3, 0.63, 0.96]:
		kit.box(m + Vector3.UP * y, Vector3(0.07, 0.27, ln), "wood", fb)
	kit.box(m + Vector3.UP * 1.17, Vector3(0.16, 0.08, ln + 0.1), "wood_dark", fb, false)
## (the second review, 10 Dec: the beach huts' and the keeper's cottage's shops stood in the open) cover at two shops:
## a striped windbreak round the beach huts' shop on its sea side, a dry-stone wall along the cliff's edge by the
## keeper's cottage's
func _shop_pockets() -> void:
	var sp := Vector2(9.0, -34.0)
	var cols := ["red", "white", "blue", "white", "yellow", "white", "red"]
	var prev := Vector3.INF
	for k in 8:
		var a := deg_to_rad(lerpf(18.0, 150.0, float(k) / 7.0))
		var p := Vector3(sp.x + cos(a) * 3.6, 0, sp.y + sin(a) * 3.6)
		p.y = height(p.x, p.z)
		kit.rod(p + Vector3.DOWN * 0.3, p + Vector3.UP * 1.5, 0.045, "wood_dark", true, 6)
		if prev != Vector3.INF:
			var mid := (prev + p) * 0.5
			var d := p - prev
			kit.box(mid + Vector3.UP * 0.78, Vector3(0.05, 1.3, Vector2(d.x, d.z).length() - 0.08), String(cols[k - 1]), Basis(Vector3.UP, atan2(d.x, d.z)))
		prev = p
	var wx := 56.7
	for z0 in [7.0, 10.5, 14.0]:
		var foot := Vector3(wx, height(wx + 0.4, z0 + 1.75), z0 + 1.75)
		kit.box(foot + Vector3.UP * 0.5, Vector3(0.9, 1.3, 3.5), "stone", Basis(Vector3.UP, 0.04 * sin(z0)))
		kit.box(foot + Vector3.UP * 1.2, Vector3(1.0, 0.16, 3.4), "stone", Basis(), false)
## a wooden crate (its boards drawn by the wood finish) with dark corner battens, size s, turned yaw; solid
func _crate(foot: Vector3, s: float, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	kit.box(foot + Vector3.UP * s * 0.5, Vector3(s, s, s), "wood", bs)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			kit.box(foot + bs * Vector3(cx * (s * 0.5 - 0.02), s * 0.5, cz * (s * 0.5 - 0.02)), Vector3(0.12, s + 0.02, 0.12), "wood_dark", bs, false)
	for y in [0.0, 1.0]:
		kit.box(foot + Vector3.UP * (0.05 + y * (s - 0.1)), Vector3(s + 0.04, 0.1, s + 0.04), "wood_dark", bs, false)

## a lobster pot: a domed creel of withies on a wooden base, rope hoops round it; solid
func _pot(foot: Vector3) -> void:
	kit.lathe(foot, [Vector2(0.0, 0.0), Vector2(0.48, 0.0), Vector2(0.48, 0.12), Vector2(0.44, 0.34), Vector2(0.32, 0.52), Vector2(0.14, 0.6), Vector2(0.0, 0.62)], "wood_dark", 12, true)
	for y in [0.12, 0.3, 0.46]:
		var r := 0.49 if y < 0.2 else (0.45 if y < 0.4 else 0.34)
		kit.lathe(foot, [Vector2(r, y - 0.025), Vector2(r, y + 0.025)], "wood", 12)
	kit.lathe(foot + Vector3.UP * 0.6, [Vector2(0.09, 0.0), Vector2(0.09, 0.06), Vector2(0.0, 0.07)], "trim", 8)

## an upturned rowing boat, hauled up and turned over (boats/boat.gd's Puffin, keel up): cover to crouch behind
func _upturned(foot: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Boat._mesh("rowboat")
	var k: Dictionary = Boat.KINDS["rowboat"]
	mi.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI), foot + Vector3.UP * float(k.free))
	add_child(mi)
	var hgt := float(k.free) + float(k.draft)
	kit.solid_box(foot + Vector3.UP * hgt * 0.5, Vector3(float(k.beam) * 1.9, hgt, float(k.len) * 0.92), "wood", Basis(Vector3.UP, yaw))

func _bandstand() -> void:
	var c := BANDSTAND
	for k in 2:   # (two squares turned a quarter apart: an eight-sided platform)
		kit.box(c + Vector3(0, 0.3, 0), Vector3(7.0, 0.6, 7.0), "stone", Basis(Vector3.UP, PI * 0.25 * k + PI / 8.0))
	for k in 2:   # a step round it
		kit.box(c + Vector3(0, 0.15, 0), Vector3(8.2, 0.3, 8.2), "stone", Basis(Vector3.UP, PI * 0.25 * k + PI / 8.0))
	for k in 8:
		var a := PI * 0.25 * k
		kit.box(c + Vector3(cos(a) * 3.1, 0.6 + 1.7, sin(a) * 3.1), Vector3(0.22, 3.4, 0.22), "white")
	for k in 2:
		kit.box(c + Vector3(0, 4.15, 0), Vector3(7.4, 0.3, 7.4), "red", Basis(Vector3.UP, PI * 0.25 * k + PI / 8.0))
	kit.box(c + Vector3(0, 4.7, 0), Vector3(3.6, 0.8, 3.6), "red", Basis(Vector3.UP, PI / 8.0))

# ---------------------------------------------------------------- the beach, the caves, the clifftop (north)

func _beach_and_caves() -> void:
	_cave_roofs()
	places["cave A"] = Vector3(-4.0, _cut_floor(-4.0, -53.0), -53.0)
	places["cave B"] = Vector3(16.0, _cut_floor(16.0, -52.0), -52.0)
	places["the tunnel"] = Vector3(-24.0, _cut_floor(-24.0, -53.5), -53.5)
	for p in [Vector3(-4.0, 0, -56.5), Vector3(16.0, 0, -54.5), Vector3(-2.0, 0, -50.0), Vector3(6.0, 0, -53.5), Vector3(-20.0, 0, -53.5), Vector3(-37.0, 0, -44.0)]:
		inside_spots.append(Vector3(p.x, height(p.x, p.z), p.z))
	# beach huts along the back of the beach (one has the shop beside it)
	for hx in [-18.5, -13.0, 22.5, 27.0]:   # (clear of the gullies down from the caves)
		_beach_hut(hx, -38.4)
	# (the review, 10 Dec) groynes: low timber walls down the beach into the sea, cover on the open sand at any tide
	for gx in [-9.5, 5.5, 28.5]:
		_groyne(gx, -33.0, -27.5)   # (clear of the huts at their top end: the beach is one walk end to end)
	# the café on the clifftop, over cave A
	_house("the café", -8.0, -57.5, 10.0, 6.0, {"finish": "yellow", "top": false, "doors": [["s", -0.25], ["e", 0.0]], "windows": [["s", 0.2], ["w", 0.0]]}, TOP + 0.02)
	# the chapel on the clifftop's east end, its door towards the sea (Pete, 10 Dec: buildings on the east side too)
	var chapel := _house("the chapel", 40.0, -57.0, 7.0, 10.0, {"finish": "white", "top": false, "doors": [["s", 0.0, 0, 3.0, 3.2]], "windows": [["e", 0.0], ["w", 0.0]]}, TOP + 0.02)   # (its door 3 m, was 2.2: Pete, 13 Dec)
	# its bell-cote on the south gable: two white piers, a little slate roof, the bell between
	var bc := Vector3(40.0, (chapel.ridge as Vector3).y, -52.35)
	kit.box(bc + Vector3(0, 0.1, 0), Vector3(1.7, 0.3, 0.8), "white", Basis(), false)
	for e in [-0.65, 0.65]:
		kit.box(bc + Vector3(e, 0.85, 0), Vector3(0.32, 1.2, 0.62), "white", Basis(), false)
	kit.box(bc + Vector3(0, 1.6, 0), Vector3(1.75, 0.3, 0.82), "white", Basis(), false)
	kit.box(bc + Vector3(0, 1.85, 0), Vector3(2.0, 0.16, 1.05), "slate", Basis(), false)
	kit.box(bc + Vector3(0, 1.0, 0), Vector3(0.5, 0.55, 0.5), "brass", Basis(), false)
	kit.box(bc + Vector3(0, 1.0, 0), Vector3(0.5, 0.55, 0.5), "brass", Basis(Vector3.UP, PI / 4.0), false)
	# the bench lookout on the clifftop's edge: a stone platform with a bench (the village and the bay laid out below)
	var lo_at := Vector3(-24.0, TOP, edge_z(-24.0) - 1.6)
	kit.box(lo_at + Vector3(0, 0.2, 0), Vector3(5.0, 0.4, 3.0), "stone")
	kit.box(lo_at + Vector3(0, 0.75, -0.9), Vector3(3.0, 0.7, 0.5), "wood")
	places["the clifftop lookout"] = lo_at + Vector3(0, 0.4, 0)
	perches["the clifftop lookout"] = lo_at + Vector3(0, 2.1, 0.6)
	places["the beach"] = Vector3(2.0, height(2.0, -30.0), -30.0)
	places["the clifftop"] = Vector3(10.0, TOP, -56.0)
	# (the second review, 10 Dec) fallen rock along the cliff's foot, two tall rocks framing each cave's mouth, and
	# lanterns along the caves and the tunnel (they were a black slot)
	var fallen: Array = []
	for q in [[-26.0, 1.3, 1.6], [-23.2, 0.9, 1.1], [1.8, 1.1, 1.4], [9.8, 1.4, 2.0], [11.2, 0.8, 1.0], [32.0, 1.2, 1.5], [34.6, 0.9, 1.1]]:
		var fz := edge_z(q[0]) + 3.6
		fallen.append([Vector3(q[0], height(q[0], fz), fz), q[1], q[2]])
	for m in [[-8.4, -42.4], [0.4, -42.4], [11.6, -42.4], [20.4, -42.4]]:
		fallen.append([Vector3(m[0], height(m[0], m[1]), m[1]), 1.25, 2.6])
	kit.aabbs.append_array(reef.boulders(fallen, 92))
	_cave_lanterns()
	_tide_gauges()
	# the wreck in the cove under the headland: an old boat on its side, its hold open towards the beach
	_wreck()
	_dinghies_build()
	# (phase 4) rock pools on the beach, between the huts and the water: the tide fills and leaves them
	var pools: Array = []
	for q in [Vector2(-15.0, -30.0), Vector2(8.5, -26.5), Vector2(24.0, -30.0)]:   # (8.5: clear of the east gully's bend)
		pools.append(Vector3(q.x, height(q.x, q.y), q.y))
	reef.rock_pools(pools)
	# (phase 6) crabs round the pools and along the beach
	crabs = CoveLife.new()
	add_child(crabs)
	crabs.build(self, pools + [Vector3(2.0, 0, -30.0), Vector3(31.0, 0, -27.0)])
	# (out of the bay onto the beach: up the sand beside each gully, and from the wreck's sandbar)
	for b in [[-4.0, -10.0], [-4.0, 2.0], [16.0, 9.5], [16.0, 22.5], [32.0, 27.0]]:
		var z_hi := _shore_z(b[1], SEA + TIDE + 0.6)
		exits.append([Vector3(gully_x(b[0], -21.3) if b[0] < 30.0 else b[0], -0.8, -21.3 if b[0] < 30.0 else -16.0), Vector3(b[1], height(b[1], z_hi), z_hi), false])

## (the second review, 10 Dec) lanterns on brackets along the caves' and the tunnel's walls, each with its own warm
## light: [x, z on the wall, out from it x, z]
func _cave_lanterns() -> void:
	for w in [[-6.75, -55.0, 1, 0], [-1.25, -48.5, -1, 0], [18.75, -54.0, -1, 0], [13.25, -48.0, 1, 0], [6.0, -55.75, 0, 1],
			[-10.0, -52.25, 0, -1], [-20.0, -55.75, 0, 1], [-30.0, -52.25, 0, -1], [-35.75, -47.0, -1, 0], [-38.25, -38.0, 1, 0]]:
		var n := Vector3(w[2], 0, w[3])
		var fl := _cut_floor(w[0], w[1])
		var ce := _cut_ceiling(w[0], w[1])
		var p := Vector3(w[0], minf(fl + 2.15, ce - 0.5), w[1])
		var hang := p + n * 0.3
		kit.rod(p - n * 0.3 + Vector3.UP * 0.32, hang + Vector3.UP * 0.32, 0.025, "metal", false, 6)
		kit.rod(hang + Vector3.UP * 0.32, hang + Vector3.UP * 0.17, 0.015, "metal", false, 5)
		kit.box(hang, Vector3(0.2, 0.26, 0.2), "lamp", Basis(), false)
		kit.lathe(hang + Vector3.UP * 0.12, [Vector2(0.16, 0.0), Vector2(0.13, 0.05), Vector2(0.04, 0.12), Vector2(0.0, 0.14)], "metal", 8)
		kit.lathe(hang - Vector3.UP * 0.17, [Vector2(0.0, 0.0), Vector2(0.13, 0.03), Vector2(0.13, 0.05), Vector2(0.0, 0.05)], "metal", 8)
		var l := OmniLight3D.new()
		l.name = "CaveLantern"
		l.position = hang + n * 0.2
		l.light_color = Color("#ffb46a")
		l.light_energy = 1.6
		l.omni_range = 7.5
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		l.light_bake_mode = Light3D.BAKE_DISABLED
		add_child(l)

## (the second review, 10 Dec) a tide gauge: a white post banded red every quarter metre, from the sea floor to over
## high water, so you can read the tide rising up it (the quay, the beach's gully, the wreck's sandbar)
func _tide_gauges() -> void:
	for g in [Vector2(QX + 1.3, -6.0), Vector2(-1.4, -37.5), Vector2(29.0, -18.5)]:
		var foot := Vector3(g.x, height(g.x, g.y) - 0.3, g.y)
		var top := SEA + TIDE + 1.1
		kit.rod(foot, Vector3(g.x, top, g.y), 0.1, "white", true, 10)
		var y := ceilf((foot.y + 0.3) * 2.0) * 0.5
		while y < top - 0.3:
			kit.rod(Vector3(g.x, y, g.y), Vector3(g.x, y + 0.25, g.y), 0.112, "red", false, 10)
			y += 0.5
		kit.lathe(Vector3(g.x, top, g.y), [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.06), Vector2(0.0, 0.16)], "yellow", 10)

## a groyne at x from z0 (up the beach) to z1 (into the sea): planks 1 m over the sand between posts every 2 m
func _groyne(x: float, z0: float, z1: float) -> void:
	var n := int(absf(z1 - z0) / 2.0)
	for k in n:
		var za := lerpf(z0, z1, float(k) / n)
		var zb := lerpf(z0, z1, float(k + 1) / n)
		var ga := height(x, za)
		var gb := height(x, zb)
		var lo := minf(ga, gb) - 0.4
		var hi := maxf(ga, gb) + 1.0
		kit.box(Vector3(x, (lo + hi) * 0.5, (za + zb) * 0.5), Vector3(0.24, hi - lo, absf(zb - za) + 0.02), "wood_dark")
		for y in range(1, 4):
			kit.box(Vector3(x, lo + (hi - lo) * y / 4.0, (za + zb) * 0.5), Vector3(0.28, 0.03, absf(zb - za)), "wood", Basis(), false)
		kit.rod(Vector3(x, lo, za), Vector3(x, hi + 0.25, za), 0.16, "wood_dark", false, 7)
	var ge := height(x, z1)
	kit.rod(Vector3(x, ge - 0.4, z1), Vector3(x, ge + 1.25, z1), 0.16, "wood_dark", false, 7)

## the rock over the caves and the tunnel: the cliff's own surface on top (the ground as it was before they were cut),
## a ceiling under it, and a face down from the cliff to the ceiling where the roof ends (a cave's lintel), on the 1 m
## grid; where the cliff stands less than 0.1 m over the ceiling it's open to the sky
func _cave_roofs() -> void:
	var i0 := GN
	var i1 := 0
	var j0 := GN
	var j1 := 0
	for c in cuts:
		if float(c[7]) < INF:
			i0 = mini(i0, int(c[0]) - GX0 - 1)
			i1 = maxi(i1, int(c[2]) - GX0 + 1)
			j0 = mini(j0, int(c[1]) - GZ0 - 1)
			j1 = maxi(j1, int(c[3]) - GZ0 + 1)
	var ni := i1 - i0 + 1
	var nj := j1 - j0 + 1
	# the ceiling at each grid point: under the rock in a cut; INF where a cut is open to the sky; and outside every cut,
	# the ground itself (the cut's walls are the ground sloping up from its edge, and the rock closes over them there,
	# or the clifftop would have a 1 m slit all round each cave)
	var cy := PackedFloat32Array()
	var inside := PackedByteArray()
	cy.resize(ni * nj)
	inside.resize(ni * nj)
	for j in nj:
		for i in ni:
			var x := float(GX0 + i0 + i)
			var z := float(GZ0 + j0 + j)
			var raw := _raw_g[(j0 + j) * GN + i0 + i]
			if _cut_floor(x, z) == INF:
				cy[j * ni + i] = raw
				continue
			inside[j * ni + i] = 1
			var c := _cut_ceiling(x, z)
			cy[j * ni + i] = c if c < INF and raw > c + 0.1 else INF
	var roofed := func(i: int, j: int) -> bool:   # a whole 1 m square with rock over it (at least a corner in a cave)
		if i < 0 or j < 0 or i >= ni - 1 or j >= nj - 1:
			return false
		var ks := [j * ni + i, j * ni + i + 1, (j + 1) * ni + i, (j + 1) * ni + i + 1]
		var any_in := false
		for k in ks:
			if cy[k] == INF:
				return false
			if inside[k] == 1:
				any_in = true
		return any_in
	var top := func(i: int, j: int) -> Vector3:
		return Vector3(GX0 + i0 + i, _raw_g[(j0 + j) * GN + i0 + i], GZ0 + j0 + j)
	var under := func(i: int, j: int) -> Vector3:
		return Vector3(GX0 + i0 + i, cy[j * ni + i], GZ0 + j0 + j)
	for j in nj - 1:
		for i in ni - 1:
			if not roofed.call(i, j):
				continue
			_roof_cells[Vector2i(GX0 + i0 + i, GZ0 + j0 + j)] = true
			# (its top: the clifftop's grass where it's flat enough, the cliff's rock where it's steep)
			var tq: Array = [top.call(i, j), top.call(i + 1, j), top.call(i + 1, j + 1), top.call(i, j + 1)]
			var tn := ((tq[1] as Vector3) - (tq[0] as Vector3)).cross((tq[3] as Vector3) - (tq[0] as Vector3)).normalized()
			kit.face(tq, Vector3.UP, "turf" if absf(tn.y) >= 0.72 else "rock")
			kit.face([under.call(i, j), under.call(i + 1, j), under.call(i + 1, j + 1), under.call(i, j + 1)], Vector3.DOWN, "rock")
			# the edges where the roof ends: a face from the ceiling up to the cliff, facing out
			for e in [[0, -1, 0, 0, 1, 0], [0, 1, 0, 1, 1, 1], [-1, 0, 0, 0, 0, 1], [1, 0, 1, 0, 1, 1]]:
				if roofed.call(i + e[0], j + e[1]):
					continue
				var a: Vector3 = under.call(i + e[2], j + e[3])
				var b: Vector3 = under.call(i + e[4], j + e[5])
				var ta: Vector3 = top.call(i + e[2], j + e[3])
				var tb: Vector3 = top.call(i + e[4], j + e[5])
				if ta.y - a.y < 0.05 and tb.y - b.y < 0.05:
					continue   # (outside the caves the rock and the ground meet: no face)
				kit.face([a, b, top.call(i + e[4], j + e[5]), top.call(i + e[2], j + e[3])], Vector3(e[0], 0, e[1]), "rock")
			# (for the bots' map: layers 1.4 m apart in the rock, so its inside never maps as a room)
			var lo := maxf(maxf(cy[j * ni + i], cy[j * ni + i + 1]), maxf(cy[(j + 1) * ni + i], cy[(j + 1) * ni + i + 1]))
			var hi := minf(minf((top.call(i, j) as Vector3).y, (top.call(i + 1, j) as Vector3).y), minf((top.call(i, j + 1) as Vector3).y, (top.call(i + 1, j + 1) as Vector3).y))
			var y := lo + 1.4
			while y < hi - 0.3:
				var x0 := float(GX0 + i0 + i)
				var z0 := float(GZ0 + j0 + j)
				_lid_fill.append_array(PackedVector3Array([Vector3(x0, y, z0), Vector3(x0 + 1, y, z0), Vector3(x0 + 1, y, z0 + 1),
						Vector3(x0, y, z0), Vector3(x0 + 1, y, z0 + 1), Vector3(x0, y, z0 + 1)]))
				y += 1.4

func _beach_hut(cx: float, cz: float) -> void:
	var fy := height_raw(cx, cz) + 0.25
	kit.box(Vector3(cx, fy - 0.35, cz), Vector3(3.0, 0.5, 3.0), "wood_dark")   # (on its little stilts)
	kit.wall(Vector3(cx - 1.4, fy, cz - 1.4), Vector3(cx + 1.4, fy, cz - 1.4), 2.6, [], "wood", 0.15)
	kit.wall(Vector3(cx - 1.4, fy, cz - 1.4), Vector3(cx - 1.4, fy, cz + 1.4), 2.6, [], "wood", 0.15)
	kit.wall(Vector3(cx + 1.4, fy, cz - 1.4), Vector3(cx + 1.4, fy, cz + 1.4), 2.6, [], "wood", 0.15)
	kit.wall(Vector3(cx - 1.4, fy, cz + 1.4), Vector3(cx + 1.4, fy, cz + 1.4), 2.6, [[0.6, 2.2, 0.0, 2.2]], "wood", 0.15)
	kit.ramp(Vector3(cx, fy + 2.5, cz + 1.8), Vector3(cx, fy + 3.3, cz - 0.2), 3.4, 0.15, "red")
	kit.ramp(Vector3(cx, fy + 2.5, cz - 1.8), Vector3(cx, fy + 3.3, cz - 0.2), 3.4, 0.15, "red")
	inside_spots.append(Vector3(cx, fy, cz))

## (the fourth review, 11 Dec: nothing but the water showed the tide go out) two dinghies moored on the sand below the
## west cove, a rope from each bow to a stake up the beach: at low water they lie over on the sand, heeled; as the tide
## comes in they lift, right themselves and ride at their moorings, and lie down again as it goes. Solid: cover on the
## open sand, and you can hop in. [x, z, which way they heel]
const DINGHIES := [[-23.0, -31.0, 1.0], [-18.5, -27.5, -1.0]]   # (clear of the groyne at x -9.5 and the rock pool)
const DINGHY_SCALE := 0.78
var _dinghies: Array = []
func _dinghies_build() -> void:
	var mesh := Boat._mesh("rowboat")
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color("#cbb68c")
	rope_mat.roughness = 0.9
	for k in DINGHIES.size():
		var d: Array = DINGHIES[k]
		var at := Vector3(d[0], 0.0, d[1])
		var stake := Vector3(at.x + 1.2 * float(d[2]), 0.0, at.z - 6.5)
		stake.y = height(stake.x, stake.z)
		kit.rod(stake + Vector3.DOWN * 0.3, stake + Vector3.UP * 0.9, 0.08, "wood_dark", false, 7)
		var body := AnimatableBody3D.new()
		body.name = "Dinghy%d" % (k + 1)
		body.collision_layer = Boat.LAYER_WORLD
		body.collision_mask = 0
		body.sync_to_physics = true
		body.set_meta("surface", "wood")
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.5, 0.62, 3.9)
		cs.shape = bx
		cs.position = Vector3(0, 0.08, 0)
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = Vector3.ONE * DINGHY_SCALE
		body.add_child(mi)
		add_child(body)
		var rope := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.022
		cyl.bottom_radius = 0.022
		cyl.height = 1.0
		cyl.radial_segments = 5
		cyl.rings = 1
		cyl.material = rope_mat
		rope.mesh = cyl
		rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rope)
		var g := height(at.x, at.z)
		_dinghies.append({"body": body, "rope": rope, "at": at, "g": g, "stake": stake + Vector3.UP * 0.8, "heel": float(d[2]),
				"yaw": atan2(-(stake.x - at.x), -(stake.z - at.z)), "seed": float(k) * 2.3})
		kit.aabbs.append(AABB(Vector3(at.x - 2.2, g - 0.3, at.z - 2.2), Vector3(4.4, 1.6, 4.4)))   # (no star or spot in it)
	_dinghy_tick()

func _dinghy_tick() -> void:
	var w := tide_at(tide_t)
	for e in _dinghies:
		var at: Vector3 = e.at
		var g: float = e.g
		var afloat := smoothstep(0.3, 0.6, w - g)   # 0: lying on the sand; 1: riding the water
		var sd: float = e.seed
		var y := maxf(g + 0.17, w - 0.16 + sin(_now * 1.3 + sd) * 0.035 * afloat)
		var roll := lerpf(0.3 * float(e.heel), sin(_now * 0.9 + sd) * 0.05, afloat)
		var pitch := lerpf(-0.05, sin(_now * 0.7 + sd * 2.0) * 0.025, afloat)
		var yaw: float = float(e.yaw) + sin(_now * 0.21 + sd) * 0.12 * afloat   # (swinging a little on its rope)
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), roll) * Basis(Vector3(1, 0, 0), pitch)
		var body: Node3D = e.body
		body.global_transform = Transform3D(bs, Vector3(at.x, y, at.z))
		# its rope: from the stake to the bow's ring, sagging onto the sand when slack
		var bow := body.global_transform * (Vector3(0, 0.32, -2.0))
		var s: Vector3 = e.stake
		var v := bow - s
		var rope: Node3D = e.rope
		var up := v.normalized()
		var side := up.cross(Vector3.UP).normalized() if absf(up.y) < 0.99 else Vector3.RIGHT
		rope.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3(1.0, v.length(), 1.0)), (s + bow) * 0.5)

func _wreck() -> void:
	var w := WRECK
	# (phase 4) the hull itself, its collider its own surface (cove_wreck.gd)
	CoveWreck.make(self, w, height)
	inside_spots.append(Vector3(w.x + 0.0, w.y + CoveWreck.floor_v(0.0) + 0.05, w.z - 2.0))
	inside_spots.append(Vector3(w.x + 1.5, w.y + CoveWreck.floor_v(1.5) + 0.05, w.z + 2.5))
	places["the wreck"] = Vector3(w.x - 1.0, w.y + CoveWreck.floor_v(-1.0) + 0.05, w.z)
# ---------------------------------------------------------------- the headland and the lighthouse (east)

func _headland() -> void:
	# the keeper's cottage on the top (one of the shops stood by it until 11 Dec: now it's at the fish cellar below)
	# (13 Dec: its south window went round to the east wall, where its south door had no room to be wider)
	_house("the keeper's cottage", 65.0, 12.0, 7.0, 6.0, {"finish": "white", "top": false, "doors": [["w", 0.0], ["s", 0.25]], "windows": [["n", 0.0], ["e", 0.0]]})
	# the coastguard house on the top, over the cove and the wreck: two floors and a flat roof to watch the bay from (a
	# zip up its west wall to the hatch); with the fish cellar and the chapel it puts buildings on the east side too
	var cg := _house("the coastguard house", 67.0, -9.0, 8.0, 10.0, {"storeys": 2, "finish": "blue", "roof": "flat", "hatch": "w",
			"stair_side": "e", "doors": [["w", 0.25], ["s", 0.0]], "windows": [["w", -0.25, 0], ["w", 0.0, 1], ["n", 0.0, 1], ["s", 0.0, 1]]})
	_cottages["coastguard"] = cg
	var cr: Vector3 = cg.ridge
	_roof_zip(Vector3(63.0 - 0.8, height(62.2, cr.z), cr.z), cr.y - 0.3, Vector3(63.0 + 1.6, cr.y, cr.z), Vector3(-1, 0, 0))   # (from the ground at its foot: the top rolls, 11 Dec)
	# the old customs house at the headland's north end, over the path up from the beach
	_house("the customs house", 65.0, -36.0, 8.0, 7.0, {"finish": "coral", "top": false, "doors": [["w", 0.0], ["s", 0.25]], "windows": [["s", -0.2], ["n", 0.0], ["e", 0.0]]})
	# the fish cellar on the lower rock: a stone store with its doors onto the rock
	_house("the fish cellar", 49.5, 15.0, 6.0, 9.0, {"finish": "stone", "top": false, "doors": [["n", 0.0], ["e", -0.2]], "windows": [["e", 0.25], ["s", 0.0]]})
	places["the headland"] = Vector3(64.0, 14.0, -6.0)
	places["the lower rock"] = Vector3(49.0, 6.0, -6.0)
	# a few big rocks on the top and the lower rock: cover (the second review, 10 Dec: real rocks, they were plain blocks)
	var rocks: Array = []
	for r in [[48.5, 2.0, 1.6, 2.4], [51.0, -14.0, 2.0, 2.0], [60.0, -2.0, 2.6, 1.8], [70.0, 22.0, 2.0, 2.2], [66.0, -26.0, 2.4, 1.6]]:
		rocks.append([Vector3(r[0], height(r[0], r[1]), r[1]), float(r[2]) * 0.62, float(r[3])])
	kit.aabbs.append_array(reef.boulders(rocks, 91))
	perches["the headland's top"] = Vector3(57.5, 15.8, 8.0)

## (the review, 10 Dec) the lighthouse is round: a tapered white tower with two red bands and a stone foot, drawn as one
## smooth shell (its openings cut in: the door at the foot, the door out onto the gallery, four windows) over a ring of
## colliders; a corbelled gallery round its top with a white rail (open on the west, where the zip leaves); a round
## lantern of glass with diagonal glazing bars round the lamp; a red dome with a vent and a brass ball. Inside, no
## stairs (Pete, 13 Dec: "Make it just a zipline inside the lighthouse on cove with no stairs"; fifteen flights wound
## up round a square well till then): an open shaft with a zip up its middle from the floor to a floor at the top, by
## the gallery door, through a hatch that lifts open as you ride up (_lh_hatch).
const LH_R0 := 5.0        # the tower's outside radius at its foot, and
const LH_R1 := 4.5        # at the top of its wall
const LH_T := 0.45        # its wall's thickness
const LH_HOLE := 1.3      # the top floor's hole round the zip, its radius
const LH_DOOR := 19.0     # the doors' half-width, degrees: five of the wall's columns, 3.6 m inside (Pete, 13 Dec: wider; 14, three, till then)
const LH_GDOOR := -135.0  # the gallery door's side (north-west)
const LH_COLS := 40
const LH_ZIP2 := PI * 7.0 / 9.0   # (Pete, 11 Dec: "a zipline to the top of the lighthouse that spans across the water") the gallery's side the long zip to the quay leaves from: south-west
## (the third review, 11 Dec) the side of the outside rope up to the gallery: north-east (13 Dec; north till then, where
## its foot stood 1.5 m in front of the foot door and walking up to the door took you up the rope)
const LH_OUT := -PI * 2.0 / 9.0

## (Pete, 12 Dec: "We need more light inside the cove lighthouse, it's a bit dark and hard to see where you're going")
## warm lanterns on the tower's inside wall, every 4 m or so up the shaft (where the flights were till 13 Dec), clear of
## the windows and doors and well over head height; two at the foot, and (13 Dec) one in the top room, across from the
## gallery door. [height over the foot, angle in degrees (0 east, 90 south, -90 north)]
const LH_LAMPS := [[2.7, 180.0], [2.5, 0.0], [6.9, 90.0], [11.1, 0.0], [15.3, -90.0], [19.5, 180.0], [23.9, 45.0]]

func _lh_lamps(c: Vector3) -> void:
	for lp in LH_LAMPS:
		var y: float = lp[0]
		var a := deg_to_rad(float(lp[1]))
		var n := -Vector3(cos(a), 0, sin(a))   # (off the wall, into the tower)
		var p := c + Vector3.UP * y - n * (_lh_r(y) - LH_T)
		var hang := p + n * 0.34
		kit.rod(p + Vector3.UP * 0.32, hang + Vector3.UP * 0.32, 0.025, "metal", false, 6)
		kit.rod(hang + Vector3.UP * 0.32, hang + Vector3.UP * 0.17, 0.015, "metal", false, 5)
		kit.box(hang, Vector3(0.2, 0.26, 0.2), "lamp", Basis(), false)
		kit.lathe(hang + Vector3.UP * 0.12, [Vector2(0.16, 0.0), Vector2(0.13, 0.05), Vector2(0.04, 0.12), Vector2(0.0, 0.14)], "metal", 8)
		kit.lathe(hang - Vector3.UP * 0.17, [Vector2(0.0, 0.0), Vector2(0.13, 0.03), Vector2(0.13, 0.05), Vector2(0.0, 0.05)], "metal", 8)
		_lh_light(hang + n * 0.25, 1.9, 8.5)

func _lh_light(at: Vector3, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.name = "LighthouseLamp"
	l.position = at
	l.light_color = Color("#ffc78a")
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	l.light_bake_mode = Light3D.BAKE_DISABLED
	add_child(l)

func _lh_r(y: float) -> float:   # (y over the tower's foot)
	return lerpf(LH_R0, LH_R1, clampf(y / (TOWER_H + 3.2), 0.0, 1.0))

static func _ang_d(a: float, b: float) -> float:   # degrees between two angles, wrapped
	return absf(wrapf(a - b, -180.0, 180.0))

func _lighthouse() -> void:
	var c := LIGHT
	var top := c.y + TOWER_H
	var hh := TOWER_H + 3.2
	var g := GALLERY
	# the wall: openings [angle (degrees: 0 east, 90 south, -90 north), half-width (degrees), from y, to y] over its foot
	# (the columns are centred on these angles: a door three columns wide, a window one)
	var opens := [[-90.0, LH_DOOR, 0.0, Kit.DOOR_H], [LH_GDOOR, LH_DOOR, TOWER_H, TOWER_H + Kit.DOOR_H], [0.0, 5.0, 4.6, 6.8],
			[90.0, 5.0, 8.6, 10.8], [90.0, 5.0, 16.6, 18.8], [180.0, 5.0, 12.6, 14.8], [-45.0, 5.0, 19.0, 21.0]]
	var ys := [0.0, 1.0, 5.0, 7.0, 13.0, 15.0, hh]
	for o in opens:
		ys.append_array([o[2], o[3]])
	var yy := 2.5
	while yy < hh:
		ys.append(yy)
		yy += 2.5
	ys.sort()
	var rows: Array[float] = []
	for y in ys:
		if rows.is_empty() or float(y) - rows[-1] > 0.05:
			rows.append(float(y))
	var nr := rows.size() - 1
	var shut := []   # [column][row]: wall there
	for j in LH_COLS:
		var aj := -180.0 + j * 360.0 / LH_COLS
		var col := []
		for i in nr:
			var ym := (rows[i] + rows[i + 1]) * 0.5
			var wall := true
			for o in opens:
				if _ang_d(aj, o[0]) < float(o[1]) and ym > float(o[2]) and ym < float(o[3]):
					wall = false
			col.append(wall)
		shut.append(col)
	var da := TAU / LH_COLS
	for j in LH_COLS:
		var t0 := -PI + (j - 0.5) * da
		var t1 := t0 + da
		var r0 := Vector3(cos(t0), 0, sin(t0))
		var r1 := Vector3(cos(t1), 0, sin(t1))
		var seg0 := -1   # the collider's run of wall up this column
		for i in nr + 1:
			var wall: bool = i < nr and shut[j][i]
			if wall and seg0 < 0:
				seg0 = i
			if seg0 >= 0 and (not wall or rows[i] - rows[seg0] > 4.0):
				_lh_col(c, (t0 + t1) * 0.5, rows[seg0], rows[i])
				seg0 = i if wall else -1
			if i == nr:
				break
			var ya := rows[i]
			var yb := rows[i + 1]
			var ra := _lh_r(ya)
			var rb := _lh_r(yb)
			var ym := (ya + yb) * 0.5
			if shut[j][i]:
				var fin := "stone" if yb <= 1.01 else ("red" if (ym > 5.0 and ym < 7.0) or (ym > 13.0 and ym < 15.0) else "white")
				var tilt := (LH_R0 - LH_R1) / hh
				kit.quad4(fin, [c + r0 * ra + Vector3.UP * ya, c + r1 * ra + Vector3.UP * ya, c + r1 * rb + Vector3.UP * yb, c + r0 * rb + Vector3.UP * yb],
						[(r0 + Vector3.UP * tilt).normalized(), (r1 + Vector3.UP * tilt).normalized(), (r1 + Vector3.UP * tilt).normalized(), (r0 + Vector3.UP * tilt).normalized()])
				kit.quad4("white", [c + r0 * (ra - LH_T) + Vector3.UP * ya, c + r1 * (ra - LH_T) + Vector3.UP * ya, c + r1 * (rb - LH_T) + Vector3.UP * yb, c + r0 * (rb - LH_T) + Vector3.UP * yb],
						[-r0, -r1, -r1, -r0])
				continue
			# an opening: its sides, sill and head where the wall goes on
			var ri := ra - LH_T
			var jl := (j - 1 + LH_COLS) % LH_COLS
			var jr := (j + 1) % LH_COLS
			if shut[jl][i]:
				var tn := Vector3(-sin(t0), 0, cos(t0))
				kit.quad4("white", [c + r0 * ri + Vector3.UP * ya, c + r0 * ra + Vector3.UP * ya, c + r0 * rb + Vector3.UP * yb, c + r0 * (rb - LH_T) + Vector3.UP * yb], [tn, tn, tn, tn])
			if shut[jr][i]:
				var tn := Vector3(sin(t1), 0, -cos(t1))
				kit.quad4("white", [c + r1 * ri + Vector3.UP * ya, c + r1 * ra + Vector3.UP * ya, c + r1 * rb + Vector3.UP * yb, c + r1 * (rb - LH_T) + Vector3.UP * yb], [tn, tn, tn, tn])
			if i > 0 and shut[j][i - 1]:
				kit.quad4("white", [c + r0 * ri + Vector3.UP * ya, c + r1 * ri + Vector3.UP * ya, c + r1 * ra + Vector3.UP * ya, c + r0 * ra + Vector3.UP * ya], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
			if i < nr - 1 and shut[j][i + 1]:
				kit.quad4("white", [c + r0 * (rb - LH_T) + Vector3.UP * yb, c + r1 * (rb - LH_T) + Vector3.UP * yb, c + r1 * rb + Vector3.UP * yb, c + r0 * rb + Vector3.UP * yb], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	var ro := _lh_r(hh)
	var rt := _lh_r(TOWER_H)
	# (Pete, 13 Dec: no stairs) the top floor, at the gallery door's sill, all round the wall but for the hole in its
	# middle the zip comes up through (_ways_up); boards, a brass rim round the hole, a collider a column at a time; the
	# hole's hatch (_lh_hatch) is solid underfoot all the time
	var tf := _lh_r(TOWER_H) - LH_T + 0.05
	kit.solid_box(c + Vector3.UP * (TOWER_H - 0.15), Vector3(LH_HOLE * 2.0, 0.3, LH_HOLE * 2.0), "wood")
	_lh_hatch(c)
	kit.lathe(c + Vector3.UP * TOWER_H, [Vector2(LH_HOLE, -0.3), Vector2(tf, -0.3), Vector2(tf, 0.0), Vector2(LH_HOLE, 0.0), Vector2(LH_HOLE, -0.3)], "wood", LH_COLS)
	kit.lathe(c + Vector3.UP * TOWER_H, [Vector2(LH_HOLE - 0.03, -0.05), Vector2(LH_HOLE - 0.03, 0.05), Vector2(LH_HOLE + 0.14, 0.05), Vector2(LH_HOLE + 0.14, 0.0)], "brass", LH_COLS)
	for j in LH_COLS:
		var tm := -PI + (j + 0.5) * da
		var rad := Vector3(cos(tm), 0, sin(tm))
		var rm := (LH_HOLE + tf) * 0.5
		kit.solid_box(c + rad * rm + Vector3.UP * (TOWER_H - 0.15), Vector3(tf - LH_HOLE, 0.3, rm * da * 1.12), "wood", Basis(rad, Vector3.UP, Vector3(-sin(tm), 0, cos(tm))))
	var r_in := LH_R0 - LH_T
	kit.lathe(c, [Vector2(0.0, -0.2), Vector2(r_in + 0.05, -0.2), Vector2(r_in + 0.05, 0.0), Vector2(0.0, 0.0)], "stone", LH_COLS, true)   # (its floor)
	# the lamp room's floor over the top floor, the cornice round the wall's top
	var fl := TOWER_H + Kit.DOOR_H + 0.2
	kit.lathe(c, [Vector2(0.0, fl), Vector2(_lh_r(fl) - LH_T + 0.05, fl), Vector2(_lh_r(fl) - LH_T + 0.05, fl + 0.3), Vector2(0.0, fl + 0.3)], "white", LH_COLS, true)
	kit.lathe(c, [Vector2(ro, hh - 0.7), Vector2(ro + 0.4, hh - 0.15), Vector2(ro + 0.4, hh + 0.15), Vector2(0.0, hh + 0.15)], "white", LH_COLS, true)
	# the gallery: a deck on corbels round the top, solid in a ring; the threshold through the door onto it
	kit.lathe(c, [Vector2(rt, TOWER_H - 1.7), Vector2(rt + g * 0.55, TOWER_H - 0.85), Vector2(rt + g, TOWER_H - 0.35)], "white", LH_COLS)
	kit.lathe(c, [Vector2(rt + g, TOWER_H - 0.35), Vector2(rt + g, TOWER_H), Vector2(rt - 0.05, TOWER_H)], "metal", LH_COLS)
	for j in LH_COLS:
		var tm := -PI + (j + 0.5) * da
		var rad := Vector3(cos(tm), 0, sin(tm))
		var tan_ := Vector3(-sin(tm), 0, cos(tm))
		kit.solid_box(c + rad * (rt - 0.2 + rt + g) * 0.5 + Vector3.UP * (TOWER_H - 0.15), Vector3(g + 0.2, 0.3, (rt + g) * da * 1.08), "metal", Basis(rad, Vector3.UP, tan_))
	var td := deg_to_rad(LH_GDOOR)
	var trd := Vector3(cos(td), 0, sin(td))
	kit.solid_box(c + trd * (rt - LH_T - 0.4 + rt) * 0.5 + Vector3.UP * (TOWER_H - 0.15), Vector3(LH_T + 0.5, 0.3, 3.2), "stone", Basis(trd, Vector3.UP, Vector3(-trd.z, 0, trd.x)))
	# its rail: white posts and two round rails, solid; open on the west where the zip down to the pier leaves
	var orr := rt + g - 0.08
	var gap := 0.85 / orr
	for j in LH_COLS:
		var t0 := -PI + j * da
		var t1 := t0 + da
		if absf(wrapf((t0 + t1) * 0.5 - PI, -PI, PI)) < gap or absf(wrapf((t0 + t1) * 0.5 - LH_OUT, -PI, PI)) < gap or absf(wrapf((t0 + t1) * 0.5 - LH_ZIP2, -PI, PI)) < gap:
			continue
		var q0 := c + Vector3(cos(t0), 0, sin(t0)) * orr + Vector3.UP * TOWER_H
		var q1 := c + Vector3(cos(t1), 0, sin(t1)) * orr + Vector3.UP * TOWER_H
		for y in [0.55, 1.1]:
			kit.rod(q0 + Vector3.UP * y, q1 + Vector3.UP * y, 0.045, "trim")
		kit.rod(q0, q0 + Vector3.UP * 1.15, 0.055, "trim")
		if absf(wrapf(t1 - PI, -PI, PI)) < gap or absf(wrapf(t1 - LH_OUT, -PI, PI)) < gap or absf(wrapf(t1 - LH_ZIP2, -PI, PI)) < gap:
			kit.rod(q1, q1 + Vector3.UP * 1.15, 0.055, "trim")
		var dq := q1 - q0
		kit.solid_box((q0 + q1) * 0.5 + Vector3.UP * 0.575, Vector3(0.12, 1.15, dq.length() + 0.06), "trim", Basis(Vector3.UP, atan2(dq.x, dq.z)))
	# the lantern: a white base, glass all round with glazing bars (upright and slanting), the lamp's lens inside, a red
	# dome with its vent and a brass ball on top
	var lr := c + Vector3.UP * (hh + 0.15)
	kit.lathe(lr, [Vector2(0.0, 0.0), Vector2(2.7, 0.0), Vector2(2.7, 0.7), Vector2(0.0, 0.7)], "white", 32, true)
	kit.lathe(lr, [Vector2(2.38, 0.7), Vector2(2.38, 2.2)], "glass", 32, true)
	for y in [0.72, 1.45, 2.18]:
		kit.lathe(lr, [Vector2(2.43, y - 0.05), Vector2(2.43, y + 0.05)], "metal", 32)
	for k in 12:
		var a := TAU * k / 12.0
		var b := a + TAU / 12.0
		var p := lr + Vector3(cos(a) * 2.42, 0.7, sin(a) * 2.42)
		kit.rod(p, p + Vector3.UP * 1.5, 0.045, "metal")
		kit.rod(p, lr + Vector3(cos(b) * 2.42, 2.2, sin(b) * 2.42), 0.03, "metal")
	kit.lathe(lr + Vector3.UP * 0.85, [Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.72, 0.3), Vector2(0.76, 0.6), Vector2(0.72, 0.9), Vector2(0.45, 1.2), Vector2(0.0, 1.2)], "lamp", 16)
	kit.lathe(lr + Vector3.UP * 2.2, [Vector2(0.0, 0.0), Vector2(2.8, 0.0), Vector2(2.8, 0.18), Vector2(2.5, 0.45), Vector2(1.95, 0.85), Vector2(1.25, 1.15), Vector2(0.5, 1.32), Vector2(0.0, 1.36)], "red", 32, true)
	kit.lathe(lr + Vector3.UP * 3.45, [Vector2(0.0, 0.0), Vector2(0.36, 0.0), Vector2(0.36, 0.42), Vector2(0.55, 0.5), Vector2(0.55, 0.6), Vector2(0.0, 0.66)], "metal", 12)
	kit.lathe(lr + Vector3.UP * 4.1, [Vector2(0.0, 0.0), Vector2(0.17, 0.04), Vector2(0.27, 0.15), Vector2(0.3, 0.3), Vector2(0.27, 0.45), Vector2(0.17, 0.56), Vector2(0.0, 0.6)], "brass", 12)
	kit.rod(lr + Vector3.UP * 4.65, lr + Vector3.UP * 5.4, 0.04, "metal")
	_beam_at(lr + Vector3.UP * 1.45)
	_lh_lamps(c)
	# (13 Dec) at the foot, clear of the zip's ring in the middle; and up on the top floor, across the hole from the door
	inside_spots.append(Vector3(c.x + 2.4, c.y, c.z + 1.6))
	inside_spots.append(Vector3(c.x + 2.6, top, c.z + 1.4))
	top_spots.append(Vector3(c.x - rt - g * 0.5, top, c.z + 1.5))
	top_spots.append(Vector3(c.x + 1.5, top, c.z + rt + g * 0.5))
	places["the lighthouse's foot"] = Vector3(c.x, c.y, c.z - LH_R0 - 1.6)
	places["the lighthouse gallery"] = Vector3(c.x - rt - g * 0.5, top, c.z)
	perches["the lighthouse gallery"] = Vector3(c.x - rt - g + 0.7, top + 1.7, c.z + 2.5)   # (at the rail, by the zip's gap)

## (13 Dec) the top floor's hatch over the zip's hole: a round wooden lid hinged at its back (away from the gallery
## door), split down the middle for the cable, lifting open as someone rides up through it and dropping shut behind
## them. It is solid underfoot all the time (a rider is moved by the zip, through it), so nobody falls back down the
## shaft onto the zip's foot (which would carry them straight back up): the ways down are the gallery's zips, the rope
## outside, or a jump off the gallery (no fall damage). Look only, the lid; its collider is _lighthouse()'s
var _hatch: Node3D = null
var _hatch_open := 0.0
var _hatch_hold := 0.0
var _hatch_b0 := Basis()   # (its turn when shut)

func _lh_hatch(c: Vector3) -> void:
	var gd := Vector3(cos(deg_to_rad(LH_GDOOR)), 0, sin(deg_to_rad(LH_GDOOR)))
	var side := Vector3(-gd.z, 0, gd.x)
	_hatch = Node3D.new()
	_hatch.name = "LighthouseHatch"
	add_child(_hatch)
	# (x along the hinge, z from the hinge across the lid towards the door: opening turns z up)
	_hatch.transform = Transform3D(Basis(-side, Vector3.UP, gd), c + Vector3.UP * TOWER_H - gd * (LH_HOLE - 0.04))   # (the map's node sits at the origin)
	_hatch_b0 = _hatch.basis
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := LH_HOLE - 0.05
	var cz := LH_HOLE - 0.04
	var gap := 0.035
	var th := 0.09
	for sg in [-1.0, 1.0]:
		var rim: Array[Vector3] = []
		var a0 := asin(gap / r)
		for k in 17:
			var a := lerpf(a0, PI - a0, k / 16.0)
			rim.append(Vector3(sg * sin(a) * r, 0, cz + cos(a) * r))
		for k in range(1, rim.size() - 1):   # top and underside (a half disc: a fan from its first corner)
			_hatch_tri(st, rim[0], rim[k], rim[k + 1], Vector3.UP)
			_hatch_tri(st, rim[0] + Vector3.DOWN * th, rim[k] + Vector3.DOWN * th, rim[k + 1] + Vector3.DOWN * th, Vector3.DOWN)
		for k in rim.size():   # its edge round the arc, and the straight edge along the slot
			var p0: Vector3 = rim[k]
			var p1: Vector3 = rim[(k + 1) % rim.size()]
			var n := Vector3(p0.x + p1.x, 0, p0.z + p1.z - cz * 2.0).normalized() if k < rim.size() - 1 else Vector3(-sg, 0, 0)
			_hatch_tri(st, p0, p1, p1 + Vector3.DOWN * th, n)
			_hatch_tri(st, p0, p1 + Vector3.DOWN * th, p0 + Vector3.DOWN * th, n)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = kit.material("wood")
	_hatch.add_child(mi)
	# two iron straps across it and a ring to lift it by
	for x in [-0.55, 0.55]:
		var strap := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 0.02, r * 2.0 * cos(asin(absf(x) / r)) - 0.1)
		strap.mesh = bm
		strap.position = Vector3(x, 0.01, cz)
		strap.material_override = kit.material("metal")
		_hatch.add_child(strap)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.07
	tm.outer_radius = 0.1
	ring.mesh = tm
	ring.position = Vector3(0.35, 0.015, cz + r - 0.3)
	ring.material_override = kit.material("brass")
	_hatch.add_child(ring)

func _hatch_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:   # (clockwise seen from the front, as the kit's)
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.z, v.y))
		st.add_vertex(v)

## the hatch opens (a quarter second) when anyone riding a zip comes up the shaft, and shuts a moment after they're off
func _hatch_tick(dt: float, fighters: Array) -> void:
	if _hatch == null:
		return
	var up := false
	for f in fighters:
		if is_instance_valid(f) and bool(f.get("zip_ride")):
			var p: Vector3 = (f as Node3D).global_position
			if Vector2(p.x - LIGHT.x, p.z - LIGHT.z).length() < LH_HOLE + 1.4 and p.y > LIGHT.y + TOWER_H - 8.0:
				up = true
				break
	_hatch_hold = 0.7 if up else maxf(0.0, _hatch_hold - dt)
	var want := 1.0 if _hatch_hold > 0.0 else 0.0
	var was := _hatch_open
	_hatch_open = move_toward(_hatch_open, want, dt * (4.0 if want > 0.5 else 2.2))
	if _hatch_open != was:
		var e := _hatch_open * _hatch_open * (3.0 - 2.0 * _hatch_open)
		_hatch.basis = _hatch_b0 * Basis(Vector3.RIGHT, -deg_to_rad(100.0) * e)   # (turning about the hinge, its far edge up)
		if was > 0.0 and _hatch_open <= 0.0:   # (shut: a wooden thump)
			Sfx.play(self, "plank1", _hatch.global_position, -6.0, 0.8, 18.0)

## one run of the tower's wall up a column (the collider under the drawn shell), from y0 to y1 over its foot
func _lh_col(c: Vector3, t: float, y0: float, y1: float) -> void:
	var r := _lh_r((y0 + y1) * 0.5) - LH_T * 0.5
	var rad := Vector3(cos(t), 0, sin(t))
	kit.solid_box(c + rad * r + Vector3.UP * (y0 + y1) * 0.5, Vector3(LH_T + 0.06, y1 - y0, r * TAU / LH_COLS * 1.06), "white", Basis(rad, Vector3.UP, Vector3(-sin(t), 0, cos(t))))
## (phase 5) the lighthouse's beam: two long soft shafts of light either side of the lamp, turning slowly (tick); faint by
## day, look only
var _beam: Node3D = null
var crabs: CoveLife = null
var _bell_t := 2.0
var boats: Array = []
## kind, one shore, the other, where in its crossing it starts
const BOAT_ROUTES := [["rowboat", Vector3(-3.0, 0, -12.0), Vector3(20.5, 0, 10.8), 0.0],   # (its far stop clear of the widened jetty)
		["fishing", Vector3(-19.5, 0, 9.0), Vector3(8.0, 0, 9.0), 0.35]]
const BEAM_SHADER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
varying float along;
void vertex() {
	along = clamp((30.0 - VERTEX.y) / 60.0, 0.0, 1.0);   // 0 at the lamp (the cylinder's narrow top, y 30), 1 at the far end
}
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));   // (soft edges, seen from any side)
	ALBEDO = vec3(1.0, 0.9, 0.65);
	ALPHA = 0.26 * pow(1.0 - along, 2.2) * face * face * smoothstep(0.0, 0.02, along);
}"
func _beam_at(at: Vector3) -> void:
	_beam = Node3D.new()
	_beam.name = "LighthouseBeam"
	add_child(_beam)
	_beam.position = at
	var sh := Shader.new()
	sh.code = BEAM_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	for side in [1.0, -1.0]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.45
		cyl.bottom_radius = 5.0
		cyl.height = 60.0
		cyl.radial_segments = 16
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# (the cylinder stands along y, its narrow end up: laid flat, its narrow end at the lamp, pointing out to `side`)
		mi.rotation = Vector3(0, 0, PI / 2.0 * side)
		mi.position = Vector3(30.0 * side, 0, 0)
		_beam.add_child(mi)
# ---------------------------------------------------------------- every way up

func _ways_up() -> void:
	var lh := LIGHT + Vector3(0, TOWER_H, 0)
	# the cliff lift: up and down the north cliff, beach to clifftop, in its slot (the Mansion's lifts, outdoors)
	var lift_box := AABB(Vector3(5.0, 2.2, -45.6), Vector3(2.0, TOP - 2.2, 2.0))
	lifts.append({"box": lift_box, "nx": 0.0, "nz": -1.0, "rung": -45.55})
	for x in [4.7, 7.3]:
		kit.box(Vector3(x, (2.2 + TOP + 2.6) * 0.5, -43.4), Vector3(0.25, TOP + 2.6 - 2.2, 0.25), "white")
	kit.box(Vector3(6.0, TOP + 2.6, -43.4), Vector3(3.0, 0.3, 0.4), "white")
	# (the second review, 10 Dec: a white goalpost with no car) its car rides up and down with whoever rides it (tick),
	# and a little slate canopy on posts over its top station
	_lift_car = _make_lift_car()
	_lift_car.position = Vector3(6.0, 2.2, -44.2)
	add_child(_lift_car)
	_lift_box = lift_box
	kit.box(Vector3(6.0, TOP + 3.0, -44.9), Vector3(3.6, 0.22, 3.4), "slate", Basis(), false)
	kit.box(Vector3(6.0, TOP + 2.82, -44.9), Vector3(3.3, 0.16, 3.1), "coral", Basis(), false)
	for c in [Vector2(4.5, -46.4), Vector2(7.5, -46.4)]:
		kit.rod(Vector3(c.x, TOP, c.y), Vector3(c.x, TOP + 2.9, c.y), 0.09, "white", false, 8)
	places["the cliff lift"] = Vector3(6.0, 2.2, -43.0)
	# vertical zips: up the cliff from the beach, from the harbour's lane to the middle terrace, from the lower rock to the
	# headland's top; and onto the pub's, the net loft's and three cottages' roofs
	_zip(Vector3(28.0, 0, edge_z(28.0) + 4.5), Vector3(28.0, TOP, edge_z(28.0) - 1.7))   # (up the back of the east cove)
	_zip(Vector3(T2X + 1.2, H1, -4.5), Vector3(T2X - 2.0, H2, -4.5))
	_zip(Vector3(53.2, 6.0, -6.0), Vector3(57.6, 14.0, -6.0))
	for k in ["pub", "loft"]:
		var b: Dictionary = _cottages[k]
		var rz: Vector3 = b.ridge
		var east: float = -34.0 if k == "pub" else -27.0
		_roof_zip(Vector3(east + 0.8, rz.y - 0.3 - 2 * Kit.STOREY, rz.z), rz.y - 0.3, Vector3(east - 1.6, rz.y, rz.z), Vector3(1, 0, 0))
	for k in ["h1b", "m3", "u3"]:
		var b: Dictionary = _cottages[k]
		var rz: Vector3 = b.ridge
		var east: float = rz.x + (3.5 if k == "h1b" else 3.0)
		var eave: float = float(b.roof_y)
		var on := Vector3(rz.x + 0.9, rz.y - 0.9 * tan(deg_to_rad(Kit.ROOF_PITCH)) + 0.05, rz.z + 2.0)
		_roof_zip(Vector3(east + 0.8, eave - Kit.STOREY, rz.z + 2.0), eave, on, Vector3(1, 0, 0))
	# the cross zip: from the lighthouse gallery down to the end of the pier, one way (the fast way back into the fight)
	var from := Vector3(lh.x - TOWER - GALLERY * 0.5, lh.y, lh.z)
	var to := Vector3(PIER_B.x + 2.0, PIER_Y, PIER_B.y - 1.0)
	level.cross_zips.append({"pad": from, "to": to, "sag": 2.0, "kit": true})
	# (Pete, 11 Dec) the long zip: from the gallery's south-west side right across the bay, over the pier, onto the quay's
	# middle bastion by the bandstand (about 90 m, the gallery straight back into the village's fight)
	var zr := _lh_r(TOWER_H) + GALLERY * 0.5
	var from2 := Vector3(LIGHT.x + cos(LH_ZIP2) * zr, lh.y, LIGHT.z + sin(LH_ZIP2) * zr)
	var to2 := Vector3(quay_x(13.5) - 1.6, H1, 13.5)
	level.cross_zips.append({"pad": from2, "to": to2, "sag": 3.0, "kit": true})
	places["the long zip's landing"] = to2
	# (Pete, 13 Dec: "Make it just a zipline inside the lighthouse on cove with no stairs") the zip up the middle of the
	# tower, from its floor up through the top floor's hole, stepping off towards the gallery door: the only way up
	# inside, the bots' too. The rider hangs ziplines.gd's ROOF_OUT (0.6 m) out from the foot along n, so the foot is that
	# far towards the door and the rider in the middle; the pulley's post stands on the top floor beside the hole, off
	# the way to the door
	var gd := Vector3(cos(deg_to_rad(LH_GDOOR)), 0, sin(deg_to_rad(LH_GDOOR)))
	var foot := LIGHT + gd * 0.6
	var post := LIGHT + gd * (LH_HOLE + 0.45) + Vector3(-gd.z, 0, gd.x) * 0.9
	var lz := {"box": AABB(Vector3(foot.x - 0.3, foot.y, foot.z - 0.3), Vector3(0.6, TOWER_H, 0.6)), "n": -gd,
			"over": LIGHT + gd * (LH_HOLE + 1.3) + Vector3.UP * (TOWER_H + 0.02), "edge": Vector3(post.x, LIGHT.y + TOWER_H, post.z)}
	level.roof_zips.append(lz)
	zips.append(lz)
	# (the third review, 11 Dec: whoever held the gallery could only be reached up the one stairwell) a second way up, a
	# rope outside the tower on its north-east side (LH_OUT), through a gap in the gallery's rail: a flank on whoever holds it
	var od := Vector3(cos(LH_OUT), 0, sin(LH_OUT))
	var ofoot := LIGHT + od * (LH_R1 + GALLERY + 0.45)
	ofoot.y = height(ofoot.x, ofoot.z)
	_roof_zip(ofoot, LIGHT.y + TOWER_H, LIGHT + od * (_lh_r(TOWER_H) + GALLERY * 0.45) + Vector3.UP * TOWER_H, od)
	kit.box(Vector3(ofoot.x, ofoot.y + 0.06, ofoot.z), Vector3(1.6, 0.12, 1.6), "stone", Basis(), false)	# launch pads: the beach onto the lower rock, the harbour green up onto the middle terrace; a stack of buoys on the
	# quay that bounces you onto the second harbour cottage's roof
	_pad(Vector3(34.0, height(34.0, -30.0), -30.0), Vector3(49.0, 6.0, -12.0), "the launch pad on the beach")
	_pad(Vector3(-40.5, H1, 27.5), Vector3(-48.0, H2, 24.5), "the launch pad on the green")
	var h1b: Dictionary = _cottages["h1b"]
	var rr: Vector3 = h1b.ridge
	_pad(Vector3(-31.0, H1, 0.0), Vector3(rr.x + 1.0, rr.y - 1.0 * tan(deg_to_rad(Kit.ROOF_PITCH)) + 0.05, rr.z - 1.5), "the buoy stack")

var _lift_car: Node3D = null
var _lift_box := AABB()

## the cliff lift's car: a cream floor, coral corner posts and roof, a rail round three sides (open on the beach's);
## look only (the ride is fighter.gd's)
func _make_lift_car() -> Node3D:
	var car := Node3D.new()
	car.name = "LiftCar"
	var parts := [[Vector3(0, 0.05, 0), Vector3(1.8, 0.12, 1.8), "cream"], [Vector3(0, 2.45, 0), Vector3(2.0, 0.14, 2.0), "coral"],
			[Vector3(0, 2.58, 0), Vector3(1.5, 0.12, 1.5), "coral"], [Vector3(0, 1.0, -0.86), Vector3(1.8, 0.07, 0.07), "brass"],
			[Vector3(-0.86, 1.0, 0), Vector3(0.07, 0.07, 1.8), "brass"], [Vector3(0.86, 1.0, 0), Vector3(0.07, 0.07, 1.8), "brass"]]
	for c in [Vector2(-0.86, -0.86), Vector2(0.86, -0.86), Vector2(-0.86, 0.86), Vector2(0.86, 0.86)]:
		parts.append([Vector3(c.x, 1.25, c.y), Vector3(0.1, 2.4, 0.1), "coral"])
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		mi.mesh = bm
		mi.position = p[0]
		mi.material_override = kit.material(String(p[2]))
		car.add_child(mi)
	return car

## the car follows whoever is riding the lift (or sinks back to the beach)
func _lift_tick(dt: float, fighters: Array) -> void:
	if _lift_car == null:
		return
	var y := -INF
	var c := _lift_box.get_center()
	for f in fighters:
		if is_instance_valid(f) and int(f.get("ride")) >= 0 and Vector2(f.global_position.x - c.x, f.global_position.z - c.z).length() < 1.2:
			y = (f as Node3D).get_global_transform_interpolated().origin.y - 0.1
			break
	var lo := _lift_box.position.y
	_lift_car.position.y = clampf(y, lo, _lift_box.end.y) if y > -INF else maxf(lo, _lift_car.position.y - dt * 10.0)

## a vertical zip up a face: `foot` (x, z; y found) to the landing `top` on the higher ground
func _zip(foot: Vector3, top: Vector3) -> void:
	foot.y = height(foot.x, foot.z) if foot.y == 0.0 else foot.y
	var n := Vector3(foot.x - top.x, 0, foot.z - top.z).normalized()   # out from the face, towards the rider
	var edge := top
	for k in range(1, 120):
		var q := top + n * (k * 0.1)
		if height(q.x, q.z) < top.y - 1.0:
			break
		edge = q
	edge -= n * 0.3
	edge.y = height(edge.x, edge.z)
	var z := {"box": AABB(Vector3(foot.x - 0.3, foot.y, foot.z - 0.3), Vector3(0.6, top.y - foot.y, 0.6)), "n": n,
			"over": top + Vector3.UP * 0.02, "edge": edge}
	level.roof_zips.append(z)
	zips.append(z)
	top_spots.append(top)

## a vertical zip up a building's wall onto its roof: its foot, the wall's top, the landing on the roof, out from the wall
func _roof_zip(foot: Vector3, wall_top: float, on: Vector3, n: Vector3) -> void:
	var z := {"box": AABB(Vector3(foot.x - 0.3, foot.y, foot.z - 0.3), Vector3(0.6, wall_top - foot.y, 0.6)), "n": n,
			"over": on + Vector3.UP * 0.02, "edge": Vector3(foot.x - n.x * 1.1, wall_top + 0.3, foot.z - n.z * 1.1)}
	level.roof_zips.append(z)
	zips.append(z)

func _pad(at: Vector3, land: Vector3, nm: String) -> void:
	var p := JumpPad.new()
	p.land = land
	add_child(p)
	p.global_position = at
	pads.append(p)
	kit.aabbs.append(AABB(at + Vector3(-0.9, 0, -0.9), Vector3(1.8, 0.2, 1.8)))   # (no star or weapon lands on it)
	var out := Vector3(at.x - land.x, 0, at.z - land.z).normalized()
	var a := at + out * 1.8
	_warps.append({"a": [a.x, at.y, a.z], "b": [land.x, land.y, land.z], "t": [at.x, at.z], "c": 3.0})
	places[nm] = at

# ---------------------------------------------------------------- spawns, shops, spots

const SPAWN_SPOTS := [[-26.0, -56.0], [24.0, -60.0], [32.0, -52.0], [66.0, -18.0], [73.5, 1.0], [69.0, 36.0], [-72.0, -14.0],
		[-72.0, 18.0], [-48.5, -40.0], [-51.0, 24.0], [-9.5, 46.6], [-17.0, -33.0]]

func _spawns_and_shops() -> void:
	var mid := Vector2(-2.0, 6.0)   # (facing the bay)
	# (the fourth review, 11 Dec: four spawns were 7–15 m from a shop; all are 24 m or more from every shop now)
	for s in SPAWN_SPOTS:
		var x: float = s[0]
		var z: float = s[1]
		var y := floor_at(x, z, maxf(height_raw(x, z), 2.0) + 3.0)   # (over the harbour wall: its top)
		# (18 Dec: the sign was the wrong way round, so every spawn faced away from the bay, four at the map's edge 1.5–5 m
		# off; forward is (sin yaw, cos yaw), fighter.gd)
		spawns.append({"x": x, "y": y, "z": z, "yaw": atan2(mid.x - x, mid.y - z)})
	# the four shops (§9c): the ice-cream kiosk on the quay, the clifftop café, the beach huts, the fish cellar. (The fourth
	# review, 11 Dec: they stood at the four far ends of the map, so a carrier toured 90–160 m in the open and half the
	# bots' matches had no winner. The café's moved to the top of the cliff lift, on the edge over the beach; the
	# keeper's cottage's came down off the headland's top to the fish cellar on the lower rock, by the jetty's end)
	for s in [[-29.5, 10.5, "the quay"], [0.5, -49.0, "the café"], [9.0, -34.0, "the beach huts"], [48.5, 7.5, "the fish cellar"]]:
		var p := Vector3(s[0], 0, s[1])
		p.y = floor_at(p.x, p.z, height_raw(p.x, p.z) + 1.0)
		shops.append([p, String(s[2])])
		places["shop " + String(s[2])] = p

## the highest piece's top under (x, z) below `below`, or the ground (the rock's top over a cave)
func floor_at(x: float, z: float, below: float) -> float:
	var y := height(x, z)
	if roofed_at(x, z) and height_raw(x, z) < below:
		y = height_raw(x, z)
	for b in kit.flat_tops:
		if x > b.position.x and x < b.end.x and z > b.position.z and z < b.end.z and b.end.y < below and b.end.y > y:
			y = b.end.y
	return y

func _clear(p: Vector3, m: float) -> bool:
	for b in kit.aabbs:
		if b.grow(m).has_point(p + Vector3.UP * 0.9):
			return false
	for s in shops:
		if (s[0] as Vector3).distance_to(p) < 3.0:
			return false
	return true

## open ground every 3 m: dry, gentle, clear of every piece; under a cave's roof it counts as inside
func _find_spots() -> void:
	var x := -HX + 3.0
	while x <= HX - 3.0:
		var z := -HZ + 3.0
		while z <= HZ - 3.0:
			var p := Vector3(x, height(x, z), z)
			if p.y > SEA + 0.3 and absf(height(x + 1.0, z) - height(x - 1.0, z)) + absf(height(x, z + 1.0) - height(x, z - 1.0)) < 1.0 and _clear(p, 0.5):
				if _cut_floor(x, z) < INF and height_raw(x, z) > p.y + 2.5:
					inside_spots.append(p)
				else:
					ground_spots.append(p)
			# (and on the rock over a cave: the clifftop above it)
			if roofed_at(x, z) and roofed_at(x + 1.0, z) and roofed_at(x - 1.0, z) and roofed_at(x, z + 1.0) and roofed_at(x, z - 1.0):
				var q := Vector3(x, height_raw(x, z), z)
				if absf(height_raw(x + 1.0, z) - height_raw(x - 1.0, z)) + absf(height_raw(x, z + 1.0) - height_raw(x, z - 1.0)) < 1.0 and _clear(q, 0.5):
					ground_spots.append(q)
			z += 3.0
		x += 3.0
	# (the inside spots kept clear too: nothing stands in them)
	var keep: Array[Vector3] = []
	for p in inside_spots:
		if _clear(p, 0.2):
			keep.append(p)
	inside_spots = keep
	# (the review, 10 Dec) the open ground's spots favour cover: every spot within 3 m of something to hide behind (a
	# building, a wall, a boat, a rock, the cliff) stays, and only enough of the bare ones to make a third of them, so
	# the stars aren't mostly out on the open meadow, seen from 100 m
	var cells := {}
	for bx in kit.aabbs:
		if bx.size.y < 0.8 or bx.size.x * bx.size.z > 900.0:
			continue
		for i in range(floori(bx.position.x / 4.0) - 1, floori(bx.end.x / 4.0) + 2):
			for j in range(floori(bx.position.z / 4.0) - 1, floori(bx.end.z / 4.0) + 2):
				var key := Vector2i(i, j)
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append(bx)
	var sheltered: Array[Vector3] = []
	var bare: Array[Vector3] = []
	for p in ground_spots:
		var near := false
		for bx in cells.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
			var ab: AABB = bx
			var dx := maxf(0.0, maxf(ab.position.x - p.x, p.x - ab.end.x))
			var dz := maxf(0.0, maxf(ab.position.z - p.z, p.z - ab.end.z))
			if dx * dx + dz * dz < 9.0 and ab.end.y > p.y + 1.0 and ab.position.y < p.y + 1.5:
				near = true
				break
		if not near:
			for d in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
				if height_raw(p.x + d.x, p.z + d.y) > p.y + 2.5:
					near = true
					break
		if near:
			sheltered.append(p)
		else:
			bare.append(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var share := minf(1.0, 0.5 * sheltered.size() / maxf(1.0, bare.size()))
	ground_spots = sheltered.duplicate()
	for p in bare:
		if rng.randf() < share:
			ground_spots.append(p)
	spot_counts = [sheltered.size(), bare.size(), ground_spots.size() - sheltered.size()]
# ---------------------------------------------------------------- what the game asks a map's builder (level/maps.gd)

var slope := 50.0
var climb_help := true

func bounds() -> Dictionary:
	return {"x0": -HX, "x1": HX, "z0": -HZ, "z1": HZ}

func warps() -> Array:
	return _warps

## the bots' navmesh: from wading depth to the lighthouse's gallery
func nav_y() -> Vector2:
	return Vector2(SEA - 1.6, 34.0)   # (down to the cellar and the tunnel; the deep water is carved out, nav_carve)

## the water levels with a navigation mesh of their own after the first (low water): high water (collection_game.gd)
func nav_levels() -> Array:
	return [SEA + TIDE]

## the bots keep out of the deep water at this water level: the sea floor deeper than DEEP, and the caves where it
## pushes you out, in strips of 1 m (and nav-only layers inside the stairs and the rock over the caves)
func nav_carve(src: NavigationMeshSourceGeometryData3D, lv := SEA) -> void:
	var sf: PackedVector3Array = kit.stair_fill()
	if not sf.is_empty():
		src.add_faces(sf, Transform3D())
	if not _lid_fill.is_empty():
		src.add_faces(_lid_fill, Transform3D())
	# (the lighthouse's flights were carved out here till 13 Dec: it has none now, only its zip)
	# the jump pads: paths go round them, and only the pads' own links (warps) cross one (11 Dec: watched live, a bot's
	# way east along the quay crossed the buoy stack, which threw it onto the cottage roof; its way down led back over
	# the pad, and it went up and down there for 27 s with 10 stars)
	for p in pads:
		var c: Vector3 = (p as Node3D).global_position
		var r := 1.0
		src.add_projected_obstruction(PackedVector3Array([Vector3(c.x - r, 0, c.z - r), Vector3(c.x + r, 0, c.z - r), Vector3(c.x + r, 0, c.z + r), Vector3(c.x - r, 0, c.z + r)]), c.y - 0.5, 2.5, false)
	var z := -HZ - 4.0
	while z < HZ + 4.0:
		var x := -HX - 4.0
		var run0 := INF
		while x <= HX + 4.0:
			var deep := false
			if x < HX + 4.0:
				var px := x + 0.5
				var pz := z + 0.5
				var kind := cut_kind(px, pz)
				if kind == "":
					deep = height(px, pz) < lv - DEEP
				elif kind == "cave":
					deep = _cut_floor(px, pz) < lv - CAVE_PUSH
			if deep and run0 == INF:
				run0 = x
			elif not deep and run0 < INF:
				src.add_projected_obstruction(PackedVector3Array([Vector3(run0, 0, z), Vector3(x, 0, z), Vector3(x, 0, z + 1.0), Vector3(run0, 0, z + 1.0)]), -12.0, 12.0 + lv, false)
				run0 = INF
			x += 1.0
		z += 1.0

## Hide & Seek's hiding places (bot_brain _pick_hide_spot): indoors, in the caves and the tunnel (most of the map's floor
## spots are open ground, where nobody hides)
func hiding_spots() -> Array:
	return inside_spots

## the cliff lift, as the layout's ladders are listed for the bots' links (collection_game.gd _bake_nav)
func lift_links() -> Array:
	var out := []
	for l in lifts:
		var b: AABB = l.box
		out.append({"b": [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z], "nx": l.nx, "nz": l.nz})
	return out

## King of the Hill's stand: the bandstand on the harbour green
func crown_home(space: PhysicsDirectSpaceState3D) -> Vector3:
	var c := BANDSTAND + Vector3(0, 0.6, 0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 1.5, c + Vector3.DOWN * 2.0, 1))
	return hit.position if not hit.is_empty() else c

## (Pete, 18 Dec, the review's M7) its landmark on the minimap (ui/minimap.gd): the lighthouse
func minimap_marks() -> Array:
	return [[LIGHT, "lighthouse"]]

## Hide & Seek's pen: the bandstand
func pen_at() -> Array:
	return [BANDSTAND + Vector3(0, 0.6, 0), PI * 0.5]

func tick(dt: float, fighters: Array, game: Node) -> void:
	if crabs:
		crabs.tick(dt, fighters)
	_tide(dt, game)
	_deep_water(dt, fighters)
	_splash_tick(dt, fighters)
	_lift_tick(dt, fighters)
	_hatch_tick(dt, fighters)
	_star_check -= dt
	if _star_check <= 0.0:
		_star_check = 1.0
		_float_stars(game)

## the water's height at t seconds into the cycle: low, rising (eased), high, falling
static func tide_at(t: float) -> float:
	t = fmod(t, T_LOW + T_RISE + T_HIGH + T_FALL)
	if t < T_LOW:
		return SEA
	if t < T_LOW + T_RISE:
		return SEA + TIDE * smoothstep(0.0, 1.0, (t - T_LOW) / T_RISE)
	if t < T_LOW + T_RISE + T_HIGH:
		return SEA + TIDE
	return SEA + TIDE * (1.0 - smoothstep(0.0, 1.0, (t - T_LOW - T_RISE - T_HIGH) / T_FALL))

func _tide(dt: float, game: Node) -> void:
	tide_t += dt
	level_y = tide_at(tide_t)
	water.position.y = level_y
	# the looks: the sea's clock and height; the sand wet up to the highest the water's been lately, drying as it
	# goes out (about a metre in a minute and a half)
	_now += dt
	_wet_to = maxf(level_y, _wet_to - dt * 0.011)
	_dinghy_tick()
	if _sea_mat:
		_sea_mat.set_shader_parameter("now", _now)
		_sea_mat.set_shader_parameter("water_y", level_y)
	if _ground_mat:
		_ground_mat.set_shader_parameter("tide_y", level_y)
		_ground_mat.set_shader_parameter("wet_to", _wet_to)
	if reef:
		reef.update(level_y, _now)
	if _beam != null:
		_beam.rotation.y = fmod(_now * 0.45, TAU)
	# (phase 6) the bell buoy rings as it rocks: two strokes of its clapper every few seconds, heard across the bay
	_bell_t -= dt
	if _bell_t <= 0.0 and reef != null and reef.bell != null:
		_bell_t = randf_range(5.0, 9.0)
		Sfx.play(self, "bell_buoy", reef.bell.global_position + Vector3.UP * 1.6, 0.0, randf_range(0.97, 1.03), 140.0)
	# (phase 5) the two boats (boats/boat.gd), put in once the bots' map is baked (a moving floor baked in where it
	# started would leave a ghost of it on their map): the rowing boat across from the beach to the pier's end, the
	# fishing boat across the bay from the quay to the pier's end; they ride the tide
	if boats.is_empty() and String(game.get("state")) != "loading":
		for k in BOAT_ROUTES.size():
			var r: Array = BOAT_ROUTES[k]
			var bt: AnimatableBody3D = _boats_made[k] if k < _boats_made.size() else Boat.make(r[0])   # (made while loading: no hitch here)
			add_child(bt)
			bt.set_route(r[1], r[2])
			bt.phase = float(r[3])
			bt.water_y = level_y
			boats.append(bt)
	for bt in boats:
		bt.water_y = level_y
	for p in _surf:
		(p as Node3D).position = Vector3((p as Node3D).position.x, level_y + 0.3, _shore_z((p as Node3D).position.x, level_y))
	var cyc := fmod(tide_t, T_LOW + T_RISE + T_HIGH + T_FALL)
	var st := "low" if cyc < T_LOW else ("rising" if cyc < T_LOW + T_RISE else ("high" if cyc < T_LOW + T_RISE + T_HIGH else "falling"))
	if st != tide_state:
		tide_state = st
		if st == "rising" or st == "falling":
			# the tell: the foghorn from the lighthouse, heard all over the bay, and a short line on the screen
			Sfx.play(self, "foghorn", LIGHT + Vector3(0, TOWER_H + 3.0, 0), 4.0, 1.0, 400.0)
			if game and game.has_signal("center_msg"):
				if st == "rising":
					game.center_msg.emit("THE TIDE'S COMING IN", "The caves and the wreck flood in %d s" % int(T_RISE), 2.0)
				else:
					game.center_msg.emit("THE TIDE'S GOING OUT", "The caves and the wreck open in %d s" % int(T_FALL), 2.0)
	# the bots' map: the high-water one from half way up (they leave the caves and the hold as the water comes in)
	var high := level_y > SEA + TIDE * 0.5
	if high != _nav_high and game and game.has_method("nav_tide"):
		_nav_high = high
		game.nav_tide(1 if high else 0)

## out of your depth (§9c): the sea holds you up at its surface and you paddle about slowly yourself (fighter.gd
## afloat; Pete, 12 Dec: the sea had carried you, steering gone, and could pin you against the side of the steps it
## was taking you to); let go and it drifts you to the nearest way out. In a flooding cave it pushes you back out of the
## mouth; over your knees it slows you (fighter.gd: 0.8 x)
func _deep_water(dt: float, fighters: Array) -> void:
	for f in fighters:
		if not f.alive:
			f.afloat = false
			continue
		var p: Vector3 = f.global_position
		var kind := cut_kind(p.x, p.z)
		f.afloat = false
		f.sea_pull = Vector3.ZERO
		if kind == "dry":
			f.wading = false
			continue
		var depth := level_y - p.y
		f.wading = depth > 0.35
		f.wade_below = level_y
		if kind == "cave" and height_raw(p.x, p.z) > p.y + 2.5:
			if depth > CAVE_PUSH:
				var to := _cave_way_out(p) - Vector2(p.x, p.z)
				var step := to.normalized() * minf(PUSH * dt, to.length())
				f.global_position = Vector3(p.x + step.x, p.y, p.z + step.y)
				pushes += 1
			continue
		# afloat: the sea under you is deeper than DEEP and you're down at its surface (not on a boat, the pier or a
		# kick up out of it)
		if level_y - height(p.x, p.z) < DEEP or depth < DEEP - 0.25:
			continue
		f.afloat = true
		f.float_y = level_y - DEEP
		var e: Array = _exit_near(p)
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var q := _exit_point(e)
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(0.01, ab.length_squared()), -1.0, 1.0)
		var off := (Vector2(p.x, p.z) - (Vector2(a.x, a.z) + ab * t)).length()
		var aim := Vector2(q.x, q.z)
		if e[2] and off > 0.7:
			# steps or a slipway: come round to its foot first (its sides are solid); once there you walk up it
			aim = Vector2(a.x, a.z) - ab.normalized() * 1.2
		var to2 := aim - Vector2(p.x, p.z)
		if to2.length() < 0.4:
			# there, and still out of your depth (a gully runs lower than the beach beside it): on up to the dry end
			to2 = Vector2(b.x - p.x, b.z - p.z)
		# (a pull, not a move: the body's own physics takes it, so it slides along a wall instead of sticking to it)
		f.sea_pull = Vector3(to2.x, 0.0, to2.y).normalized() * 3.0
		floats += 1

## the way out of the sea nearest p: [under the water, up on dry ground, steps (solid sides)]
func _exit_near(p: Vector3) -> Array:
	var best: Array = exits[0]
	var bd := INF
	for e in exits:
		var q := _exit_point(e)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < bd:
			bd = d
			best = e
	return best

## where along a way out the water is about waist deep now
func _exit_point(e: Array) -> Vector3:
	var a: Vector3 = e[0]
	var b: Vector3 = e[1]
	return a.lerp(b, clampf((level_y - 0.6 - a.y) / maxf(0.01, b.y - a.y), 0.0, 1.0))

## where the sea carries you from p (the checks)
func exit_at(p: Vector3) -> Vector3:
	return _exit_point(_exit_near(p))

## the way the water carries you out of the caves: along the passage to the nearer cave, then down it to its mouth;
## up the tunnel's slope past its sill (it stays dry)
func _cave_way_out(p: Vector3) -> Vector2:
	if p.x < -7.0:
		return Vector2(-12.5, p.z)
	if p.z < -52.0 and p.z > -56.0 and p.x > -1.0 and p.x < 13.0:
		return Vector2(-4.0 if p.x < 6.0 else 16.0, -53.5)
	return Vector2(-4.0 if p.x < 6.0 else 16.0, -40.0)

## stars under the rising water float away: one in a flooded cave or the wreck's hold moves to a dry spot
func _float_stars(game: Node) -> void:
	if game == null or level_y < SEA + 0.4 or not game.has_method("_star_spot"):
		return
	var all: Array = []
	for k in ["stars", "drops", "bonus"]:
		if k in game:
			all.append_array(game.get(k))
	for s in all:
		if not is_instance_valid(s) or not s.active:
			continue
		var p: Vector3 = s.global_position
		if level_y - p.y < 0.6 or cut_kind(p.x, p.z) == "dry":
			continue
		for k in 8:
			var q: Variant = game._star_spot(s)
			if q != null and (q as Vector3).y > SEA + TIDE + 0.3:
				s.move_to(q)
				floated_stars += 1
				break

func reset_match() -> void:
	tide_t = 0.0
	level_y = SEA
	tide_state = "low"
	_wet_to = SEA
	if water:
		water.position.y = SEA

func hit(col: Object, dmg: float, dir: Vector3, game: Node) -> bool:
	return false

func blast(at: Vector3, radius: float, game: Node) -> void:
	pass

## what a shot hit is made of, for its puff and its hole
func surface(n: Node, normal: Vector3) -> String:
	if n.name.begins_with("GroundCollider"):
		return "dirt" if normal.y > 0.72 else "stone"
	if n.has_meta("finish"):
		var f := String(n.get_meta("finish"))
		return "wood" if f.begins_with("wood") else ("dirt" if f == "sand" else "stone")
	return ""

## (the review, 10 Dec) where gulls sit (wildlife.gd, as the Valley's roof birds: they fly off when you come close): on
## the quay's lamps and on chimney pots round the village
func gull_perches() -> Array:
	var out: Array = []
	for z in [-24.0, -1.0, 26.0]:
		out.append(Vector3(QX - 1.1 + 0.55, H1 + 3.6, z))
	for k in range(1, kit.chimneys.size(), 6):
		if out.size() < 8:
			out.append(kit.chimneys[k])
	return out

## (phase 6) the gulls' flocks over the cove (level/wildlife.gd, its gulls): wide slow circles over the bay, a few
## over the harbour and round the lighthouse, gliding more than flapping
func gull_flocks() -> Array:
	return [{"c": Vector3(6, 17, 14), "r": 26.0, "w": 0.13, "drift": 10.0, "n": 6},
			{"c": Vector3(-24, 13, 30), "r": 12.0, "w": -0.2, "drift": 5.0, "n": 4},
			{"c": Vector3(60, 34, 40), "r": 10.0, "w": 0.24, "drift": 3.0, "n": 4}]
## a footstep's kind on the open ground (audio/surfaces.gd): sand by the sea, stone on the quay and lanes, grass on top
func step_at(p: Vector3) -> String:
	if p.y < SEA + 3.0 and (p.z > edge_z(p.x) + 3.0 or p.x > 30.0) and not (p.x < quay_x(p.z) + 0.5 and p.z > -36.0):
		return "sand"
	if p.x < quay_x(p.z) + 0.5 and absf(p.y - H1) < 0.3:
		return "stone"
	return "grass"

func escape_for(f: Node) -> Vector3:
	return Vector3.INF

## the start screen's backdrop: slow camera moves round the cove
func backdrop_shots() -> Array:
	return [
		[Vector3(18, 26, 70), Vector3(0, 26, 70), Vector3(-40, 6, 0), Vector3(-40, 8, -6), 12.0],
		[Vector3(-12, height(-12, -30) + 1.9, -30), Vector3(8, height(8, -32) + 2.1, -32), Vector3(62, 24, 44), Vector3(62, 26, 40), 11.0],
		[Vector3(-10, 42, -82), Vector3(14, 42, -80), Vector3(0, 0, 18), Vector3(4, 0, 20), 11.0],
		[Vector3(55, 32, 38), Vector3(55, 32, 32), Vector3(-40, 8, 0), Vector3(-40, 8, -10), 10.0],
	]

## the minimap's picture: the sea, the land, and every piece's footprint, px_per_m to a metre
## (15 Dec: drawn smooth, ui/minimap_plan.gd; the pieces are minimap_blocks())
func minimap_image(px_per_m: int) -> Image:
	return MinimapPlan.ground(-HX, -HZ, int(HX * 2.0), int(HZ * 2.0), px_per_m, height_raw, SEA,
			Color(0.3, 0.36, 0.28, 0.55), Color(0.42, 0.46, 0.36, 0.7), TOP)

## the minimap's solid pieces: every footprint over a metre square and a metre tall, above the sea
func minimap_blocks() -> Array:
	var out: Array = []
	for b in kit.aabbs:
		if b.end.y - b.position.y > 1.0 and b.size.x * b.size.z > 1.0 and b.end.y > SEA:
			out.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	return out

# ---------------------------------------------------------------- the checks (phase 2: measured)

## which part of the cove p is in (the bots' match: time in each)
func area_of(p: Vector3) -> String:
	if absf(p.x - LIGHT.x) < TOWER + GALLERY + 0.5 and absf(p.z - LIGHT.z) < TOWER + GALLERY + 0.5 and p.y > LIGHT.y - 0.5:
		return "lighthouse"
	if _cut_floor(p.x, p.z) < INF and height_raw(p.x, p.z) > p.y + 2.5:
		return "caves and tunnel"
	if p.y < level_y - 0.2 and cut_kind(p.x, p.z) != "dry":
		return "in the water"
	if absf(p.x - WRECK.x) < 4.5 and absf(p.z - WRECK.z) < 8.0:
		return "wreck"
	if p.z < edge_z(p.x) + 0.5 and p.y > TOP - 1.0:
		return "clifftop"
	if p.x > 40.0:
		return "headland"
	if p.x > -10.0 and p.z > 8.0 and p.y > 1.0:
		return "pier"
	if p.z > 12.0 and p.x < -10.0 and p.y < 5.0:
		return "harbour"
	if p.x < quay_x(p.z) + 1.0:
		return "village"
	if p.z < -14.0:
		return "beach"
	return "elsewhere"

## (the checks) walk times from the bandstand, the spots the bots can reach, and what each perch sees
func routes(map: RID) -> PackedStringArray:
	var out := PackedStringArray()
	var all: Array[Vector3] = []
	all.append_array(ground_spots)
	all.append_array(inside_spots)
	all.append_array(top_spots)
	var covered := 0
	var off: Array = []
	for s in all:
		if NavigationServer3D.map_get_closest_point(map, s).distance_to(s) < 1.0:
			covered += 1
		elif off.size() < 12:
			off.append(Vector3i(s.round()))
	out.append("spots on the navigation mesh: %d of %d (ground %d, inside %d, tops %d); off it: %s" % [covered, all.size(), ground_spots.size(), inside_spots.size(), top_spots.size(), str(off)])
	out.append("open ground spots: %d by cover, %d bare of which %d kept" % spot_counts)
	# and reached: a path from the bandstand that ends at the spot, not at the nearest point of a cut-off bit
	var cut_off: Array = []
	var n_cut := 0
	var from := NavigationServer3D.map_get_closest_point(map, BANDSTAND + Vector3(0, 0.7, 0))
	var rq := NavigationPathQueryParameters3D.new()
	rq.map = map
	rq.start_position = from
	rq.path_search_max_polygons = 0   # (as the bots search: no cap; map_get_path stops at 4096 polygons)
	var rr := NavigationPathQueryResult3D.new()
	for s in all:
		rq.target_position = s
		NavigationServer3D.query_path(rq, rr)
		var path := rr.path
		if path.is_empty() or path[path.size() - 1].distance_to(s) > 1.5:
			n_cut += 1
			if cut_off.size() < 24:
				cut_off.append(Vector3i(s.round()))
			if n_cut == 1:   # (the first: where its path stops, and the nearest point of the map to it)
				out.append("  first cut-off spot %s: its path ends at %s; the map's nearest point to it %s" % [str(s), str(path[path.size() - 1]) if not path.is_empty() else "-", str(NavigationServer3D.map_get_closest_point(map, s))])
	out.append("spots reached from the bandstand: %d of %d; not: %s" % [all.size() - n_cut, all.size(), str(cut_off)])
	# every zip: from its foot (on the map), does a path reach where it lets you off
	var zbad: Array = []
	for z in zips:
		var bx: AABB = z.box
		var foot := NavigationServer3D.map_get_closest_point(map, bx.position + Vector3(bx.size.x * 0.5, 0.3, bx.size.z * 0.5))
		rq.start_position = foot
		rq.target_position = z.over
		NavigationServer3D.query_path(rq, rr)
		if rr.path.is_empty() or rr.path[rr.path.size() - 1].distance_to(z.over) > 1.5:
			zbad.append("%s -> %s (ends %s)" % [str(Vector3i(foot.round())), str(Vector3i((z.over as Vector3).round())), str(Vector3i(rr.path[rr.path.size() - 1].round())) if not rr.path.is_empty() else "-"])
	rq.start_position = from
	out.append("zips whose top a path from their foot doesn't reach: %d of %d %s" % [zbad.size(), zips.size(), str(zbad)])
	out.append("pieces %d, triangles %d (ground %d chunks), zips %d, lifts %d, pads %d, bot short cuts %d" % [kit.pieces, tris + kit.tris, chunks, zips.size(), lifts.size(), pads.size(), _warps.size()])
	var hub := ["the bandstand", BANDSTAND + Vector3(0, 0.7, 0)]
	for k in places:
		if k == "the bandstand":
			continue
		out.append(_route(map, hub, [k, (places[k] as Vector3) + Vector3(0, 0.5, 0)]))
	# up the lighthouse from the foot of its well: every step of the path, and what carries it (the mesh or a link: the rope)
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = LIGHT + Vector3(1.0, 0.2, 1.0)
	q.target_position = (places["the lighthouse gallery"] as Vector3) + Vector3(0, 0.5, 0)
	q.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES | NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_OWNERS
	var r := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, r)
	var steps := PackedStringArray()
	var worst := 0.0
	for i in r.path.size():
		var o: Object = instance_from_id(r.path_owner_ids[i]) if i < r.path_owner_ids.size() else null
		steps.append("%s %s %s" % [str(Vector3i((r.path[i] * 10.0).round())), "link" if i < r.path_types.size() and r.path_types[i] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK else "mesh", (o as Node).name if o is Node else "-"])
		if i > 0:
			worst = maxf(worst, r.path[i].y - r.path[i - 1].y)
	out.append("up the lighthouse (x10): biggest rise in one step %.1f m: %s" % [worst, ", ".join(steps)])
	return out

## what each perch sees: of the open ground's spots, how many it has a clear line to (within 90 m)
func sight(space: PhysicsDirectSpaceState3D) -> PackedStringArray:
	var out := PackedStringArray()
	for k in perches:
		var eye: Vector3 = perches[k]
		var seen := 0
		var near := 0
		for s in ground_spots:
			var t := s + Vector3.UP * 1.2
			if eye.distance_to(t) > 90.0:
				continue
			near += 1
			var q := PhysicsRayQueryParameters3D.create(eye, t, 1)
			if space.intersect_ray(q).is_empty():
				seen += 1
		out.append("%s sees %d of the %d open-ground spots within 90 m (%d%%)" % [k, seen, near, roundi(100.0 * seen / maxf(1.0, near))])
	return out

func _route(map: RID, a: Array, b: Array) -> String:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = NavigationServer3D.map_get_closest_point(map, a[1])
	q.target_position = NavigationServer3D.map_get_closest_point(map, b[1])
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	var path := res.path
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	var reached := path.size() > 0 and path[path.size() - 1].distance_to(q.target_position) < 1.5 and q.target_position.distance_to(b[1]) < 2.0
	return "%s -> %s: %.0f m walked, %.1f s at run speed%s" % [a[0], b[0], length, length / RUN, "" if reached else
			" (NO PATH: nearest mesh %s, the path ends at %s)" % [str(Vector3i(q.target_position.round())), str(Vector3i(path[path.size() - 1].round())) if path.size() > 0 else "-"]]
