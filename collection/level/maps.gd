extends RefCounted
## The maps (Lighthouse Cove plan, phase 1, 10 Dec): every map the game knows, in the start screen's order (and Next
## map's), with its name, its words for the menus, loading screen, tips and HUD, its look and the files to read ahead.
## A new map is one more entry here, plus its builder ("site"): a Node3D script that LevelBuilder makes, adds and awaits
## `build(level)` on, and then sets as `level.site`. The game asks a site for:
##   spawns [{x, y, z, yaw}], shops [[Vector3, name]], ground_spots / inside_spots / top_spots (Array[Vector3]: where
##   stars and weapons go; top_spots are the roofs' and rock tops' share), zips (vertical zips: {box, n, over}),
##   bounds() {x0, x1, z0, z1}, warps() (one-way bot links: {a, b, t, c}), step_links() (if it has stepping rocks: one-way
##   bot links up them, [from, to, cost]), via_links() (if a place is reached by way of a perch the bots' map has no floor
##   on, a tree's top: one-way bot links [take-off, perch, landing, cost]), lift_links() (its lifts and ladders, as the Mansion's layout lists them),
##   twin_spots() (if it has spots where a star always comes as two), height(x, z), floor_at(x, z, below),
##   nav_y() Vector2(lowest, height) for the bots' navmesh, slope (degrees you walk up), climb_help (pull-up onto
##   ledges, and the bots' ledge links), minimap_image(px_per_m) (land and water), minimap_blocks() (its pieces' footprints, Rect2 x by z,
##   drawn as one smooth outline: ui/minimap_plan.gd), minimap_marks() (if it has landmarks: [[Vector3, "lighthouse" / "mill" /
##   "fort"]], ui/minimap.gd), backdrop_shots(), crown_home(space) (King of the
##   Hill's stand), pen_at() ([spot, yaw]: Hide & Seek's pen), tick(dt, fighters, game), reset_match(), hit(col, dmg, dir, game) -> bool (a shot hit something of
##   its own, like a tree), blast(at, radius, game), surface(node, normal) -> String ("" for the game's own guess), and
##   escape_for(fighter) -> Vector3 (where a bot runs from a danger of its own, Vector3.INF for none); and, if it has
##   rides a bot may take, ride_for(fighter, goal, state) -> Vector3 (the spot to walk to or stand on while it boards
##   and rides, Vector3.INF to go its own way: fighter/bot_brain.gd asks every tick).
## The Mansion has no site: it's built by LevelBuilder itself from its layout (level.site stays null).

const ORDER := ["mansion", "valley", "cove"]

## maps being built: not in the start screen's list, Random or Next map in a build players get; a run from the editor
## lists them after the others, and `--map=<name>` or a check's "map" plays one anywhere
const BUILDING := ["toybox"]

const INFO := {
	"mansion": {
		"name": "The Mansion",
		"site": "",
		"building": "Building the house",
		"label": "THE MANSION",
		"stars": "Find 10, hidden around the house and on the roof",
		"shop": "Hold 10 and stand at the open shop; three lawn corners or the roof, you only see which up close, and it moves every minute",
		"shop_hint": "Find the open shop (a lawn corner or the roof) and cash in",
		"blurb": "A bat, then whatever you find. Find 10 of the gold stars hidden in the house, then get outside to the open shop and cash them in: first to cash in wins.",
		"goal": "Start with a bat · find 10 hidden stars · cash them in at the shop outside · first to cash in wins",
		"stars_where": "around the house",
		"crown_where": "in the grand hall",
		"crown_where_long": "in the grand hall, in the middle of the house",
		"pen_where": "at the jail in the grand hall",   # (the pen moved to the jail's door, 14 Dec)
		"tip_move": "Get into the house: the stars are inside and up on the roof.",
		"shops_where": "on three lawn corners and the roof",
		"shops_where_short": "shops (three lawn corners and the roof)",
		"look": {"bounce": 1.2, "contrast": 1.05, "saturation": 1.04},
		"files": ["res://level/", "res://props/"],
		"own_dir": "",
	},
	"valley": {
		"name": "The Valley",
		"site": "res://level/valley.gd",
		"building": "Building the valley",
		"label": "THE VALLEY",
		"stars": "Find 10, hidden round the valley: in the cabins, the barn and the mill, out in the open and on the rocks you zip up",
		"shop": "Hold 10 and stand at the open shop; one of four round the valley, you only see which up close, and it moves every minute",
		"shop_hint": "Find the open shop and cash in",
		"blurb": "A bat, then whatever you find. Find 10 of the gold stars hidden round the valley, then get to the open shop and cash them in: first to cash in wins.",
		"goal": "Start with a bat · find 10 hidden stars · cash them in at the open shop · first to cash in wins",
		"stars_where": "round the valley",
		"crown_where": "on the Fort's roof",
		"crown_where_long": "on the Fort's roof, in the pond",
		"pen_where": "at the jail by the Fort",
		"tip_move": "Head out across the valley: the stars are in the buildings, out in the open and up on the rocks.",
		"shops_where": "round the valley",
		"shops_where_short": "round the valley",
		"minimap_m": "90",   # the minimap's width in metres (60 when a map doesn't say; Pete, 18 Dec, the review's M7)
		"shop_next": "nearer",   # when the shop moves, one of the nearer two of the other three (Pete, 18 Dec: they're 80-117 m apart)
		# (Pete, 4 Dec: "Valley looks washed out") less real-time bounce and a touch more contrast and colour (main.gd)
		"look": {"bounce": 0.4, "contrast": 1.1, "saturation": 1.08, "low_ambient": ["#97a3ab", 0.85], "medium_bounce": false},
		"files": ["res://level/valley/"],
		"own_dir": "res://level/valley/",
	},
	# (Lighthouse Cove, DESIGN.md §9c) golden hour all match: a low warm sun from the west-south-west, over the sea.
	# "sun": [pitch, yaw] in degrees (main.gd _apply_quality), "sun_colour", "sun_energy", "fog" (the haze), "sky_warm" and
	# "sky_warm_amt" (the low sky warmed round the sun, level/sky.gdshader); the other maps keep the default.
	# "medium_bounce" (any map, 18 Dec, the review's G6): false turns the real-time bounce light off on Medium too (the
	# Valley and the Cove: big and open, where it cost most), leaving the sky's light; High and Ultra keep it.
	# "low_ambient" (any map, 18 Dec): [colour, energy], the flat ambient on Low, which has no bounce light; the house's
	# warm grey ["#a8a399", 1.0] when a map doesn't say. The Valley's and the Cove's are cooler and a little lower, a sky's
	# fill, so their shadows keep some depth
	"cove": {
		"name": "Lighthouse Cove",
		"site": "res://level/cove.gd",
		"building": "Building the cove",
		"label": "LIGHTHOUSE COVE",
		"stars": "Find 10, hidden round the cove: in the cottages, the pub and the sea caves, on the beach and the quay, on the roofs and up the lighthouse",
		"shop": "Hold 10 and stand at the open shop; one of four round the cove, you only see which up close, and it moves every minute",
		"shop_hint": "Find the open shop and cash in",
		"blurb": "A bat, then whatever you find. Find 10 of the gold stars hidden round the cove, then get to the open shop and cash them in: first to cash in wins.",
		"goal": "Start with a bat · find 10 hidden stars · cash them in at the open shop · first to cash in wins",
		"stars_where": "round the cove",
		"crown_where": "on the bandstand",
		"crown_where_long": "on the bandstand, on the harbour green",
		"pen_where": "at the jail by the bandstand",
		"tip_move": "Head into the village and down to the beach: the stars are in the cottages and the caves, out on the sand and up on the roofs.",
		"shops_where": "round the cove",
		"shops_where_short": "round the cove",
		"minimap_m": "90",
		"look": {"bounce": 0.35, "contrast": 1.1, "saturation": 1.1, "medium_bounce": false, "sun": [-13.0, -68.0], "sun_colour": "#ffb877", "sun_energy": 1.85, "fog": 0.00045, "fog_colour": "#ffd9b0", "sky_warm": "#ffc48e", "sky_warm_amt": 0.85, "low_ambient": ["#9a98a6", 0.8]},
		"files": [],
		"own_dir": "res://level/cove/",
	},
	# (Toybox, DESIGN.md §9d; docs/collection/plan_toybox.md) its words are first drafts. Its look (plan phase 4): a
	# sunny late afternoon, the sun low and warm from the window's side (the north wall), heading south and a little
	# west, so the beam through the window (level/toybox_look.gd lights(), which reads "sun") lies across the north
	# floor and the castle
	"toybox": {
		"name": "Toybox",
		"site": "res://level/toybox.gd",
		"building": "Building the bedroom",
		"label": "TOYBOX",
		"stars": "Find 10, hidden round the bedroom: in the castle, the box fort and the dollhouse, under the bed, out on the floor and up on the furniture",
		"shop": "Hold 10 and stand at the open shop; one of four round the bedroom, you only see which up close, and it moves every minute",
		"shop_hint": "Find the open shop and cash in",
		"blurb": "A bat, then whatever you find. Find 10 of the gold stars hidden round the bedroom, then get to the open shop and cash them in: first to cash in wins.",
		"goal": "Start with a bat · find 10 hidden stars · cash them in at the open shop · first to cash in wins",
		"stars_where": "round the bedroom",
		"crown_where": "on the castle's keep",
		"crown_where_long": "on the castle's keep, in the middle of the rug",
		"pen_where": "at the jail by the castle",
		"tip_move": "Head for the castle on the rug: the stars are in the toys, under the bed, out on the floor and up on the furniture.",
		"shops_where": "round the bedroom",
		"shops_where_short": "round the bedroom",
		"minimap_m": "90",   # (the Valley's size: the big maps' width, Pete, 18 Dec)
		"look": {"bounce": 0.5, "contrast": 1.06, "saturation": 1.06, "sun": [-38.0, 165.0], "sun_colour": "#ffeed8", "sun_energy": 0.8, "fog": 0.0004, "low_ambient": ["#b3a898", 0.95]},
		"files": [],
		"own_dir": "res://level/toybox/",
	},
}

## the start screen's Random (Pete, 10 Dec: "Add a random option to map selection in the menu, it should be last after
## the 2 maps"): not a map, one of ORDER drawn when Play is pressed (main.gd random_map); only its name and blurb
const RANDOM := {"name": "Random", "blurb": "A bat, then whatever you find. Find 10 of the gold stars hidden round the map, then get to the open shop and cash them in: first to cash in wins. The map's drawn when you press Play."}

static func has(map: String) -> bool:
	return INFO.has(map)

## the map's own words (the names above), or "" for one it doesn't have
static func text(map: String, what: String) -> String:
	if map == "random":
		return String(RANDOM.get(what, ""))
	return String((INFO.get(map, INFO.mansion) as Dictionary).get(what, ""))

static func name_of(map: String) -> String:
	return text(map, "name")

## the map after this one, round the list (Next map)
static func next(map: String) -> String:
	return ORDER[(ORDER.find(map) + 1) % ORDER.size()]

## its builder's script, or null for the Mansion (built by LevelBuilder itself)
static func site_script(map: String) -> Script:
	var p := text(map, "site")
	return load(p) as Script if p != "" else null

static func look(map: String) -> Dictionary:
	return (INFO.get(map, INFO.mansion) as Dictionary).look

## [name, title] pairs for the start screen's Map row: every map, then Random last
static func choices() -> Array:
	var out: Array = []
	for m in ORDER:
		out.append([m, name_of(m)])
	if OS.has_feature("editor"):
		for m in BUILDING:
			out.append([m, name_of(m) + " (grey box)"])
	out.append(["random", String(RANDOM.name)])
	return out
