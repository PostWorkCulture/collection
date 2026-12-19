extends Node
## A bot (DESIGN §7). It drives the same Fighter you do, through the same inputs, so it obeys the same physics,
## weapons and rules. It plays by its own information: it only knows about a star or weapon it has actually seen
## (in line of sight, within 9 m on Easy / 15 m Normal / 20 m Hard, under 4 m up or down, checked every 0.3 s) and
## remembers it until it's gone. It sees other players in line of sight; marked players (8+ stars) are always
## known. It hears gunshots and punches and may go and look.
## Each think (every 0.3 s), in order:
##   1. holding 10 stars → run for the shop (fighting only what blocks the way). It learns which of the four is open
##      from the minimap's ping as you do (at once with 10 stars, then every 10 s; Pete, 11 Dec), or by coming within
##      10 m of it (Pete, 30 Nov). When the shop moves, everything it knew is stale until the next ping, except that the
##      old one is now closed; meanwhile it checks the corners it hasn't ruled out, best tour first.
##   2. an enemy in its face (under 7 m with fists or a bat, under 13 m with a gun) → fight
##   3. the nearest known star or weapon (distance = across + 3 × up/down; weapons count 4 m closer when it's
##      unarmed; no gun pickups while armed, no bat if it has one)
##   4. a roof check is due (every 40–70 s) → up a roof zip to a random roof spot
##   5. something it heard → go and look
##   6. nothing → explore the house: a random indoor spot 8–32 m away (a roof spot 30% of the time, up a roof zip;
##      40% once on the roof), re-picked after 10–16 s or on arrival
## It keeps shooting at anyone further off while moving. Targets: nearest and visible first, then whoever just hurt
## it, downed players (to finish), its current target, revenge (not on Easy), plus a lean of 1.5 × stars towards the
## leader. Difficulty numbers (reaction, aim error, headshot chance, turn speed, firing rhythm, damage) are the web
## game's. Styles come from the web game's Rumble pool and are picked at random each match, hidden.

const Weapons := preload("res://weapons/weapons.gd")
const Ziplines := preload("res://ziplines/ziplines.gd")
const BatThrow := preload("res://game/modes/bat_throw.gd")

const DIFF := {
	# (Easy, 18 Dec, the review's P2: its gun bursts came 2.7–4.6 s apart, past the 2 s before you heal, so a gun bot
	# couldn't down you, while its bat swung flat out, 32 damage a second; now bursts 1.1–2.1 s apart, aim err 8 (was
	# 10, rof 2.1, pause 1.3–2.2), and "swing": a bat or fist swing no sooner than 1.7× the weapon's rate)
	"easy": {"react": 2.2, "err": 8.0, "head": 0.0, "turn": 2.0, "sight": 9.0, "hear": 0.4, "revenge": false, "rof": 1.6, "burst": 2, "pause": [0.7, 1.3], "dmg": 0.7,
		"cover": 0.5, "flank": false, "ambush": 0.0, "clear": 8.0, "dodge": 0.4, "potshot": 10.0, "contest": 0.4, "lead": 0.0, "feet": false, "swap": false, "swing": 1.7},
	"normal": {"react": 0.8, "err": 3.6, "head": 0.08, "turn": 5.2, "sight": 15.0, "hear": 0.7, "revenge": true, "rof": 1.4, "burst": 5, "pause": [0.5, 1.0], "dmg": 1.0,
		"cover": 1.0, "flank": true, "ambush": 0.45, "clear": 12.0, "dodge": 1.0, "potshot": 14.0, "contest": 0.7, "lead": 0.7, "feet": false, "swap": true},
	"hard": {"react": 0.4, "err": 1.6, "head": 0.26, "turn": 10.0, "sight": 20.0, "hear": 0.9, "revenge": true, "rof": 1.15, "burst": 8, "pause": [0.2, 0.45], "dmg": 1.0,
		"cover": 1.0, "flank": true, "ambush": 0.6, "clear": 16.0, "dodge": 1.3, "potshot": 20.0, "contest": 0.7, "lead": 1.0, "feet": true, "swap": true},
}
## The Bots 2.0 tactics scale with the level too (AAA phase 7, 1 Dec; Pete: "scale the difficulty levels"; Normal is as
## tuned): cover = × its caution (and on Easy a bat under fire doesn't run for cover), flank = flankers and hunters circle
## and bats curve in at guns, ambush = chance a lurker waits by a doorway, clear = how far out it fights people off at the
## shop before cashing in, dodge = × DODGE, potshot = how far it shoots while busy with something else,
## contest = chance it goes after someone heading for the shop with 10 stars (Pete, 1 Dec: shop fights)
## (tier 2, 15 Dec) lead = how much of a moving target's run a bolt or rocket is aimed ahead by (_lead), feet = a
## rocket at the ground under them, not their chest (a near miss still catches them), swap = it changes its gun for a
## better one lying about (_wants_swap).
## strafe = side-to-side while fighting, jump = chance per second of a hop, react/err scale the difficulty values.
## Calmer than 1v1's (Pete, 1 Dec: "calmer"; they were 0.1–0.35 hops a second and quick jukes): a hop now and then, and
## a dodge hop just after being hit (DODGE)
const STYLES := {
	"rusher": {"strafe": 1.15, "jump": 0.1, "react": 0.75, "err": 1.25},     # charges straight in
	"lurker": {"strafe": 0.8, "jump": 0.02, "react": 0.85, "err": 1.0},      # holds still until you're within 13 m, then springs
	"flanker": {"strafe": 1.0, "jump": 0.04, "react": 0.95, "err": 1.0},     # comes at you from the side
	"duelist": {"strafe": 0.9, "jump": 0.03, "react": 1.0, "err": 1.0},      # strafes and trades shots at mid range
	"hunter": {"strafe": 0.95, "jump": 0.04, "react": 0.9, "err": 1.0},      # keeps tracking where it last saw you
	"breacher": {"strafe": 1.05, "jump": 0.08, "react": 0.8, "err": 1.1},    # closes in hard
}
const DODGE := 0.9             # chance a second of a hop in the half second after a hit (to throw off aim)
## Personalities (AAA phase 7; Pete, 1 Dec: each character's look matched to a play style, Claude's pick, his to change):
## style; aggro = how far out it picks a fight (× the fight range); caution = health it falls back to cover at (share of
## 100); roof = how keen it is on the roof (× the roof chances)
const PERSONALITIES := {
	"wednesday": {"style": "lurker", "aggro": 0.85, "caution": 0.45, "roof": 0.8},      # deadpan, waits in the dark
	"lilpink": {"style": "rusher", "aggro": 1.2, "caution": 0.2, "roof": 1.0},          # bubbly, straight in
	"northwest": {"style": "duelist", "aggro": 1.0, "caution": 0.35, "roof": 1.0},      # cool, trades shots
	"johnnyrotten": {"style": "breacher", "aggro": 1.3, "caution": 0.15, "roof": 0.7},  # punk, picks every fight
	"emobunny": {"style": "hunter", "aggro": 0.95, "caution": 0.4, "roof": 0.9},        # broods, follows you
	"glitch": {"style": "duelist", "aggro": 1.05, "caution": 0.3, "roof": 1.3},         # precise, likes high ground
	"kitty": {"style": "flanker", "aggro": 1.0, "caution": 0.35, "roof": 1.2},          # a cat: round the side
	"puffa": {"style": "rusher", "aggro": 1.15, "caution": 0.25, "roof": 0.6},          # big jacket, charges
	"raven": {"style": "hunter", "aggro": 1.0, "caution": 0.4, "roof": 1.6},            # a bird: perches up high, stalks
	"toxic": {"style": "breacher", "aggro": 1.2, "caution": 0.2, "roof": 1.0},          # loud, closes in hard
	# the four made from the template (Pete, 4 Dec)
	"riptide": {"style": "flanker", "aggro": 1.05, "caution": 0.3, "roof": 1.1},        # a skater: loops round the side
	"jinx": {"style": "breacher", "aggro": 1.25, "caution": 0.2, "roof": 0.9},          # a little devil: straight at you
	"cosmo": {"style": "duelist", "aggro": 1.0, "caution": 0.35, "roof": 1.5},          # a space kid: up high, trades shots
	"rust": {"style": "hunter", "aggro": 0.9, "caution": 0.45, "roof": 0.7},            # a scout: tracks you, stays low
	# six more from three templates (Pete, 18 Dec)
	"frost": {"style": "lurker", "aggro": 0.9, "caution": 0.4, "roof": 1.1},            # ice cool: waits for you to come
	"blaze": {"style": "rusher", "aggro": 1.25, "caution": 0.15, "roof": 0.7},          # hot-headed, straight in
	"mint": {"style": "flanker", "aggro": 1.0, "caution": 0.35, "roof": 1.0},           # light on her feet: round the side
	"nova": {"style": "duelist", "aggro": 1.0, "caution": 0.3, "roof": 1.4},            # a star: up high, trades shots
	"hex": {"style": "hunter", "aggro": 1.05, "caution": 0.35, "roof": 1.2},            # a little witch: follows you
	"mocha": {"style": "breacher", "aggro": 1.15, "caution": 0.25, "roof": 0.8},        # steady: walks straight in
}
const THINK := 0.3
const SEE_FAR := 60.0          # how far it can spot another player
const MELEE_FIGHT := 7.0
const GUN_FIGHT := 13.0
const GUN_REACH := 32.0        # shoots at players this close while doing something else
const ROOF_EXPLORE := 0.3      # chance an explore spot is on the roof (from inside or the lawns)
const ROOF_STAY := 0.4         # chance of another roof spot once up there
const ROOF_EVERY := [40.0, 70.0]   # seconds between roof checks (the first after 15–45 s)
const SHOP_SEE := 10.0         # it can tell whether a shop is the open one from this close (the cue shows from 12 m)
## refill trips (Pete, 6 Dec: "Bots should occasionally go to refill their guns from the shop"): with a gun run dry and
## no gun in sight, it now and then heads for the shop (finding the open one as it does with 10 stars) to have it refilled
const REFILL_CHANCE := 0.35        # chance of a trip each time it weighs one
const REFILL_EVERY := [15.0, 25.0] # seconds between those (the first as soon as it runs dry)
const REFILL_GIVE_UP := 40.0       # a trip ends after this long, refilled or not

var difficulty := "normal"
var style := "duelist"
var game: Node = null

var f: CharacterBody3D             # the fighter it drives
var agent: NavigationAgent3D
var state := "explore"             # shop / fight / item / refill / roof / listen / explore
var goal := Vector3.INF
var target: Node = null
var seen := {}                     # item → where it was when seen
var visible_foes: Array = []   # foes it can see right now (a clear line): what it aims and fires at
var known_foes: Array = []     # those plus the marked, wherever they are (review, 2 Dec: it shot marked players through walls)
var killer: Node = null            # who eliminated it last (revenge)
var _d: Dictionary
var _s: Dictionary
var _think_t := 0.0
var _gadget_t := 2.0
var _explore_t := 0.0
var _roof_t := 0.0                 # time to the next roof check
var _roof_goal := Vector3.INF      # the roof spot of the check under way
var _roof_left := 0.0
var _refill_t := 0.0               # time to the next refill weighing (while its gun is dry)
var _refill_left := 0.0            # > 0: on a refill trip
var refill_trips := 0              # (the checks) trips started
var refill_chance := REFILL_CHANCE # (the checks set it)
var _floor_y := 0.0                # height it last stood at (a big change means it fell or rode: plan again)
var _shop_known := -1             # the open shop, once it has been close enough to see it (-1: doesn't know)
var _shops_checked := {}           # shop index → true: corners it has seen are closed since the shop last moved
const CLEAR_MAX := 5.0             # (the cash-in runs) seconds it fights people off at the shop before cashing in anyway
var _clear_t := 0.0
const HEAL_HP := 70.0              # (the cash-in runs) a carrier hurt below this heals before the run
const HEAL_CLEAR := 25.0           # ... when nobody is in sight this close
const HEAL_MAX := 8.0              # ... for this long at most (then it goes anyway)
var _heal_at := Vector3.INF
var _heal_left := HEAL_MAX
var heals := 0                     # (the checks) carriers that stopped to heal before the run
const PING_EVERY := 10.0           # the minimap's shop ping with 10 stars (ui/minimap.gd SHOP_EVERY)
var _ping_t := 0.0
var pings := 0                     # (the checks) shop pings it heard
var _corner := -1                  # the corner it's on its way to check (picked by _pick_corner)
var _corner_until := 0.0           # when to weigh the corners again (where it stands has changed)
var _heard := Vector3.INF
var _heard_t := 0.0
var _last_seen := {}               # foe → [position, time]
var _react_t := 0.0                # time spent looking at the current target before it may fire
var _swing_t := 0.0                # (Easy, 18 Dec) till its next bat or fist swing may start
var _burst_left := 0
var _pause_t := 0.0
var _strafe_dir := 1.0
var _strafe_t := 0.0
var _stuck_t := 0.0
var _rides := -1                   # whether this map's builder has rides for the bots (ride_for): -1 not looked yet
var _last_pos := Vector3.ZERO
var _aim_err := Vector2.ZERO
var _aim_head := false
var _label: Label3D
var _path_mesh: MeshInstance3D
var _side := 1.0
var _ladder_t := 0.0
var _wiggle_t := 0.0
var _wiggle_dir := Vector3.ZERO
var _p: Dictionary = PERSONALITIES["northwest"]   # its personality (by character)
var _dodge_t := 0.0                # just hit: a dodge hop may come
var _cover := Vector3.INF          # where it's falling back to, out of its attacker's sight (AAA phase 7)
var _cover_t := 0.0
var _cover_cd := 0.0               # no cover found: don't look again for a moment
var cover_uses := 0                # (counted for the checks)
var _ambush_face := Vector3.INF    # a lurker waiting beside a doorway: the doorway it watches
var ambushes := 0
var window_trips := 0
var window_kinds := {}             # (the checks) "up out", "in", "out" → count
var _in_window := false
var shop_clears := 0               # (the checks) times it fought someone off at the shop before cashing in
var replans := 0                   # (the checks) paths planned again because they started on another floor
var _clearing := false
## shop fights (Pete, 1 Dec: "when someone has 10 stars they are heading for a shop!"): when a player holds 10, each bot
## decides once whether to stop them at the shop ("guard", its level's contest chance) or leave them to it and keep
## collecting (""). A guard that knows which shop is open waits 5–9 m off it, watching it; one that doesn't follows the
## carrier about 12 m back (they're going there), holding fire on the way unless they start it. Once the carrier is
## within 20 m of the open shop, every guard goes in at them (shooting from 32 m), unless someone else is in its face.
## Chasing carriers to fight them anywhere was tried and taken out: whoever killed one picked up all 10 and was the
## next, and matches stalled; waiting at the shop alone hardly ever met them (the carrier found it first)
const SHOP_FIGHT := 20.0
const TAIL := 12.0
var _carrier: Node = null          # the 10-star player it last decided about
var _contest := ""
var _guard := Vector3.INF          # its waiting spot by the open shop
var _guard_shop := -1              # the shop that spot is by
var contests := {"guard": 0, "no": 0}   # (the checks) what it decided, per carrier
var shop_fights := 0               # (the checks) carriers it fought within 15 m of the open shop (once each)
var _fought_carrier := false
## chasing (Pete, 4 Dec: "following/tracking you and each other on to roofs, cliffs, bridges, houses and zips"): once in
## a fight, it goes after that player when they get away, to where it last saw them (up the rocks, onto a roof, across a
## bridge or a zip: the route takes it), for CHASE seconds after losing sight of them (hunters twice as long)
const CHASE := 5.0
var _chase_foe: Node = null
var chases := 0                    # (the checks) chases started
var ledge_jumps := 0               # (the checks) jumps at a ledge on its route
var link_jumps := 0                # (the checks) jumps a link on its route asked for (11 Dec: collection_game._ledge_links' kinds)
var double_jumps := 0              # (the checks) second jumps in the air on one
var _try_link: NavigationLink3D    # the jump link it last took off on, how many times, since when (_link_try)
var _try_n := 0
var _try_t := 0.0
var _jump_was := false             # it pressed jump last tick (a press only counts when it wasn't held)
var _walk_lk: NavigationLink3D     # the walked link (a drop, a step across) it's on, and for how long on its feet
var _walk_t := 0.0
var _replan_t := 0.0               # when to plan its route again after shutting a link (the map takes a tick to drop it)
var _via_leap := false             # (a "via" link) it has jumped off the perch for the landing
var _via_lk: NavigationLink3D      # the "via" link it's part way along, and since when: its route is planned afresh
var _via_t := 0.0                  # when it lands on the perch (a new floor), from ground the perch isn't part of

func _ready() -> void:
	f = get_parent()
	_d = DIFF.get(difficulty, DIFF["normal"])
	set_personality(String(f.character) if f.character != "" else String(f.display_name).to_lower().replace(" ", ""))
	f.dmg_mul = float(_d.dmg)
	f.can_headshot = difficulty != "easy"
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.8
	agent.target_desired_distance = 1.0
	agent.path_max_distance = 3.0
	agent.radius = 0.45
	agent.height = 2.0
	if game and game.level and game.level.site:
		agent.path_search_max_polygons = 0   # (a map with its own builder) no cap: the open valley has far more than the 4096 searched by default
	f.add_child.call_deferred(agent)
	_side = 1.0 if randf() < 0.5 else -1.0
	_think_t = randf() * THINK
	_roof_t = randf_range(15.0, 45.0)
	if game:
		game.noise.connect(_on_noise)
		game.shop_moved.connect(_on_shop_moved)
	f.died.connect(func(src): killer = src; seen.clear())
	f.hurt.connect(func(_a, _src, _h): _dodge_t = 0.5)
	f.took_out.connect(_on_took_out)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 28
	_label.outline_size = 6
	_label.position.y = 2.9
	_label.visible = false
	f.add_child.call_deferred(_label)
	_path_mesh = MeshInstance3D.new()
	_path_mesh.top_level = true
	_path_mesh.mesh = ImmediateMesh.new()
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(1, 0.8, 0.2)
	pm.no_depth_test = true
	_path_mesh.material_override = pm
	_path_mesh.visible = false
	f.add_child.call_deferred(_path_mesh)

## its personality from its character (and the style that goes with it); a character swap (character select) calls it again
func set_personality(cid: String) -> void:
	_p = PERSONALITIES.get(cid, {"style": style, "aggro": 1.0, "caution": 0.3, "roof": 1.0})
	style = String(_p.style)
	_s = STYLES.get(style, STYLES["duelist"])

func set_difficulty(d: String) -> void:
	difficulty = d
	_d = DIFF.get(d, DIFF["normal"])
	f.dmg_mul = float(_d.dmg)
	f.can_headshot = d != "easy"

## ---- a cheer after an elimination (15 Dec, "emotes in play"): when nobody else is in sight within CHEER_CLEAR m, a
## bot sometimes stops where it is and celebrates for a second or two (more often on Easy, seldom on Hard). A hit
## ends it at once.
const CHEER_CLEAR := 22.0
const CHEER_CHANCE := {"easy": 0.65, "normal": 0.45, "hard": 0.2}
const CHEERS := ["cel_cheer", "cel_flex", "cel_arms_back", "dance_raise_roof", "dance_shimmy"]
var _cheer_t := 0.0
var _cheer_on := false
var cheers := 0                    # (the checks)
func _on_took_out(victim: Node) -> void:
	if not f.alive or f.downed or game == null or not game.fighting() or randf() > float(CHEER_CHANCE.get(difficulty, 0.4)):
		return
	for o in game.fighters:
		if o != f and o != victim and o.alive and o.global_position.distance_to(f.global_position) < CHEER_CLEAR \
				and _sees(f.eye_pos(), o.eye_pos()):
			return
	_cheer_t = 2.4
	_cheer_on = false

## true while it stands and cheers (nothing else is done that step)
func _cheer(dt: float) -> bool:
	if _cheer_t <= 0.0:
		return false
	_cheer_t -= dt
	var over: bool = _cheer_t <= 0.0 or _now() - f.last_hurt < 0.3 or f.downed or (_cheer_on and not f.emoting())
	if not over and not _cheer_on and f.is_on_floor() and Vector2(f.velocity.x, f.velocity.z).length() < 0.6:
		_cheer_on = f.emote_now(CHEERS.pick_random())   # (once it has come to a stop)
		if _cheer_on:
			cheers += 1
	if over:
		_cheer_t = 0.0
		f.stop_emote()
		return false
	f.in_move = Vector2.ZERO
	f.in_fire = false
	f.in_aim = false
	return true

func _now() -> float:
	return f._now()   # (the fighter's match time, still while paused; 16 Dec, was the PC's clock)

# ---------------------------------------------------------------- senses

func _eye() -> Vector3:
	return f.eye_pos()

func _clear_line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return f.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## whether it can see from a to b: as _clear_line, but in Hide & Seek its covers' cloth is in the way too
## (covers/sheet.gd LAYER; Pete, 11 Dec: sheets as hiding spots)
const COVER_LAYER := 1 << 6
func _sees(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | (COVER_LAYER if game.hide_seek != null else 0))
	return f.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _items() -> Array:
	return game.stars + game.drops + game.bonus + game.pickups

func _perceive() -> void:
	var eye := _eye()
	var sight: float = _d.sight
	# forget what's gone or moved
	for it in seen.keys():
		if not is_instance_valid(it) or not it.active or it.global_position.distance_to(seen[it]) > 0.5:
			seen.erase(it)
	for it in _items():
		if not it.active or seen.has(it):
			continue
		var p: Vector3 = it.global_position
		var d := p - f.global_position
		var flat := Vector2(d.x, d.z).length()
		if absf(d.y) > 4.0 or flat > sight:
			continue
		# only in front of it (half of all round), like a person; anything within 4 m it hears or glimpses anyway
		# (AAA phase 7: the bots were finding stars behind them)
		if flat > 4.0 and Vector3(d.x, 0, d.z).normalized().dot(f.forward()) < 0.0:
			continue
		if _clear_line(eye, p + Vector3.UP * 1.0):
			seen[it] = p
	visible_foes.clear()
	known_foes.clear()
	var hs: Node = game.hide_seek   # (Hide & Seek: hiders fight nobody; seekers see only hiders, in the hunt, out to
	var see_far: float = SEE_FAR    # their difficulty's sight: plan_modes.md §2)
	if hs != null:
		if not hs.is_seeker(f) or hs.phase != "seek":
			return
		see_far = float(hs.SIGHT.get(difficulty, 15.0))
	for o in game.fighters:
		if o == f or not o.alive:
			continue
		if hs != null and (hs.is_seeker(o) or hs.is_jailed(o)):
			continue   # (nor the caught, in jail)
		var top: Vector3 = o.global_position + Vector3.UP * (0.4 if o.downed else (0.35 if o.lying else 1.4))
		var dist := eye.distance_to(top)
		var near: float = see_far * (LIE_SEEN if o.lying else 1.0)   # (Hide & Seek: a hider flat on the floor is seen less far)
		if dist > near and not (is_instance_valid(f.binos) and f.binos.sees_far(eye, top, near)):
			continue   # (a seeker with its binoculars up sees further, straight ahead: binoculars.gd)
		if o.marked:   # marked players are always known (§7: "seen" for tracking), but only shot at when really in sight
			known_foes.append(o)
			_last_seen[o] = [o.global_position, _now()]
			if _sees(eye, top):
				visible_foes.append(o)
			continue
		if dist > SEE_FAR:
			continue
		var to := (top - eye).normalized()
		var ahead := to.dot(f.aim_forward()) > 0.2 or dist < 5.0   # about 155° ahead, plus anything close (was 215° and 10 m)
		if ahead and _sees(eye, top):
			visible_foes.append(o)
			known_foes.append(o)
			_last_seen[o] = [o.global_position, _now()]
	# (Hide & Seek, Pete 13 Dec) a seeker looking through its binoculars tags a hider it sees in them, out to TAG_SIGHT
	# times its sight, for the others and itself (_tag_spot)
	if hs != null and is_instance_valid(f.binos) and f.binos.up() and hs.tag_look(f, see_far * TAG_SIGHT) != null:
		glass_sees += 1

func _on_noise(pos: Vector3, radius: float, src: Node) -> void:
	if src == f or not f.alive or f.global_position.distance_to(pos) > radius:
		return
	if randf() < float(_d.hear):
		_heard = pos
		_heard_t = 6.0

# ---------------------------------------------------------------- deciding

func _armed() -> bool:
	return f.gun_id != ""

## someone down with under 3 stars, outside Sniper Splat!: not worth finishing (AAA phase 7, kill pace: they finished
## everyone). (18 Dec: it was only scored down, so a bot with nobody else in view still picked them and shot them)
func _not_worth(o: Node) -> bool:
	return o.downed and int(o.stars) < 3 and game.splat == null   # (Splat Snipers: eliminations are the score)

func _pick_target() -> void:
	var best: Node = null
	var best_s := -1e9
	for o in known_foes:   # (marked ones too, wherever they are: it can go after them; aiming and firing need sight)
		if o.untouchable():
			continue   # (King of the Hill: only the king can be hurt, so only the king is worth a shot)
		if _not_worth(o):
			continue
		var dist: float = o.global_position.distance_to(f.global_position)
		var sc := -dist
		if f.last_by == o and _now() - f.last_hurt < 4.0:
			sc += 12.0
		if o.downed:   # (the rest of the downed carry stars, or it's Sniper Splat!)
			sc += 6.0
		if o == target:
			sc += 4.0
		if bool(_d.revenge) and o == killer:
			sc += 8.0
		sc += 1.5 * float(mini(o.stars, 10))
		if game.king != null and o == game.king.holder:   # (King of the Hill) the king is the chasers' first pick; the rest
			sc += 14.0 if game.king.chasing(f) else 4.0   # only lean that way, so a king isn't shot by the whole house
		if sc > best_s:
			best_s = sc
			best = o
	if best != target:
		_react_t = 0.0
		_burst_left = 0
		_new_aim_error()
	target = best

# ---------------------------------------------------------------- leading a moving target, swapping guns (tier 2, 15 Dec)

## seconds a bolt or rocket takes to fly `dist` m (weapons.gd's speed; a rocket's speeds up to its top speed)
static func flight_time(g: Dictionary, dist: float) -> float:
	var v0: float = float(g.get("speed", 0.0))
	if v0 <= 0.0:
		return 0.0
	if not g.has("accel"):
		return dist / v0
	var a: float = float(g.accel)
	var v1: float = float(g.max_speed)
	var t1 := (v1 - v0) / a
	var d1 := v0 * t1 + 0.5 * a * t1 * t1
	if dist <= d1:
		return (-v0 + sqrt(v0 * v0 + 2.0 * a * dist)) / a
	return t1 + (dist - d1) / v1

## how far ahead of a moving target a bolt or rocket has to be aimed to meet it: their run over the shot's flight, as
## much of it as the level leads by, and the bolt's drop. Nothing for bullets (they land at once) or on Easy.
func _lead(at: Vector3, who: Node) -> Vector3:
	var gid: String = f.current_weapon()
	if Weapons.is_melee(gid):
		return Vector3.ZERO
	var g: Dictionary = Weapons.stat(gid)
	if not g.get("proj", false):
		return Vector3.ZERO
	var t := flight_time(g, at.distance_to(_eye()))
	var v: Vector3 = who.velocity
	var off := Vector3(v.x, 0.0, v.z) * t * float(_d.lead)
	off.y += 0.5 * float(g.get("grav", 0.0)) * t * t
	return off

## the guns each style reaches for (weapons.gd's ids)
const LIKES := {
	"rusher": ["shotgun", "mp5", "uzi", "vector", "sting"],
	"breacher": ["shotgun", "rocket", "vector", "sting", "uzi"],
	"flanker": ["mp5", "uzi", "p90", "vector", "pistol"],
	"duelist": ["aug", "akm", "m4", "ump", "p90", "revolver"],
	"hunter": ["akm", "m4", "aug", "ump", "crossbow"],
	"lurker": ["crossbow", "shotgun", "revolver", "rocket"],
}
const SWAP_LOW := 0.34             # its gun counts as nearly spent under this share of a full load
const SWAP_DETOUR := 6.0           # a gun worth swapping for counts as this much further off than it is
var gun_swaps := 0                 # (the checks)

## would it give up its gun for this one lying here? (Normal and Hard.) Yes when its own is nearly spent and this one
## has a good deal more left in it, or when this is a gun its style likes, at least half full, and its own isn't one
func _wants_swap(it: Node) -> bool:
	if not bool(_d.swap) or f.gun_id == "" or it.kind != "gun" or it.id == f.gun_id:
		return false
	var mine := float(f.ammo) / float(maxi(Weapons.full(f.gun_id), 1))
	var theirs := float(it.ammo) / float(maxi(Weapons.full(it.id), 1))
	if mine < SWAP_LOW and theirs > mine + 0.25:
		return true
	var likes: Array = LIKES.get(style, [])
	return likes.has(it.id) and not likes.has(f.gun_id) and theirs >= 0.5

func _new_aim_error() -> void:
	var e: float = float(_d.err) * float(_s.err)
	_aim_err = Vector2(randfn(0.0, e * 0.5), randfn(0.0, e * 0.35))
	_aim_head = randf() < float(_d.head)

func _think() -> void:
	# a goal it can't get to (no path): give it up
	# (or one whose path ends well short of it: the closest the map gets is somewhere else, a pickup the high-tide map
	# had cut off on the Cove, and it stood at that end for the rest of the match, 10 Dec)
	var short_end := agent.is_inside_tree() and goal != Vector3.INF and agent.is_navigation_finished() \
			and f.is_on_floor() and f.global_position.distance_to(goal) > 3.0 and state in ["item", "explore", "roof", "listen", "refill", "post"]
	if short_end or (agent.is_inside_tree() and goal != Vector3.INF and not agent.is_navigation_finished() and not agent.is_target_reachable()):
		match state:
			"item":
				seen.erase(_goal_item())
			"listen":
				_heard_t = 0.0
				_last_seen.clear()
			"explore":
				_explore_t = 0.0
			"roof":
				_roof_left = 0.0
			"post":
				_post_left = 0.0
			"peek":
				_peek_left = 0.0
			"refill":
				_refill_left = 0.0
			"chase":
				_chase_foe = null
			"hide", "flee":   # (Hide & Seek) somewhere else for the round (not while flat in its spot: it's there)
				if not f.lying:
					_hide_round = -1
	# a path that starts on another floor: plan again from where it stands (the gym stuck spot, 1 Dec: hopping onto one of
	# the 1.4 m blocks by the conservatory door, the agent took it to be on the floor above, and back on the ground it
	# walked at a point 6 m overhead for minutes, hopping back onto the block each time it felt stuck)
	if agent.is_inside_tree() and goal != Vector3.INF and f.is_on_floor() and not f.zip_ride and not f.on_ladder \
			and absf(f.velocity.y) < 1.0:
		var pts := agent.get_current_navigation_path()
		if pts.size() > 0 and absf(pts[0].y - f.global_position.y) > 2.0:
			replans += 1
			agent.target_position = goal + Vector3(0.001, 0, 0)
			agent.target_position = goal
	_roof_t -= THINK
	_perceive()
	_look_at_shops()
	_lead_heard()
	_pick_target()
	var tdist := INF
	if target:
		tdist = target.global_position.distance_to(f.global_position)
	var fight_r: float = (GUN_FIGHT if _armed() else MELEE_FIGHT) * float(_p.aggro)
	if state not in ["ambush", "guard", "peek", "steady"]:
		_ambush_face = Vector3.INF
	if game.hide_seek != null:   # (Hide & Seek: its own goals in place of everything below)
		_hide_goal(game.hide_seek)
		return
	var carrier := _decide_contest()
	var flee := _dragon_flee()
	if flee != Vector3.INF:
		_set_state("flee", flee)   # (the Valley fort's cave) the dragon is up: into cover, whatever it was doing
	elif game.king != null and _king_goal(tdist, fight_r):
		pass   # (King of the Hill: the crown, the Hill or the king came first)
	elif game.splat != null and _splat_goal(tdist, fight_r):
		pass   # (Splat Snipers: the golden crate came first, for the nearest few)
	elif f.stars >= game.STARS:
		# the cash-in run (AAA phase 7): heal in cover first if it's badly hurt and being shot at; at the shop, fight off
		# anyone close before standing still (a hit stops the cash-in and moves the shop)
		var sg := _shop_goal()
		var near_shop: bool = _shop_known >= 0 and f.global_position.distance_to(sg) < 9.0
		# (once its cash-in has started it stays in the cone and shoots from there: it counts on through hits, and stepping out
		# to fight cut it short; watched live 11 Dec, a carrier 1.9 s in stepped off the quay after a guard and lost it)
		var cashing: bool = float(game.cash_t.get(f, 0.0)) > 0.0
		# (and it clears the shop for CLEAR_MAX s at most: hits don't stop a cash-in since 4 Dec, and watched live with
		# four guards on it, a carrier fought at the quay for 24 s without ever starting one)
		_clear_t = _clear_t + THINK if near_shop and _clearing else (_clear_t if near_shop else 0.0)
		if target and visible_foes.has(target) and tdist < float(_d.clear) and near_shop and not target.downed and not cashing and _clear_t < CLEAR_MAX:
			if not _clearing:
				shop_clears += 1
			_clearing = true
			_set_state("fight", target.global_position)
		elif f.hp < 40.0 and not cashing and _take_cover(tdist):
			_clearing = false
			_set_state("cover", _cover)
		elif _carry_heal():
			_clearing = false
			_set_state("heal", _heal_at)
		else:
			_clearing = false
			_set_state("shop", sg)
	elif _take_cover(tdist):
		_set_state("cover", _cover)
	elif carrier and _shop_fight(carrier) and (target == carrier or tdist > fight_r * 0.5):
		# the carrier is at the shop: go in at them, whatever it was doing (unless someone else is in its face)
		if target != carrier:
			target = carrier
			_react_t = 0.0
			_burst_left = 0
			_new_aim_error()
		_set_state("fight", carrier.global_position)
	elif target and tdist < fight_r and _worth_fighting(tdist, fight_r):
		_set_state("fight", target.global_position)
		_chase_foe = target
	elif _chase_spot() != Vector3.INF:
		if state != "chase":
			chases += 1
		_set_state("chase", _chase_spot())
	elif carrier and _contest == "guard" and _shop_known >= 0:
		var g := _guard_spot()
		_set_state("guard", g)
		if _guard != Vector3.INF and f.global_position.distance_to(_guard) < 2.0:
			_ambush_face = game.cash_point + Vector3.UP * 1.3   # there: watching the shop
	elif carrier and _contest == "guard":
		# doesn't know which shop is open: follow the carrier at a distance, they're going there
		var back: Vector3 = f.global_position - carrier.global_position
		back.y = 0.0
		var tail: Vector3 = carrier.global_position + (back.normalized() * TAIL if back.length() > 0.5 else Vector3.ZERO)
		# (close enough to wait where it is, unless the carrier is a floor or a cliff above or below: Lighthouse Cove's
		# clifftop over its caves)
		var level_gap := absf(f.global_position.y - carrier.global_position.y) > 3.0
		_set_state("tail", tail if back.length() > TAIL * 0.7 or level_gap else f.global_position)
	else:
		var it: Variant = _best_item()
		if it != null:
			_set_state("item", it.global_position)
		elif _refill_trip():
			_set_state("refill", _shop_goal())
		elif _roof_trip():
			_set_state("roof", _roof_goal)
		elif style == "hunter" and _hunt_spot() != Vector3.INF:
			_set_state("listen", _hunt_spot())
		elif _heard_t > 0.0:
			_set_state("listen", _heard)
		else:
			_explore_t -= THINK
			if state == "ambush" and _explore_t > 0.0:
				pass   # still waiting beside the doorway
			elif state not in ["explore", "ambush"] or _explore_t <= 0.0 or f.global_position.distance_to(goal) < 2.0:
				_explore_t = randf_range(10.0, 16.0)
				# a lurker sometimes waits beside a doorway instead, watching it (AAA phase 7: doors)
				if style == "lurker" and randf() < float(_d.ambush):
					var amb: Variant = _ambush_spot()
					if amb != null:
						_explore_t = randf_range(7.0, 11.0)
						_ambush_face = amb[1]
						ambushes += 1
						_set_state("ambush", amb[0])
						return
				var spot: Variant = _explore_spot()
				if spot != null and spot.y > 10.0 and f.global_position.y < 10.0:
					_explore_t = randf_range(20.0, 28.0)   # a trip up to the roof takes longer
				elif spot != null:   # (the Valley map) time to run there, at least the usual
					_explore_t = maxf(_explore_t, f.global_position.distance_to(spot) / 7.0 + 4.0)
				_set_state("explore", spot if spot != null else f.global_position)
			else:
				state = "explore"

## King of the Hill (plan_modes.md §1): what the crown asks of it, in place of stars and shops. Returns false to fall
## through to the usual (fights in its face, pickups, exploring), e.g. for a bot that isn't one of the king's chasers.
## - its own crown: to the Hill (a spot inside the ring, moved about now and then), fighting anyone who comes close,
##   backing off to heal under its usual caution
## - the crown loose or on its stand: the nearest few (as below) go for it, fighting only what's in its face
## - someone else is king: the nearest few (Easy 3, Normal 5, Hard all) go after them; the king is marked, so known.
##   On Hard, in the 25 s before the Hill moves, the two nearest its next spot go and wait round it instead (plan §1)
##   wherever they are, but only shot at in sight
const HILL_WANDER := 2.6
var _hill_spot := Vector3.INF
var _hill_spot_t := 0.0
var king_hunts := 0                # (the checks) times it set off after a king
var hill_guards := 0               # (the checks) times it went to wait at the Hill's next spot (Hard)
var _guard_hill := Vector3.INF
var _guard_hill_t := 0.0
## (Splat Snipers, 11 Dec) the golden crate with a minute left: the nearest few go for it (splat_mode.gd chasing),
## fighting only what's right in their face, and take it even with a sniper in hand (a swap)
var rainbow_runs := 0   # (the checks)
func _splat_goal(tdist: float, fight_r: float) -> bool:
	var sp: Node = game.splat
	if not sp.on:
		return false
	var at: Vector3 = sp.rainbow_pos() if sp.chasing(f) else Vector3.INF
	if at == Vector3.INF:
		return _snipe_goal(tdist)
	_snipe_end(true)
	if target and visible_foes.has(target) and tdist < minf(fight_r, 9.0) and not target.downed:
		_set_state("fight", target.global_position)
		return true
	if state != "rainbow":
		rainbow_runs += 1
	_set_state("rainbow", at)
	var pk: Node = sp.rainbow_pick
	if pk and is_instance_valid(pk) and pk.active and f.global_position.distance_to(at) < 1.6 and f.gun_id != Weapons.RAINBOW:
		pk.swap(f)
	return true

## (Sniper Splat!, Pete 18 Dec: "bots should favour hiding, peeking and shooting, crouch shooting or scaling high
## points for good angles sometimes once they have a sniper") With a paint sniper in hand and paint in it, a bot
## - peeks: seeing someone at range with cover close by, it gets behind the cover, steps back out to where it saw
##   them, scopes, shoots once and gets back in, for as long as they're about (PEEK_FOR at most);
## - shoots steady: with no cover close, it stops where it is, crouches and shoots from there for a few seconds
##   (and in a fight at range it stands still at a crouch for some of its shots: _fight_move);
## - posts: with nobody about, now and then it climbs to one of the map's high spots (game.cand_roof: the roofs,
##   rock tops and towers a hard star can be on), of a few the one that sees most of the ground, and waits there at
##   a crouch, looking round and shooting whoever shows, for POST_STAY.
## From any of them it shoots out to SNIPE_REACH (walking about, only to its level's potshot range, as ever).
## Someone inside SNIPE_CLOSE, or hurt enough to want cover, and it fights or runs as ever. How often is its
## character's: the cautious peek more, the ones keen on roofs post more; Easy does each half as often.
const SNIPE_REACH := 55.0
const SNIPE_CLOSE := 9.0
const PEEK_COVER := 9.0            # cover further off than this isn't worth peeking from
const PEEK_FOR := [10.0, 18.0]
const PEEK_OUT := [2.0, 3.2]       # out at the shot this long at most (it goes back in as soon as it has fired)
const PEEK_IN := [1.2, 2.4]        # behind the cover this long between shots
const PEEK_LOST := 6.0             # nobody seen for this long: the peek is over
const STEADY_CHANCE := 0.6
const STEADY_FOR := [2.5, 4.5]
const POST_EVERY := [16.0, 30.0]   # seconds between weighing a trip up
const POST_CHANCE := 0.45          # x how keen its character is on roofs
const POST_TRIP := 34.0            # it gives the climb this long
const POST_STAY := [14.0, 24.0]
var _peek_hide := Vector3.INF      # behind the cover
var _peek_out := Vector3.INF       # where it shoots from
var _peek_in := true
var _peek_t := 0.0                 # this in or out's time left
var _peek_left := 0.0
var _peek_seen := 0.0
var _peek_ammo := 0
var _peek_cd := 0.0
var _snipe_low := false            # this peek is shot from a crouch
var _steady_at := Vector3.INF
var _steady_left := 0.0
var _post := Vector3.INF
var _post_there := false
var _post_left := 0.0
var _post_t := 8.0                 # till it next weighs a trip up
var _post_yaw := 0.0
var _post_low := true             # from its post it sees as much at a crouch
var _still := false                # (a fight at range) this stretch it stands still at a crouch
var _low := false                  # it's at a crouch of its own (not a low roof's)
var peeks := 0                     # (the checks)
var steadies := 0
var posts := 0
var posts_reached := 0
var snipe_shots := 0               # shots fired from a peek, a steady stop or a post

## no peek or steady stop any more; with post, no trip up either (a peek or a fight on the way up only holds it up)
func _snipe_end(post := false) -> void:
	_peek_hide = Vector3.INF
	_steady_at = Vector3.INF
	_steady_left = 0.0
	if post and _post != Vector3.INF:
		_post = Vector3.INF
		_post_there = false
		_post_t = randf_range(POST_EVERY[0], POST_EVERY[1])

func _snipe_goal(tdist: float) -> bool:
	_peek_cd -= THINK
	_post_t -= THINK
	if not Weapons.is_sniper(f.gun_id) or f.ammo <= 0 or f.downed:
		_snipe_end(true)
		return false
	if f.zip_ride:
		_snipe_end()
		return false
	var seen: bool = target != null and is_instance_valid(target) and visible_foes.has(target) and not target.downed
	if (seen and tdist < SNIPE_CLOSE) or _wants_cover(tdist) or (_cover != Vector3.INF and _cover_t > 0.0):
		_snipe_end()   # in its face, or hurt: the usual fight or run
		return false
	var lv := 0.5 if difficulty == "easy" else 1.0
	if seen:
		_peek_seen = _now()
		_ambush_face = target.global_position + Vector3.UP * 1.3
	# a peek under way: in behind the cover, out to the shot, in again
	if _peek_hide != Vector3.INF:
		_peek_left -= THINK
		_peek_t -= THINK
		if _peek_left <= 0.0 or _now() - _peek_seen > PEEK_LOST:
			_peek_hide = Vector3.INF
			_peek_cd = randf_range(4.0, 8.0)
		else:
			if _peek_in:
				if _peek_t <= 0.0 and (f.global_position.distance_to(_peek_hide) < 1.5 or _peek_t < -2.5):
					_peek_in = false
					_peek_t = randf_range(PEEK_OUT[0], PEEK_OUT[1]) + 1.0   # (and the steps out)
					_peek_ammo = f.ammo
			elif f.ammo < _peek_ammo or _peek_t <= 0.0:
				_peek_in = true
				_peek_t = randf_range(PEEK_IN[0], PEEK_IN[1])
			_set_state("peek", _peek_hide if _peek_in else _peek_out)
			return true
	# up at its post it shoots from there; anywhere else, someone at range: a peek if there's cover close, else steady
	var posted := _post != Vector3.INF and _post_there
	if seen and not posted and _steady_at == Vector3.INF and _peek_cd <= 0.0 and f.is_on_floor() and not f.on_ladder:
		_peek_cd = randf_range(5.0, 9.0)
		if randf() < clampf(0.45 + float(_p.caution), 0.0, 0.95) * lv:
			var c := _find_cover(target)
			if c != Vector3.INF and c.distance_to(f.global_position) < PEEK_COVER:
				_snipe_end()
				_peek_hide = c
				_peek_out = f.global_position
				_peek_in = true
				_peek_t = randf_range(0.6, 1.4)
				_peek_left = randf_range(PEEK_FOR[0], PEEK_FOR[1])
				_snipe_low = randf() < 0.5
				peeks += 1
				_set_state("peek", _peek_hide)
				return true
		if randf() < STEADY_CHANCE * lv:
			_snipe_end()
			_steady_at = f.global_position
			_steady_left = randf_range(STEADY_FOR[0], STEADY_FOR[1])
			steadies += 1
	if _steady_at != Vector3.INF:
		_steady_left -= THINK
		if _steady_left > 0.0 and _now() - _peek_seen < 2.0:
			_set_state("steady", _steady_at)
			return true
		_steady_at = Vector3.INF
	# its post: the climb, then the wait
	if _post != Vector3.INF:
		_post_left -= THINK
		if not _post_there and f.global_position.distance_to(_post) < 1.6 and f.is_on_floor():
			_post_there = true
			_post_left = randf_range(POST_STAY[0], POST_STAY[1])
			posts_reached += 1
		if _post_left <= 0.0:
			_snipe_end(true)
			return false
		_set_state("post", _post)
		return true
	if _post_t <= 0.0 and not seen and f.is_on_floor():
		_post_t = randf_range(POST_EVERY[0], POST_EVERY[1])
		if randf() < POST_CHANCE * clampf(float(_p.roof), 0.5, 1.6) * lv:
			var pp := _pick_post()
			if pp != Vector3.INF:
				_post = pp
				_post_there = false
				_post_left = POST_TRIP
				posts += 1
				_set_state("post", _post)
				return true
	return false

## a high spot to shoot from: of up to 24 of the map's tops within 80 m (not the one it's on), the one that sees the
## most of 14 places people get to (8 on the open ground, 6 on the tops), standing, nearer ones a little ahead; the
## way to face there (towards what it sees); and whether it sees as much from a crouch (_post_low: then it waits at
## a crouch, else standing). The Mansion's roof sees little of its own lawns (they're narrow, under its edge), but
## all of the roof
func _pick_post() -> Vector3:
	if game.cand_roof.is_empty() or game.cand_out.is_empty() or not agent.is_inside_tree():
		return Vector3.INF
	var me := f.global_position
	var ground: Array[Vector3] = []
	for i in 14:
		var from: Array[Vector3] = game.cand_out if i < 8 else game.cand_roof
		ground.append(from[randi() % from.size()] + Vector3.UP * 1.2)
	var best := Vector3.INF
	var best_s := 1.0   # (it has to see something)
	for i in 24:
		var c: Vector3 = game.cand_roof[randi() % game.cand_roof.size()]
		var d := c.distance_to(me)
		if d < 5.0 or d > 80.0:
			continue
		var eye := c + Vector3.UP * 1.9
		var eye_low := c + Vector3.UP * 1.25
		var n := 0
		var n_low := 0
		var mid := Vector3.ZERO
		for g in ground:
			if g.distance_to(eye) < SNIPE_REACH and g.distance_to(eye) > 6.0 and _clear_line(eye, g):
				n += 1
				mid += g
				if _clear_line(eye_low, g):
					n_low += 1
		var sc := float(n) - d / 25.0
		if sc > best_s:
			best_s = sc
			best = c
			_post_yaw = atan2(mid.x / float(n) - c.x, mid.z / float(n) - c.z)
			_post_low = n_low * 2 >= n
	return best

## down to a crouch of its own, or up from it (never out of one a low roof put it in)
func _crouch(on: bool) -> void:
	if f.downed or f.lying:
		_low = false
		return
	if on == _low:
		return
	if on and (f.crouching or not f.is_on_floor()):
		return
	f._set_crouch(on)
	if on:
		_low = f.crouching
	else:
		_low = false
		if f.crouching:
			f._low_roof = true   # (no room to stand here: up by itself once there is)

func _king_goal(tdist: float, fight_r: float) -> bool:
	var k: Node = game.king
	if not k.on:
		return false
	if k.holder == f:
		if _take_cover(tdist):
			_set_state("cover", _cover)
			return true
		if target and visible_foes.has(target) and tdist < fight_r and not target.downed:
			_set_state("fight", target.global_position)
			return true
		var h: Vector3 = k.hill_pos()
		if h == Vector3.INF:
			return false
		_hill_spot_t -= THINK
		if _hill_spot == Vector3.INF or _hill_spot.distance_to(h) > k.HILL_R or _hill_spot_t <= 0.0:
			_hill_spot_t = randf_range(3.0, 6.0)
			var a := randf() * TAU
			var want := h + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, HILL_WANDER)
			var near := NavigationServer3D.map_get_closest_point(f.get_world_3d().navigation_map, want)
			_hill_spot = near if near.distance_to(want) < 1.0 else h
		_set_state("hill", _hill_spot)
		return true
	if k.guarding(f):   # (Hard) waiting at the Hill's next spot for whoever will be king when it moves
		if target and visible_foes.has(target) and tdist < fight_r and not target.downed:
			_set_state("fight", target.global_position)
			return true
		var nx: Vector3 = k.next_hill_pos()
		_guard_hill_t -= THINK
		if _guard_hill == Vector3.INF or _guard_hill.distance_to(nx) > k.HILL_R * 1.5 or _guard_hill_t <= 0.0:
			_guard_hill_t = randf_range(3.0, 6.0)
			var a := randf() * TAU
			var want := nx + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, k.HILL_R + 1.0)   # round its edge, not in the middle
			var near := NavigationServer3D.map_get_closest_point(f.get_world_3d().navigation_map, want)
			_guard_hill = near if near.distance_to(want) < 1.0 else nx
		if state != "guard hill":
			hill_guards += 1
		_set_state("guard hill", _guard_hill)
		return true
	if k.holder == null:
		if k.crown_at == Vector3.INF or not k.chasing(f):   # (only the nearest few go for it)
			return false
		if target and visible_foes.has(target) and tdist < fight_r * 0.4 and not target.downed:
			_set_state("fight", target.global_position)
			return true
		var at: Vector3 = k.crown_at
		_set_state("crown", Vector3(at.x, at.y - (k.STAND_H + k.FLOAT) if not k.loose else at.y, at.z))
		return true
	if not k.chasing(f):
		return false
	var kg: Node = k.holder
	if target != kg:
		target = kg
		_react_t = 0.0
		_burst_left = 0
		_new_aim_error()
	var kd: float = kg.global_position.distance_to(f.global_position)
	if visible_foes.has(kg) and kd < fight_r * 1.6:
		_set_state("fight", kg.global_position)
	else:
		if state != "hunt":
			king_hunts += 1
		_set_state("hunt", kg.global_position)
	_chase_foe = kg
	return true

## Hide & Seek (plan_modes.md §2, phase 2: "bots just wander as hiders and chase what they see as seekers"; their
## proper hiding spots come in phase 3)
## - a seeker: in the hunt, after a hider it sees (to bat range), then to where it last saw one, to a noise, else
##   roaming the map; counting at the pen it does nothing (it's held)
## - a hider: off to a spot away from the pen and the other hiders when the round starts, and stays there, moving to
##   another spot now and then when it's safe (_move_on); a seeker in sight within FLEE_R sends it running the other way. At a spot it lies
##   flat half the time (Pete, 10 Dec: hold crouch to lie flat), and gets up to move on or run.
const LIE_SEEN := 0.6              # a hider lying flat is seen out to this much of a seeker's sight
const LIE_CHANCE := 0.5
var _hide_spot := Vector3.INF
var _hide_round := -1
var _hide_move_t := 0.0
var _hide_lie := false
var _in_cover := false             # its spot this round is in one of the covers
const COVER_CHANCE := 0.35
var cover_hides := 0               # (the checks) rounds it hid in a cover
var cover_looks := 0               # (the checks) times it went to look in one, seeking
var hide_flees := 0                # (the checks) times a hider ran from a seeker
var rescues := 0                   # (the checks) times a hider set off to break the jail's lock
var glass_looks := 0               # (the checks) times a seeker stopped to look through its binoculars
var _glass_t := 6.0                # till it next stops to look through them
var _glass_left := 0.0             # this look's time left
var _glass_yaw := 0.0              # the way it faced as it stopped (it sweeps either side of it)
const TAG_GO := 45.0               # a seeker heads for a tag this close (Pete, 13 Dec)
const TAG_SIGHT := 3.0             # and tags through its binoculars out to this many times its sight
const TAG_KEEP := 8.0              # and keeps on there this long after the tag shows
var tag_follows := 0               # (the checks) tags it set off for
var glass_sees := 0                # (the checks) times it saw a hider with its binoculars up
var _tag_go := Vector3.INF
var _tag_until := 0.0
## where another seeker's tag sends it: the nearest fresh one within TAG_GO, kept TAG_KEEP s or till it gets there
func _tag_spot(hs: Node) -> Vector3:
	for t in hs.tags:
		var at: Vector3 = t.at
		if float(t.t) > hs.TAG_SHOW - 1.0 and f.global_position.distance_to(at) < TAG_GO \
				and (_tag_go == Vector3.INF or at.distance_to(_tag_go) > 2.0) \
				and (_tag_go == Vector3.INF or f.global_position.distance_to(at) < f.global_position.distance_to(_tag_go)):
			_tag_go = at
			_tag_until = _now() + TAG_KEEP
			tag_follows += 1
	if _tag_go != Vector3.INF and (_now() > _tag_until or f.global_position.distance_to(_tag_go) < 2.5):
		_tag_go = Vector3.INF
	return _tag_go
## (the hunt's last 20 s, Pete, 15 Dec) the nearest hider still free, as they show on the minimap
var reveal_chases := 0             # (the checks) thinks spent heading for a revealed hider
func _reveal_spot(hs: Node) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for h in hs.hiders():
		var d: float = f.global_position.distance_to(h.global_position)
		if d < best_d:
			best_d = d
			best = h.global_position
	return best
func _hide_goal(hs: Node) -> void:
	if hs.is_seeker(f):
		if hs.phase != "seek":
			_set_state("explore", f.global_position)
			return
		var thrown: Vector3 = hs.bats.bat_down(f) if hs.bats else Vector3.INF
		if thrown != Vector3.INF:   # its bat's out: fetch it first (it can't catch anyone without it)
			_set_state("fetch", thrown)
			return
		if target and visible_foes.has(target):
			_set_state("fight", target.global_position)
			_chase_foe = target
		elif _chase_spot() != Vector3.INF:
			if state != "chase":
				chases += 1
			_set_state("chase", _chase_spot())
		elif _tag_spot(hs) != Vector3.INF:   # a seeker's tag (Pete, 13 Dec): off to where they were seen
			_set_state("chase", _tag_go)
		elif hs.revealing() and _reveal_spot(hs) != Vector3.INF:   # (Pete, 15 Dec) the last 20 s, everyone on the map
			reveal_chases += 1
			_set_state("chase", _reveal_spot(hs))
		elif _heard_t > 0.0:
			_set_state("listen", _heard)
		else:
			# (Pete, 12 Dec: binoculars) now and then it stops to look round with them, for 2.5-3.5 s (_physics_process
			# sweeps its view and holds them up; binoculars.gd lets it see further while they're up)
			_glass_t -= THINK
			if state == "glass":
				_glass_left -= THINK
				if _glass_left > 0.0:
					return
				_glass_t = randf_range(8.0, 14.0)
			elif _glass_t <= 0.0 and is_instance_valid(f.binos) and f.is_on_floor() and not f.on_ladder:
				_glass_left = randf_range(2.5, 3.5)
				_glass_yaw = f.yaw
				glass_looks += 1
				_set_state("glass", f.global_position)
				return
			_explore_t -= THINK
			if state != "explore" or _explore_t <= 0.0 or f.global_position.distance_to(goal) < 2.0:
				var spot: Variant = _explore_spot()
				_explore_t = randf_range(10.0, 16.0)
				if spot != null:
					_explore_t = maxf(_explore_t, f.global_position.distance_to(spot) / 7.0 + 4.0)
				_set_state("explore", spot if spot != null else f.global_position)
		return
	if hs.is_jailed(f):   # (Pete, 15 Dec) in jail: bang the bars for help, hit back, a stun at a seeker by the bars
		_jail_think(hs)
		return
	if _hide_round != int(hs.round_i) or not hs.spots.has(f):   # (a new round, or just out of jail: a fresh spot)
		_hide_round = int(hs.round_i)
		_hide_spot = _pick_hide_spot(hs)
		_hide_move_t = randf_range(MOVE_EVERY.x, MOVE_EVERY.y)
		_close = false
		_move_waiting = false
		_hide_lie = randf() < LIE_CHANCE and not _in_cover
	var threat: Node = _seeker_near(hs)
	if threat != null:
		f.set_lying(false, true)
		if state != "flee":
			hide_flees += 1
			_hide_spot = _flee_spot(threat)
		_set_state("flee", _hide_spot)
		return
	if hs.rescuer == f:   # (Pete, 14 Dec) sent to break the others out: to the jail's lock, and punch it (_physics_process)
		if state != "rescue":
			rescues += 1
			f.set_lying(false, true)
		_set_state("rescue", hs.jail.lock_stand())
		return
	if state == "rescue":   # (done, or another went) off to a fresh spot
		_hide_round = -1
	if hs.phase == "seek":
		_hide_move_t -= THINK
		_move_on(hs)
	_set_state("hide", _hide_spot if _hide_spot != Vector3.INF else f.global_position)
	if _hide_lie and not f.lying and _hide_spot != Vector3.INF and f.global_position.distance_to(_hide_spot) < 1.2 \
			and Vector2(f.velocity.x, f.velocity.z).length() < 0.5:
		f.set_lying(true)

## Hide & Seek's jail (Pete, 15 Dec: a bat in jail "to beat your team mates up ... hit the bars to make cling sounds to
## ask for people to come and find you quicker ... still use you recharging stuns"): it stays where it was put
## (hide_mode.gd penned) and every 5-11 s bangs the bars beside it a few times, or now and then bats a team-mate next
## to it; one that bats it is hit back 70% of the time; a seeker it can see 4-13 m off gets its stun grenade.
var _jail_at: Node = null          # who it's swinging at
var _jail_until := 0.0             # till when (the bars too)
var _jail_bars := false            # banging the bars
var _jail_next := 0.0              # its next go
var _jail_stun: Node = null        # a seeker to throw its stun at
var jail_calls := 0                # (the checks) times it set about the bars
var jail_hits_back := 0            # (the checks) times it hit back
func _jail_think(hs: Node) -> void:
	_set_state("jail", f.global_position)
	f.set_lying(false, true)
	var now := _now()
	var by: Node = hs.bonked_by(f, 1.5)
	if by != null and _jail_at != by and randf() < 0.7:
		_jail_at = by
		_jail_bars = false
		_jail_until = now + randf_range(1.2, 2.4)
		jail_hits_back += 1
	if now > _jail_until:
		_jail_at = null
		_jail_bars = false
	if _jail_next <= 0.0:
		_jail_next = now + randf_range(1.0, 4.0)   # (just caught: a moment first)
	if _jail_at == null and not _jail_bars and now > _jail_next:
		_jail_next = now + randf_range(5.0, 11.0)
		var near: Array = hs.jailed.filter(func(g): return g != f and g.alive and not g.downed and g.global_position.distance_to(f.global_position) < hs.BONK_REACH)
		if not near.is_empty() and randf() < 0.25:
			_jail_at = near.pick_random()
			_jail_until = now + randf_range(0.8, 1.6)
		else:
			_jail_bars = true
			_jail_until = now + randf_range(0.9, 2.2)
			jail_calls += 1
	_jail_stun = null
	if f.has_stun and hs.phase == "seek" and randf() < 0.2:
		var eye := _eye()
		for s in hs.seekers:
			if is_instance_valid(s) and s.alive and not s.downed and s.daze_t <= 0.0:
				var d: float = eye.distance_to(s.global_position + Vector3.UP * 1.2)
				if d > 4.0 and d < 13.0 and _sees(eye, s.global_position + Vector3.UP * 1.2):
					_jail_stun = s
					break

## Hide & Seek: a seeker throws its bat at a hider it sees running, 4.5–14 m off (Pete, 11 Dec: "right click should
## throw the bat"; bat_throw.gd), a look every 1.5–3 s and then only sometimes, leading the runner and lobbing it over
## the drop, with an error by difficulty; then it goes to fetch it (_hide_goal)
const THROW_CHANCE := {"easy": 0.25, "normal": 0.4, "hard": 0.55}
const THROW_ERR := {"easy": 4.0, "normal": 2.6, "hard": 1.6}   # degrees, one spread either way
var _throw_t := 0.0
var bat_throws := 0                # (the checks)
func _try_throw(tdist: float) -> void:
	var hs: Node = game.hide_seek
	if hs == null or not hs.is_seeker(f) or not f.has_bat or tdist < 4.5 or tdist > 14.0 or _now() < _throw_t:
		return
	_throw_t = _now() + randf_range(1.5, 3.0)
	if randf() > float(THROW_CHANCE.get(difficulty, 0.4)):
		return
	var tv: Vector3 = target.velocity
	var at: Vector3 = target.global_position + Vector3(tv.x, 0, tv.z) * (tdist / BatThrow.SPEED) + Vector3.UP * (0.3 if target.lying else 1.1)
	var from := _eye()
	var t := Vector2(at.x - from.x, at.z - from.z).length() / BatThrow.SPEED
	at.y += 0.5 * BatThrow.GRAV * t * t
	var dir := (at - from).normalized()
	if absf(wrapf(atan2(dir.x, dir.z) - f.yaw, -PI, PI)) > 0.35:
		return   # (not facing them yet)
	var err := deg_to_rad(float(THROW_ERR.get(difficulty, 2.6)))
	dir = dir.rotated(Vector3.UP, randfn(0.0, err))
	var side := dir.cross(Vector3.UP)
	if side.length() > 0.01:
		dir = dir.rotated(side.normalized(), randfn(0.0, err * 0.6))
	if hs.throw_bat(f, dir):
		bat_throws += 1

## (Pete, 10 Dec: with you seeking, "a 10 second countdown (and they're all hidden)") the round's spot picked now, for
## hide_mode.gd to put the bot straight in it
func hide_spot_now(hs: Node) -> Vector3:
	_hide_round = int(hs.round_i)
	_hide_spot = _pick_hide_spot(hs)
	_hide_move_t = randf_range(MOVE_EVERY.x, MOVE_EVERY.y)
	_close = false
	_move_waiting = false
	_hide_lie = randf() < LIE_CHANCE and not _in_cover
	return _hide_spot

## a hiding spot for the round: a floor spot (inside 7 times in 10, else the roof or the lawns; the first run, 10 Dec,
## had three in four out on the open lawns) at least 15 m from the pen and 8 m from the other hiders' spots, the
## furthest of a few tries from the pen
func _pick_hide_spot(hs: Node) -> Vector3:
	# a third of the time one of the sheets or covers (covers.gd; Pete, 11 Dec), if there's one free, standing up in it
	_in_cover = false
	var cov: Array = hs.cover_spots()
	if not cov.is_empty() and randf() < COVER_CHANCE:
		cov.shuffle()
		for c in cov:
			var p: Vector3 = c
			var free := p.distance_to(hs.pen) >= 15.0
			for o in hs.spots:
				if o != f and p.distance_to(hs.spots[o]) < 8.0:
					free = false
			if free:
				_in_cover = true
				cover_hides += 1
				hs.spots[f] = p
				return p
	var inside: Array = game.cand_in
	# (a map whose "inside" floor spots are mostly open ground, Lighthouse Cove: its own, in buildings, caves and tunnel)
	var site: Variant = game.level.site if game.level else null
	if site and site.has_method("hiding_spots") and not (site.hiding_spots() as Array).is_empty():
		inside = site.hiding_spots()
	var pools: Array = [inside, game.cand_roof, game.cand_out]
	if game.cand_in.is_empty() and game.cand_roof.is_empty() and game.cand_out.is_empty():
		return Vector3.INF
	var taken: Array = []
	for o in hs.spots:
		if o != f:
			taken.append(hs.spots[o])
	var best := Vector3.INF
	var best_d := -1.0
	for t in 12:
		var r := randf()
		var pool: Array = pools[0] if r < 0.7 else (pools[1] if r < 0.85 else pools[2])
		if pool.is_empty():
			pool = pools[0] if not pools[0].is_empty() else (pools[2] if not pools[2].is_empty() else pools[1])
		var p: Vector3 = pool[randi() % pool.size()]
		var d: float = p.distance_to(hs.pen)
		if d < 15.0:
			continue
		var ok := true
		for q in taken:
			if p.distance_to(q) < 8.0:
				ok = false
				break
		if ok and d > best_d:
			best_d = d
			best = p
	if best == Vector3.INF:
		for l in pools:
			if not (l as Array).is_empty():
				best = l[randi() % l.size()]
				break
	hs.spots[f] = best
	return best

## (Pete, 16 Dec: "Bot hiders should occasionally change hiding spots depending on when it's safe") in the hunt, every
## MOVE_EVERY s a hider bot thinks of moving, and goes only while it's safe: no seeker within MOVE_SAFE_R (it hears
## them about) and none it can see at all. A seeker that came within CLOSE_R without finding it (behind a wall, or it
## lying flat) makes it want to move on soon, once that seeker's gone. The new spot is a proper one (a cover a third of
## the time), 8-40 m off, clear of the pen and the other hiders' spots, the furthest of a few from every seeker.
## Till then it stays put, however long that is. (Till 16 Dec it moved to a spot within 12 m every 30-50 s, safe or not.)
const MOVE_EVERY := Vector2(35.0, 60.0)
const MOVE_SAFE_R := 22.0
const MOVE_SEE_R := 45.0           # a seeker it can see this close counts as about (past its flee range)
const CLOSE_R := 12.0
var _close := false                # a seeker's been close since it last moved
var _move_waiting := false
var hide_moves := 0                # (the checks) moves made
var hide_move_waits := 0           # (the checks) times it wanted to and waited for it to be safe
var close_calls := 0               # (the checks) seekers past within CLOSE_R that didn't find it
var move_near_min := INF           # (the checks) the nearest any seeker was as it set off

func _move_on(hs: Node) -> void:
	var near := INF
	var seen := false
	var eye := _eye()
	for o in hs.seekers:
		if not is_instance_valid(o) or not o.alive:
			continue
		var d: float = f.global_position.distance_to(o.global_position)
		near = minf(near, d)
		if d < MOVE_SEE_R and _sees(eye, o.global_position + Vector3.UP * 1.4):
			seen = true
	if near < CLOSE_R and not _close and f.global_position.distance_to(_hide_spot) < 2.0:
		_close = true
		close_calls += 1
		_hide_move_t = minf(_hide_move_t, randf_range(2.0, 5.0))   # (counted from when it's safe, below)
	if _hide_move_t > 0.0:
		return
	if near < MOVE_SAFE_R or seen:
		if not _move_waiting:
			_move_waiting = true
			hide_move_waits += 1
		_hide_move_t = randf_range(2.0, 5.0) if _close else 0.0   # (after a close call, a few seconds more once it's gone)
		return
	var p := _move_spot(hs)
	_hide_move_t = randf_range(MOVE_EVERY.x, MOVE_EVERY.y)
	_move_waiting = false
	_close = false
	if p == Vector3.INF:
		return
	hide_moves += 1
	move_near_min = minf(move_near_min, near)
	_hide_spot = p
	hs.spots[f] = p
	_hide_lie = randf() < LIE_CHANCE and not _in_cover
	f.set_lying(false, true)

## where a hider bot moves to (_move_on): Vector3.INF if nowhere will do
func _move_spot(hs: Node) -> Vector3:
	var here := f.global_position
	var others: Array = []
	for o in hs.spots:
		if o != f:
			others.append(hs.spots[o])
	var pool: Array = []
	var cov: Array = hs.cover_spots()
	var use_cov: bool = not cov.is_empty() and randf() < COVER_CHANCE
	if use_cov:
		pool = cov
	else:
		var site: Variant = game.level.site if game.level else null
		var inside: Array = game.cand_in
		if site and site.has_method("hiding_spots") and not (site.hiding_spots() as Array).is_empty():
			inside = site.hiding_spots()
		pool.append_array(inside)
		pool.append_array(inside)   # (inside twice as likely as the roof and lawns)
		pool.append_array(game.cand_roof)
		pool.append_array(game.cand_out)
	if pool.is_empty():
		return Vector3.INF
	var best := Vector3.INF
	var best_s := -INF
	for t in (pool.size() if use_cov else 16):
		var p: Vector3 = pool[t] if use_cov else pool[randi() % pool.size()]
		var d: float = p.distance_to(here)
		if d < 8.0 or d > 40.0 or p.distance_to(hs.pen) < 15.0:
			continue
		var ok := true
		for q in others:
			if p.distance_to(q) < 8.0:
				ok = false
				break
		if not ok:
			continue
		var s := 60.0
		for o in hs.seekers:
			if is_instance_valid(o) and o.alive:
				s = minf(s, p.distance_to(o.global_position))
		if s > best_s:
			best_s = s
			best = p
	_in_cover = use_cov and best != Vector3.INF
	if _in_cover:
		cover_hides += 1
	return best

## a seeker it can see within FLEE_R (in the hunt)
func _seeker_near(hs: Node) -> Node:
	if hs.phase != "seek":
		return null
	var eye := _eye()
	for o in hs.seekers:
		if not is_instance_valid(o) or not o.alive:
			continue
		var top: Vector3 = o.global_position + Vector3.UP * 1.4
		if eye.distance_to(top) < hs.FLEE_R and _sees(eye, top):
			return o
	return null

## somewhere away from the seeker: the floor spot 15-35 m off that's most the other way from it
func _flee_spot(threat: Node) -> Vector3:
	var away: Vector3 = f.global_position - threat.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else -f.forward()
	var pool: Array[Vector3] = []
	pool.append_array(game.cand_in)
	pool.append_array(game.cand_out)
	var best := Vector3.INF
	var best_s := -INF
	for t in 24:
		if pool.is_empty():
			break
		var p: Vector3 = pool[randi() % pool.size()]
		var d: Vector3 = p - f.global_position
		var flat := Vector2(d.x, d.z).length()
		if flat < 15.0 or flat > 35.0:
			continue
		var s: float = Vector3(d.x, 0, d.z).normalized().dot(away)
		if s > best_s:
			best_s = s
			best = p
	return best if best != Vector3.INF else f.global_position + away * 12.0

## a floor spot within r of p (on about the same floor)
func _spot_near(p: Vector3, r: float) -> Vector3:
	var pool: Array[Vector3] = []
	pool.append_array(game.cand_in)
	pool.append_array(game.cand_roof)
	pool.append_array(game.cand_out)
	for t in 30:
		if pool.is_empty():
			break
		var q: Vector3 = pool[randi() % pool.size()]
		if q.distance_to(p) < r and absf(q.y - p.y) < 2.0:
			return q
	return p

## (the Valley) where to run from the Fort cave's dragon while it's awake, if this bot is in the cave (behind a pillar)
## or in front of the crack (off to the side), else Vector3.INF: any map's own danger (its builder's escape_for)
func _dragon_flee() -> Vector3:
	var st: Node = game.level.site
	if st == null:
		return Vector3.INF
	return st.escape_for(f)

## a person busy with something doesn't chase everyone they see (AAA phase 7, tuning the match length: the bots were
## fighting nonstop, a kill every 2–3 s, and the dropped piles decided the match): it takes the fight when they're close,
## just hit it, are downed (to finish) or are marked (8+ stars)
func _worth_fighting(tdist: float, fight_r: float) -> bool:
	if target.downed and int(target.stars) < 3 and game.splat == null:
		return false
	if _shop_fight(target):   # at the shop with 10 stars: the guards have a go (shop fights)
		return true
	if _contest != "" and _carrier != null and not (f.last_by == target and _now() - f.last_hurt < 4.0):
		return false   # out to stop the carrier at the shop: no fight on the way (with them or anyone) unless they start one
	if target.marked and game.king == null:   # 8+ stars: everyone's after them, so any bot in range takes the fight (Pete,
		return true                           # 18 Dec; King of the Hill's king is marked too, and its own goals say who chases)
	if tdist < fight_r * 0.5 or target.downed or bool(target.alive) == false:
		return true
	if f.last_by == target and _now() - f.last_hurt < 4.0:
		return true
	return false   # (AAA phase 7, kill pace: with nothing to do they used to take on anyone in range too)

## whether to get out of its attacker's sight: hurt below its caution (its personality), or a bat being shot at from
## range by a gun. Against a gun only, and only one it can see
func _wants_cover(tdist: float) -> bool:
	if target == null or not is_instance_valid(target) or not visible_foes.has(target) or String(target.gun_id) == "" or tdist > GUN_REACH:
		return false
	var caution: float = float(_p.caution) + (0.2 if f.marked else 0.0)   # marked: everyone's after it, so it backs off sooner
	if f.stars >= game.STARS:
		caution = maxf(caution, 0.4)
	if f.hp < caution * float(_d.cover) * 100.0:
		return true
	return float(_d.cover) >= 1.0 and not _armed() and tdist > 5.0 and f.last_by == target and _now() - f.last_hurt < 2.0

## (11 Dec, the cash-in runs) with 10 stars and hurt (under HEAL_HP), nobody in sight within HEAL_CLEAR and away from the
## shop: it stands still where it is to heal (twice as fast standing still) before the run, up to HEAL_MAX s. The traces
## showed most carriers setting off straight from the fight that won their 10th star, at a third or half health, and
## going down on the way; a person would get their health back first
func _carry_heal() -> bool:
	var near_foe := false
	for o in visible_foes:
		if is_instance_valid(o) and o.alive and o.global_position.distance_to(f.global_position) < HEAL_CLEAR:
			near_foe = true
			break
	if f.hp >= (95.0 if state == "heal" else HEAL_HP) or near_foe or _heal_left <= 0.0 \
			or (f.last_hurt > 0.0 and _now() - f.last_hurt < 0.5):
		if state != "heal" and f.hp >= HEAL_HP:
			_heal_left = HEAL_MAX   # (ready for the next time it's hurt)
		return false
	if state != "heal":
		_heal_at = f.global_position
		heals += 1
	_heal_left -= THINK
	return true

## falls back to cover and stays until it has healed (health comes back 3 s after the last hit) or 9 s pass
func _take_cover(tdist: float) -> bool:
	_cover_t -= THINK
	_cover_cd -= THINK
	if _cover != Vector3.INF and _cover_t > 0.0 and not f.downed:
		if f.hp >= 85.0 and not _wants_cover(tdist):
			_cover = Vector3.INF
			return false
		return true
	_cover = Vector3.INF
	if f.downed or _cover_cd > 0.0 or not _wants_cover(tdist):
		return false
	var c := _find_cover(target)
	if c == Vector3.INF:
		_cover_cd = 2.0
		return false
	_cover = c
	_cover_t = 9.0
	cover_uses += 1
	return true

## the nearest walkable spot 3–11 m away that the threat can't see (a doorway, a corner, furniture), leaning away from them
func _find_cover(threat: Node) -> Vector3:
	if not agent.is_inside_tree():
		return Vector3.INF
	var map := agent.get_navigation_map()
	var eye: Vector3 = threat.eye_pos()
	var me := f.global_position
	var tp: Vector3 = threat.global_position
	var best := Vector3.INF
	var best_s := INF
	for i in 16:
		var a := TAU * float(i) / 16.0 + randf() * 0.2
		for r in [3.5, 7.0, 10.5]:
			var p := me + Vector3(cos(a) * r, 0.0, sin(a) * r)
			var c := NavigationServer3D.map_get_closest_point(map, p)
			if c.distance_to(p) > 1.5 or absf(c.y - me.y) > 1.2:
				continue
			if _clear_line(eye, c + Vector3.UP * 1.3) or _clear_line(eye, c + Vector3.UP * 0.6):
				continue   # they'd still see it
			var s := c.distance_to(me) - 0.4 * c.distance_to(tp)
			if s < best_s:
				best_s = s
				best = c
	return best

## a spot beside a doorway within 15 m on its floor, on its own side of the wall, and the doorway to watch
func _ambush_spot() -> Variant:
	if not agent.is_inside_tree():
		return null
	var map := agent.get_navigation_map()
	var me := f.global_position
	var best: Variant = null
	var bd := 15.0
	for dr in game.level.layout.get("doors", []):
		var dp := Vector3(float(dr.x), float(dr.y), float(dr.z))
		if absf(dp.y - me.y) > 2.0:
			continue
		var d := dp.distance_to(me)
		if d > bd or d < 3.0:
			continue
		var along := Vector3(1, 0, 0) if bool(dr.ax) else Vector3(0, 0, 1)
		var across := Vector3(0, 0, 1) if bool(dr.ax) else Vector3(1, 0, 0)
		var mine := 1.0 if (me - dp).dot(across) >= 0.0 else -1.0
		var p := dp + along * (float(dr.w) * 0.5 + 1.1) * (1.0 if randf() < 0.5 else -1.0) + across * mine * 1.4
		var c := NavigationServer3D.map_get_closest_point(map, p)
		if c.distance_to(p) > 0.8:
			continue
		bd = d
		best = [c, dp + Vector3.UP * 1.3]
	return best

## a check of the roof for stars and weapons every 40–70 s (Pete, 29 Nov: bots use the roof more): when nothing it
## knows of is worth fetching, it heads up a roof zip to a random roof spot; done on arrival or after 28 s
func _roof_trip() -> bool:
	if _roof_goal != Vector3.INF:
		_roof_left -= THINK
		if _roof_left > 0.0 and f.global_position.distance_to(_roof_goal) > 2.0:
			return true
		_roof_goal = Vector3.INF
		_roof_t = randf_range(ROOF_EVERY[0], ROOF_EVERY[1]) / maxf(1.0, float(_p.roof))   # (Raven goes up more often)
		return false
	if _roof_t > 0.0 or game.cand_roof.is_empty() or f.global_position.y > 10.0:
		return false
	if randf() > clampf(float(_p.roof), 0.0, 1.0):   # one less keen on the roof skips this check
		_roof_t = randf_range(ROOF_EVERY[0], ROOF_EVERY[1])
		return false
	_roof_goal = game.cand_roof[randi() % game.cand_roof.size()]
	_roof_left = 28.0
	return true

## whether it's on a refill trip (see REFILL_CHANCE): only with a dry gun waiting (f.empty_gun) and nothing in hand;
## weighed every 15–25 s from when it runs dry, kept up till the shop refills it or 40 s pass
func _refill_trip() -> bool:
	if f.empty_gun.is_empty() or f.gun_id != "" or game.splat != null or game.race != null:   # (King of the Hill too: its shop refills, 8 Dec; Splat Snipers and Kill Race have no shop)
		_refill_left = 0.0
		_refill_t = 0.0   # (the next time it runs dry it weighs a trip at once)
		return false
	if _refill_left > 0.0:
		_refill_left -= THINK
		return _refill_left > 0.0
	_refill_t -= THINK
	if _refill_t > 0.0 or not game.refill_ready(f):   # (one refill every 2 minutes, Pete, 10 Dec: no trip till it's due)
		return false
	_refill_t = randf_range(REFILL_EVERY[0], REFILL_EVERY[1])
	if randf() >= refill_chance:
		return false
	_refill_left = REFILL_GIVE_UP
	refill_trips += 1
	return true

## where to go with 10 stars: the open shop if it has seen which one that is, else the nearest corner it hasn't
## checked yet (it walks the corners like a person would; Pete, 30 Nov)
func _shop_goal() -> Vector3:
	var spots: Array = game.level.shop_spots
	if _shop_known >= 0 or spots.is_empty():
		return game.cash_point
	var left: Array = []
	for i in spots.size():
		if not _shops_checked.has(i):
			left.append(i)
	if left.is_empty():   # checked them all without finding it (it moved meanwhile): start again
		_shops_checked.clear()
		return _shop_goal()
	if _corner < 0 or _shops_checked.has(_corner) or _now() > _corner_until:
		_corner = _pick_corner(left)
		_corner_until = _now() + 4.0
	var sp: Dictionary = spots[_corner]
	return sp.pos + sp.face * 1.7

## which unchecked corner to try next (11 Dec, the cash-in runs): the one that starts the shortest tour on foot, by the
## walk there (not as the crow flies: on Lighthouse Cove the nearest corner was often 80 m round the cliffs), each later
## leg counted by the chance it's still needed (the open one is any of those left, as likely as each other)
func _pick_corner(left: Array) -> int:
	if left.size() == 1 or not agent.is_inside_tree():
		return int(left[0])
	var map := agent.get_navigation_map()
	var me := f.global_position
	var first := {}
	for i in left:
		first[i] = _walk(map, me, _corner_spot(i))
	var best := int(left[0])
	var best_e := INF
	for order in _orders(left):
		var e: float = first[order[0]]
		for k in range(1, order.size()):
			e += _shop_leg(map, int(order[k - 1]), int(order[k])) * float(order.size() - k) / float(order.size())
		if e < best_e:
			best_e = e
			best = int(order[0])
	return best

func _corner_spot(i: int) -> Vector3:
	var sp: Dictionary = game.level.shop_spots[i]
	return sp.pos + sp.face * 1.7

## the walk from a to b on the navigation map (a path that falls short counts the rest as the crow flies, doubled)
func _walk(map: RID, a: Vector3, b: Vector3) -> float:
	var pts := NavigationServer3D.map_get_path(map, a, b, true)
	if pts.is_empty():
		return a.distance_to(b) * 2.0
	var d := 0.0
	for k in range(1, pts.size()):
		d += pts[k - 1].distance_to(pts[k])
	return d + pts[pts.size() - 1].distance_to(b) * 2.0

## the walk between two shop corners, worked out once a match and shared by every bot (kept on the level)
func _shop_leg(map: RID, i: int, j: int) -> float:
	var legs: Dictionary = game.level.get_meta("shop_legs", {})
	var key := Vector2i(mini(i, j), maxi(i, j))
	if not legs.has(key):
		legs[key] = _walk(map, _corner_spot(key.x), _corner_spot(key.y))
		game.level.set_meta("shop_legs", legs)
	return float(legs[key])

## every order of the corners left (three at most: six orders)
func _orders(xs: Array) -> Array:
	if xs.size() <= 1:
		return [xs.duplicate()]
	var out: Array = []
	for i in xs.size():
		var rest: Array = xs.duplicate()
		rest.remove_at(i)
		for o in _orders(rest):
			out.append([xs[i]] + o)
	return out

## learns which shop is open the way you do: by coming close enough to see the cue (pad and sign glow) at a corner, and,
## holding 10 stars, from the minimap's ping (Pete, 11 Dec: bots get the ping too), as soon as it has them and every 10 s
func _look_at_shops() -> void:
	var spots: Array = game.level.shop_spots
	if game.king == null and f.stars >= game.STARS:
		_ping_t -= THINK
		if _ping_t <= 0.0 and game.shop_i >= 0 and game.shop_i < spots.size():
			_ping_t = PING_EVERY
			_shop_known = game.shop_i
			pings += 1
	else:
		_ping_t = 0.0
	for i in spots.size():
		var d: Vector3 = spots[i].pos - f.global_position
		if absf(d.y) > 4.0 or Vector2(d.x, d.z).length() > SHOP_SEE:
			continue
		if i == game.shop_i:
			_shop_known = i
		else:
			_shops_checked[i] = true

## whether this is a carrier it's out to stop, close enough to the open shop for the shop fight
func _shop_fight(o: Node) -> bool:
	return _contest != "" and o == _carrier and o.global_position.distance_to(game.cash_point) < SHOP_FIGHT

## the player holding 10 stars nearest to it (not itself), and, the first time it sees that one, whether it goes to the
## shop to stop them (its level's contest chance)
func _decide_contest() -> Node:
	var c: Node = null
	var cd := INF
	for o in game.fighters:
		if o != f and o.alive and int(o.stars) >= game.STARS:
			var d: float = o.global_position.distance_to(f.global_position)
			if d < cd:
				cd = d
				c = o
	if c != _carrier:
		_carrier = c
		_contest = ""
		_fought_carrier = false
		_guard = Vector3.INF
		if c != null and f.stars < game.STARS:
			if randf() < float(_d.contest):
				_contest = "guard"
			contests[_contest if _contest != "" else "no"] += 1
	if c == null or f.stars >= game.STARS:
		return null
	if not _fought_carrier and target == c and state == "fight" and c.global_position.distance_to(game.cash_point) < 15.0:
		_fought_carrier = true
		shop_fights += 1
	return c

## where a guard that knows the open shop waits: 5–9 m off it on the walkable ground in front of it, looking at it
func _guard_spot() -> Vector3:
	if _guard == Vector3.INF or _guard_shop != _shop_known:
		_guard_shop = _shop_known
		var sp: Dictionary = game.level.shop_spots[_shop_known]
		var cp: Vector3 = game.cash_point
		_guard = cp
		if agent.is_inside_tree():
			var map := agent.get_navigation_map()
			for i in 8:
				var a := randf_range(-1.1, 1.1)
				var dir: Vector3 = Vector3(sp.face).rotated(Vector3.UP, a)
				var p: Vector3 = cp + dir * randf_range(5.0, 9.0)
				var c := NavigationServer3D.map_get_closest_point(map, p)
				if c.distance_to(p) < 1.5 and absf(c.y - cp.y) < 1.5:
					_guard = c
					break
	return _guard

## the shop has moved (everyone hears the gong): the one it knew is closed now, the rest are unknown again
func _on_shop_moved(_i: int) -> void:
	_shops_checked.clear()
	if _shop_known >= 0:
		_shops_checked[_shop_known] = true
	_shop_known = -1
	_corner = -1

## where the player it was fighting was last seen, while that's fresh (CHASE s; hunters twice as long) and not yet
## reached; INF when there's no chase on
func _chase_spot() -> Vector3:
	if _chase_foe == null or not is_instance_valid(_chase_foe) or not _chase_foe.alive or not _last_seen.has(_chase_foe):
		_chase_foe = null
		return Vector3.INF
	if _chase_foe.downed and int(_chase_foe.stars) < 3 and game.splat == null:
		return Vector3.INF
	var e: Array = _last_seen[_chase_foe]
	var fresh: float = CHASE * (2.0 if style == "hunter" else 1.0)
	if _chase_foe == _lead_foe:   # (the last minute's leader: till the next flash)
		fresh = maxf(fresh, float(game.LEAD_EVERY))
	if _now() - float(e[1]) > fresh or f.global_position.distance_to(e[0]) < 2.5:
		_chase_foe = null
		return Vector3.INF
	return e[0]

## (Star Hunt's last minute, Pete 18 Dec, the review's P5) each time the leader flashes on the minimaps (every 10 s from
## 1:00 left), a bot hears where they are and goes after them, as a chase, till the next flash: not the leader itself,
## not one on its way to cash in, and not if it's in a fight it can see
var _lead_cycle := -1
var _lead_foe: Node = null
var lead_chases := 0   # (the checks)
func _lead_heard() -> void:
	var lc: int = game.lead_cycle()
	if lc == _lead_cycle:
		return
	_lead_cycle = lc
	_lead_foe = null
	if lc < 0 or f.stars >= game.STARS or not f.alive:
		return
	var best: Node = null
	for o in game.leaders():
		if o == f or not f.can_hurt(o):
			continue
		if best == null or o.global_position.distance_to(f.global_position) < best.global_position.distance_to(f.global_position):
			best = o
	if best == null:
		return
	_last_seen[best] = [best.global_position, _now()]
	_lead_foe = best
	if _chase_foe == null or not visible_foes.has(_chase_foe):
		_chase_foe = best
		lead_chases += 1

## hunters keep heading for where they last saw someone, for 6 s
func _hunt_spot() -> Vector3:
	for o in _last_seen:
		var e: Array = _last_seen[o]
		if is_instance_valid(o) and o.alive and _now() - float(e[1]) < 6.0 and f.global_position.distance_to(e[0]) > 3.0:
			return e[0]
	return Vector3.INF

func _best_item() -> Variant:
	var best: Variant = null
	var best_d := INF
	var unarmed := not _armed()
	for it in seen:
		if not is_instance_valid(it) or not it.active:
			continue
		var is_star: bool = "dropped" in it
		if is_star and f.stars >= game.STARS:
			continue
		if not is_star:
			if it.kind == "gun" and _armed() and not _wants_swap(it):
				continue
			if (it.kind == "mine" and f.mines >= f.ITEMS_MAX) or (it.kind == "stun" and f.stuns >= f.ITEMS_MAX):
				continue
			if it.kind == "bat" and f.has_bat:
				continue
		var d: Vector3 = it.global_position - f.global_position
		var score := Vector2(d.x, d.z).length() + 3.0 * absf(d.y)
		if not is_star and unarmed and it.kind == "gun":
			score -= 4.0
		if not is_star and not unarmed and it.kind == "gun":   # (a swap: only when it's close by)
			score += SWAP_DETOUR
		if score < best_d:
			best_d = score
			best = it
	return best

func _explore_spot() -> Variant:
	# (Hide & Seek's seekers: a look behind one of the sheets or covers a quarter of the time; covers.gd)
	if game.hide_seek != null and randf() < 0.25:
		var cov: Array = game.hide_seek.cover_spots()
		cov.shuffle()
		for c in cov:
			if (c as Vector3).distance_to(f.global_position) >= 6.0:
				cover_looks += 1
				return c
	var list: Array[Vector3] = game.cand_in
	var far := 32.0
	# the roof too (Pete, 29 Nov: use the roof more): from inside or the lawns a roof spot 30% of the time, any
	# distance (it's a ride up a zip); once up there, another roof spot 40% of the time, else back down and inside
	var on_roof: bool = f.global_position.y > 10.0
	if not game.cand_roof.is_empty() and randf() < (ROOF_STAY if on_roof else ROOF_EXPLORE) * float(_p.roof):
		list = game.cand_roof
		if not on_roof:
			far = INF
	if list.is_empty():
		return null
	for t in 30:
		var p: Vector3 = list[randi() % list.size()]
		var d := p.distance_to(f.global_position)
		if d >= 8.0 and d <= far:
			return p
	return list[randi() % list.size()]

func _set_state(s: String, g: Vector3) -> void:
	state = s
	if g.distance_to(goal) > 0.75:
		goal = g
		if agent.is_inside_tree():
			agent.target_position = g

# ---------------------------------------------------------------- every physics tick

func _physics_process(dt: float) -> void:
	if game == null or not f.alive or not game.fighting() or (game.hide_seek != null and game.hide_seek.holds(f)):
		f.in_move = Vector2.ZERO
		f.in_fire = false
		f.in_aim = false
		f.in_jump = false
		return
	_jump_was = f.in_jump
	f.in_jump = false
	_count_shots()
	if _cheer(dt):
		return
	if agent.is_inside_tree() and goal != Vector3.INF and agent.target_position.distance_to(goal) > 0.5:
		agent.target_position = goal
	if _replan_t > 0.0 and _now() >= _replan_t:
		_replan_t = 0.0
		if agent.is_inside_tree() and goal != Vector3.INF:
			agent.target_position = goal + Vector3(0.001, 0, 0)
			agent.target_position = goal
	# after a drop (off the roof through a zip's gap) or a ride up, plan the path again from where it landed: the agent
	# still points at the far end of the link it left early, and walking back to it means riding the same zip up again
	if f.is_on_floor() and not f.zip_ride:
		if absf(f.global_position.y - _floor_y) > 2.5 and agent.is_inside_tree() and goal != Vector3.INF:
			agent.target_position = goal + Vector3(0.001, 0, 0)
			agent.target_position = goal
		_floor_y = f.global_position.y
	_heard_t -= dt
	_swing_t -= dt
	_think_t -= dt
	if _think_t <= 0.0:
		_think_t = THINK
		_think()
	var move_dir := _path_dir()
	# (Toybox, 18 Dec) a map's rides: its builder may send it to board a train waiting close by and going its way, and
	# has it stand on its wagon till its station (ride_for: the spot to walk to, or Vector3.INF for its own way)
	if _rides < 0:
		_rides = 1 if game.level.site != null and game.level.site.has_method("ride_for") else 0
	if _rides == 1 and goal != Vector3.INF and not f.downed and not f.on_ladder and not f.zip_ride:
		var spot: Vector3 = game.level.site.ride_for(f, goal, state)
		if spot != Vector3.INF:
			var to_spot := Vector3(spot.x - f.global_position.x, 0.0, spot.z - f.global_position.z)
			move_dir = to_spot.normalized() if to_spot.length() > 0.4 else Vector3.ZERO
	if is_instance_valid(f.binos) and not (f.is_player and not f.autopilot):   # (Hide & Seek) it takes its binoculars in hand and up while it stops to look (a
		# weapon of their own: fighter.gd slot "binos"), and the bat again after
		f.binos.want = state == "glass"
		var sl: String = "binos" if state == "glass" else "melee"
		if f.slot != sl and (sl == "binos" or f.slot == "binos"):
			f.select_slot(sl)
		if state == "glass":
			move_dir = Vector3.ZERO
	var aim_at := Vector3.INF
	var tvis: bool = target != null and is_instance_valid(target) and target.alive and visible_foes.has(target)
	if tvis:
		# (16 Dec: at a crouch the head and chest are lower; the standing heights went over a crouched body's top)
		aim_at = target.global_position + Vector3.UP * (0.35 if target.downed or target.lying else (1.95 if _aim_head else 1.3) * (f.CROUCH_HEIGHT / f.HEIGHT if target.crouching else 1.0))
		if bool(_d.feet) and f.current_weapon() == "rocket" and target.is_on_floor() and target.global_position.y < f.global_position.y + 1.5:
			aim_at.y = target.global_position.y + 0.25   # (Hard) a rocket at the ground under them
		aim_at += _lead(aim_at, target)
	var fire := false
	var aim := false
	if f.downed:
		# crawl away from whoever put it down
		if target:
			var away: Vector3 = f.global_position - target.global_position
			move_dir = Vector3(away.x, 0, away.z).normalized()
	elif tvis:
		var tdist: float = target.global_position.distance_to(f.global_position)
		var melee: bool = Weapons.is_melee(f.current_weapon())
		var fighting := state == "fight" or (state == "shop" and tdist < 3.0)
		if fighting:
			move_dir = _fight_move(tdist, melee, dt)
		_react_t += dt
		var react: float = float(_d.react) * float(_s.react)
		if _react_t >= react:
			if melee:
				var mg := Weapons.stat(f.current_weapon())
				fire = fighting and tdist < float(mg.reach) * 0.9 and _swing_t <= 0.0
				if fire and f.fire_t <= 0.0:   # (this tick's swing) the next one no sooner than "swing" × the weapon's rate
					_swing_t = float(mg.rate) * float(_d.get("swing", 1.0))
				_try_throw(tdist)
			else:
				# shoots on the move only out to 20 m unless it's in the fight (AAA phase 7: fewer potshots across the house)
				var hit_me: bool = f.last_by == target and _now() - f.last_hurt < 4.0
				var gid: String = f.current_weapon()
				# (Sniper Splat!, 18 Dec) from a peek, a steady stop or its post, a sniper shoots as far as it sees
				var sniping: bool = state in ["peek", "steady", "post"] and Weapons.is_sniper(gid)
				fire = tdist < (SNIPE_REACH if sniping else (GUN_REACH if fighting or hit_me or _shop_fight(target) else float(_d.potshot))) and _gun_rhythm(dt)
				# out to stop a carrier at the shop: no shots on the way, at them or anyone, unless they start it (§7; the
				# review, 2 Dec, found guards tailing at 12 m inside their 14-20 m potshot range firing at the carrier)
				if _contest != "" and _carrier != null and not _shop_fight(target) and not hit_me:
					fire = false
				# (Pete, 2 Dec) the launcher not inside its own blast, the shotgun only where its pellets still hurt (1v1's)
				if (gid == "rocket" and tdist < 7.5) or (gid == "shotgun" and tdist > 18.0):
					fire = false
				aim = tdist > 10.0 and Vector2(f.velocity.x, f.velocity.z).length() < 3.0
				if Weapons.is_sniper(gid) and tdist > 5.0:   # (the snipers, 11 Dec) it scopes in, and shoots once it's through the scope
					aim = true
					fire = fire and f.ads_k > 0.9
			if _not_worth(target):   # (18 Dec) gone down since it was picked, with too few stars to be worth finishing
				fire = false
	# face the target when fighting it, otherwise the way it's going
	var want_yaw: float = f.yaw
	var want_pitch := 0.0
	if aim_at != Vector3.INF and (fire or state == "fight" or not Weapons.is_melee(f.current_weapon())):
		var d := aim_at - _eye()
		want_yaw = atan2(d.x, d.z) + deg_to_rad(_aim_err.x)
		want_pitch = atan2(d.y, Vector2(d.x, d.z).length()) + deg_to_rad(_aim_err.y)
	elif state == "rescue" and game.hide_seek != null and Vector2(goal.x - f.global_position.x, goal.z - f.global_position.z).length() < 1.2:
		var ld: Vector3 = game.hide_seek.jail.lock_pos() - f.global_position   # (at the jail's door: face the lock, punch it)
		want_yaw = atan2(ld.x, ld.z)
		fire = game.hide_seek.at_lock(f)
	elif state == "jail" and game.hide_seek != null:   # (Pete, 15 Dec) in jail: _jail_think's swing, bars or stun
		move_dir = Vector3.ZERO
		if is_instance_valid(_jail_stun):
			var sd: Vector3 = _jail_stun.global_position + Vector3.UP * 1.2 - _eye()
			want_yaw = atan2(sd.x, sd.z)
			want_pitch = atan2(sd.y, Vector2(sd.x, sd.z).length()) + 0.12
			if absf(wrapf(want_yaw - f.yaw, -PI, PI)) < 0.12 and absf(f.pitch - want_pitch) < 0.12 and f.use_stun():
				_jail_stun = null
		elif is_instance_valid(_jail_at):
			var jd: Vector3 = _jail_at.global_position - f.global_position
			want_yaw = atan2(jd.x, jd.z)
			fire = absf(wrapf(want_yaw - f.yaw, -PI, PI)) < 0.3 and Vector2(jd.x, jd.z).length() < game.hide_seek.BONK_REACH
		elif _jail_bars:
			want_yaw = game.hide_seek.jail.wall_yaw(f.global_position)
			fire = absf(wrapf(want_yaw - f.yaw, -PI, PI)) < 0.3
	elif state == "glass":   # looking through its binoculars: a slow sweep either side of the way it faced
		want_yaw = _glass_yaw + sin(_now() * 0.9) * 0.8
	elif move_dir.length() > 0.1:
		want_yaw = atan2(move_dir.x, move_dir.z)
	elif state == "post" and _post_there:   # (Sniper Splat!) up at its post: a slow look round, either side of the open ground
		want_yaw = _post_yaw + sin(_now() * 0.45 + float(get_instance_id() % 7)) * 1.1
		want_pitch = -0.12
	elif state in ["ambush", "guard", "peek", "steady"] and _ambush_face != Vector3.INF:   # waiting: watching the doorway, the shop, or where it last saw them
		var fd := _ambush_face - f.global_position
		want_yaw = atan2(fd.x, fd.z)
	var turn: float = float(_d.turn) * dt * (1.6 if state != "fight" else 1.0)
	f.yaw += clampf(wrapf(want_yaw - f.yaw, -PI, PI), -turn, turn)
	f.pitch = move_toward(f.pitch, want_pitch, turn)
	# only fire once roughly on target
	if fire and aim_at != Vector3.INF and absf(wrapf(want_yaw - f.yaw, -PI, PI)) > 0.25:
		fire = false
	f.in_fire = fire
	f.in_aim = aim
	# (Sniper Splat!, 18 Dec) at a crouch up at its post, stopped to shoot steady, for some peeks and some of a fight
	if game.splat != null:
		var low := false
		match state:
			"post":
				low = _post_there and _post_low
			"steady":
				low = true
			"peek":
				low = _snipe_low and f.global_position.distance_to(_peek_hide if _peek_in else _peek_out) < 1.3
			"fight":
				low = _still and tvis and not Weapons.is_melee(f.current_weapon())
		_crouch(low)
	# (tier 2, 15 Dec) standing on a gun it would rather have, with nobody in sight close by: it swaps
	if is_instance_valid(f.swap_offer) and f.swap_offer_t > 0.0 and _wants_swap(f.swap_offer) \
			and not (tvis and target.global_position.distance_to(f.global_position) < 14.0):
		f.swap_offer.swap(f)
		gun_swaps += 1
	# gadgets (Pete, 26 Nov): a stun grenade into a fight at middle range once roughly facing it; a mine left behind
	# while moving through the house, as a trap
	_gadget_t -= dt
	if _gadget_t <= 0.0:
		_gadget_t = randf_range(0.8, 1.6)
		if f.has_stun and tvis and target and absf(wrapf(want_yaw - f.yaw, -PI, PI)) < 0.2:
			var td: float = target.global_position.distance_to(f.global_position)
			if td > 5.0 and td < 15.0 and randf() < 0.5:
				f.use_stun()
		elif f.has_mine and state in ["explore", "item", "roof", "listen"] and randf() < 0.25:
			f.use_mine()
	# movement relative to where it's facing (so it can strafe while aiming)
	var fw: Vector3 = f.forward()
	var rt: Vector3 = f.right()
	f.in_move = Vector2(move_dir.dot(rt), move_dir.dot(fw))
	# ladders: climb while the goal is above, otherwise come down; never hang on one for long
	if f.on_ladder and not f.is_on_floor():
		_ladder_t += dt
		var lad: Variant = _ladder_here()
		# (11 Dec) up while the goal is at this ladder's top or above it, to the top: by the goal being a metre over
		# its feet, it stopped a metre short of a goal on the top itself and hung there till the 6 s were up, then
		# climbed down again (the Valley loft ladder's "stuck at its top", 4 Dec). It gives up after the time the whole
		# ladder takes and 4 s more (it was 6 s, a 12 m ladder's worth)
		var top_y: float = (lad[0] as AABB).end.y if lad != null else f.global_position.y + 1.0
		var long: float = 4.0 + ((lad[0] as AABB).size.y / f.LADDER_SPEED if lad != null else 2.0)
		var up: bool = goal != Vector3.INF and goal.y > minf(f.global_position.y + 1.0, top_y - 1.0)
		# and by its route where it has one, not the goal's height: coming down a 9.5 m ladder to a goal on higher ground
		# somewhere else, it climbed again whenever its feet were under the goal's height and hung half way for 11 s
		var way: int = _ladder_way(lad[0] as AABB) if lad != null and goal != Vector3.INF else 0
		if way != 0:
			up = way > 0
		up = up and _ladder_t < long
		f.in_move = Vector2(0, 1 if up else -1)
		if up and lad != null:
			# stay over the ladder until the top (so it doesn't drift under the floor above), then step off
			var box: AABB = lad[0]
			var n: Vector3 = lad[1]
			var c := box.get_center()
			var hold := Vector3(c.x, 0, c.z) - n * 0.2
			if f.global_position.y > box.end.y - 0.4:
				hold = Vector3(c.x, 0, c.z) + n * 1.2
			var to := hold - Vector3(f.global_position.x, 0, f.global_position.z)
			f.yaw = atan2(to.x, to.z)
			f.in_move = Vector2(0, clampf(to.length() * 2.0, 0.12, 1.0))
	else:
		_ladder_t = 0.0
	# stuck: wriggle a random way with a hop for a second
	if _wiggle_t > 0.0:
		_wiggle_t -= dt
		f.in_move = Vector2(_wiggle_dir.dot(rt), _wiggle_dir.dot(fw))
		f.in_jump = f.is_on_floor() and randf() < dt * 4.0
	_unstick(dt, move_dir)
	if f.lying:   # (Hide & Seek) no hops while flat: a jump stands it up, and getting up is _hide_goal's call
		f.in_jump = false
	if game.debug:
		_draw_debug()
	elif _label.visible:
		_label.visible = false
		_path_mesh.visible = false

## direction along the nav path to the goal (flat), or straight at the goal when there's no path yet
func _path_dir() -> Vector3:
	if goal == Vector3.INF:
		return Vector3.ZERO
	var to_goal := goal - f.global_position
	if (state == "shop" or state == "hide" or state == "heal" or state == "rescue") and Vector2(to_goal.x, to_goal.z).length() < 0.8:
		return Vector3.ZERO   # on the pad: stand still to cash in (or, Hide & Seek, in its hiding spot)
	if state == "hide" and f.lying:
		return Vector3.ZERO   # (flat in its spot: it keeps still; it gets up to go anywhere)
	var nxt := goal
	if agent.is_inside_tree() and not agent.is_navigation_finished():
		nxt = agent.get_next_path_position()
	# taking a short cut (launch trampoline, portal): from its start, head for the trampoline / portal itself
	for w in game.level.layout.get("warps", []):
		var b := Vector3(w.b[0], w.b[1], w.b[2])
		var a := Vector3(w.a[0], w.a[1], w.a[2])
		if Vector2(nxt.x - b.x, nxt.z - b.z).length() < 1.5 and absf(nxt.y - b.y) < 1.5 \
				and Vector2(f.global_position.x - a.x, f.global_position.z - a.z).length() < 3.0 and absf(f.global_position.y - a.y) < 1.0:
			nxt = Vector3(w.t[0], a.y, w.t[1])
			break
	# through a window (AAA phase 7): straight across it, jumping at the glass if it's still in; upstairs, over the sill
	# and down onto the lawn
	var went := false
	for w in game.level.windows:
		if not bool(w.ax):
			continue
		var at: float = w.at
		var dm: float = f.global_position.z - at
		var dn: float = nxt.z - at
		# the path really goes through this window: the next point is well across (not a doorway on the wall line), close
		# (a window link is 3–4 m), and the line to it crosses the wall inside the opening
		if absf(dm) > 2.6 or absf(dn) < 0.5 or signf(dm) == signf(dn) or absf(f.global_position.y - (float(w.s0) - 0.45)) > 1.0:
			continue
		if Vector2(nxt.x - f.global_position.x, nxt.z - f.global_position.z).length() > 4.5:
			continue
		var u: float = lerpf(f.global_position.x, nxt.x, dm / (dm - dn))
		if u < float(w.a) + 0.3 or u > float(w.b) - 0.3:
			continue
		# (16 Dec: a broken pane is kept and switched off since 12 Dec, so "still there" was always true: glass_whole)
		var glass: bool = w.body != null and game.glass_whole(w.body)
		if glass and absf(dm) < 1.5 and f.is_on_floor():
			f.in_jump = true
		went = true
		if not _in_window:
			window_trips += 1
			var kind := "up out" if float(w.s0) > 1.0 else ("in" if absf(nxt.z) < absf(f.global_position.z) else "out")
			window_kinds[kind + " " + state] = int(window_kinds.get(kind + " " + state, 0)) + 1
		_in_window = true
		return Vector3(0, 0, -signf(dm))
	if not went:
		_in_window = false
	# taking a roof zip up (Pete, 29 Nov): from its foot, stand on the ring and jump to grab the handle
	for z in game.level.roof_zips:
		var box: AABB = z.box
		var pad := Ziplines.roof_pad(z)
		var land: Vector3 = z.over if z.has("over") else pad   # (the Valley's rock lifts land a few metres in)
		if nxt.y > box.end.y - 1.0 and Vector2(nxt.x - land.x, nxt.z - land.z).length() < 3.0 \
				and absf(f.global_position.y - pad.y) < 1.0 and Vector2(f.global_position.x - pad.x, f.global_position.z - pad.z).length() < 3.0:
			var to := Vector3(pad.x - f.global_position.x, 0, pad.z - f.global_position.z)
			if to.length() < 0.35:
				f.in_jump = f.is_on_floor()
				return Vector3.ZERO
			return to.normalized()
	# (the Valley) a zip from rock to rock: when the route goes across to its far pad, stand on this pad and jump
	for c in game.level.cross_zips:
		var cp: Vector3 = c.pad
		var ct: Vector3 = c.to
		if Vector2(nxt.x - ct.x, nxt.z - ct.z).length() < 3.0 and absf(nxt.y - ct.y) < 1.5 \
				and absf(f.global_position.y - cp.y) < 1.0 and Vector2(f.global_position.x - cp.x, f.global_position.z - cp.z).length() < 3.0:
			var tc := Vector3(cp.x - f.global_position.x, 0, cp.z - f.global_position.z)
			if tc.length() < 0.5:
				f.in_jump = f.is_on_floor()
				return Vector3.ZERO
			return tc.normalized()
	# (11 Dec, Pete: "Ensure that bots climb/jump and scale all areas a human can") the route is crossing a link that
	# takes a jump (collection_game._ledge_links marks each with its move), and it makes the move a person would:
	# - "up2", a ledge over one jump's height: it stands on the take-off spot, jumps straight up, jumps again at the
	#   top, and only then goes in over the edge (run at the wall, it ends up under whatever overhangs the ledge: the
	#   first try, bots at a hut's eaves jumped into them 12 times in 37);
	# - "hop" and "leap", over a hole or a gap: a jump from the take-off end; in the air a second jump if it's coming
	#   down short, and it holds back if it's going to fly past (a 4 m leap down 2.4 m at a run carries 6.7 m);
	# - "up": a jump from the take-off end (and the rule below, as ever, where the map has the pull-up: that one
	#   wants something solid at foot height, and a ledge that overhangs has none: bots stood under those). One it
	#   jumps at five times in 15 s without getting up is shut for the match: a few have something overhead;
	# - "drop" and "step" are walked. One it has stood on for 3 s is shut: some drops are a gap a body doesn't fit
	#   down, which bots only reach now that the tops they're on are joined up;
	# - "via", by way of a perch its map has no floor on (a tree's top; the map lists them): onto the perch as up a
	#   high ledge, from the take-off spot the map gives; from the perch a jump at the landing and a second at the top.
	var lk := _route_link()
	if lk == null and _via_lk != null:
		if is_instance_valid(_via_lk) and _via_lk.enabled and _now() - _via_t < 8.0:
			lk = _via_lk
		else:
			_via_lk = null
	if lk != null and lk.has_meta("jump") and not f.on_ladder and not f.zip_ride and not f.downed:
		var kind: String = lk.get_meta("jump")
		var le := lk.get_global_end_position()
		var ls := lk.get_global_start_position()
		var here: Vector3 = f.global_position
		var off := Vector2(le.x - here.x, le.z - here.z).length()
		var span := Vector2(le.x - ls.x, le.z - ls.z)
		var from := Vector2(here.x - ls.x, here.z - ls.z)
		var grounded: bool = f.is_on_floor()
		var can_double: bool = f.air_jumps > 0 and f.stamina >= f.DJ_COST
		if kind == "via":
			var perch: Vector3 = lk.get_meta("via")
			var foot: Vector3 = lk.get_meta("foot")
			var to_perch := Vector3(perch.x - here.x, 0, perch.z - here.z)
			var to_foot := Vector3(foot.x - here.x, 0, foot.z - here.z)
			var to_land := Vector3(le.x - here.x, 0, le.z - here.z)
			if grounded and here.y > le.y - 1.0:
				_via_lk = null   # (up)
			elif grounded and absf(here.y - perch.y) < 0.7 and to_perch.length() < 1.3:
				# on the perch: the jump across, once it has the breath for the second
				_via_leap = false
				_via_lk = lk
				_via_t = _now()
				if f.stamina < f.DJ_COST:
					return Vector3.ZERO
				if not _jump_was:
					f.in_jump = true
					link_jumps += 1
					_via_leap = true
				return to_land.normalized()
			if _via_leap:
				if grounded:
					_via_leap = false
				else:
					if can_double and not _jump_was and f.velocity.y < 0.5 and here.y < le.y - 1.0:
						f.in_jump = true
						double_jumps += 1
					return to_land.normalized()
			if here.y < le.y - 1.0:
				if grounded:
					if absf(here.y - foot.y) < 0.8 and to_foot.length() < 10.0:
						if to_foot.length() < 0.3 and Vector2(f.velocity.x, f.velocity.z).length() < 2.5:
							# (the perch gone, a felled tree: the link is shut)
							if _clear_line(perch + Vector3(0, 0.6, 0), perch - Vector3(0, 0.5, 0)):
								lk.enabled = false
								game.shut_links.append(lk)   # (opened again for the next match: collection_game.reset_match)
								game.dead_links.append("via %s: its perch is gone" % str(perch.snapped(Vector3.ONE * 0.1)))
							elif f.stamina >= f.DJ_COST and not _jump_was and _link_try(lk, kind):
								f.in_jump = true
								link_jumps += 1
								_via_lk = lk
								_via_t = _now()
							return Vector3.ZERO
						return to_foot.normalized() * clampf(to_foot.length() * 1.5, 0.25, 1.0)
				elif can_double:
					if f.velocity.y < 0.5 and not _jump_was:
						f.in_jump = true
						double_jumps += 1
					return to_foot.normalized() * clampf(to_foot.length() * 2.0, 0.0, 1.0)
				else:
					return to_perch.normalized() * clampf(to_perch.length() * 2.0, 0.0, 1.0)
		elif kind == "up2":
			if here.y < le.y - 0.5:
				var back := Vector3(ls.x - here.x, 0, ls.z - here.z)
				if grounded:
					if absf(here.y - ls.y) < 0.8 and from.length() < span.length() + 2.0:
						if back.length() < 0.3 and Vector2(f.velocity.x, f.velocity.z).length() < 2.5:
							# (it waits for the breath for the second jump: without it the first is wasted)
							if f.stamina >= f.DJ_COST and not _jump_was and _link_try(lk, kind):
								f.in_jump = true
								link_jumps += 1
							return Vector3.ZERO
						return back.normalized() * clampf(back.length() * 1.5, 0.25, 1.0)
				elif can_double:
					# (at the top of a whole jump: stopped short by something overhead, the second is wasted)
					if f.velocity.y < 0.5 and here.y > ls.y + 1.2 and not _jump_was:
						f.in_jump = true
						double_jumps += 1
					return back.normalized() * clampf(back.length() * 2.0, 0.0, 1.0)
		elif kind == "drop" or kind == "step":
			if lk != _walk_lk:
				_walk_lk = lk
				_walk_t = 0.0
			elif grounded and not (target != null and is_instance_valid(target) and visible_foes.has(target)):
				_walk_t += get_physics_process_delta_time()
				if _walk_t > 3.0:
					_shut_link(lk, kind)
					_walk_lk = null
		elif kind == "hop" or kind == "leap" or kind == "up":
			if grounded:
				# (only from the take-off end: landed on the far side it walks on; fallen short somewhere else, it doesn't
				# jump at the air)
				var prog := span.normalized().dot(from)
				if absf(here.y - ls.y) < 0.8 and from.length() < 1.6 and prog < maxf(0.5, span.length() * 0.35):
					if kind == "leap" and prog < -0.4:
						return Vector3(ls.x - here.x, 0, ls.z - here.z).normalized()
					if not _jump_was and _link_try(lk, kind, 5 if kind == "up" else 3):
						f.in_jump = true
						link_jumps += 1
				elif kind == "up" and not game.pull_up and absf(here.y - ls.y) < 0.8 and here.y < le.y - 0.5 and from.length() < 6.0:
					# (the Mansion) still down, off the take-off end: a jump that slid off the thing's side left it
					# pressing at it from beside (a bot stood so for 15 s). Back to the take-off end
					return Vector3(ls.x - here.x, 0, ls.z - here.z).normalized()
			elif kind != "up" and off > 0.3:
				# where it comes down, by how fast it's going at the far end and how long till it's down at its height
				var to_end := Vector2(le.x - here.x, le.z - here.z) / off
				var v_to := to_end.dot(Vector2(f.velocity.x, f.velocity.z))
				var h := here.y - le.y
				var vy: float = f.velocity.y
				var fall := (vy + sqrt(maxf(0.0, vy * vy + 86.0 * h))) / 43.0
				if can_double and not _jump_was and vy < 0.5 and h > -1.5 and (h < 0.0 or v_to * fall < off - 0.8):
					f.in_jump = true
					double_jumps += 1
				elif v_to * fall > off + 0.6:
					return Vector3(-to_end.x, 0, -to_end.y)
	# (the Valley) the route climbs a ledge (collection_game._ledge_links): jump at it; the pull-up (fighter._mantle) does
	# the rest while it keeps going at it
	# (not when the route's next point is the top of a ladder: it walks onto the rungs; a jump there pushes it off them)
	var rise := nxt.y - f.global_position.y
	if rise > 0.6 and f.is_on_floor() and game.level.site and game.level.site.climb_help and Vector2(nxt.x - f.global_position.x, nxt.z - f.global_position.z).length() < 3.0 \
			and not _ladder_up_to(nxt):
		var feet := f.global_position + Vector3.UP * 0.3
		if not _clear_line(feet, Vector3(nxt.x, feet.y, nxt.z)):
			if not f.in_jump:
				ledge_jumps += 1
			f.in_jump = true
	var d := nxt - f.global_position
	d.y = 0
	if d.length() < 0.3:
		d = Vector3(to_goal.x, 0, to_goal.z)
		if d.length() < 0.6:
			return Vector3.ZERO
	return d.normalized()

## the link its route is crossing now (the last point of the route it passed was a link's start), or null
func _route_link() -> NavigationLink3D:
	if not agent.is_inside_tree() or agent.is_navigation_finished():
		return null
	var res := agent.get_current_navigation_result()
	var i := agent.get_current_navigation_path_index()
	if i < 1 or i > res.path_types.size() or i > res.path_owner_ids.size():
		return null
	if res.path_types[i - 1] != NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK:
		return null
	return instance_from_id(res.path_owner_ids[i - 1]) as NavigationLink3D

## a take-off on a jump link: true to go. The fourth (or `tries` and one) on the same link inside 15 s shuts the link for the match instead
## (one no bot can make would have them jumping at it for good; game.dead_links lists them for the checks)
func _link_try(lk: NavigationLink3D, kind: String, tries := 3) -> bool:
	if lk != _try_link or _now() - _try_t > 15.0:
		_try_link = lk
		_try_n = 0
		_try_t = _now()
	_try_n += 1
	if _try_n <= tries:
		return true
	_shut_link(lk, kind)
	_try_link = null
	return false

## a link no bot gets along: shut for the match (game.dead_links lists them for the checks), and its route planned again
func _shut_link(lk: NavigationLink3D, kind: String) -> void:
	if lk.enabled:
		lk.enabled = false
		game.shut_links.append(lk)   # (opened again for the next match: collection_game.reset_match)
		game.dead_links.append("%s %s to %s" % [kind, str(lk.get_global_start_position().snapped(Vector3.ONE * 0.1)), str(lk.get_global_end_position().snapped(Vector3.ONE * 0.1))])
	_replan_t = _now() + 0.2

## whether its route goes within r of p (valley_dressing.gd asks before a tyre throws it up onto a roof)
func heading_to(p: Vector3, r: float) -> bool:
	if not agent.is_inside_tree() or goal == Vector3.INF:
		return false
	for q in agent.get_current_navigation_path():
		if q.distance_to(p) < r:
			return true
	return false

## how it moves in a fight, by style
func _fight_move(tdist: float, melee: bool, dt: float) -> Vector3:
	var to: Vector3 = target.global_position - f.global_position
	to.y = 0
	var dir := to.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	_strafe_t -= dt
	if _strafe_t <= 0.0:   # steadier than 1v1's 0.5–1.3 s (Pete, 1 Dec: calmer)
		_strafe_t = randf_range(1.0, 2.2)
		_strafe_dir = -_strafe_dir
		# (Sniper Splat!, 18 Dec) with a sniper, past SNIPE_CLOSE: half of these stretches it stands still at a crouch
		_still = game.splat != null and not melee and Weapons.is_sniper(f.gun_id) and difficulty != "easy" and randf() < 0.5
	if _still and tdist > SNIPE_CLOSE and not _wants_cover(tdist):
		return Vector3.ZERO
	_still = false if tdist <= SNIPE_CLOSE else _still
	var strafe: float = float(_s.strafe) * float(_d.get("strafe_k", 1.0))
	_dodge_t -= dt
	var hop: float = float(_s.jump) + (DODGE * float(_d.dodge) if _dodge_t > 0.0 and not melee else 0.0)
	var flank: bool = bool(_d.flank)
	if randf() < hop * dt and f.is_on_floor():
		f.in_jump = true
	var path := _path_dir()
	if melee:
		if target.downed or tdist < 2.2:
			return dir if tdist > 1.4 else side * _strafe_dir * 0.4
		if flank and String(target.gun_id) != "" and tdist > 3.5 and style != "lurker":   # at a gun: curve in, harder to hit (AAA phase 7)
			return (dir + side * _side * 0.6).normalized()
		match style:
			"flanker" when flank:
				return (dir + side * _side * 0.9).normalized() if tdist > 3.5 else dir
			"lurker":
				return Vector3.ZERO if tdist > 13.0 else dir
			_:
				return (dir + side * _strafe_dir * 0.35 * strafe).normalized() if path.dot(dir) > 0.5 or path == Vector3.ZERO else path
	# with a gun: keep a fighting distance and strafe
	var want := 9.0 if style == "duelist" else (4.0 if style == "rusher" or style == "breacher" else 7.0)
	var push := 0.0
	if tdist > want + 2.0:
		push = 1.0
	elif tdist < want - 2.0:
		push = -0.7
	var m := dir * push + side * _strafe_dir * 0.6 * strafe
	if flank and (style == "flanker" or style == "hunter"):   # round to their side and keep circling one way (AAA phase 7: flanking)
		m = dir * push * 0.7 + side * _side * 0.95 * strafe
	if push > 0.0 and path != Vector3.ZERO and path.dot(dir) < 0.5:
		m = path + side * _strafe_dir * 0.3   # follow the path round corners when closing in
	return m.normalized() if m.length() > 0.05 else Vector3.ZERO

## guns fire in bursts with pauses between them (shorter, faster bursts on harder levels). Shots are counted by the
## ammo going down: the fighter fires before this runs each tick, so "ready to fire" was almost never seen here and the
## bursts never ended (review, 2 Dec: every bot emptied its magazine in one go on one aim error)
var _rh_ammo := -1
var _rh_gun := ""
var _rh_shots := 0

func _count_shots() -> void:
	if f.gun_id == _rh_gun and f.ammo < _rh_ammo:
		_rh_shots += _rh_ammo - f.ammo
		if state in ["peek", "steady", "post"]:
			snipe_shots += _rh_ammo - f.ammo
	_rh_ammo = f.ammo
	_rh_gun = f.gun_id

func _gun_rhythm(dt: float) -> bool:
	if _pause_t > 0.0:
		_pause_t -= dt * (1.0 / float(_d.rof))
		_rh_shots = 0
		return false
	if _burst_left <= 0:
		_burst_left = int(_d.burst) + randi() % 3
	if _rh_shots > 0:
		_burst_left -= _rh_shots
		_rh_shots = 0
		if _burst_left <= 0:
			var p: Array = _d.pause
			_pause_t = randf_range(p[0], p[1])
			_new_aim_error()
			return false
	return true

## if it hasn't moved for a while when it should have: hop, then pick something else to do
func _unstick(dt: float, move_dir: Vector3) -> void:
	if move_dir.length() < 0.1 or f.downed or f.on_ladder:
		_stuck_t = 0.0
		_last_pos = f.global_position
		return
	if f.global_position.distance_to(_last_pos) < dt * 1.5:
		_stuck_t += dt
	else:
		_stuck_t = maxf(0.0, _stuck_t - dt * 2.0)
	_last_pos = f.global_position
	if _stuck_t > 0.6 and f.is_on_floor():
		f.in_jump = true
	if _stuck_t > 2.5:
		_stuck_t = 0.0
		var a := randf() * TAU
		_wiggle_dir = Vector3(cos(a), 0, sin(a))
		_wiggle_t = 1.0
		seen.erase(_goal_item())
		_explore_t = 0.0
		if state == "roof":
			_roof_left = 0.0
		_chase_foe = null
		state = "stuck"
		goal = Vector3.INF

## whether p is the top of a ladder (where its link sets the route down: collection_game.gd)
func _ladder_up_to(p: Vector3) -> bool:
	for l in game.level.layout.get("ladders", []):
		if l.get("lift", false):
			continue
		var a: Array = l.b
		if absf(p.y - float(a[4])) < 1.0 and Vector2(p.x - (float(a[0]) + float(a[3])) * 0.5, p.z - (float(a[2]) + float(a[5])) * 0.5).length() < 2.0:
			return true
	return false

## which end of a ladder its route leaves by: 1 the top, -1 the foot, 0 when the route doesn't say (no route yet, or
## what's left of it isn't by the ladder). The last point of the route that is still by the ladder (within 3 m across)
## is where it leaves: nearer the top or the foot
func _ladder_way(box: AABB) -> int:
	if not agent.is_inside_tree():
		return 0
	var pts := agent.get_current_navigation_path()
	var mid := box.get_center()
	var got := false
	var y := 0.0
	for i in range(maxi(agent.get_current_navigation_path_index(), 0), pts.size()):
		if Vector2(pts[i].x - mid.x, pts[i].z - mid.z).length() > 3.0:
			break
		got = true
		y = pts[i].y
	if not got:
		return 0
	return 1 if y > mid.y else -1

func _ladder_here() -> Variant:
	for l in game.level.layout.get("ladders", []):
		if l.get("lift", false):
			continue
		var a: Array = l.b
		var box := AABB(Vector3(a[0], a[1], a[2]), Vector3(float(a[3]) - float(a[0]), float(a[4]) - float(a[1]), float(a[5]) - float(a[2])))
		if box.grow(0.6).has_point(f.global_position + Vector3.UP * 0.6):
			return [box, Vector3(float(l.get("nx", 0)), 0, float(l.get("nz", 0)))]
	return null

func _goal_item() -> Variant:
	for it in seen:
		if is_instance_valid(it) and it.global_position.distance_to(goal) < 0.5:
			return it
	return null

# ---------------------------------------------------------------- debug view (F3)

func _draw_debug() -> void:
	_label.visible = true
	var tname: String = target.display_name if target and is_instance_valid(target) else "-"
	_label.text = "%s · %s · %s\nsees %d · target %s" % [state, style, difficulty, seen.size(), tname]
	if state == "shop":
		_label.text += "\nshop %s · ruled out %d" % [game.level.shop_spots[_shop_known].name if _shop_known >= 0 else "?", _shops_checked.size()]
	_path_mesh.visible = true
	var im := _path_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	var pts := agent.get_current_navigation_path()
	if pts.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in pts:
			im.surface_add_vertex(p + Vector3.UP * 0.15)
		im.surface_end()
