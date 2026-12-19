extends Node3D
## Toybox, the fourth map (DESIGN.md §9d, docs/collection/plan_toybox.md): a child's bedroom 30 times life size, you a
## toy figure 7.5 cm tall. Phase 1, the grey box: the room, every piece of furniture and big toy as plain blocks, every
## way up, the spawns, shops, star spots, the crown's stand and what the bots' map needs. Phase 2, the rides: two
## trains round the room, the truck on its road, the biplane on its string (toys/). Phase 3, the toys that harm: the
## truck's front, the wind-up robot on its line west of the rug, three jack-in-the-boxes at pinch points and the giant
## marbles down their lane on the north floor; bots keep clear of each (escape_for). Phase 4, the art of the room and
## the furniture (level/toybox_look.gd): floorboards, wallpaper, the rug, the castle's bricks, the bedding, the books,
## the window, the door, the light. The toys and the hidden places are still plain blocks (phase 5).
## North is the window wall (-z). The floor is y 0; the rug's top 0.3. Built with the Cove's kit (level/cove_kit.gd:
## boxes, stairs, walls with openings, one merged mesh per finish), drawn in finishes of its own (toybox_look.gd
## finish(): the kit's finish names, with what each means here).
## What the game asks of a map's builder is listed at the top of level/maps.gd.

const Kit := preload("res://level/cove_kit.gd")
const JumpPad := preload("res://jump_pad/jump_pad.gd")
const MinimapPlan := preload("res://ui/minimap_plan.gd")
const ToyTrack := preload("res://toys/toy_track.gd")
const Train := preload("res://toys/train.gd")
const Truck := preload("res://toys/truck.gd")
const Biplane := preload("res://toys/biplane.gd")
const ToyKnock := preload("res://toys/toy_knock.gd")
const Robot := preload("res://toys/robot.gd")
const JackBox := preload("res://toys/jack_box.gd")
const Marbles := preload("res://toys/marbles.gd")
const Look := preload("res://level/toybox_look.gd")
const Toys := preload("res://level/toybox_toys.gd")
const Life := preload("res://level/toybox_life.gd")
const ToyParts := preload("res://toys/toy_parts.gd")

const HX := 75.0             # the room: x -75..75
const HZ := 65.0             # z -65..65
const CEIL := 72.0           # the ceiling (out of reach)
const TUN := 3.2             # the mouse tunnel inside the west and south walls: its width
const TUN_H := 3.4           # and its height
const RUG := Vector3(2.0, 0.0, 6.0)
const RUG_R := 25.0
const RUG_H := 0.3           # (under the 0.55 m step: run straight onto it)
const DOOR := 3.0            # a way through for people (2.6 m or more: Pete, 13 Dec)
const DOOR_H := 3.3
const KEEP_TOP := Vector3(-1.4, 15.0, 9.4)   # the crown's stand, on the castle's keep
const HOLE := 4.5            # the least width of a hole you are meant to fall through (see the keep's trapdoor)
const SLIDE := 56.0          # degrees: a slide (steeper than `slope`, so nobody walks up it)
# the rides (phase 2)
const TRACK_N := -43.6       # the train's loop, on the floor: its north run (z): through the den, the fort's south rooms, under the chair, into the desk's leg room
const TRACK_S := 34.0        # its south run, along the rug's edge
const TRACK_W := -62.0       # its west run (x), up the middle of the den
const TRACK_E := 61.0        # its east run: out between the desk's legs, then stepping in to
const TRACK_E2 := 58.0       # here, clear of the bookcase's stair
## where the engine stops, in the order the plan names them
const STATIONS := [["Under-Bed", -62.0, -32.0], ["Fort", -19.0, TRACK_N], ["Desk", 61.0, -30.0], ["Castle Halt", -8.0, TRACK_S]]
const BLOCKS := [[-23.5, -17.5, 3.0, -20.0, -14.0, "tile"], [-22.5, -19.5, 6.0, 27.0, 30.0, "leaf"], [22.0, 26.0, 4.0, -40.0, -36.0, "bloom2"],
		[30.0, 34.0, 3.0, 38.0, 44.0, "blue"], [28.9, 31.2, 1.2, 9.0, 17.0, "slate_dark"], [-4.0, 2.0, 2.4, 38.0, 41.0, "leaf"],
		[14.0, 17.0, 5.0, -34.0, -31.0, "slate_dark"], [-52.0, -46.0, 3.0, 14.0, 20.0, "blue"], [46.0, 49.0, 4.0, 38.0, 44.0, "tile"]]   # x0, x1, height, z0, z1, finish
const PENCILS := [[-18.0, -6.0, 0.5, -30.0, -29.0], [64.0, 65.0, 0.5, -10.0, 4.0]]
const ROAD := [33.0, 52.0, -3.0, 29.0]   # the truck's road, east of the rug inside the train's loop: x0, x1, z0, z1
const CHARGER := Vector3(33.0, 0.0, 13.0)
const HOOK := Vector3(0.0, CEIL, 0.0)    # the ceiling hook the biplane's string hangs from
## the biplane's loop: the middle of its lower wing's top. Four points in a line make a dead level, dead straight run
## between the middle two: one along the wall shelf (42 m), one along the front of the wardrobe's top (48 m), its wing
## tip half a metre off each (you run across the gap)
const SKY := [[-64.0, 42.0, -50.0], [-64.0, 42.0, -44.0], [-64.0, 42.0, -19.5], [-64.0, 42.0, -12.0], [-54.0, 45.0, 6.0], [-28.0, 49.0, 32.0],
		[2.0, 48.0, 44.0], [12.0, 48.0, 44.0], [40.0, 48.0, 44.0], [50.0, 48.0, 44.0], [61.0, 45.0, 26.0], [63.0, 40.0, -4.0],
		[56.0, 37.0, -32.0], [34.0, 36.5, -50.0], [0.0, 38.0, -55.0], [-44.0, 41.0, -58.0], [-60.0, 41.8, -57.0]]
# the toys that harm (phase 3)
const ROBOT_LINE := [Vector3(-29.0, 0.0, -17.0), Vector3(-29.0, 0.0, 27.0)]   # west of the rug, the bed's foot to the door end; clear of the train's loop
const LANE_Z := -24.0        # the marbles' lane: along the north floor from the marble run's north face (the chute down it)
const LANE_X := [38.5, -38.9]   # west to the sock at the bed's side (a marble's middle stops its own radius short of it)
const SOCK_X := -40.0
const LANE_W := 3.0
const CHUTE_TOP := Vector3(49.0, 30.0, LANE_Z)
## the jack-in-the-boxes: what it guards, its middle (x, z), the way it faces (x, z), the glove's reach, where its lid
## throws you (x, y, z) and how far over that you go, and the side bots leave its mat by (0: the nearer)
const JACKS := [["the den's foot", -53.0, 0.5, -1.0, 0.0, 5.0, [-53.0, 15.0, -7.5], 2.0, 0.0],
		["the wardrobe's door", 18.3, 47.2, 1.0, 0.0, 5.0, [18.3, 48.0, 51.8], 3.0, -1.0],
		["the bookcase's balloons", 63.5, 39.5, 0.0, 1.0, 4.2, [69.8, 10.0, 45.8], 3.0, 0.0]]   # (north of the balloons, facing
		# south across the way to them from the room: its mat stops just short of the balloons, which would lift you out
		# of the punch, and its lid's throw goes over the bookcase's second flight onto the first shelf)
const RIDE_STATES := ["item", "explore", "roof", "listen", "refill"]   # what a bot may be doing when it takes a train
const RIDE_CHANCE := 0.7     # how often it does, a train waiting close by and going its way (its next station nearer
							 # where the bot is going than the bot is now; a bot looking round takes any)
const RIDE_NEARER := 10.0    # it stays on past its station when the one after is this much nearer still

var level: Node3D
var kit                       # cove_kit.gd: everything in the room
var shell                     # cove_kit.gd: the room itself (floor, walls, ceiling, the tunnel): casts no shadow
var dress                     # cove_kit.gd: what is only looked at (toybox_look.gd dress()): nothing solid
var far                       # cove_kit.gd: outside the window
var toyk                      # cove_kit.gd: what the toys and the hidden places are dressed in (toybox_toys.gd): nothing solid
var life: Node3D              # toybox_life.gd: what moves and does no harm, and the room's sounds (phase 6)
var studs: Array = []         # the castle's tops, for the studs on its bricks: [x0, x1, z0, z1, y, hole]
var spawns: Array = []
var shops: Array = []
var ground_spots: Array[Vector3] = []
var inside_spots: Array[Vector3] = []
var top_spots: Array[Vector3] = []
var zips: Array = []          # the vertical zips: {box, n, over, edge} (level.roof_zips too)
var pads: Array = []          # the launch pads
var _warps: Array = []        # one-way bot links: {a, b, t, c}
var _ladders: Array = []      # the white ladders, as the layout lists them (lift_links)
var _twins: Array = []        # spots where a star always comes as two (the wardrobe's top, the wall shelf)
var _decks: Array = []        # where people stand: [x0, x1, z0, z1, y, kind, name]
var places := {}              # name -> where you stand at it (the checks' routes)
var perches := {}             # name -> where a sniper stands (the checks' sight lines)
var slope := 50.0
var climb_help := true
var clear_links := true       # (collection_game.gd) no bot links through a shelf or a floor
var track                     # toy_track.gd: the train's loop
var road                      # the truck's
var sky                       # the biplane's
var trains: Array = []        # toys/train.gd: two, half a lap apart
var truck: Node3D
var plane: Node3D
var station_names: Array = [] # in the order the track's stops are in
var bot_asks := 0             # (the checks) times a bot was near enough a waiting train to think about it,
var bot_rides := 0            # trains the bots have boarded, and the seconds they've spent aboard
var bot_ride_secs := 0.0
var bot_passed := [0, 0, 0]   # and why it let one go: the next station no nearer its goal, it chose not to, a wall between
var _rides_in := false        # they go into the map once the bots' map is baked
var knocks: Node              # toys/toy_knock.gd: the harm and the throw every toy here deals
var robot: Node3D
var marbles: Node3D
var jacks: Array = []         # toys/jack_box.gd, in JACKS' order
var dangers: Array = []       # every toy that harms (the truck among them): each answers danger_for(a bot)
var bot_dodges := 0           # (the checks) times a bot was sent out of a toy's way
var _riding := {}             # a bot's id -> {train, from, off, wagon, on}
var _asked := {}              # a bot's id -> the train's stop it last made its mind up about

func build(lv: Node3D) -> void:
	level = lv
	name = "Toybox"
	var sh := Node3D.new()
	sh.name = "Room"
	add_child(sh)
	shell = Kit.new(sh)
	kit = Kit.new(self)
	var dn := Node3D.new()
	dn.name = "Dressing"
	add_child(dn)
	dress = Kit.new(dn)
	var fn := Node3D.new()
	fn.name = "Outside"
	add_child(fn)
	far = Kit.new(fn)
	var tn := Node3D.new()
	tn.name = "ToyDressing"
	add_child(tn)
	toyk = Kit.new(tn)
	Look.finish(toyk, "toys")
	ToyParts.paint = Look.make(Look.TOY, Color.WHITE, {"rough": 0.36})   # the rides and the toys that harm: glossy paint, and the sun through the window on them
	Look.finish(shell, "shell")
	Look.finish(kit, "kit", RUG)
	Look.finish(dress, "dress")
	Look.finish(far, "far")
	_room()
	_castle()
	await lv.breathe("room, castle")
	_bed()
	_box_fort()
	_windowsill()
	await lv.breathe("bed, fort, windowsill")
	_chair_and_desk()
	_marble_run()
	_bookcase()
	await lv.breathe("desk, marble run, bookcase")
	_wardrobe()
	_dollhouse()
	_chest_and_horse()
	_floor_things()
	await lv.breathe("wardrobe, dollhouse, chest")
	_rides()
	_dangers()
	await lv.breathe("rides, dangers")
	Look.dress(self)
	await lv.breathe("dressing")
	Toys.dress(self)
	await lv.breathe("toys")
	life = Life.new()
	life.build(self)
	add_child(life)
	await lv.breathe("life")
	shell.commit()
	kit.commit()
	dress.commit()
	far.commit()
	toyk.commit()
	Look.surfaces(kit)
	Look.surfaces(shell)   # (the windowsill and the skirting: painted wood, where the Cove's names say stone)
	for c in sh.get_children() + fn.get_children():
		if c is GeometryInstance3D:
			# (the room's shell casts no shadow and blocks no bounce light: the map's sun lights the room through the
			# walls, as daylight fills a room, and the patch of sun through the window is the room's shader's own,
			# toybox_room.gdshader)
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(c as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for c in dn.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			# (the cost cut after phase 4) only the big dressing casts shadows: the bedding (the den's dark is its
			# shadow), the bed's base, the lamp's shade, the pencil pot. The rest is small or lies flat on something
			# (frames, panels, knobs, the fringe, pencils, plants, the bricks' studs), and each finish that casts is
			# drawn again for every part of the sun's shadow
			if not String(c.name).trim_prefix("CoveLook_") in ["blue", "navy", "trim", "leaf", "wood_dark", "brass", "mint"]:
				(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in tn.get_children():   # (the toys' dressing: small, or indoors out of the sun)
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Look.lights(self)
	Toys.lights(self)   # the dark places: a warm light each, no shadows, at its lantern, fairy lights or torch
	_spawns_and_shops()
	_find_spots()
	await lv.breathe("spots")

# ---------------------------------------------------------------- building helpers

## a box by its corners
func _b(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, fin: String, solid := true, k = null) -> void:
	(k if k else kit).box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), fin, Basis(), solid)

## a soft thing (bedding): the block's own collider, drawn with rounded edges (toybox_look.gd soft())
func _soft(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, fin: String, r: float, solid_fin := "trim") -> void:
	kit.solid_box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), solid_fin)
	Look.soft(dress, x0, x1, y0, y1, z0, z1, r, fin)

## a block that is only a collider: its look is the dressing's (toybox_look.gd dress())
func _c(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, fin: String) -> void:
	kit.solid_box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), fin)

## a floor people stand on, top at y, `t` thick, with a hole in it (x0, z0, sx, sz) or none
func _slab(x0: float, x1: float, z0: float, z1: float, y: float, t: float, fin: String, hole := Rect2()) -> void:
	kit._slab_with_hole(x0, z0, x1 - x0, z1 - z0, y - t * 0.5, t, hole, fin)

## where people stand (the star spots, and the bots' time in each part): kind "" (the floor's share, or indoors where
## something roofs it), "top" (the high places: the roofs' share) or "twin" (a top where a star always comes as two)
func _deck(x0: float, x1: float, z0: float, z1: float, y: float, kind := "", nm := "") -> void:
	_decks.append([x0, x1, z0, z1, y, kind, nm])

## a vertical zip (balloons, a cord): its foot `m` out from the face, n out from the face towards the rider, up to
## `top`, setting you down at `on`
func _zip(foot: Vector3, top: float, on: Vector3, n: Vector3, nm := "") -> void:
	var z := {"box": AABB(Vector3(foot.x - 0.3, foot.y, foot.z - 0.3), Vector3(0.6, top - foot.y, 0.6)), "n": n,
			"over": on + Vector3.UP * 0.02, "edge": Vector3(foot.x - n.x * 1.1, top + 0.3, foot.z - n.z * 1.1)}
	level.roof_zips.append(z)
	zips.append(z)
	if nm != "":
		places[nm] = foot + n * 1.5

## a zip from one high place down to another, one way
func _cross(from: Vector3, to: Vector3, sag := 2.0) -> void:
	level.cross_zips.append({"pad": from, "to": to, "sag": sag, "kit": true})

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

## a white ladder (DESIGN.md §10) up a face: its middle at the foot, the height it reaches, `out` from the face
func _ladder(foot: Vector3, top: float, out: Vector3) -> void:
	var c := foot + out * 0.2
	var side := Vector3(out.z, 0, -out.x)
	var box := AABB(Vector3(c.x - 0.45, foot.y - 0.1, c.z - 0.45), Vector3(0.9, top - foot.y + 0.1, 0.9))
	level.ladders.append(box)
	level.ladder_normals.append(out)
	_ladders.append({"b": [box.position.x, box.position.y, box.position.z, box.end.x, box.end.y, box.end.z], "nx": -out.x, "nz": -out.z})
	var bs := Basis(side, Vector3.UP, out)
	for s: float in [-0.4, 0.4]:
		kit.box(c + side * s + Vector3.UP * (top - foot.y) * 0.5, Vector3(0.08, top - foot.y, 0.08), "white", bs, false)
	var y := foot.y + 0.35
	while y < top - 0.1:
		kit.box(Vector3(c.x, y, c.z), Vector3(0.8, 0.06, 0.06), "white", bs, false)
		y += 0.4

## a flight of steps a to b, standing on whatever is under it
func _stair(a: Vector3, b: Vector3, w: float, fin: String) -> void:
	kit.stair(a, b, w, fin, minf(a.y, b.y) - 0.3)

# ---------------------------------------------------------------- the room

func _room() -> void:
	var x0 := -HX - 1.0 - TUN - 0.8
	var z1 := HZ + 1.0 + TUN + 0.8
	_b(x0, HX + 1.0, -1.0, 0.0, -HZ - 1.0, z1, "wood", true, shell)
	_b(x0, HX + 1.0, CEIL, CEIL + 1.0, -HZ - 1.0, z1, "white", true, shell)
	# the north wall, with the window over the sill (glass in it: nobody gets out)
	shell.wall(Vector3(-HX - 1.0, 0, -HZ - 0.5), Vector3(HX + 1.0, 0, -HZ - 0.5), CEIL, [[HX + 1.0 - 2.0, HX + 1.0 + 44.0, 27.0, 60.0]], "cream", 1.0)
	shell.solid_box(Vector3(21.0, 43.5, -HZ - 0.5), Vector3(46.0, 33.0, 0.6), "cream")
	_b(HX, HX + 1.0, 0.0, CEIL, -HZ - 1.0, z1, "cream", true, shell)
	# the west wall: the mouse hole by the door, and the knothole into the toy chest
	shell.wall(Vector3(-HX - 0.5, 0, -HZ - 1.0), Vector3(-HX - 0.5, 0, HZ + 1.0), CEIL,
			[[HZ + 1.0 + 36.0, HZ + 1.0 + 36.0 + DOOR, 0.0, DOOR_H], [HZ + 1.0 + 45.5, HZ + 1.0 + 45.5 + DOOR, 0.0, DOOR_H]], "cream", 1.0)
	# the south wall: the ways out of the tunnel into the dollhouse and the back of the wardrobe
	shell.wall(Vector3(-HX - 1.0, 0, HZ + 0.5), Vector3(HX + 1.0, 0, HZ + 0.5), CEIL,
			[[HX + 1.0 - 14.5, HX + 1.0 - 14.5 + DOOR, 0.0, DOOR_H], [HX + 1.0 + 24.5, HX + 1.0 + 24.5 + DOOR, 0.0, DOOR_H]], "cream", 1.0)
	# the mouse tunnel: inside the west wall from the mouse hole south, then inside the south wall east to the wardrobe
	var tx0 := -HX - 1.0 - TUN
	var tz1 := HZ + 1.0 + TUN
	_b(tx0 - 0.8, tx0, 0.0, CEIL, 33.0, z1, "cream", true, shell)                      # its outer walls
	_b(tx0 - 0.8, HX + 1.0, 0.0, CEIL, tz1, z1, "cream", true, shell)
	_b(tx0, -HX - 1.0, 0.0, TUN_H + 0.6, 33.0, 34.0, "cream", true, shell)             # its ends
	_b(30.0, 31.0, 0.0, TUN_H + 0.6, HZ + 1.0, tz1, "cream", true, shell)
	_b(tx0, -HX - 1.0, TUN_H, TUN_H + 0.6, 34.0, tz1, "cream", true, shell)            # its ceiling
	_b(-HX - 1.0, 30.0, TUN_H, TUN_H + 0.6, HZ + 1.0, tz1, "cream", true, shell)
	_b(tx0 - 0.8, -HX - 1.0, 0.0, CEIL, -HZ - 1.0, 33.0, "cream", true, shell)         # (the rest of the west wall's back)
	_deck(tx0, -HX - 1.0, 34.0, tz1, 0.0, "in", "tunnel")
	_deck(-HX - 1.0, 30.0, HZ + 1.0, tz1, 0.0, "in", "tunnel")
	_deck(-HX, HX, -HZ, HZ, 0.0, "", "floor")
	# the door on the west wall (out of bounds: drawn only)
	_b(-HX, -HX + 0.1, 0.0, 60.0, 10.0, 34.0, "white", false, shell)
	places["the mouse hole"] = Vector3(-HX + 2.0, 0, 37.5)
	# the rug
	kit.lathe(RUG, [Vector2(RUG_R, 0.0), Vector2(RUG_R, RUG_H), Vector2(0.0, RUG_H)], "turf", 64, true)

# ---------------------------------------------------------------- the brick castle, on the rug

func _castle() -> void:
	var x0 := -11.0
	var x1 := 15.0
	var z0 := -7.0
	var z1 := 19.0
	var wy := 9.0
	# the walls, their tops a walkway 3 m wide; a gate north and south
	kit.wall(Vector3(x0 + 5.0, 0, z0 + 1.5), Vector3(x1 - 5.0, 0, z0 + 1.5), wy, [[6.0, 10.0, 0.0, 4.5]], "red", 3.0)
	kit.wall(Vector3(x0 + 5.0, 0, z1 - 1.5), Vector3(x1 - 5.0, 0, z1 - 1.5), wy, [[6.0, 10.0, 0.0, 4.5]], "red", 3.0)
	_b(x0, x0 + 3.0, 0.0, wy, z0 + 5.0, z1 - 5.0, "red")
	_b(x1 - 3.0, x1, 0.0, wy, z0 + 5.0, z1 - 5.0, "red")
	_deck(x0 + 5.0, x1 - 5.0, z0, z0 + 3.0, wy, "", "castle")
	_deck(x0 + 5.0, x1 - 5.0, z1 - 3.0, z1, wy, "", "castle")
	_deck(x0, x0 + 3.0, z0 + 5.0, z1 - 5.0, wy, "", "castle")
	_deck(x1 - 3.0, x1, z0 + 5.0, z1 - 5.0, wy, "", "castle")
	studs.append_array([[x0 + 5.0, x1 - 5.0, z0, z0 + 3.0, wy, Rect2()], [x0 + 5.0, x1 - 5.0, z1 - 3.0, z1, wy, Rect2()],
			[x0, x0 + 3.0, z0 + 5.0, z1 - 5.0, wy, Rect2()], [x1 - 3.0, x1, z0 + 5.0, z1 - 5.0, wy, Rect2()]])
	# four towers, 18 m: a white ladder up each from the walkway
	for cx: float in [x0, x1 - 5.0]:
		for cz: float in [z0, z1 - 5.0]:
			_b(cx, cx + 5.0, 0.0, 18.0, cz, cz + 5.0, "red")
			_deck(cx, cx + 5.0, cz, cz + 5.0, 18.0, "top", "castle towers")
			studs.append([cx, cx + 5.0, cz, cz + 5.0, 18.0, Rect2()])
			var east := cx < 0.0
			_ladder(Vector3(cx + 5.0 if east else cx, wy, cz + (1.5 if cz < 0.0 else 3.5)), 18.0, Vector3(1.0 if east else -1.0, 0, 0))
	perches["H castle tower"] = Vector3(x0 + 2.5, 18.0, z0 + 2.5)
	# up from the courtyard to the walkway: a flight along the west wall and one along the east
	_stair(Vector3(x0 + 4.4, RUG_H, 14.0), Vector3(x0 + 4.4, wy, 2.0), 2.8, "rock")
	_stair(Vector3(x1 - 4.4, RUG_H, -2.0), Vector3(x1 - 4.4, wy, 10.0), 2.8, "rock")
	# the keep, 15 m: the dungeon inside at the ground (a gate out to the courtyard), a trapdoor down into it from the top
	var kx0 := -2.5
	var kx1 := 6.5
	var kz0 := 1.5
	var kz1 := 10.5
	kit.wall(Vector3(kx0, 0, kz0 + 0.5), Vector3(kx1, 0, kz0 + 0.5), 14.5, [], "red", 1.0)
	kit.wall(Vector3(kx0, 0, kz1 - 0.5), Vector3(kx1, 0, kz1 - 0.5), 14.5, [[1.2, 1.2 + DOOR, 0.0, DOOR_H]], "red", 1.0)
	_b(kx0, kx0 + 1.0, 0.0, 14.5, kz0 + 1.0, kz1 - 1.0, "red")
	_b(kx1 - 1.0, kx1, 0.0, 14.5, kz0 + 1.0, kz1 - 1.0, "red")
	# (the trapdoor: 4.5 m. A hole you fall through is HOLE or more across: the pull-up (fighter._mantle) reaches 1.25 m
	# up, and at a run you cross a smaller one before you've dropped that far and are pulled up onto its far side. Played
	# live at 2.6 and 3.6 m: run straight across. And a bot whose way down was a 3.2 m hole crossed it over and over)
	_slab(kx0, kx1, kz0, kz1, 15.0, 0.5, "red", Rect2(-0.25, 3.75, HOLE, HOLE))
	studs.append([kx0, kx1, kz0, kz1, 15.0, Rect2(-0.25, 3.75, HOLE, HOLE)])
	_deck(kx0, kx1, kz0, kz1, 15.0, "", "castle")
	_deck(kx0 + 1.0, kx1 - 1.0, kz0 + 1.0, kz1 - 1.0, RUG_H, "in", "castle dungeon")
	_zip(Vector3(4.0, RUG_H, kz1 + 0.8), 15.0, Vector3(4.0, 15.0, kz1 - 1.6), Vector3(0, 0, 1), "the keep's zip")
	_zip(Vector3(-0.5, RUG_H, kz0 - 0.8), 15.0, Vector3(-0.5, 15.0, kz0 + 1.6), Vector3(0, 0, -1))
	# the walkway runs right round: a landing inside each corner joins two walls' tops past the tower between them, and
	# each flight of steps ends on one (the first grey box had none: the north and south walls and all four towers could
	# not be reached, and a bot sent for a star up there rode the keep's zip up and down all match)
	for c: Array in [[x0 + 3.0, kx0, z0 + 3.0, 2.0], [kx1, x1 - 3.0, z0 + 3.0, 2.0], [x0 + 3.0, kx0, 10.0, z1 - 3.0], [kx1, x1 - 3.0, 10.0, z1 - 3.0]]:
		_slab(c[0], c[1], c[2], c[3], wy, 0.6, "red")
		studs.append([c[0], c[1], c[2], c[3], wy, Rect2()])
		_deck(c[0], c[1], c[2], c[3], wy, "", "castle")
	places["the castle's courtyard"] = Vector3(2.0, RUG_H, 13.0)
	places["the keep's top"] = KEEP_TOP
	# the bouncy ball by the east wall, up onto its walkway (Hide & Seek's jail takes the open ground west of the castle)
	_pad(Vector3(x1 + 4.0, RUG_H, 6.0), Vector3(x1 - 1.5, wy, 6.0), "the bouncy ball")

# ---------------------------------------------------------------- the bed, the den under it, the wall shelf

func _bed() -> void:
	var x0 := -HX
	var x1 := -43.0
	var z0 := -62.0
	var z1 := -3.0
	_b(x0, x1, 0.0, 30.0, -HZ, z0, "wood_dark")                       # the headboard: a ledge 3 m wide
	_deck(x0, x1, -HZ, z0, 30.0, "top", "headboard")
	perches["E headboard"] = Vector3(-59.0, 30.0, -63.5)
	_soft(x0, x1, 9.0, 15.0, z0, z1, "blue", 0.7)                      # the mattress
	_deck(x0, x1, z0, z1, 15.0, "", "bed")
	for lx: float in [x0, x1 - 3.0]:                                   # its legs: the den between them
		for lz: float in [z0, z1 - 3.0]:
			_b(lx, lx + 3.0, 0.0, 9.0, lz, lz + 3.0, "wood_dark")
	# the den: shoeboxes and a slipper for cover
	_b(-70.0, -62.0, 0.0, 4.0, -50.0, -45.0, "sand")
	_b(-58.0, -52.0, 0.0, 3.0, -38.0, -30.0, "sand")
	_b(-71.0, -66.0, 0.0, 5.0, -24.0, -16.0, "sand")
	_c(-56.0, -49.0, 0.0, 2.6, -14.0, -10.0, "trim")    # (the slipper: toybox_toys.gd draws it)
	places["the den"] = Vector3(-60.0, 0, -26.0)
	# the duvet's hills, in steps you jump
	_soft(-70.0, -56.0, 15.0, 16.5, -44.0, -32.0, "navy", 0.6)
	_soft(-67.0, -59.0, 16.5, 18.0, -41.5, -34.5, "navy", 0.6)
	_soft(-65.0, -61.0, 18.0, 19.0, -39.5, -36.5, "navy", 0.45)
	_soft(-58.0, -46.0, 15.0, 16.5, -26.0, -17.0, "navy", 0.6)
	_soft(-55.0, -49.0, 16.5, 18.0, -24.0, -19.0, "navy", 0.6)
	# the pillow fort at the head: three pillows and a front with a way in, a blanket over them, a cushion on top
	_soft(-73.0, -68.0, 15.0, 21.5, -62.0, -49.0, "trim", 1.4)
	_soft(-50.0, -45.0, 15.0, 21.5, -62.0, -49.0, "trim", 1.4)
	_soft(-68.0, -50.0, 15.0, 21.5, -62.0, -58.0, "trim", 1.4)
	kit.wall(Vector3(-68.0, 15.0, -49.5), Vector3(-50.0, 15.0, -49.5), 6.5, [[7.5, 7.5 + DOOR, 0.0, DOOR_H]], "trim", 1.0)
	_slab(-73.0, -45.0, -62.0, -49.0, 22.0, 0.5, "bloom")
	_deck(-73.0, -45.0, -62.0, -49.0, 22.0, "", "pillow fort")
	_deck(-68.0, -50.0, -58.0, -50.0, 15.0, "in", "pillow fort")
	_soft(-66.0, -52.0, 22.0, 26.0, -62.0, -53.0, "leaf", 1.2)
	_deck(-66.0, -52.0, -62.0, -53.0, 26.0, "top", "pillow fort")
	_stair(Vector3(-71.0, 15.0, -38.0), Vector3(-71.0, 22.0, -48.8), 3.0, "bloom")     # the duvet up onto the blanket
	_stair(Vector3(-46.5, 22.0, -57.0), Vector3(-52.0, 26.0, -57.0), 3.0, "bloom")     # the blanket up onto the cushion
	_stair(Vector3(-62.0, 26.0, -54.0), Vector3(-62.0, 30.0, -61.9), 3.0, "bloom")     # the cushion up onto the headboard
	places["inside the pillow fort"] = Vector3(-59.0, 15.0, -54.0)
	# the wall shelf over the bed, 42 m: balloons up to it from the blanket
	_b(x0, -69.0, 41.0, 42.0, -52.0, -20.0, "wood_dark")
	_deck(x0, -69.0, -52.0, -20.0, 42.0, "twin", "wall shelf")
	for tz: float in [-44.0, -36.0, -27.0]:
		_c(-74.0, -72.0, 42.0, 45.0, tz, tz + 2.0, "metal")   # (its cups)
	_zip(Vector3(-68.2, 22.0, -51.0), 42.0, Vector3(-70.6, 42.0, -51.0), Vector3(1, 0, 0), "the shelf's balloons")
	perches["B wall shelf"] = Vector3(-70.0, 42.0, -32.0)
	# onto the mattress: a cord at its foot, a launch pad, and the hanging blanket (a slide down)
	_zip(Vector3(-68.0, 0, z1 + 0.8), 15.0, Vector3(-68.0, 15.0, z1 - 1.6), Vector3(0, 0, 1), "the bed's cord")
	_pad(Vector3(-37.0, 0, -8.0), Vector3(-47.0, 15.0, -8.0), "the launch pad by the bed")
	var run := 15.0 / tan(deg_to_rad(SLIDE))
	kit.ramp(Vector3(x1 + run, 0.0, -30.0), Vector3(x1, 15.0, -30.0), 6.0, 0.5, "slate")
	places["the bed's foot"] = Vector3(-59.0, 15.0, -8.0)

# ---------------------------------------------------------------- the box fort

func _box_fort() -> void:
	var x0 := -36.0
	var x1 := -8.0
	var z0 := -HZ
	var z1 := -40.0
	var f1 := 7.5
	var top := 15.0
	var t := 0.6
	var win := [8.5, 11.5]   # the upstairs windows: up from the wall's foot
	# (phase 2) the train's way through the two south rooms: in by the west wall, through the wall between, out by the
	# east. 4.6 m wide (the engine and someone it is moving aside), measured along those walls from their north end
	var rail := [TRACK_N - 2.3 - (z0 + t), TRACK_N + 2.3 - (z0 + t), 0.0, 4.4]
	# its outside: flap doors at the ground, open windows upstairs
	kit.wall(Vector3(x0, 0, z1 - t * 0.5), Vector3(x1, 0, z1 - t * 0.5), top, [[6.0, 6.0 + DOOR, 0.0, DOOR_H], [21.0, 21.0 + DOOR, 0.0, DOOR_H],
			[10.5, 14.9, win[0], win[1]], [15.9, 20.3, win[0], win[1]]], "sand", t)
	kit.wall(Vector3(x0, 0, z0 + t * 0.5), Vector3(x1, 0, z0 + t * 0.5), top, [], "sand", t)
	kit.wall(Vector3(x0 + t * 0.5, 0, z0 + t), Vector3(x0 + t * 0.5, 0, z1 - t), top, [[12.4, 12.4 + DOOR, 0.0, DOOR_H], rail, [15.8, 18.3, win[0], win[1]]], "sand", t)   # (a wall takes one opening at each place along it: the windows moved off the train's)
	kit.wall(Vector3(x1 - t * 0.5, 0, z0 + t), Vector3(x1 - t * 0.5, 0, z1 - t), top, [[0.4, 0.4 + DOOR, 0.0, DOOR_H], rail, [13.5, 17.9, win[0], win[1]]], "sand", t)
	# inside at the ground: two walls make three rooms
	kit.wall(Vector3(-22.0, 0, z0 + t), Vector3(-22.0, 0, z1 - t), f1 - 0.5, [[7.0, 7.0 + DOOR, 0.0, DOOR_H], rail], "sand", t)
	kit.wall(Vector3(x0 + t, 0, -51.0), Vector3(-22.3, 0, -51.0), f1 - 0.5, [[2.0, 2.0 + DOOR, 0.0, DOOR_H]], "sand", t)
	# upstairs: one wall, two ways through
	kit.wall(Vector3(-32.0, f1, -51.5), Vector3(-12.0, f1, -51.5), top - 0.5 - f1, [[3.0, 3.0 + DOOR, 0.0, DOOR_H], [13.0, 13.0 + DOOR, 0.0, DOOR_H]], "sand", t)
	# the floors, and the flights up through them
	_slab(x0 + t, x1 - t, z0 + t, z1 - t, f1, 0.5, "sand", Rect2(-11.8, -57.0, 3.2, 10.6))
	_slab(x0 + t, x1 - t, z0 + t, z1 - t, top, 0.5, "sand", Rect2(-35.4, -59.2, 3.2, 13.2))
	_stair(Vector3(-10.2, 0.0, -46.5), Vector3(-10.2, f1, -57.0), 2.8, "wood")   # (phase 2: its foot 2.5 m back, clear of the track)
	_stair(Vector3(-33.8, f1, -59.0), Vector3(-33.8, top, -46.0), 2.8, "wood")
	_deck(x0 + t, x1 - t, z0 + t, z1 - t, 0.0, "in", "box fort")
	_deck(x0 + t, x1 - t, z0 + t, z1 - t, f1, "in", "box fort")
	_deck(x0, x1, z0, z1, top, "", "box fort")
	places["the box fort"] = Vector3(-28.5, 0, -38.0)
	places["the box fort's roof"] = Vector3(-20.0, top, -50.0)

# ---------------------------------------------------------------- the windowsill

func _windowsill() -> void:
	_b(-2.0, 44.0, 25.0, 27.0, -HZ, -61.0, "white")
	_deck(-2.0, 44.0, -HZ, -61.0, 27.0, "top", "windowsill")
	for px: float in [5.0, 20.0, 35.0]:   # plant pots: the only cover
		_c(px, px + 3.0, 27.0, 30.0, -64.5, -61.8, "coral")
	_zip(Vector3(0.5, 0, -60.2), 27.0, Vector3(0.5, 27.0, -62.6), Vector3(0, 0, 1), "the curtain cord")
	_zip(Vector3(42.0, 0, -60.2), 27.0, Vector3(42.0, 27.0, -62.6), Vector3(0, 0, 1))
	perches["F windowsill"] = Vector3(14.0, 27.0, -62.5)

# ---------------------------------------------------------------- the chair and the desk

func _chair_and_desk() -> void:
	# the chair: its seat at 13 m is the step up to the desk
	_b(40.0, 54.0, 11.5, 13.0, -52.0, -38.0, "wood")
	_deck(40.0, 54.0, -50.0, -38.0, 13.0, "", "chair")
	for lx: float in [40.0, 52.0]:
		for lz: float in [-52.0, -40.0]:
			_b(lx, lx + 2.0, 0.0, 11.5, lz, lz + 2.0, "wood")
	_b(40.0, 54.0, 13.0, 27.0, -52.0, -50.0, "wood")                   # its back: a ledge 2 m wide
	_deck(40.0, 54.0, -52.0, -50.0, 27.0, "top", "chair")
	_stair(Vector3(52.0, 0.0, -19.0), Vector3(52.0, 13.0, -37.8), 3.0, "berry")        # a flight of books up to the seat
	_stair(Vector3(41.5, 13.0, -44.0), Vector3(54.0, 22.0, -44.0), 2.8, "berry")       # and on up to the desk,
	_c(54.0, 57.2, 21.6, 22.0, -45.5, -42.5, "wood")                                   # over a ruler (drawn by toybox_toys.gd)
	_zip(Vector3(47.0, 13.0, -49.2), 27.0, Vector3(47.0, 27.0, -51.0), Vector3(0, 0, 1))
	places["the chair's seat"] = Vector3(47.0, 13.0, -42.0)
	# the desk, 22 m: its top, the drawers' block at the north end (hollow at the ground: the way through from the
	# bottom drawer), two legs at the south end, open leg room between
	_b(57.0, HX, 20.0, 22.0, -HZ, -27.0, "wood")
	_deck(57.0, HX, -HZ, -27.0, 22.0, "", "desk")
	_b(57.0, HX, 5.5, 20.0, -HZ, -51.0, "wood_dark")
	kit.wall(Vector3(57.3, 0, -HZ), Vector3(57.3, 0, -51.0), 5.5, [[6.0, 6.0 + DOOR, 0.0, DOOR_H]], "wood_dark", 0.6)
	kit.wall(Vector3(57.6, 0, -51.3), Vector3(HX, 0, -51.3), 5.5, [[7.0, 7.0 + DOOR, 0.0, DOOR_H]], "wood_dark", 0.6)
	_deck(57.6, HX, -HZ, -51.6, 0.0, "in", "desk drawer")
	for lx: float in [57.0, HX - 2.0]:
		_b(lx, lx + 2.0, 0.0, 20.0, -29.0, -27.0, "wood")
	# the bottom drawer, pulled out: in at its west end, out through its back into the drawers' block
	kit.wall(Vector3(50.0, 0, -61.2), Vector3(57.0, 0, -61.2), 5.0, [], "wood", 0.6)
	kit.wall(Vector3(50.0, 0, -53.8), Vector3(57.0, 0, -53.8), 5.0, [], "wood", 0.6)
	kit.wall(Vector3(50.3, 0, -60.9), Vector3(50.3, 0, -54.1), 5.0, [[1.9, 1.9 + DOOR, 0.0, DOOR_H]], "wood", 0.6)
	_b(50.0, 57.0, 4.6, 5.0, -61.5, -53.5, "wood")
	_deck(50.6, 57.0, -60.9, -54.1, 0.0, "in", "desk drawer")
	places["the bottom drawer"] = Vector3(48.0, 0, -57.5)
	places["under the desk"] = Vector3(66.0, 0, -40.0)
	_zip(Vector3(66.0, 0, -26.2), 22.0, Vector3(66.0, 22.0, -28.6), Vector3(0, 0, 1), "the desk's cord")
	# on the desk: a stack of books, the lamp's arm up from it to the shade (36 m), a pencil pot and a snow globe
	_b(68.0, 74.0, 22.0, 26.0, -40.0, -34.0, "berry")
	_deck(68.0, 74.0, -40.0, -34.0, 26.0, "", "desk")
	_stair(Vector3(71.0, 22.0, -28.2), Vector3(71.0, 26.0, -33.9), 2.8, "berry")
	kit.ramp(Vector3(71.0, 26.0, -40.0), Vector3(71.0, 36.0, -52.0), 2.8, 0.5, "metal")
	_c(64.0, 72.0, 35.0, 36.0, -60.0, -52.0, "brass")   # (the shade's top: toybox_life.gd draws the shade, on a look that wobbles)
	_deck(64.0, 72.0, -60.0, -52.0, 36.0, "top", "desk lamp")
	_b(67.25, 68.75, 22.0, 35.0, -56.75, -55.25, "metal")
	_c(59.0, 62.0, 22.0, 29.0, -33.0, -30.0, "mint")     # (the pencil pot)
	_c(59.0, 64.0, 22.0, 27.0, -52.5, -47.5, "white")    # (the snow globe)
	perches["D desk lamp"] = Vector3(66.0, 36.0, -54.0)
	places["the desk"] = Vector3(62.0, 22.0, -40.0)

# ---------------------------------------------------------------- the marble run

func _marble_run() -> void:
	_b(38.0, 50.0, 0.0, 30.0, -22.0, -10.0, "yellow")
	_deck(38.0, 50.0, -22.0, -10.0, 30.0, "top", "marble run")
	_zip(Vector3(44.0, 0, -9.2), 30.0, Vector3(44.0, 30.0, -11.6), Vector3(0, 0, 1), "the marble run's cord")
	var run := 30.0 / tan(deg_to_rad(SLIDE))                           # its slide down, west onto the floor
	kit.ramp(Vector3(38.0 - run, 0.0, -16.0), Vector3(38.0, 30.0, -16.0), 4.0, 0.5, "mint")
	_cross(Vector3(64.6, 36.0, -54.0), Vector3(48.0, 30.0, -19.5))     # the lamp's shade down to the marble run
	places["the marble run's top"] = Vector3(44.0, 30.0, -16.0)

# ---------------------------------------------------------------- the bookcase

func _bookcase() -> void:
	var x0 := 66.0
	var z0 := 14.0
	var z1 := 48.0
	_b(x0, HX, 0.0, 39.0, z0, z0 + 0.6, "wood_dark")
	_b(x0, HX, 0.0, 39.0, z1 - 0.6, z1, "wood_dark")
	_slab(x0, HX, z0 + 0.6, z1 - 0.6, 10.0, 0.5, "wood_dark")
	_slab(x0, HX, z0 + 0.6, z1 - 0.6, 20.0, 0.5, "wood_dark", Rect2(x0, 30.0, 2.6, 14.2))
	_slab(x0, HX, z0 + 0.6, z1 - 0.6, 30.0, 0.5, "wood_dark", Rect2(68.8, 15.8, 2.7, 12.7))
	_slab(x0, HX, z0, z1, 39.0, 1.0, "wood_dark", Rect2(x0, 32.5, 2.6, 12.7))
	for y: float in [0.0, 10.0, 20.0, 30.0]:
		_deck(x0, HX, z0 + 0.6, z1 - 0.6, y, "in", "bookcase")
	_deck(x0, HX, z0, z1, 39.0, "top", "bookcase")
	# books up to the first shelf, outside, and a book lying flat as the landing you step in from; then shelf to shelf
	# inside, in two lanes (played live, and a bot stood there 45 s: with one lane the back of the next flight walled in
	# the top of the one before, on the second shelf and at the outside flight's top). The west lane's flights are flush
	# with the shelves' open edge: 0.3 m in, a bot stood on the lip beside one, pressed to its side, for 195 s
	_stair(Vector3(64.5, 0.0, 13.0), Vector3(64.5, 10.0, 26.0), 2.8, "berry")
	_b(63.1, x0, 9.4, 10.0, 26.0, 29.6, "berry")
	_stair(Vector3(67.2, 10.0, 44.0), Vector3(67.2, 20.0, 30.0), 2.4, "berry")
	_stair(Vector3(70.1, 20.0, 16.0), Vector3(70.1, 30.0, 28.5), 2.4, "berry")
	_stair(Vector3(67.2, 30.0, 45.0), Vector3(67.2, 39.0, 32.5), 2.4, "berry")
	# books: cover on every shelf, and on the second a row with a passage behind it (the book tunnel)
	for bz: float in [16.0, 26.0, 37.0]:
		_b(71.5, HX, 0.0, 6.0, bz, bz + 6.0, "sage")
		_b(71.5, HX, 10.0, 16.0, bz + 2.0, bz + 7.0, "slate_sage")
		_b(71.5, HX, 30.0, 36.0, bz, bz + 5.0, "sage")
	_b(71.5, 72.3, 20.0, 26.0, 18.0, 44.0, "slate_plum")
	places["the book tunnel"] = Vector3(73.6, 20.0, 31.0)
	_zip(Vector3(65.2, 0, 46.0), 39.0, Vector3(67.6, 39.0, 46.6), Vector3(-1, 0, 0), "the bookcase's balloons")
	_cross(Vector3(68.0, 39.0, 15.5), Vector3(61.0, 22.0, -29.5), 3.0)   # the bunting down to the desk
	perches["C bookcase top"] = Vector3(69.0, 39.0, 24.0)

# ---------------------------------------------------------------- the wardrobe

func _wardrobe() -> void:
	var x0 := 10.0
	var x1 := 42.0
	var z0 := 49.0
	_b(x0, x0 + 1.0, 0.0, 47.0, z0, HZ, "wood_dark")
	_b(x1 - 1.0, x1, 0.0, 47.0, z0, HZ, "wood_dark")
	# its front: the door ajar, 8 m of way in
	kit.wall(Vector3(x0 + 1.0, 0, z0 + 0.5), Vector3(x1 - 1.0, 0, z0 + 0.5), 47.0, [[11.0, 19.0, 0.0, 34.0]], "wood_dark", 1.0)
	# the shelf inside at 36 m (balloons up to it at its open west end), and the top at 48 m (the kite string up to it)
	_slab(16.0, x1 - 1.0, z0 + 1.0, HZ, 36.0, 1.0, "wood")
	_deck(16.0, x1 - 1.0, z0 + 1.0, HZ, 36.0, "in", "wardrobe")
	_slab(x0, x1, z0, HZ, 48.0, 1.0, "wood_dark", Rect2(34.5, 60.2 - HOLE - 0.2, 3.0, HOLE + 0.2))
	_deck(x0, x1, z0, HZ, 48.0, "twin", "wardrobe top")
	_deck(x0 + 1.0, x1 - 1.0, z0 + 1.0, HZ, 0.0, "in", "wardrobe")
	_zip(Vector3(15.4, 0, 60.0), 36.0, Vector3(17.8, 36.0, 60.0), Vector3(-1, 0, 0), "the wardrobe's balloons")
	# (played live: you walk north along the shelf into the string, and it sets you down past the hole, by the back wall)
	_zip(Vector3(36.0, 36.0, 59.7), 48.0, Vector3(36.0, 48.0, 62.0), Vector3(0, 0, -1), "the kite string")
	# coats: two to the floor and two hung, a forest to fight in; shoes by the door
	# (colliders only: toybox_toys.gd draws them soft, on their hangers)
	_c(17.5, 20.5, 0.0, 30.0, 54.0, 62.0, "trim")
	_c(23.5, 26.5, DOOR_H + 0.4, 30.0, 54.0, 62.0, "trim")
	_c(29.5, 32.5, 0.0, 30.0, 54.0, 62.0, "trim")
	_c(36.5, 39.5, DOOR_H + 0.4, 30.0, 52.0, 57.0, "trim")
	_c(33.5, 40.5, 0.0, 2.6, 50.4, 53.0, "trim")
	places["inside the wardrobe"] = Vector3(22.0, 0, 58.0)
	# on top: a suitcase and a toy rocket, and the ribbon down to the castle's keep
	_b(12.0, 22.0, 48.0, 51.0, 58.0, 64.0, "cobble")
	_c(37.0, 40.0, 48.0, 54.0, 51.0, 54.0, "metal")     # (the rocket: toybox_toys.gd draws it round)
	_cross(Vector3(24.0, 48.0, 50.2), Vector3(4.6, 15.0, 8.8), 3.0)
	perches["A wardrobe top"] = Vector3(26.0, 48.0, 50.5)

# ---------------------------------------------------------------- the dollhouse

func _dollhouse() -> void:
	var x0 := -32.0
	var x1 := -8.0
	var z0 := 53.0
	var fl := [9.0, 18.0, 27.0]
	_b(x0, x0 + 0.6, 0.0, 27.0, z0, HZ, "coral")
	_b(x1 - 0.6, x1, 0.0, 27.0, z0, HZ, "coral")
	# its front is open; two walls on each floor make three rooms, joined along the back
	for y: float in [0.0, 9.0, 18.0]:
		for px: float in [-24.3, -16.3]:   # (a door in each: the west room upstairs had no way in but the stairwell)
			kit.wall(Vector3(px + 0.3, y, z0), Vector3(px + 0.3, y, 58.3), 8.5, [[1.2, 1.2 + DOOR, 0.0, DOOR_H]], "coral", 0.6)
		_deck(x0 + 0.6, x1 - 0.6, z0, HZ, y, "in", "dollhouse")
	# (each hole runs to the side wall, over the landing at its flight's foot: a 1.2 m strip of floor left beside one was
	# a spot no bot could reach)
	_slab(x0 + 0.6, x1 - 0.6, z0, HZ, fl[0], 0.5, "coral", Rect2(x0 + 0.6, 62.0, 14.4, 3.0))
	_slab(x0 + 0.6, x1 - 0.6, z0, HZ, fl[1], 0.5, "coral", Rect2(-23.0, 58.5, 13.2, 3.0))
	_slab(x0, x1, z0, HZ, fl[2], 0.5, "coral", Rect2(x0 + 0.6, 62.0, 14.4, 3.0))
	_stair(Vector3(-30.0, 0.0, 63.5), Vector3(-17.0, 9.0, 63.5), 2.8, "wood")
	_stair(Vector3(-10.0, 9.0, 60.0), Vector3(-23.0, 18.0, 60.0), 2.8, "wood")
	_stair(Vector3(-30.0, 18.0, 63.5), Vector3(-17.0, 27.0, 63.5), 2.8, "wood")
	_deck(x0, x1, z0, HZ, 27.0, "top", "dollhouse roof")
	perches["G dollhouse roof"] = Vector3(-20.0, 27.0, 54.5)
	places["the dollhouse"] = Vector3(-20.0, 0, 50.0)

# ---------------------------------------------------------------- the toy chest and the rocking horse

func _chest_and_horse() -> void:
	# the chest: 13 m of wall, a tray inside its east end to land on, the pit below, the knothole out at the back
	var x1 := -51.0
	kit.wall(Vector3(-HX, 0, 40.6), Vector3(x1, 0, 40.6), 13.0, [], "navy", 1.2)
	kit.wall(Vector3(-HX, 0, 53.4), Vector3(x1, 0, 53.4), 13.0, [], "navy", 1.2)
	_b(x1 - 1.2, x1, 0.0, 13.0, 41.2, 52.8, "navy")
	_slab(-57.0, x1 - 1.2, 41.2, 52.8, 13.0, 0.6, "navy")
	_deck(-57.0, x1, 41.2, 52.8, 13.0, "", "toy chest")
	_deck(-HX, x1 - 1.2, 41.2, 52.8, 0.0, "in", "toy chest")
	_pad(Vector3(-44.0, 0, 38.0), Vector3(-54.5, 13.0, 47.0), "the launch pad by the chest")
	_zip(Vector3(x1 + 0.8, 0, 43.0), 13.0, Vector3(x1 - 1.8, 13.0, 43.0), Vector3(1, 0, 0))
	places["the toy chest's pit"] = Vector3(-66.0, 0, 47.0)
	# the rocking horse: its back at 12 m, a pad up to it
	# (its blocks are colliders only: toybox_life.gd draws the whole horse, on a look that rocks)
	_c(-48.0, -37.0, 9.0, 12.0, 47.0, 50.0, "cream")
	_deck(-48.0, -37.0, 47.0, 50.0, 12.0, "", "rocking horse")
	for lx: float in [-47.5, -39.0]:
		for lz: float in [45.0, 50.5]:
			_c(lx, lx + 1.5, 0.0, 9.0, lz, lz + 1.5, "cream")
	_pad(Vector3(-33.0, 0, 48.5), Vector3(-41.0, 12.0, 48.5), "the pad by the horse")

# ---------------------------------------------------------------- the floor's cover

func _floor_things() -> void:
	# blocks, a ball's stand-in, pencils, a slipper and a skateboard: cover out on the open floor (phase 2: the blue block
	# and a pencil moved off the track, and the coral block is now the low one beside the truck's charger, level with
	# its load bed; phase 3: the yellow and mint blocks moved east, off the robot's line and the marbles' lane)
	# (phase 5) each block painted wood in a colour of its own; toybox_toys.gd adds their frames and shapes, and draws the
	# two pencils (colliders only here)
	for b in BLOCKS:
		_b(b[0], b[1], 0.0, b[2], b[3], b[4], String(b[5]))
	for b in PENCILS:
		_c(b[0], b[1], 0.0, b[2], b[3], b[4], "wood")

# ---------------------------------------------------------------- the rides (phase 2)

## the train's loop and its two trains, the truck's road and the truck, the biplane's path and the biplane: made here
## while the map loads, put in by tick() once the bots' map is baked (a moving floor baked in where it started would
## leave a ghost of itself on their map: boats/boat.gd)
func _rides() -> void:
	# the train: a loop of the whole room on the floor, about 390 m
	track = ToyTrack.new()
	track.lay(ToyTrack.rounded([Vector3(TRACK_W, 0, TRACK_N), Vector3(TRACK_E, 0, TRACK_N), Vector3(TRACK_E, 0, -22.0), Vector3(TRACK_E2, 0, -6.0),
			Vector3(TRACK_E2, 0, TRACK_S), Vector3(TRACK_W, 0, TRACK_S)], 5.0))
	var st: Array = []
	for sn in STATIONS:
		st.append([track.nearest(Vector3(sn[1], 0, sn[2])), Train.WAIT, String(sn[0])])
	st.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	station_names = st.map(func(a: Array) -> String: return String(a[2]))
	track.timetable(Train.SPEED, st, Train.ACCEL)
	var s := 0.0
	while s < track.length - 0.5:   # its rails and sleepers, drawn only (nothing to trip on), and no star or weapon on them
		var p: Vector3 = track.at(s)
		var bs := Basis.looking_at(track.dir(s), Vector3.UP)
		kit.box(p + Vector3.UP * 0.03, Vector3(2.5, 0.06, 0.4), "wood_dark", bs, false)
		var q: Vector3 = track.at(s + 1.0)
		var b2 := Basis.looking_at(track.dir(s + 1.0), Vector3.UP)
		for sx: float in [-0.9, 0.9]:
			kit.box(q + b2.x * sx + Vector3.UP * 0.09, Vector3(0.1, 0.06, 2.08), "metal", b2, false)
		kit.aabbs.append(AABB(p + Vector3(-1.7, 0, -1.7), Vector3(3.4, 0.2, 3.4)))
		s += 2.0
	trains = [Train.make(track, ["#d9534a", "#6f8fd0", "#f2cf5e", "#9fd0b4"]), Train.make(track, ["#4e73ad", "#e79aa9", "#cfae7c", "#7d9c84"])]
	trains[1].ahead = track.lap * 0.5
	for i in STATIONS.size():
		places["station " + String(STATIONS[i][0])] = Vector3(STATIONS[i][1], 0, STATIONS[i][2])
	# the truck: a road east of the rug, inside the train's loop (they never cross), its charger on the west side
	road = ToyTrack.new()
	road.lay(ToyTrack.rounded([Vector3(ROAD[0], 0, ROAD[2]), Vector3(ROAD[1], 0, ROAD[2]), Vector3(ROAD[1], 0, ROAD[3]), Vector3(ROAD[0], 0, ROAD[3])], 5.0))
	road.timetable(Truck.SPEED, [[road.nearest(CHARGER), Truck.WAIT]], Truck.ACCEL)
	s = 0.0
	while s < road.length - 0.5:
		var p: Vector3 = road.at(s + 1.0)
		kit.box(p + Vector3.UP * 0.015, Vector3(3.4, 0.03, 2.1), "stone", Basis.looking_at(road.dir(s + 1.0), Vector3.UP), false)
		kit.aabbs.append(AABB(p + Vector3(-2.0, 0, -2.0), Vector3(4.0, 0.2, 4.0)))
		s += 2.0
	kit.box(CHARGER + Vector3(-2.6, 0.6, -5.2), Vector3(1.0, 1.2, 1.0), "metal")   # the charger: a post at the block's end
	truck = Truck.make(road)
	places["the truck's charger"] = CHARGER + Vector3(2.5, 0, 0)
	# the biplane: a loop of the room between 36 and 50 m, level past the wall shelf and the wardrobe's top
	sky = ToyTrack.new()
	var through: Array = []
	for c in SKY:
		through.append(Vector3(c[0], c[1], c[2]))
	sky.lay(ToyTrack.smooth(through, 24))
	# (slow along its two level runs, so you can walk on and off: the 2nd to 3rd points and the 8th to 9th)
	sky.timetable(Biplane.SPEED, [], Biplane.ACCEL, [[sky.nearest(through[1]), sky.nearest(through[2]), Biplane.SLOW], [sky.nearest(through[7]), sky.nearest(through[8]), Biplane.SLOW]])
	plane = Biplane.make(sky, HOOK)

# ---------------------------------------------------------------- the toys that harm (phase 3)

## the robot on its line, the marbles' chute, lane and sock, the three jack-in-the-boxes; and the truck's front. The
## jack-in-the-boxes are solid and stand still, so they go in now (the bots' map is baked round them); the robot and
## the marbles go in with the rides
func _dangers() -> void:
	knocks = ToyKnock.new()
	knocks.name = "ToyKnocks"
	add_child(knocks)
	truck.knocks = knocks
	robot = Robot.make(ROBOT_LINE[0], ROBOT_LINE[1])
	robot.knocks = knocks
	# the marbles: a chute down the marble run's north face, a lane along the floor (drawn only: nothing to trip on, as
	# the rails are), a sock at the bed's side that stops them (flush with the hanging blanket's side: no gap to wedge in)
	var x0 := SOCK_X
	var x1: float = LANE_X[0]
	kit.ramp(Vector3(x1, 0.0, LANE_Z), CHUTE_TOP, LANE_W, 0.3, "mint", false)
	kit.box(Vector3((x0 + x1) * 0.5, 0.02, LANE_Z), Vector3(x1 - x0, 0.04, LANE_W), "wood_dark", Basis(), false)
	for sz: float in [-1.0, 1.0]:
		kit.box(Vector3((x0 + x1) * 0.5, 0.07, LANE_Z + sz * (LANE_W * 0.5 + 0.12)), Vector3(x1 - x0, 0.14, 0.24), "wood", Basis(), false)
	var x := x0
	while x < x1:   # (no star or weapon in the lane)
		kit.aabbs.append(AABB(Vector3(x, 0, LANE_Z - LANE_W * 0.5 - 0.4), Vector3(4.0, 0.2, LANE_W + 0.8)))
		x += 4.0
	_c(SOCK_X - 3.0, SOCK_X, 0.0, 2.6, -27.0, -21.0, "trim")   # (the sock: toybox_toys.gd draws it)
	marbles = Marbles.make(CHUTE_TOP, Vector3(x1, 0.0, LANE_Z), Vector3(float(LANE_X[1]), 0.0, LANE_Z))
	marbles.knocks = knocks
	for j: Array in JACKS:
		var jb: Node3D = JackBox.make(float(j[5]))
		jb.name = "JackBox " + String(j[0])
		jb.land = Vector3(j[6][0], j[6][1], j[6][2])
		jb.over = float(j[7])
		jb.exit_side = float(j[8])
		jb.knocks = knocks
		add_child(jb)
		var at := Vector3(float(j[1]), 0.0, float(j[2]))
		var way := Vector3(float(j[3]), 0.0, float(j[4]))
		jb.transform = Transform3D(Basis.looking_at(way, Vector3.UP), at)
		jacks.append(jb)
		# (its box and its mat: no star or weapon on either, and the box on the minimap)
		var h := JackBox.SIZE * 0.5
		kit.aabbs.append(AABB(at + Vector3(-h, 0, -h), Vector3(h * 2.0, JackBox.TOP, h * 2.0)))
		var mat := AABB(at + way * h + Vector3(-absf(way.z) * h, 0, -absf(way.x) * h), Vector3.ZERO).expand(at + way * (h + float(j[5])) + Vector3(absf(way.z) * h, 0.2, absf(way.x) * h))
		kit.aabbs.append(mat)
		places["jack " + String(j[0])] = at + way * (h + float(j[5]) + 2.0)
	dangers = [truck, robot, marbles] + jacks

## (the checks) the toys' own facts
func danger_report() -> String:
	var by := func(nm: String) -> String: return "%d hits (%d thrown)" % [int(knocks.hits.get(nm, 0)), int(knocks.throws.get(nm, 0))]
	return "the truck %s; the robot %d stamps, %s; the jack-in-the-boxes %d pops, %s, %d thrown up off a lid; the marbles %d lots, %s; bots sent out of a toy's way %d times" % [
			by.call("The truck"), int(robot.stamps), by.call("The robot"), jacks.reduce(func(a: int, j: Node) -> int: return a + int(j.pops), 0), by.call("A jack-in-the-box"),
			int(knocks.lifts), int(marbles.rolls), by.call("A marble"), bot_dodges]

func _exit_tree() -> void:   # (left before the rides went in: free them, they're in no tree)
	if not _rides_in:
		for r in trains + [truck, plane, robot, marbles]:
			if r != null and is_instance_valid(r) and not (r as Node).is_inside_tree():
				(r as Node).free()
		trains = []
		truck = null
		plane = null
		robot = null
		marbles = null
		dangers = []

## (the bots: fighter/bot_brain.gd asks every tick) a train for f: where to walk to board one waiting close by and
## going its way, or where to stand on its wagon while it rides; Vector3.INF when it should go its own way. A train
## is slower than a run (6 m/s against 8.6): they take one for the ride now and then, not to get there sooner, and
## only when the next station is a good deal nearer where they're going. They don't use the truck or the biplane.
func ride_for(f: Node3D, goal: Vector3, state: String) -> Vector3:
	if not _rides_in or goal == Vector3.INF:
		return Vector3.INF
	var id := f.get_instance_id()
	var at := f.global_position
	if _riding.has(id):
		var r: Dictionary = _riding[id]
		var tr: Node3D = r.train
		var w: int = tr.aboard(f)
		var wt: Array = tr.waiting()
		if not (state in RIDE_STATES):
			_riding.erase(id)   # (a fight, the shop: the ride's over)
			return Vector3.INF
		if bool(r.on):
			if w < 0:
				_riding.erase(id)   # (knocked or shoved off)
				return Vector3.INF
			bot_ride_secs += get_physics_process_delta_time()
			if int(wt[0]) == int(r.off):   # at its station: off it gets by its own way, unless the next is nearer still
				var nx: int = tr.next_stop(int(r.off))
				if _stop_at(nx).distance_to(goal) + RIDE_NEARER < _stop_at(int(r.off)).distance_to(goal):
					r.off = nx
				else:
					_riding.erase(id)
					return Vector3.INF
			return tr.wagon_spot(w)
		if w >= 0:
			r.on = true
			bot_rides += 1
			return tr.wagon_spot(w)
		if int(wt[0]) != int(r.from) or float(wt[1]) < 0.4:
			_riding.erase(id)   # (it left without it)
			return Vector3.INF
		return tr.wagon_spot(int(r.wagon))
	if not (state in RIDE_STATES) or not f.is_on_floor() or at.y > 1.0:
		return Vector3.INF
	for tr: Node3D in trains:
		var wt: Array = tr.waiting()
		if int(wt[0]) < 0:
			continue
		var stamp := "%d/%d/%d" % [tr.get_instance_id(), int((float(tr.t) + float(tr.ahead)) / float(track.lap)), int(wt[0])]
		if String(_asked.get(id, "")) == stamp:
			continue   # (it made its mind up about this stop already)
		var best := -1
		var bd := (float(wt[1]) - 1.0) * 8.0   # (as far off as it can run before the train leaves, with a second in hand)
		for k in Train.WAGONS:
			var d: float = (tr.wagon_spot(k) as Vector3).distance_to(at)
			if d < bd:
				bd = d
				best = k
		if best < 0:
			continue
		_asked[id] = stamp
		bot_asks += 1
		var nx: int = tr.next_stop(int(wt[0]))
		# going somewhere: only when the next station is nearer it than the bot is. Looking round (its goal is anywhere
		# it hasn't been): any train
		var gain: float = at.distance_to(goal) - _stop_at(nx).distance_to(goal)
		if state != "explore" and gain < 0.0:
			bot_passed[0] += 1
			continue
		if randf() > RIDE_CHANCE:
			bot_passed[1] += 1
			continue
		var spot: Vector3 = tr.wagon_spot(best)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, spot + Vector3.UP * 0.9, 1))
		if not hit.is_empty() and not (hit.collider is AnimatableBody3D):
			bot_passed[2] += 1
			continue   # (a wall between them)
		_riding[id] = {"train": tr, "from": int(wt[0]), "off": nx, "wagon": best, "on": false}
		return spot
	return Vector3.INF

func _stop_at(i: int) -> Vector3:
	return track.at(float(track.stops[i][0]))

## (the checks) the rides' own facts
func ride_report() -> String:
	var names := PackedStringArray()
	for i in (track.stops as Array).size():
		names.append("%s at %.0f s" % [station_names[i], float(track.stops[i][2])])
	return "the train's loop %.0f m, a lap %.0f s (%s), two trains %.0f s apart; the truck's road %.0f m, a lap %.1f s; the biplane's loop %.0f m, a lap %.0f s at %.1f m/s; bots were near a waiting train %d times and boarded %d times, %.0f s aboard in all (let go: %d going the wrong way, %d by choice, %d a wall between)" % [
			track.length, track.lap, ", ".join(names), float(trains[1].ahead), road.length, road.lap, sky.length, sky.lap, sky.speed, bot_asks, bot_rides, bot_ride_secs, bot_passed[0], bot_passed[1], bot_passed[2]]

# ---------------------------------------------------------------- spawns, shops, spots

const SPAWN_SPOTS := [[-4.0, -58.0], [20.0, -58.0], [70.0, -12.0], [70.0, 6.0], [58.0, 58.0], [48.0, 60.0], [1.0, 60.0],
		[-42.0, 60.0], [-70.0, 30.0], [-70.0, 20.0], [-36.0, -16.0], [-22.0, -34.0]]

func _spawns_and_shops() -> void:
	for s in SPAWN_SPOTS:
		var x: float = s[0]
		var z: float = s[1]
		spawns.append({"x": x, "y": height(x, z), "z": z, "yaw": atan2(RUG.x - x, RUG.z - z)})   # (facing the rug: forward is (sin yaw, cos yaw))
	for s in [[2.0, RUG_H, 23.0, "the castle gate"], [62.0, 22.0, -40.0, "the desk"], [-59.0, 15.0, -8.0, "the bed"], [-20.0, 0.0, 47.0, "the dollhouse"]]:
		var p := Vector3(s[0], s[1], s[2])
		shops.append([p, String(s[3])])
		places["shop " + String(s[3])] = p

func height(x: float, z: float) -> float:
	return RUG_H if Vector2(x - RUG.x, z - RUG.z).length() < RUG_R else 0.0

## the highest piece's top under (x, z) below `below`, or the floor
func floor_at(x: float, z: float, below: float) -> float:
	var y := height(x, z)
	for b in kit.flat_tops:
		if x > b.position.x and x < b.end.x and z > b.position.z and z < b.end.z and b.end.y < below and b.end.y > y:
			y = b.end.y
	return y

## nothing solid where someone would stand at p, m clear all round
func _clear(p: Vector3, m: float) -> bool:
	var body := AABB(p + Vector3(-m, 0.25, -m), Vector3(m * 2.0, 1.9, m * 2.0))
	for b in kit.aabbs:
		if b.intersects(body):
			return false
	for s in shops:
		if (s[0] as Vector3).distance_to(p) < 3.0:
			return false
	return true

## something overhead within 13 m (the den, a room, a shelf): indoors
func _roofed(p: Vector3) -> bool:
	for b in kit.aabbs:
		if b.position.y > p.y + 2.0 and b.position.y < p.y + 13.0 and p.x > b.position.x and p.x < b.end.x and p.z > b.position.z and p.z < b.end.z:
			return true
	return false

## inside the castle's walls: indoors for the stars' share, and not the open ground Hide & Seek's jail looks for by the
## crown's stand (modes/jail.gd spot: it stood in the south gate's mouth, and its footprint is cut from the bots' map in
## every mode, so the gate was shut to them)
func _courtyard(p: Vector3) -> bool:
	return p.y < 1.0 and p.x > -8.0 and p.x < 12.0 and p.z > -4.0 and p.z < 16.0

## a spot every 3 m on every deck, clear of every piece: the floor's go to the ground's share (indoors where something
## roofs them), the high places' to the roofs' share
func _find_spots() -> void:
	for d in _decks:
		var kind := String(d[5])
		var step := 3.0 if float(d[4]) < 0.5 and kind == "" else 2.5
		var x: float = float(d[0]) + 1.0
		while x <= float(d[1]) - 1.0:
			var z: float = float(d[2]) + 1.0
			while z <= float(d[3]) - 1.0:
				var p := Vector3(x, maxf(float(d[4]), height(x, z)) if float(d[4]) < 0.5 else float(d[4]), z)
				if _clear(p, 0.55) and absf(floor_at(x, z, p.y + 1.0) - p.y) < 0.05:
					if kind == "top" or kind == "twin":
						top_spots.append(p)
						if kind == "twin":
							_twins.append(p)
					elif kind == "in" or _roofed(p) or _courtyard(p):
						inside_spots.append(p)
					else:
						ground_spots.append(p)
				z += step
			x += step

# ---------------------------------------------------------------- what the game asks a map's builder (level/maps.gd)

func bounds() -> Dictionary:
	return {"x0": -HX - 1.0 - TUN - 1.0, "x1": HX + 1.0, "z0": -HZ - 1.0, "z1": HZ + 1.0 + TUN + 1.0}

func warps() -> Array:
	return _warps

## the bots' navmesh: from the floor to the wardrobe's top
func nav_y() -> Vector2:
	return Vector2(-0.5, 53.0)

## nav-only layers inside the flights (the bake reads solids as their surfaces), and paths go round the pads: only a
## pad's own link crosses it
func nav_carve(src: NavigationMeshSourceGeometryData3D, _lv := 0.0) -> void:
	var sf: PackedVector3Array = kit.stair_fill()
	if not sf.is_empty():
		src.add_faces(sf, Transform3D())
	for p in pads:
		var c: Vector3 = (p as Node3D).global_position
		var r := 1.0
		src.add_projected_obstruction(PackedVector3Array([Vector3(c.x - r, 0, c.z - r), Vector3(c.x + r, 0, c.z - r), Vector3(c.x + r, 0, c.z + r), Vector3(c.x - r, 0, c.z + r)]), c.y - 0.5, 2.5, false)

func hiding_spots() -> Array:
	return inside_spots

func lift_links() -> Array:
	return _ladders

func twin_spots() -> Array:
	return _twins

## King of the Hill's stand: the top of the castle's keep
func crown_home(space: PhysicsDirectSpaceState3D) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(KEEP_TOP + Vector3.UP * 1.5, KEEP_TOP + Vector3.DOWN * 2.0, 1))
	return hit.position if not hit.is_empty() else KEEP_TOP

## Hide & Seek's pen: the castle's courtyard
func pen_at() -> Array:
	return [Vector3(2.0, RUG_H, 13.5), PI]

func tick(_dt: float, fighters: Array, game: Node) -> void:
	life.tick(_dt, fighters)
	if not _rides_in:
		if String(game.get("state")) == "loading":
			return
		_rides_in = true   # (the bots' map is baked: in go the rides, the robot and the marbles)
		for r in trains + [truck, plane, robot, marbles]:
			add_child(r)
		life.rides_in()   # (and the music box's turning stand)
	for r in trains + dangers:
		r.fighters = fighters
	knocks.game = game

func reset_match() -> void:
	_riding.clear()
	_asked.clear()
	if _rides_in:   # every match starts with the trains at the same stations, the robot wound up, the marbles up their tower
		for r in trains + [plane] + dangers:
			r.reset()
	if knocks != null:
		knocks.reset()
	if life != null:
		life.reset()

func hit(_col: Object, _dmg: float, _dir: Vector3, _game: Node) -> bool:
	return false

func blast(_at: Vector3, _radius: float, _game: Node) -> void:
	pass

## (audio/surfaces.gd) underfoot on anything that says nothing of itself (a jump pad, a crate): the room's wood
func step_at(_p: Vector3) -> String:
	return "wood"

## what a shot hit is made of: a wooden room of wooden and plastic toys
func surface(n: Node, _normal: Vector3) -> String:
	return "wood" if n.has_meta("finish") else ""

## (the bots: fighter/bot_brain.gd asks, as on the Valley for its dragon) where to step to out of a toy's way: off the
## truck's road as it comes, away from the robot's stamp, off a jack-in-the-box's mat while its tune plays, out of the
## marbles' lane; Vector3.INF with nothing coming
func escape_for(f: Node) -> Vector3:
	if not _rides_in or not f.is_on_floor():
		return Vector3.INF
	for d in dangers:
		var to: Vector3 = d.danger_for(f)
		if to != Vector3.INF:
			bot_dodges += 1
			return to
	return Vector3.INF

## the start screen's backdrop: slow camera moves round the room
func backdrop_shots() -> Array:
	return [
		[Vector3(-30, 44, -40), Vector3(-10, 44, -46), Vector3(10, 6, 14), Vector3(14, 6, 16), 12.0],
		[Vector3(40, 3.0, 34), Vector3(30, 3.4, 30), Vector3(2, 9, 6), Vector3(2, 10, 6), 11.0],
		[Vector3(60, 28, -30), Vector3(52, 30, -24), Vector3(-40, 14, -30), Vector3(-44, 14, -24), 11.0],
		[Vector3(26, 50, 52), Vector3(18, 50, 50), Vector3(0, 4, 0), Vector3(-6, 4, -4), 10.0],
	]

## the minimap's picture: the room's floor
func minimap_image(px_per_m: int) -> Image:
	var b := bounds()
	return MinimapPlan.ground(float(b.x0), float(b.z0), int(float(b.x1) - float(b.x0)), int(float(b.z1) - float(b.z0)), px_per_m,
			func(x: float, z: float) -> float: return 1.0 if absf(x) < HX and absf(z) < HZ else -1.0, 0.0,
			Color(0.42, 0.36, 0.28, 0.6), Color(0.5, 0.43, 0.33, 0.7), 2.0)

## the minimap's solid pieces: every footprint over a metre square and a metre tall
func minimap_blocks() -> Array:
	var out: Array = []
	for b in kit.aabbs:
		if b.size.y > 1.0 and b.size.x * b.size.z > 1.0 and b.position.y < 30.0:
			out.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	return out

# ---------------------------------------------------------------- the checks (phase 1: measured)

## which part of the room p is in (the bots' match: time in each): the deck under them, or the floor
func area_of(p: Vector3) -> String:
	var best := "floor"
	var best_y := -1.0
	for d in _decks:
		var y: float = d[4]
		if String(d[6]) != "floor" and p.x >= float(d[0]) and p.x <= float(d[1]) and p.z >= float(d[2]) and p.z <= float(d[3]) and y <= p.y + 0.6 and y > best_y:
			if y > 0.5 or String(d[5]) == "in":
				best_y = y
				best = String(d[6])
	if best == "floor" and p.y < 1.0 and _roofed(Vector3(p.x, 0.0, p.z)) and p.x < -43.0 and p.z < -3.0:
		best = "den"
	if best == "floor" and Vector2(p.x - RUG.x, p.z - RUG.z).length() < RUG_R:
		best = "rug"
	return best

## the bots' ways between the places, by their map: metres and seconds at a run (a zip or a pad counted as its line)
func routes(map: RID) -> PackedStringArray:
	var out := PackedStringArray()
	var from := ["shop the castle gate", "the den", "shop the dollhouse"]
	for a in from:
		for b in places:
			if b != a:
				out.append(_route(map, String(a), String(b)))
	# every star and weapon spot must be somewhere the bots' map reaches (a bot sent after one it can't get to rides the
	# nearest zip up and down for the whole match)
	var gate: Vector3 = places["shop the castle gate"]
	var miss := {}
	var eg := PackedStringArray()
	var n := 0
	var all := 0
	for list: Array in [ground_spots, inside_spots, top_spots]:
		for p: Vector3 in list:
			all += 1
			var path := NavigationServer3D.map_get_path(map, gate, p, true)
			if path.is_empty() or (path[path.size() - 1] as Vector3).distance_to(p) > 1.5:
				n += 1
				var k := area_of(p)
				miss[k] = int(miss.get(k, 0)) + 1
				if eg.size() < 12:
					eg.append("(%.1f, %.1f, %.1f)%s" % [p.x, p.y, p.z, "" if path.is_empty() else " its path ends at %s" % str((path[path.size() - 1] as Vector3).snappedf(0.1))])
	out.append("spots the bots' map doesn't reach from the castle gate: %d of %d %s %s (want 0, or the one under Hide & Seek's jail)" % [n, all, miss, ", ".join(eg)])
	return out

func _route(map: RID, a: String, b: String) -> String:
	var pa: Vector3 = places[a]
	var pb: Vector3 = places[b]
	var path := NavigationServer3D.map_get_path(map, pa, pb, true)
	if path.is_empty() or (path[path.size() - 1] as Vector3).distance_to(pb) > 2.5:
		return "%s -> %s: NO WAY (ends %.1f m short)" % [a, b, (path[path.size() - 1] as Vector3).distance_to(pb) if not path.is_empty() else -1.0]
	var m := 0.0
	for i in range(1, path.size()):
		m += path[i].distance_to(path[i - 1])
	return "%s -> %s: %.0f m, %.0f s" % [a, b, m, m / 8.6]

## what each perch sees: the share of the floor's spots, of the indoor spots, and which other perches
func sight(space: PhysicsDirectSpaceState3D) -> PackedStringArray:
	var out := PackedStringArray()
	for k in perches:
		var eye: Vector3 = (perches[k] as Vector3) + Vector3.UP * 1.9
		var seen := [0, 0]
		var sets: Array = [ground_spots, inside_spots]
		for i in 2:
			for p in sets[i]:
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, (p as Vector3) + Vector3.UP * 1.2, 1)).is_empty():
					seen[i] += 1
		var others := PackedStringArray()
		for o in perches:
			if o != k and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, (perches[o] as Vector3) + Vector3.UP * 1.5, 1)).is_empty():
				others.append(String(o).substr(0, 1))
		out.append("%s (%.0f m): sees %d%% of the open floor's spots, %d%% of the indoor ones, and perches %s" % [k, eye.y - 1.9,
				roundi(100.0 * seen[0] / maxf(1.0, ground_spots.size())), roundi(100.0 * seen[1] / maxf(1.0, inside_spots.size())), ", ".join(others)])
	return out
