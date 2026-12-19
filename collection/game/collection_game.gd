extends Node3D
## The match: every fighter, the stars, the weapon pickups, the shop cash-in, respawning, glass and the kill feed.
## main.gd creates it (as "Game") and hands it to every fighter. It isn't an autoload: the open editor rewrites
## project.godot, so keeping the match out of it means nothing an agent adds there can be lost.
##
## Rules (DESIGN §2–6): 6 stars hidden inside the house (both floors, never the roof), each at least 7 m from other
## stars, pickups and players and as far from the other stars as it can be; a taken star comes back 8-14 s later at
## least 25 m away. Hold 10 and you can't pick up more: get to the open shop and stand at it.
## Going down costs 2 stars, dying costs the rest; lost stars lie where you fell for 10 s (approved improvement; 20 s until Pete, 1 Dec).
## 8+ stars and you're marked: outlined through walls and pinned on every minimap. Cashing in takes 5 s: start it
## standing at the shop, then a rainbow cone goes up over it and you can move and fight inside it while it counts
## (Pete, 4 Dec); stepping out or going down stops it. First to cash in wins; if nobody has when the 6-minute clock
## runs out, whoever holds the most stars does, a tie playing on till one is ahead (15 Dec, _tick_limit).
## Four shops: three in lawn corners against the boundary hedge and one on the roof (Pete, 3 Dec); only one is open. It moves to another corner every
## minute, when a cash-in there is cut short by going down, and when stars dropped by a downed or killed player are picked up
## near it (Pete, 26 Nov). Which one is open only shows close up: a faint pad and a warm glow on its sign (Pete, 30 Nov).
## Weapons: everyone carries a bat (a random colour); 8 gun pickups, 80% indoors, 6 m apart, back somewhere new 15 s
## after being taken. Standing on a different gun offers a swap (interact): yours drops there with its bullets for 20 s.
## Respawn 3 s after dying at the spawn point furthest from everyone, leaving out the 3 roof spawns (test dummies go
## back to their own spot).

signal feed_msg(text: String, mine: bool)
signal center_msg(title: String, sub: String, secs: float)
signal leader_marked(f: Node)         # someone just reached 8 stars: the cue's sound (its screen-edge flash went on 10 Dec)
signal star_alarm(kind: String)       # "nine" (someone just reached 9), "ten" (someone holds 10), "clear" (nobody does)
signal state_changed(state: String)
signal won(f: Node)
signal shop_moved(i: int)            # the open shop is now shop i (level.shop_spots)
signal item_revealed(f: Node, kind: String, id: String, skin: String)   # f burst a pickup's crate (hud: crates/item_reveal.gd)
signal noise(pos: Vector3, radius: float, src: Node)   # gunshots and punches; bots within earshot may go and look
signal hide_news(parts: Array, sub: String)   # (Hide & Seek) found, spotted, the jail: big on screen (hud.gd), words and fighters

const Weapons := preload("res://weapons/weapons.gd")
const Effects := preload("res://weapons/effects.gd")
const Sfx := preload("res://audio/sfx.gd")
const StarBurst := preload("res://stars/star_burst.gd")
const WINDOW_IN_COST := 16.0     # a bot's path in through a ground-floor window costs this many metres extra (out: 8)
const Pickup := preload("res://pickups/pickup.gd")
const Star := preload("res://stars/star.gd")
const Gadgets := preload("res://gadgets/gadgets.gd")
const ShopCover := preload("res://shop/shop_cover.gd")
const ShopOutline := preload("res://shop/shop_outline.gd")
const Bolts := preload("res://weapons/bolts.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const KingMode := preload("res://game/modes/king_mode.gd")
const HideMode := preload("res://game/modes/hide_mode.gd")
const Jail := preload("res://game/modes/jail.gd")
const SplatMode := preload("res://game/modes/splat_mode.gd")
const RaceMode := preload("res://game/modes/race_mode.gd")

## the game mode (DESIGN §13; Pete, 6 Dec): "collection" (the stars and the shop, all of this file), "king" (King of
## the Hill: game/modes/king_mode.gd takes the fight's ticks, downs and deaths; no stars, the shop for refills only), or
## "hide" (Hide & Seek: game/modes/hide_mode.gd runs the rounds; no stars, shops or damage, only the speed boosts out),
## or "splat" (Splat Snipers, 11 Dec: game/modes/splat_mode.gd keeps the 5-minute clock and the eliminations; no stars
## or shops, every gun crate a paint sniper), or "race" (Kill Race, 18 Dec: game/modes/race_mode.gd keeps the clock
## and the race to 20; no stars or shops, twice the crates, no downs).
## main.gd sets it before start() from the start screen's Mode (Settings.mode), `--mode=` or an autotest file's "mode".
var mode := "collection"
var king: Node = null                 # game/modes/king_mode.gd in King of the Hill
var hide_seek: Node = null            # game/modes/hide_mode.gd in Hide & Seek (not "hide": Node3D's own hide())
var splat: Node = null                # game/modes/splat_mode.gd in Splat Snipers
var paint: Node = null                # and its paint (paint/paint.gd), which fighter.gd hands each shot
var race: Node = null                 # game/modes/race_mode.gd in Kill Race

const STARS := 10             # to win
# Star Hunt's clock (15 Dec, the whole-game review's tier 1; the length is ours: King of the Hill's 6 minutes, Pete's
# pick there). A match had no clock and could go on for ever: 3 of 6 bot matches on the Cove never ended.
const TIME := 360.0
const LAST_MINUTE := 60.0     # the gong
const LOSE := 2               # lost when you go down
const DIE_DROP := 5           # dying loses them all, but only this many drop for others to take (Pete, 3 Dec)
const MARK := 8               # marked from here
const ON_MAP := 9             # Pete, 3 Dec: "increase star pickups" (was 6; 24 Nov: fewer stars out, was 14)
const STAR_GAP := 10.0        # never this close to a player, pickup or another star (Pete, 26 Nov: spread out; was 7)
const STAR_FAR := 25.0        # a replacement appears at least this far from the star just taken (was 12)
const STAR_WAIT := Vector2(5.0, 9.0)   # and only after this many seconds (Pete, 3 Dec: was 8-14; at first, at once)
const STAR_TRIES := 40        # candidate spots weighed for each star: the one furthest from the other stars wins
var _star_wait := {}          # hidden star -> seconds until it comes back
var star_wait := STAR_WAIT     # (the checks may try others when tuning the match length)
var _star_from := {}          # hidden star -> where it was taken
const STAR_R := 1.2           # pick-up reach, across
const STAR_H := 1.6           # and up/down
const DROP_LIFE := 20.0       # swapped-out guns lie there this long
const DEATH_GUN_LIFE := 5.0   # the gun someone held when eliminated lies where they fell this long (Pete, 4 Dec)
const STAR_DROP_LIFE := 5.0  # lost stars lie there this long (Pete, 1 Dec: was 20, then 10; less of a pile for the killer)
const CASH_TIME := 5.0   # (Pete, 4 Dec: "Increase the time you have to wait at the shop to deposit for the win to 5 seconds", was 2)
const CASH_R := 2.2
const SHOP_MOVE := 60.0       # the open shop moves to another corner after this long (Pete, 26 Nov)
const SHOP_NEAR := 15.0       # stars from a fallen player picked up this close to the open shop move it too
const SHOP_SEE := 12.0        # the open shop's cue starts to show this close (Pete, 30 Nov: only seen close up)
const SHOP_CLEAR := 6.0       # and is at full strength from here
const COUNTDOWN := 3.0
const GUN_PICKS := 12  # (Pete, 5 Dec: "increase the weapon boxes", was 8; 26 Nov: the two bat pickups became guns)
const BAT_PICKS := 0
const GADGET_PICKS := {"mine": 2, "stun": 2, "boost": 2}   # (Pete, 26 Nov)
const PICK_GAP := 10.0        # (Pete, 26 Nov: collectables never grouped; was 6)
const INDOOR_SHARE := 0.7     # pickups: 70% inside, 20% on the roof, 10% on the lawns (Pete, 26 Nov: mostly inside
const ROOF_SHARE := 0.2       # or on the roof; was 80% inside, 20% lawns)
const STAR_ROOF := 0.15       # and 15% of stars on the roof (they were never on it)
## double stars (Pete, 4 Dec: "On occasion place double stars next to each other as an added bonus for the harder to
## reach/higher/hidden spots they appear in"): a star that lands in a hard spot (_hard_spot: on a roof or rock top,
## up on something on the Valley, or tucked in a nook) sometimes gets a second star beside it, a bonus that isn't
## replaced once taken
const PAIR_CHANCE := 0.4      # a star in a hard spot comes as a pair this often
const PAIR_MAX := 2           # bonus stars out at once
const PAIR_GAP := 1.0         # the two this far apart (both within reach of one spot between them)
var pair_chance := PAIR_CHANCE   # (the checks set it)
var bonus: Array = []         # the bonus stars out now
var pairs := 0                # (the checks) pairs placed

var level: Node3D
var fighters: Array = []
var pickups: Array = []
var stars: Array = []                # map stars (always 6 nodes, some waiting to come back)
var drops: Array = []                # stars dropped by players
var cand_in: Array[Vector3] = []     # walkable floor spots inside the house (both floors, never the roof)
var cand_out: Array[Vector3] = []    # walkable spots on the front and back lawns
var cand_roof: Array[Vector3] = []   # walkable spots on the roof (over 10 m up)
var ready_done := false
var state := "loading"               # loading → countdown → fight → won
var clock := 0.0                     # counts up from the start of the fight
var countdown := COUNTDOWN
var winner: Node = null
var overtime := false                # Star Hunt: the clock ran out on a tie at the top
var on_time := false                 # (how_won) Star Hunt was won on the clock, not by a cash-in
var no_limit := false                # (the scripted checks, which stand about for minutes) no clock: it counts up
var _warned := false                 # the last minute's gong has gone
var cash_point := Vector3.ZERO       # where you stand to cash in: just in front of the shop
var cash_t := {}                     # fighter → seconds stood at the shop
var _cash_seen := {}                 # fighter → cash_t at the end of the last tick (a drop to 0 means it was cut short)
var _cash_snd := {}                  # fighter → its depositing sound, stopped if the cash-in is cut short
const CASH_FAIL_MIN := 0.25          # a cash-in cut shorter than this makes no sound (brushing the pad's edge)
var cash_stops := 0                  # (the checks) cash-ins cut short by going down
var shop_i := 0                      # which of level.shop_spots is open
var shop_t := SHOP_MOVE              # seconds until it moves on its own
var _pad: MeshInstance3D
var gadgets: Node3D                  # mines and stun grenades in play (gadgets/gadgets.gd)
var bolts: Node3D                    # crossbow bolts in flight (weapons/bolts.gd)
var _glow: OmniLight3D               # the open shop's sign glow (only close up)
var nav_region: NavigationRegion3D
var covers: Array = []                # the rainbow cones over the shops (shop/shop_cover.gd)
var outlines: Array = []              # the closed shop spots' outlines (shop/shop_outline.gd)
var nav_ms := 0                      # how long the navigation bake took
var ladder_links := 0
var cross_links := 0                 # (the Valley) nav links along the rock-to-rock zips
var warp_links := 0
var ledge_up := 0                    # (the Valley) nav links up onto a ledge (a jump and a pull-up)
var ledge_down := 0                  # (the Valley) nav links down off one
var ledge_up2 := 0                   # nav links up a higher ledge: a double jump (11 Dec)
var ledge_step := 0                  # nav links across to ground the mesh doesn't join, walked
var ledge_hop := 0                   # the same over a hole or a low thing: a jump
var ledge_leap := 0                  # nav links over a wider gap: a running jump
var via_links := 0                   # (a map's own: site.via_links) nav links by way of a perch with no floor of the bots' on it
var dead_links: Array[String] = []   # links bots gave up on (bot_brain._link_try, _shut_link), shut for the match
var ledge_ms := 0                    # how long finding the ledge links took
var step_links := 0                  # (a map's own stepping rocks: site.step_links) nav links up them, one jump each
var window_links := 0               # nav links through the windows (AAA phase 7)
var debug := false                   # F3: show what every bot is doing, seeing and where it's going
var _pad_mat: StandardMaterial3D
var _t := 0.0

func add_fighter(f: Node) -> void:
	fighters.append(f)
	f.went_down.connect(_on_down.bind(f))
	f.died.connect(_on_died.bind(f))
	f.got_up.connect(_on_up.bind(f))

func fighting() -> bool:
	return state == "fight"

## call once the level is built: waits for physics, finds floor spots, bakes navigation, lays out stars and pickups,
## then starts the countdown (or, with begin = false, waits on the start screen until begin_countdown())
func start(begin := true) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_find_spots()
	await _bake_nav()
	_shops_make()
	gadgets = Gadgets.new()
	gadgets.name = "Gadgets"
	gadgets.game = self
	add_child(gadgets)
	bolts = Bolts.new()
	bolts.name = "Bolts"
	bolts.game = self
	add_child(bolts)
	_stars_make()
	for i in GUN_PICKS + BAT_PICKS:
		var p := Pickup.new()
		p.game = self
		p.kind = "gun" if i < GUN_PICKS else "bat"
		add_child(p)
		pickups.append(p)
		place_pickup(p)
	for k in GADGET_PICKS:
		for i in int(GADGET_PICKS[k]):
			var p := Pickup.new()
			p.game = self
			p.kind = k
			add_child(p)
			pickups.append(p)
			place_pickup(p)
	_king_make()
	_race_make()   # (before Hide & Seek's: its extra crates are parked first)
	_hide_make()
	_splat_make()
	ready_done = true
	_add_room_echo()
	if begin:
		begin_countdown()
	else:
		_set_state("menu")

# ---------------------------------------------------------------- the mode's own things

## Both modes' own things are made at load, whichever is chosen, and the other's are parked (hidden, still, out of
## the match's lists), so the start screen's Mode row swaps them at once (Pete, 6 Dec: "Change maps or modes in the
## menu really needs to be instant"; it used to rebuild the whole world, and making them on the spot still took
## 0.1-0.4 s: the Hill's spots are a survey of the map, and new things are slow to draw the first time).

## Collection's shops: the rainbow cones (Pete, 4 Dec; after the bake, only up during a cash-in), the closed spots'
## outlines (Pete, 5 Dec), the open shop's pad and glow
var _parked_pad: MeshInstance3D
func _shops_make() -> void:
	if covers.is_empty() or not is_instance_valid(covers[0]):
		covers = ShopCover.add_all(level)
	if outlines.is_empty() or not is_instance_valid(outlines[0]):
		outlines = ShopOutline.add_all(level, level.SHOP_SIZE)
	_make_pad()
	_shops_on(mode == "collection" or mode == "king")

func _shops_on(on: bool) -> void:
	if on:
		if _pad == null:
			_pad = _parked_pad
		_open_shop(randi() % level.shop_spots.size())
		_sparkle_covers()   # (a rematch: the last winner's cone stops sparkling)
		return
	if _pad != null:
		_parked_pad = _pad
		_pad = null   # (_tick_shop_cue leaves it alone)
	_parked_pad.visible = false
	_glow.visible = false
	for c in covers:
		if is_instance_valid(c):
			ShopCover.set_up(c, false)
	for o in outlines:
		if is_instance_valid(o):
			(o as Node3D).visible = false
	cash_t.clear()

## Collection's stars on the map
var _parked_stars: Array = []
func _stars_make() -> void:
	for i in ON_MAP:
		var s := Star.new()
		add_child(s)
		stars.append(s)
	_stars_on(mode == "collection")

func _stars_on(on: bool) -> void:
	if on:
		stars.append_array(_parked_stars)
		_parked_stars.clear()
		for s in stars:
			s.visible = true
			s.process_mode = Node.PROCESS_MODE_INHERIT
			var spot: Variant = _star_spot(s)
			if spot == null:
				s.hide_star()
				_star_wait[s] = 1.0
			else:
				s.move_to(spot)
				_maybe_pair(spot)
		return
	for s in bonus + drops:
		if is_instance_valid(s):
			s.queue_free()
	bonus.clear()
	drops.clear()
	_star_wait.clear()
	for s in stars:
		s.hide_star()
		s.visible = false
		s.process_mode = Node.PROCESS_MODE_DISABLED
	_parked_stars.append_array(stars)
	stars.clear()

## King of the Hill's crown, stand and Hill
var _king_node: Node
func _king_make() -> void:
	_king_node = KingMode.new()
	_king_node.name = "King"
	add_child(_king_node)
	_king_node.setup(self)
	_king_on(mode == "king")

func _king_on(on: bool) -> void:
	king = _king_node if on else null
	if not on:
		_king_node.visible = false

## Hide & Seek's rounds (it has nothing on the map of its own till the fight starts), and the pickups it leaves out:
## every gun and gadget crate but the speed boosts (plan_modes.md §2: "Gun crates are off. Speed boosts are out")
var _hide_node: Node
var _parked_picks: Array = []
func _hide_make() -> void:
	_hide_node = HideMode.new()
	_hide_node.name = "Hide"
	add_child(_hide_node)
	_hide_node.setup(self)
	_hide_on(mode == "hide")

func _hide_on(on: bool) -> void:
	hide_seek = _hide_node if on else null
	_hide_node.set_on(on)   # (its sheets and covers, Pete, 11 Dec)
	if on:
		for p in pickups.duplicate():
			if String(p.kind) != "boost":
				pickups.erase(p)
				_parked_picks.append(p)
				p.visible = false
				p.process_mode = Node.PROCESS_MODE_DISABLED
		return
	for p in _parked_picks:
		if is_instance_valid(p):
			p.visible = true
			p.process_mode = Node.PROCESS_MODE_INHERIT
			pickups.append(p)
	_parked_picks.clear()

## Splat Snipers' clock and paint; and its crates: every gun crate out holds a sniper while it's on (and a random gun
## again when it's turned off before a match)
var _splat_node: Node
func _splat_make() -> void:
	_splat_node = SplatMode.new()
	_splat_node.name = "Splat"
	add_child(_splat_node)
	_splat_node.setup(self)
	_splat_on(mode == "splat")

func _splat_on(on: bool) -> void:
	var was: bool = splat != null
	splat = _splat_node if on else null
	paint = _splat_node.paint if on else null
	_splat_node.set_on(on)
	if on == was:
		return
	_reroll_guns()

## a gun for a crate by the mode's rules: a sniper in Sniper Splat!, any gun as likely as any other in Kill Race, else
## Star Hunt's pool with the SMGs weighted
func gun_roll() -> String:
	if splat:
		return Weapons.random_sniper()
	return Weapons.random_any() if race else Weapons.random_gun()

## every gun crate out now holds a gun by the new mode's rules (a mode switched on the start screen)
func _reroll_guns() -> void:
	for p in pickups:
		if String(p.kind) == "gun" and p.active and not p.temporary:
			var gid := gun_roll()
			p.ammo = Weapons.full(gid)
			p.show_at(p.global_position, gid)

## Kill Race's clock and race, and its extra crates (Pete, 18 Dec: "double the usual gun availability"): twelve more gun
## crates and two more of each gadget, made at load with the rest and parked outside this mode
var _race_node: Node
var _race_extra: Array = []
func _race_make() -> void:
	_race_node = RaceMode.new()
	_race_node.name = "Race"
	add_child(_race_node)
	_race_node.setup(self)
	for i in RaceMode.EXTRA_GUNS:
		_race_extra.append(_race_pick("gun"))
	for k in RaceMode.EXTRA_GADGETS:
		for i in int(RaceMode.EXTRA_GADGETS[k]):
			_race_extra.append(_race_pick(k))
	_race_on(mode == "race")

func _race_pick(kind: String) -> Node:
	var p := Pickup.new()
	p.game = self
	p.kind = kind
	add_child(p)
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	return p

func _race_on(on: bool) -> void:
	var was: bool = race != null
	race = _race_node if on else null
	_race_node.set_on(on)
	if on == was:
		if on:   # (made at load in this mode: the extra crates out)
			for p in _race_extra:
				if not pickups.has(p):
					_race_unpark(p)
		return
	for p in _race_extra:
		if on:
			_race_unpark(p)
		else:
			pickups.erase(p)
			p.visible = false
			p.process_mode = Node.PROCESS_MODE_DISABLED
	_reroll_guns()

func _race_unpark(p: Node) -> void:
	p.visible = true
	p.process_mode = Node.PROCESS_MODE_INHERIT
	pickups.append(p)
	place_pickup(p)

## how long a taken crate waits before it comes back somewhere new (pickups/pickup.gd)
func pick_back() -> float:
	return RaceMode.PICK_BACK if race else Pickup.PICK_BACK

## another mode on the start screen, at once: the old mode's things parked, the new one's out. Only before a match.
var mode_switches := 0   # (the checks)
var mode_ms := 0.0       # (the checks) how long the last switch took
func set_mode(m: String) -> void:
	if m == mode or state != "menu":
		return
	var t0 := Time.get_ticks_usec()
	mode = m
	_shops_on(m == "collection" or m == "king")   # (King of the Hill: refills only, 8 Dec)
	_stars_on(m == "collection")
	_king_on(m == "king")
	_race_on(m == "race")   # (before Hide & Seek's: its extra crates are parked before Hide & Seek parks the rest)
	_hide_on(m == "hide")
	_splat_on(m == "splat")   # (after Hide & Seek's: the crates it hands back are made snipers)
	if m == "race":   # (and Kill Race's flat odds on those Hide & Seek handed back)
		_reroll_guns()
	mode_ms = (Time.get_ticks_usec() - t0) / 1000.0
	mode_switches += 1

func begin_countdown() -> void:
	reset_props()
	if gadgets:
		gadgets.clear_all()
	if bolts:
		bolts.clear_all()
	countdown = COUNTDOWN
	_set_state("countdown")
	if race:   # (Kill Race: the pistol in hand through the countdown)
		race.kit_all()
	Sfx.play_ui(self, "count_beat", -8.0)   # (8 Dec) the 3; the 2 and 1 in _process, GO as the fight starts
	center_msg.emit(mode_name().to_upper() + " · 8 PLAYERS · " + level.text("name").to_upper(), goal_text(), COUNTDOWN)

func mode_name() -> String:
	match mode:
		"king": return "King of the Hill"
		"hide": return "Hide & Seek"
		"splat": return "Sniper Splat!"
		"race": return "Kill Race"
	return "Star Hunt"   # (Pete, 11 Dec: Collection renamed Star Hunt; the code still calls the mode "collection")

## the match's goal in a line (the countdown's message)
func goal_text() -> String:
	return " · ".join(rules())

## the match's rules, one short line each: the HUD's loading card shows them big through the countdown (Pete, 14 Dec:
## "much bigger and crystal clear, 1 line per rule")
func rules() -> PackedStringArray:
	return rules_for(mode)

## any mode's rules, the same lines (the start screen's mode cards show them on hover, Pete 16 Dec); Random's own two
func rules_for(m: String) -> PackedStringArray:
	match m:
		"random":
			return PackedStringArray(["One of the five modes, drawn when you press Play", "The countdown tells you which, and how to win"])
		"race":
			return PackedStringArray(["You spawn with a bat and a pistol: twice the crates", "Streaks of 3, 5 and 8 in one life pay off",
				"The leader wears the crown: worth %d" % RaceMode.BOUNTY, "First to %d points, or the most in %d minutes" % [RaceMode.WIN, int(RaceMode.TIME / 60.0)]])
		"king":
			return PackedStringArray(["Grab the crown and keep it", "Only the king can be hurt",
				"1 point a second, 2 in the gold Hill", "First to %d points, or the most in %d minutes" % [KingMode.WIN, int(KingMode.TIME / 60.0)]])
		"hide":
			return PackedStringArray(["Two teams of %d: one seeks, one hides, then swap" % HideMode.TEAM_N, "A seeker's bat sends you to jail",
				"Smash the jail's lock 10 times to free your team", "Hiders: your stun comes back every minute", "Seekers win a round only by finding everyone", "Best of %d rounds: first team to %d wins" % [HideMode.ROUNDS, HideMode.WIN_ROUNDS]])
		"splat":
			return PackedStringArray(["Find a paint sniper in a purple crate", "Splat players to eliminate them",
				"At 1:00 left, grab the rainbow sniper", "Most eliminations in %d minutes wins" % int(SplatMode.TIME / 60.0)])
	var out := PackedStringArray()   # (Star Hunt: the map's own line, as maps.gd words it, minus "Start with a bat")
	for r in String(level.text("goal")).split(" · "):
		if r != "Start with a bat":
			out.append(r[0].to_upper() + r.substr(1))
	out.append("Or hold the most stars after %d minutes" % int(TIME / 60.0))   # (15 Dec: the clock)
	return out

## the clock as shown (the HUD, pause): counting down from 6:00 in Star Hunt (15 Dec; up till then) and King of the
## Hill, from 5:00 in Sniper Splat!, "OT" in overtime, and in Hide & Seek the hiding time, then the hunt's
func clock_text() -> String:
	if (king and king.overtime) or (splat and splat.overtime) or (race and race.overtime) or overtime:
		return "OT"
	if hide_seek:
		return hide_seek.clock_text()
	var secs: int = ceili(mode_time_left()) if (king or splat or race) else (int(clock) if no_limit else ceili(time_left()))
	return "%d:%02d" % [secs / 60, secs % 60]

## Star Hunt's clock: seconds left; 0 in overtime
func time_left() -> float:
	return maxf(0.0, TIME - clock)

## (18 Dec, the HUD's last-10-seconds beat) seconds left on whatever clock is running out now, or -1 with none (overtime,
## no limit, Hide & Seek's hiding time, which has its own count on the seekers' black screen)
func secs_left() -> float:
	if state != "fight" or (king and king.overtime) or (splat and splat.overtime) or (race and race.overtime) or overtime or no_limit:
		return -1.0
	if hide_seek:
		return hide_seek.time_left() if hide_seek.phase == "seek" else -1.0
	return mode_time_left()

## the running mode's clock: seconds left
func mode_time_left() -> float:
	if king:
		return king.time_left()
	if splat:
		return splat.time_left()
	return race.time_left() if race else time_left()

## (Pete, 18 Dec, the review's P5: "the last minute plays like any other") Star Hunt's last minute: whoever has the most
## stars flashes on everyone else's minimap every 10 s (from 1:00 left, for 2.5 s; ui/minimap.gd), and each bot hears
## of it as it flashes and goes after them (bot_brain.gd _lead_heard)
const LEAD_FROM := 60.0
const LEAD_EVERY := 10.0
const LEAD_SHOW := 2.5
var lead_flashes := 0   # (the checks)

## seconds into the leader's flash cycle now, or -1 outside Star Hunt's last minute
func lead_phase() -> float:
	if mode != "collection" or hide_seek or king or splat or race:
		return -1.0
	var s := secs_left()
	if s < 0.0 or s > LEAD_FROM:
		return -1.0
	return fmod(LEAD_FROM - s, LEAD_EVERY)

## which flash of the last minute it is (0 at 1:00 left, 1 at 0:50 ...), or -1 outside it
func lead_cycle() -> int:
	var s := secs_left()
	return int((LEAD_FROM - s) / LEAD_EVERY) if lead_phase() >= 0.0 else -1

## the leader (or leaders, tied): the most stars, one at least, alive
func leaders() -> Array:
	var most := 0
	var out: Array = []
	for f in fighters:
		if not f.alive or int(f.stars) < most or int(f.stars) <= 0:
			continue
		if int(f.stars) > most:
			most = int(f.stars)
			out.clear()
		out.append(f)
	return out

## what the standings count: stars, the crown's points, Hide & Seek's, or Splat Snipers' eliminations
func score_of(f: Node) -> int:
	if hide_seek:   # (no points since 15 Dec: the team's rounds are the score; here, who they found)
		return int(hide_seek.found.get(f, 0))
	if splat:
		return splat.points(f)
	if race:
		return race.points(f)
	return king.points(f) if king else int(f.stars)

## and the most there is (the HUD's plate): 10 stars, or 100 points (Hide & Seek has no goal: its plate shows the round;
## Splat Snipers none: the most when the clock runs out)
func score_goal() -> int:
	if mode == "hide":
		return HideMode.ROUNDS
	if mode == "splat":
		return 0
	if mode == "race":
		return RaceMode.WIN
	return KingMode.WIN if mode == "king" else STARS

func _set_state(s: String) -> void:
	state = s
	state_changed.emit(s)

# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	_t += dt
	_tick_props(dt)
	_tick_holes(dt)
	_tick_settling(dt)
	_tick_shards()
	_tick_chunks()
	_tick_shop_cue()
	match state:
		"countdown":
			var before := ceili(countdown)
			countdown -= dt
			if ceili(countdown) != before and countdown > 0.0:
				Sfx.play_ui(self, "count_beat", -8.0)   # (8 Dec, Pete: "B marimba", in place of 1v1's tick)
			if countdown <= 0.0:
				_set_state("fight")
				Sfx.play_ui(self, "count_go", -8.0)
				if hide_seek:   # (Hide & Seek: round 1's own message)
					hide_seek.begin()
				elif splat:
					center_msg.emit("GO", "Find a sniper", 1.0)
				elif race:
					center_msg.emit("GO", "First to %d" % RaceMode.WIN, 1.0)
				else:
					center_msg.emit("GO", "Grab the crown" if king else "Find 10 stars", 1.0)
				if king:
					king.begin()
				if splat:
					splat.begin()
				if race:
					race.begin()
		"fight":
			clock += dt
			_tick_bounds(dt)
			if hide_seek:   # (no stars, shops or refills)
				hide_seek.tick(dt)
				return
			if splat:   # (no stars, shops or refills: a sniper's crate tops it up)
				splat.tick(dt)
				return
			if race:   # (no stars, shops or refills: crates and eliminations fill your gun)
				race.tick(dt)
				return
			if king:   # (the shop stands open for refills only, and moves as in Collection: Pete, 8 Dec)
				king.tick(dt)
				_tick_refill()
				shop_t -= dt
				if shop_t <= 0.0:
					move_shop("")
				return
			_tick_stars(dt)
			_tick_cash_in(dt)
			_tick_limit()
			_tick_refill()
			_sparkle_covers()
			shop_t -= dt
			if shop_t <= 0.0 and not _cashing():   # (never mid cash-in)
				move_shop("")

## Star Hunt's 6-minute clock (15 Dec): the gong with a minute left; at 0:00 whoever holds the most stars wins, or a tie
## at the top goes to overtime, which ends the moment one of them is ahead (the next star, or the other going down),
## as King of the Hill's does, or with a cash-in
func _tick_limit() -> void:
	if no_limit or state != "fight":
		return
	var left := time_left()
	if not _warned and left <= LAST_MINUTE:
		_warned = true
		Sfx.gong(self, "minute", -6.0)
		center_msg.emit("1 MINUTE LEFT", "The most stars at 0:00 wins · the leader shows on the map", 2.2)   # (17 Dec: the feed only shows kills)
		feed("1 minute left", false)
	if left > 0.0:
		return
	var best := -1
	var top: Array = []
	for f in fighters:
		var n := int(f.stars)
		if n > best:
			best = n
			top = [f]
		elif n == best:
			top.append(f)
	if top.size() == 1:
		on_time = true
		_win(top[0])
	elif not overtime:
		overtime = true
		Sfx.gong(self, "overtime", -4.0)
		center_msg.emit("OVERTIME", "A tie at %d · the next star wins" % best, 2.5)
		feed("Time's up: a tie at %d. Overtime" % best, false)

func _tick_stars(dt: float) -> void:
	# taking stars
	for f in fighters:
		if not f.alive or f.downed or f.stars >= STARS:
			continue
		for s in stars + drops + bonus:
			if not s.active:
				continue
			var d: Vector3 = f.global_position - s.global_position
			if Vector2(d.x, d.z).length() < STAR_R and absf(d.y) < STAR_H:
				_take_star(f, s)
				break
	# dropped stars fade out after 10 s
	for s in drops.duplicate():
		s.life -= dt
		if s.life <= 0.0:
			drops.erase(s)
			s.queue_free()
	# a taken star comes back somewhere else after a wait (8-14 s), far from where it went and from the others
	for s in stars:
		if s.active or not _star_wait.has(s):
			continue
		_star_wait[s] = float(_star_wait[s]) - dt
		if float(_star_wait[s]) <= 0.0:
			var spot: Variant = _star_spot(s, _star_from.get(s, Vector3.INF), STAR_FAR)
			if spot == null:
				spot = _star_spot(s)
			if spot != null:
				s.move_to(spot)
				_star_wait.erase(s)
				_maybe_pair(spot)
			else:
				_star_wait[s] = 1.0

## spreads the stars round the house: of STAR_TRIES good spots, the one furthest from every other star
## (another floor counts as 12 m apart)
## (18 Dec, the review's M3) the floor is picked first (the roof STAR_ROOF of the time), then the spot on it: picked a
## try at a time, a roof try nearly always won (another floor counts as 12 m further), so about 25% went up there
func _star_spot(s: Node, far_from := Vector3.INF, far_d := 0.0) -> Variant:
	var avoid := _avoid_for_star(s)
	var roof := randf() < STAR_ROOF and not cand_roof.is_empty()
	var best: Variant = _star_spot_in(cand_roof if roof else cand_in, s, avoid, far_from, far_d)
	if best == null and roof:   # (no room on the roof: inside, then)
		best = _star_spot_in(cand_in, s, avoid, far_from, far_d)
	return best

func _star_spot_in(list: Array[Vector3], s: Node, avoid: Array[Vector3], far_from: Vector3, far_d: float) -> Variant:
	var best: Variant = null
	var best_d := -1.0
	for i in STAR_TRIES:
		var p: Variant = pick_spot(list, avoid, STAR_GAP, far_from, far_d)
		if p == null:
			break
		var d := 999.0
		for o in stars:
			if o == s or not o.active:
				continue
			var q: Vector3 = o.global_position
			d = minf(d, Vector2(q.x - p.x, q.z - p.z).length() + (12.0 if absf(q.y - p.y) > 3.0 else 0.0))
		if d > best_d:
			best_d = d
			best = p
	return best

## (double stars) maybe a bonus star beside a map star just placed at p: only in a hard spot, PAIR_CHANCE of the time,
## and no more than PAIR_MAX out; always at one of a map's twin spots (the Valley's perches: Pete, 11 Dec)
func _maybe_pair(p: Vector3, force := false) -> bool:
	if not force and level.site and level.site.has_method("twin_spots") and (level.site.twin_spots() as Array).has(p):
		force = true
	if not force and (bonus.size() >= PAIR_MAX or randf() >= pair_chance or not hard_spot(p)):
		return false
	var q := _beside(p)
	if q == Vector3.INF:
		return false
	var b := Star.new()
	b.bonus = true
	add_child(b)
	b.move_to(q)
	bonus.append(b)
	pairs += 1
	return true

## a hard spot for a star: on a roof or a rock top (cand_roof), up on something on the Valley (a roof, a loft, a
## walkway's top: over 2.5 m above the ground there), or tucked away (walls within 3.5 m on 8 of 12 sides: a nook, a
## closet, behind the stairs; 9 within 3 m let under 1% of the house through)
func hard_spot(p: Vector3) -> bool:
	if cand_roof.has(p):
		return true
	if level.site and p.y - float(level.site.height(p.x, p.z)) > 2.5:
		return true
	var space := get_world_3d().direct_space_state
	var eye := p + Vector3.UP * 1.0
	var shut := 0
	for i in 12:
		var a := TAU * i / 12.0
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3(cos(a), 0, sin(a)) * 3.5, 1)).is_empty():
			shut += 1
	return shut >= 8

## a floor spot PAIR_GAP from p at its height with room to stand and nothing between, or INF
func _beside(p: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.7
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = body
	sq.collision_mask = 1
	var a0 := randf() * TAU
	for i in 8:
		var a := a0 + TAU * i / 8.0
		var q := p + Vector3(cos(a), 0, sin(a)) * PAIR_GAP
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, q + Vector3.UP * 1.0, 1)).is_empty():
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.2, q + Vector3.DOWN * 0.6, 1))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.8 or absf((hit.position as Vector3).y - p.y) > 0.3:
			continue
		sq.transform = Transform3D(Basis(), (hit.position as Vector3) + Vector3.UP * 1.0)
		if space.intersect_shape(sq, 1).is_empty():
			return hit.position
	return Vector3.INF

func _take_star(f: Node, s: Node) -> void:
	var at: Vector3 = s.global_position
	if f.get("model") != null and f.model != null:   # (15 Dec) a smile for it
		f.model.face("happy", 0.9)
	if s.bonus:
		bonus.erase(s)
		s.queue_free()
	elif s.dropped:
		drops.erase(s)
		s.queue_free()
		if state == "fight" and Vector2(at.x - cash_point.x, at.z - cash_point.z).length() < SHOP_NEAR:
			move_shop("stars taken near it")
	else:
		s.hide_star()
		_star_from[s] = at
		_star_wait[s] = randf_range(star_wait.x, star_wait.y)
	add_stars(f, 1)
	StarBurst.spawn(self, at + Vector3.UP * 1.05, f.stars >= STARS)   # it breaks into tiny sparkly stars (Pete, 9 Dec)
	# (Pete, 10 Dec: "I can barely hear it") all three louder: the pluck +5 dB (was -1), the chime +3 (was 0)
	# (Pete, 10 Dec, again: "still not loud enough!") your own star plays straight to you, not from the star's spot:
	# heard there, it faded with the camera's distance behind you (3-4 m in third person) and from walls between.
	# Everyone else's stays where it is.
	if f.is_player:
		if f.stars >= STARS:
			Sfx.play_ui(self, "star_last", 4.0)
		else:
			Sfx.play_ui(self, "star_b", 4.0)
			Sfx.play_ui(self, "star_ding", 3.0, ding_rate(f.stars))
	elif f.stars >= STARS:   # the 10th: brighter (Pete, 3 Dec), and heard a little further
		Sfx.play(self, "star_last", at, 3.0, 1.0, 20.0)
	else:
		Sfx.play(self, "star_b", at, 4.0, 1.0, 14.0, 0.03)   # the pluck (Pete, 6 Dec)
		Sfx.play(self, "star_ding", at, 3.0, ding_rate(f.stars), 14.0)   # and a ding over it, higher each star (Pete, 10 Dec)
	if f.is_player:
		feed("You found a star (%d/%d)" % [f.stars, STARS], true)
		if f.stars >= STARS:
			# (18 Dec, the review's B8: §6's words are the Mansion's; the Valley's and the Cove's shops aren't "outside")
			var how: String = "Get outside to the shop and cash them in" if level == null or level.site == null else String(level.text("shop_hint"))
			center_msg.emit("%d STARS" % STARS, how, 2.6)

## (Pete, 10 Dec: "rising a little in pitch with each star you hold") the ding's playback rate for the nth star held:
## up the C major scale from its E (audio/sfx/star_ding.mp3), in key with the pluck's C E G; the 9th is an octave and
## a step above the 1st (the 10th has its own chime)
const DING_STEPS := [0, 1, 3, 5, 7, 8, 10, 12, 13]
static func ding_rate(n: int) -> float:
	return pow(2.0, float(DING_STEPS[clampi(n - 1, 0, DING_STEPS.size() - 1)]) / 12.0)

## change someone's stars, with the feed lines and the marking that come with it
func add_stars(f: Node, n: int) -> void:
	var before: int = f.stars
	f.stars = clampi(before + n, 0, STARS)
	_update_mark(f, before)
	if not f.is_player and f.stars > before:
		if f.stars >= STARS:
			feed("%s has %d stars and is heading for the shop" % [f.display_name, STARS], false)

func _update_mark(f: Node, before: int) -> void:
	var now: int = f.stars
	_update_alarm(now, before)
	f.set_marked(now >= MARK)
	if now >= MARK and before < MARK:
		feed("%s %s %d stars: %s marked" % ["You" if f.is_player else f.display_name, "have" if f.is_player else "has", now, "you're" if f.is_player else "they're"], f.is_player)
		Sfx.gong(self, "marked", -6.0)
		leader_marked.emit(f)

## the 9-star alarm (Pete, 3 Dec: "When someone has collected 9 stars there should be a subtle alarm that goes off and
## maybe something like a subtle yellow flashing light in every room goes off - it only stays on if someone currently
## has 10 stars"): star_alarm for the rooms' lights, which flash 5 s at 9 and stay on while anyone holds 10. The
## sound only goes off when someone gets 10 (Pete, 4 Dec: "The alarm sound should only sound when someone has 10
## stars too"); the old code-made two-tone was taken out (Pete, 4 Dec: "remove the annoying alarm sound") and
## ALARM_SOUND is the one Pete picked of seven (4 Dec: "c", a facility siren; Freesound 420661, CC0, 3.5 s)
const ALARM_AT := 9
const ALARM_SOUND := "alarm_ten"
var alarm_ten := false        # someone holds 10 right now
var alarms := 0               # how many times the alarm sound went off, at 10 (the checks)

func _update_alarm(now: int, before: int) -> void:
	if now >= ALARM_AT and before < ALARM_AT and now < STARS:
		star_alarm.emit("nine")
	var ten := false
	for o in fighters:
		if o.stars >= STARS:
			ten = true
	if ten != alarm_ten:
		alarm_ten = ten
		star_alarm.emit("ten" if ten else "clear")
		if ten:
			alarms += 1
			if ALARM_SOUND != "":
				Sfx.play_ui(self, ALARM_SOUND, -6.0)

## (18 Dec, the review's S6) stars spilling where someone fell: the star ding falling a step for each star dropped,
## from the note of the most they held, 70 ms apart (dropped stars were silent), with a caption
var drop_runs := 0   # (the checks)
func _drop_run(at: Vector3, held: int, k: int) -> void:
	drop_runs += 1
	if Sfx.listener.is_valid():
		Sfx.listener.call("stars_dropped", at, 28.0)   # (the subtitles: the ding alone is a star taken)
	for i in mini(k, 5):
		Sfx.play(self, "star_ding", at, -5.0 - 1.5 * i, ding_rate(maxi(1, held - i)), 28.0, 0.02)
		await get_tree().create_timer(0.07).timeout
		if not is_inside_tree():
			return

## lose up to n stars; they drop where you fell as pickups for STAR_DROP_LIFE, at most `drop` of them (-1: all)
func lose_stars(f: Node, n: int, drop := -1) -> void:
	var k: int = mini(n, f.stars)
	if k <= 0:
		return
	var before: int = f.stars
	f.stars -= k
	_update_mark(f, before)
	if f.is_player:
		feed("You lost %d star%s (%d/%d)" % [k, "" if k == 1 else "s", f.stars, STARS], true)
	else:
		feed("%s lost %d star%s" % [f.display_name, k, "" if k == 1 else "s"], false)
	if drop >= 0:
		k = mini(k, drop)
	if k > 0:
		_drop_run(f.global_position + Vector3.UP * 0.6, before, k)
	var space := get_world_3d().direct_space_state
	for i in k:
		var s := Star.new()
		s.dropped = true
		s.life = STAR_DROP_LIFE
		add_child(s)
		drops.append(s)
		# spread them in a small ring so each one shows, kept on the floor and out of walls
		var a := TAU * float(i) / maxf(1.0, float(k)) + randf() * 0.4
		var want: Vector3 = f.global_position + Vector3(cos(a), 0, sin(a)) * (0.0 if k == 1 else 1.1)
		var from: Vector3 = f.global_position + Vector3.UP * 0.6
		var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, want + Vector3.UP * 0.6, 1))
		if side:
			want = f.global_position
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(want + Vector3.UP * 0.6, want + Vector3.DOWN * 3.0, 1))
		s.move_to(down.position if down else want)

# ---------------------------------------------------------------- the shop

func _make_pad() -> void:
	_pad = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.2
	cm.height = 0.02
	cm.radial_segments = 40
	_pad.mesh = cm
	_pad_mat = StandardMaterial3D.new()
	_pad_mat.albedo_color = Color(1, 1, 1, 0.35)
	_pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad.material_override = _pad_mat
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pad)
	# a soft warm glow on the open machine's sign: a small light just in front of it, no shadows
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.82, 0.55)
	_glow.omni_range = 3.2
	_glow.omni_attenuation = 1.6
	_glow.shadow_enabled = false
	_glow.light_energy = 0.0
	add_child(_glow)

## the open shop's cue only shows close up (Pete, 30 Nov): the pad and the sign glow fade in from SHOP_SEE to
## SHOP_CLEAR metres from the camera, so you have to go round the corners to find which one is open
func _tick_shop_cue() -> void:
	if _pad == null:
		return
	var cam := get_viewport().get_camera_3d()
	var k := 0.0
	if cam:
		var d: Vector3 = cam.global_position - cash_point
		k = 1.0 - smoothstep(SHOP_CLEAR, SHOP_SEE, Vector2(d.x, d.z).length())
	_pad.visible = k > 0.01
	_pad_mat.albedo_color.a = k * (0.3 + sin(_t * 3.0) * 0.12)
	_glow.visible = k > 0.01
	_glow.light_energy = k * (3.0 + sin(_t * 3.0) * 0.4)

## open shop i: the pad and sign glow go there, and so does everyone heading to cash in
func _open_shop(i: int) -> void:
	shop_i = i
	shop_t = SHOP_MOVE
	var sp: Dictionary = level.shop_spots[i]
	cash_point = sp.pos + sp.face * 1.7   # you stand in front of it
	_pad.global_position = cash_point + Vector3(0, 0.02, 0)
	_glow.global_position = sp.pos + sp.face * 1.0 + Vector3(0, 2.3, 0)   # in front of the machine's lit panel
	for f in cash_t:
		cash_t[f] = 0.0
	ShopOutline.show_open(level, outlines, i, fighters, level.SHOP_SIZE)   # the other three: outlines you walk through
	shop_moved.emit(i)

## the open shop moves to one of the other three (on a map whose shops are far apart, maps.gd "shop_next": "nearer",
## one of the nearer two: Pete, 18 Dec, the review's M10, the Valley's are 80-117 m apart)
func move_shop(why: String) -> void:
	var others: Array = []
	for i in level.shop_spots.size():
		if i != shop_i:
			others.append(i)
	if String(level.text("shop_next")) == "nearer" and others.size() > 2 and shop_i >= 0:
		var here: Vector3 = level.shop_spots[shop_i].pos
		others.sort_custom(func(a: int, b: int) -> bool: return here.distance_to(level.shop_spots[a].pos) < here.distance_to(level.shop_spots[b].pos))
		others = others.slice(0, 2)
	_open_shop(others.pick_random())
	# the feed doesn't say where to (Pete, 30 Nov: you find it by going to look)
	feed("The shop has moved%s" % ((" (%s)" % why) if why != "" else ""), false)
	Sfx.gong(self, "shop", -10.0)

func _cashing() -> bool:
	for f in cash_t:
		if float(cash_t[f]) > 0.0:
			return true
	return false

func at_shop(f: Node) -> bool:
	var d: Vector3 = f.global_position - cash_point
	return Vector2(d.x, d.z).length() < CASH_R and absf(d.y) < 2.0

## inside the open shop's cone (its floor circle, a little in from the panels), where a cash-in once started carries on
func in_cone(f: Node) -> bool:
	var sp: Dictionary = level.shop_spots[shop_i]
	var d: Vector3 = f.global_position - (sp.pos + sp.face * ShopCover.CENTRE)
	return Vector2(d.x, d.z).length() < ShopCover.R - 0.35 and d.y > -1.0 and d.y < 3.0

## you start a cash-in standing at the shop with 10 stars; then it counts on while you stay in the cone, moving and
## fighting as you like, hits and all (Pete, 4 Dec: "Make it so you can start the deposit and still fight (as long as
## you are inside the cone) with the deposit time still counting down while you do"; until then a hit reset it and moved
## the shop). Stepping out, going down or losing stars stops it; going down also moves the shop, as a hit used to.
func _tick_cash_in(dt: float) -> void:
	for f in fighters:
		var before := float(_cash_seen.get(f, 0.0))
		var able: bool = f.alive and not f.downed and f.stars >= STARS
		var standing: bool
		if float(cash_t.get(f, 0.0)) > 0.0:
			standing = able and in_cone(f)
		else:
			standing = able and at_shop(f) and Vector2(f.velocity.x, f.velocity.z).length() < 2.0
		var cur := float(cash_t.get(f, 0.0)) if standing else 0.0
		if cur == 0.0 and before > 0.0:   # cut short since last tick: stepped out, downed, or the shop moved
			_cash_sound_stop(f)
			if before > CASH_FAIL_MIN:
				Sfx.play(self, "cash_fail", f.global_position + Vector3.UP, -4.0, 1.0, 22.0)
			if (not f.alive or f.downed) and state == "fight" and float(cash_t.get(f, 0.0)) > 0.0:
				cash_t[f] = 0.0
				_cash_seen[f] = 0.0
				cash_stops += 1
				move_shop("a cash-in was stopped")
				continue
		if standing:
			if cur == 0.0:   # depositing (Pete, 3 Dec): 2 s from the shop itself, so others nearby hear it too
				_cash_snd[f] = Sfx.play(self, "cash_in", cash_point + Vector3.UP, -5.0, 1.0, 28.0)
			cash_t[f] = cur + dt
			_cash_seen[f] = cash_t[f]
			if cash_t[f] >= CASH_TIME:
				_win(f)
				return
		else:
			cash_t[f] = 0.0
			_cash_seen[f] = 0.0

## ammo refills (Pete, 5 Dec: "Once you have a weapon and run out of ammo you can refill at the shop which should show
## you a refill message"): the gun you emptied comes back with a fresh load when you walk into the open shop's cone
## Since 10 Dec any gun is topped up to a full load, however much it still holds (Pete: "you should be able to fill up
## to full from the shop (cone or no cone) no matter how much ammo you have"), one refill every 2 minutes each, an
## emptied gun or a part-used one alike (Pete, 10 Dec: "Let's do one refill every 2 minutes"); in the shop before it's
## due, the middle of the screen says how long is left (once a visit)
const REFILL_EVERY := 120.0
var refills := 0   # (the checks)
var _refilled_at := {}   # fighter: the clock at its last refill
var _wait_told := {}     # fighters told this visit how long the next refill is

func refill_ready(f: Node) -> bool:
	return not _refilled_at.has(f) or clock - float(_refilled_at[f]) >= REFILL_EVERY

func _tick_refill() -> void:
	for f in fighters:
		if not f.alive or f.downed or not (in_cone(f) or at_shop(f)):
			_wait_told.erase(f)
			continue
		var id := ""
		var skin := ""
		var dry: bool = not f.empty_gun.is_empty() and (f.gun_id == "" or (f.gun_id == String(f.empty_gun[0]) and f.ammo <= 0))   # (yours kept in hand, empty: 7 Dec)
		if dry:
			id = String(f.empty_gun[0])
			skin = String(f.empty_gun[1])
		elif f.gun_id != "" and f.ammo < Weapons.full(f.gun_id):
			id = f.gun_id
			skin = f.gun_skin
		if id == "":
			continue
		if not refill_ready(f):
			if f.is_player and not _wait_told.has(f):
				_wait_told[f] = true
				var left := ceilf(REFILL_EVERY - (clock - float(_refilled_at[f])))
				center_msg.emit("NEXT REFILL IN %d:%02d" % [int(left) / 60, int(left) % 60], "One refill every 2 minutes", 1.8)
			continue
		var n := Weapons.full(id)
		if dry:
			f.give_gun(id, n, skin)
		else:
			f.ammo = n   # (topped up where it is: in your hands or slung while the bat's out)
		_refilled_at[f] = clock
		refills += 1
		Sfx.play(self, "swap", f.global_position + Vector3.UP, -2.0, 1.0, 14.0)
		Sfx.play(self, "bing", f.global_position + Vector3.UP, -6.0, 0.8, 14.0)
		if f.is_player:
			center_msg.emit("AMMO REFILLED", "%s  ·  %d %s" % [Weapons.stat(id).name, n, Weapons.unit(id)], 1.8)
		_feed(f, "refilled the %s at the shop" % Weapons.stat(id).name)

## the cone stands only over the open shop and only while someone cashes in there (Pete, 4 Dec: "the protective cone
## should only appear when using the shop and on that shop only"), sparkling as the cash-in fills up
func _sparkle_covers() -> void:
	var most := 0.0
	for f in cash_t:
		most = maxf(most, cash_progress(f))
	for i in covers.size():
		if is_instance_valid(covers[i]):
			var on := i == shop_i and most > 0.0
			ShopCover.set_up(covers[i], on)
			ShopCover.set_sparkle(covers[i], most if on else 0.0)

func _cash_sound_stop(f: Node) -> void:
	var p: Variant = _cash_snd.get(f)
	if p != null and is_instance_valid(p):
		(p as AudioStreamPlayer3D).queue_free()
	_cash_snd.erase(f)

func cash_progress(f: Node) -> float:
	return clampf(float(cash_t.get(f, 0.0)) / CASH_TIME, 0.0, 1.0)

func _win(f: Node) -> void:
	winner = f
	_set_state("won")
	for g in _cash_snd.keys():
		_cash_sound_stop(g)
	if not hide_seek:
		if on_time and not (king or splat or race):
			Sfx.gong(self, "win", -2.0)
		else:
			Sfx.play_ui(self, "crown_take" if (king or splat or race) else "cash", 1.5 if (king or splat or race) else -2.0)
	var you_won: bool = f.is_player
	if hide_seek:   # (Pete, 14 Dec: the winning team wins)
		you_won = hide_seek.won_by(hide_seek._player())
	# (18 Dec, the review's S7) the "win"/"lose" a moment after the sting, not on top of it (main.gd starts the music at
	# the podium)
	var wl: String = "win" if you_won else "lose"
	if hide_seek:
		Sfx.play_ui(self, wl, -4.0)
	else:
		get_tree().create_timer(0.4).timeout.connect(func() -> void:
			if is_inside_tree() and state == "won":
				Sfx.play_ui(self, wl, -4.0))
	if hide_seek:
		feed("%s won, %d rounds to %d" % ["Your team" if you_won else "The other team", hide_seek.team_wins(hide_seek.winning_team()), hide_seek.team_wins(1 - hide_seek.winning_team())], true)
	else:
		feed("%s %s" % ["You" if f.is_player else f.display_name, how_won()], f.is_player)
	won.emit(f)

## how the match was won, after the winner's name (the feed, the podium, the results)
func how_won() -> String:
	if hide_seek:
		var wt: int = hide_seek.winning_team()   # (Pete, 14-15 Dec: the team wins, best of 3; the winner shown is its best)
		if wt < 0:
			return "won Hide & Seek"
		return "won as a team, %d rounds to %d" % [hide_seek.team_wins(wt), hide_seek.team_wins(1 - wt)]
	if king:
		return ("had the most points, %d" % king.points(winner)) if king.on_time and winner else "held the crown for %d" % KingMode.WIN
	if splat:
		return "splatted the most, %d" % (splat.points(winner) if winner else 0)
	if race:
		return ("had the most, %d" % race.points(winner)) if race.on_time and winner else "won the race, %d" % RaceMode.WIN
	if on_time and winner:   # (Star Hunt on the clock, 15 Dec)
		return "had the most stars, %d" % int(winner.stars)
	return "cashed in %d stars" % STARS

# ---------------------------------------------------------------- room echo

## the house is 15 rooms a floor on a 5 × 3 grid: each gets an audio area sending its sounds to an echo bus. The
## grand hall (centre, double height) rings, ground-floor rooms have some echo, upstairs is soft (carpets), outside
## stays dry. Phase 6 gives each real room its own echo.
func _add_room_echo() -> void:
	Sfx.setup()
	var h: Dictionary = level.house
	if h.is_empty():
		return
	var hx: float = float(h.x)
	var hz: float = float(h.z)
	var cw := hx * 2.0 / 5.0
	var cd := hz * 2.0 / 3.0
	for fl in 2:
		for i in 5:
			for j in 3:
				var hall := i == 2 and j == 1
				if hall and fl == 1:
					continue   # the hall's one tall area covers both floors
				var a := Area3D.new()
				a.collision_layer = Sfx.AREA_LAYER
				a.collision_mask = 0
				a.monitoring = false
				a.reverb_bus_enabled = true
				a.reverb_bus_name = "Hall" if hall else ("Room" if fl == 0 else "Soft")
				a.reverb_bus_amount = 0.6 if hall else 0.4
				a.reverb_bus_uniformity = 0.4
				var cs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				var tall := 11.0 if hall else 5.6
				bx.size = Vector3(cw, tall, cd)
				cs.shape = bx
				a.add_child(cs)
				add_child(a)
				a.global_position = Vector3(-hx + cw * (i + 0.5), (0.0 if fl == 0 else 5.8) + tall * 0.5, -hz + cd * (j + 0.5))

# ---------------------------------------------------------------- navigation

var nav_tides: Array = []   # the navigation meshes, one per water level (just the one on maps without a tide)
var jail_at: Array = []     # Hide & Seek's jail: [floor centre, yaw] (game/modes/jail.gd spot), found before the bake

## the bots' map for water level i (0 the first; nav_levels' order after it)
func nav_tide(i: int) -> void:
	# (10 Dec) one region, its mesh swapped, not one region per water level turned on and off: with the high-water
	# region on, no path went up any link (the zips, the ledges, the lighthouse rope), so every star on a roof was out of
	# the bots' reach till the tide went out, and matches that started with the tide coming in stalled
	if _tide_meshes.is_empty():
		for r in nav_tides:
			_tide_meshes.append((r as NavigationRegion3D).navigation_mesh)
	if i < _tide_meshes.size():
		nav_region.navigation_mesh = _tide_meshes[i]
var _tide_meshes: Array = []   # each water level's navigation mesh (nav_tide)

## bake a navigation mesh from the Mansion's own collision boxes (both floors, the stairs, the lawns and the roof),
## with a link up every roof zip (where the roof ladders were: bots ride up, bot_brain._path_dir; coming down they
## drop off the edge through the parapet gap, as there's no fall damage) and every lift
func _bake_nav() -> void:
	var bd: Dictionary = level.layout.get("bounds", {"x0": -60, "x1": 60, "z0": -45, "z1": 45})
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 50.0
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.filter_baking_aabb = AABB(Vector3(float(bd.x0), -1.0, float(bd.z0)), Vector3(float(bd.x1) - float(bd.x0), 14.0, float(bd.z1) - float(bd.z0)))
	if level.site:   # (a map with its own builder) its playable ground: on the Valley from the river beds to the tops of the rocks
		var ny: Vector2 = level.site.nav_y()
		nm.filter_baking_aabb = AABB(Vector3(float(bd.x0), ny.x, float(bd.z0)), Vector3(float(bd.x1) - float(bd.x0), ny.y, float(bd.z1) - float(bd.z0)))
		nm.agent_max_slope = float(level.site.slope)   # (as steep as you walk there: the Valley's rocks)
	var t_nav := Time.get_ticks_msec()
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, level)
	if level.site and level.site.has_method("nav_carve"):   # (ground the bots keep off: Lighthouse Cove's deep water)
		level.site.nav_carve(src)
	jail_at = Jail.spot(self)   # (Hide & Seek's jail, Pete 14 Dec: paths go round it in every mode)
	Jail.carve(src, jail_at)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_ms = Time.get_ticks_msec() - t_nav
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nm.cell_size)
	NavigationServer3D.map_set_cell_height(map, nm.cell_height)
	nav_region = NavigationRegion3D.new()
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	# (a map whose water rises, Lighthouse Cove's tide) a mesh per water level, only one on at a time: nav_tide()
	nav_tides = [nav_region]
	if level.site and level.site.has_method("nav_levels"):
		for lv in level.site.nav_levels():
			var nm2: NavigationMesh = nm.duplicate()
			nm2.clear_polygons()
			nm2.vertices = PackedVector3Array()
			var src2 := NavigationMeshSourceGeometryData3D.new()
			NavigationServer3D.parse_source_geometry_data(nm2, src2, level)
			level.site.nav_carve(src2, float(lv))
			Jail.carve(src2, jail_at)
			NavigationServer3D.bake_from_source_geometry_data(nm2, src2)
			var r2 := NavigationRegion3D.new()
			r2.navigation_mesh = nm2
			r2.enabled = false
			add_child(r2)
			nav_tides.append(r2)
		nav_ms = Time.get_ticks_msec() - t_nav
	# Godot loads the baked mesh into the map in the background: wait until it answers (a few frames)
	var probe := Vector3(0, 0, -32)
	for i in 240:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, probe) != Vector3.ZERO:
			break
	# zip and lift links (the layout still lists the roof zips as ladders): the foot on the floor in front of it, the
	# top on the floor past its top edge
	# (stepping further out until there's walkable floor to land on)
	for l in level.layout.get("ladders", []):
		var a: Array = l.b
		var n := Vector3(float(l.get("nx", 0)), 0, float(l.get("nz", 0)))
		var c := Vector3((float(a[0]) + float(a[3])) * 0.5, 0, (float(a[2]) + float(a[5])) * 0.5)
		var foot := _nav_floor(map, c - n * 0.9 + Vector3(0, float(a[1]), 0), -n)
		var top := _nav_floor(map, c + n * 0.9 + Vector3(0, float(a[4]), 0), n)
		if foot == Vector3.INF or top == Vector3.INF:
			continue
		var link := NavigationLink3D.new()
		link.bidirectional = true
		add_child(link)
		link.start_position = foot
		link.end_position = top
		ladder_links += 1
	# (the Valley map) the zips up the outcrops: from the foot of the face to the top, 1 m in (where the zip sets you down)
	if level.site:
		for z in level.site.zips:
			var zb: AABB = z.box
			var zn: Vector3 = z.n
			var zc := zb.get_center()
			var zfoot := _nav_floor(map, Vector3(zc.x, zb.position.y, zc.z) + zn * 0.9, zn)
			var ztop := _nav_floor(map, (z.over as Vector3) if z.has("over") else Vector3(zc.x, zb.end.y, zc.z) - zn * 1.2, -zn)
			if zfoot == Vector3.INF or ztop == Vector3.INF:
				continue
			var zl := NavigationLink3D.new()
			zl.bidirectional = true
			add_child(zl)
			zl.start_position = zfoot
			zl.end_position = ztop
			ladder_links += 1
	# (the Valley) the zips from rock to rock, each way: from its start pad to the far pad
	for c in level.cross_zips:
		var ca := _nav_floor(map, c.pad, Vector3.ZERO)
		var cb := _nav_floor(map, c.to, Vector3.ZERO)
		if ca == Vector3.INF or cb == Vector3.INF:
			continue
		var cl := NavigationLink3D.new()
		cl.bidirectional = false
		cl.enter_cost = 2.0
		add_child(cl)
		cl.start_position = ca
		cl.end_position = cb
		cross_links += 1
	# one-way short cuts (phase 6): the launch trampoline up to the trophy room and the two portal pairs.
	# Bots walk to the start, then step onto the trampoline / into the portal (bot_brain._path_dir)
	for w in level.layout.get("warps", []):
		var a := _nav_floor(map, Vector3(w.a[0], w.a[1], w.a[2]), Vector3.ZERO)
		var b := _nav_floor(map, Vector3(w.b[0], w.b[1], w.b[2]), Vector3.ZERO)
		if a == Vector3.INF or b == Vector3.INF:
			continue
		var wl := NavigationLink3D.new()
		wl.bidirectional = false
		wl.enter_cost = float(w.c)
		add_child(wl)
		wl.start_position = a
		wl.end_position = b
		warp_links += 1
	# (every map since 11 Dec, Pete: "Ensure that bots climb/jump and scale all areas a human can"; it was the maps with
	# the pull-up only, so on the Mansion bots never jumped onto anything. There every link is checked for a clear way)
	var t_l := Time.get_ticks_msec()
	clear_links = level.site == null or level.site.get("clear_links") == true
	pull_up = level.site != null and level.site.climb_help == true
	_ledge_links(nm)
	ledge_ms = Time.get_ticks_msec() - t_l
	# (a map's own stepping rocks, the Valley Fort's climb: Pete, 11 Dec) a cheap one-way link up each jump, so a bot
	# near them goes up them (the ledge links join them too, but at 3.0 a jump the launch pads always won)
	if level.site and level.site.has_method("step_links"):
		for s in level.site.step_links():
			var sa := _nav_floor(map, s[0], Vector3.ZERO)
			var sb := _nav_floor(map, s[1], Vector3.ZERO)
			if sa == Vector3.INF or sb == Vector3.INF:
				continue
			var sl := NavigationLink3D.new()
			sl.bidirectional = false
			sl.enter_cost = float(s[2])
			add_child(sl)
			sl.start_position = sa
			sl.end_position = sb
			step_links += 1
	# (a map's own ways by a perch the mesh has nothing on, a tree's top: the Valley's boathouse roof, 11 Dec) one link
	# from the ground by the take-off to the landing; bot_brain._path_dir does the two jumps between
	if level.site and level.site.has_method("via_links"):
		for v in level.site.via_links():
			var va := NavigationServer3D.map_get_closest_point(map, v[0])
			var vb := _nav_floor(map, v[2], Vector3.ZERO)
			if va.distance_to(v[0]) > 4.0 or vb == Vector3.INF:
				continue
			var vl := NavigationLink3D.new()
			vl.bidirectional = false
			vl.enter_cost = float(v[3])
			vl.set_meta("jump", "via")
			vl.set_meta("foot", v[0])
			vl.set_meta("via", v[1])
			add_child(vl)
			vl.start_position = va
			vl.end_position = vb
			via_links += 1
	# windows (AAA phase 7: bots use doors and windows): out through each front and back window onto the lawn (jump at
	# the glass, step over the sill once it's open; upstairs, a drop with no fall damage), and back in through the
	# ground-floor ones (Pete, 1 Dec: "ensure bots also jump in and out of windows"; in was by the doors only before,
	# to keep them indoors). The side windows are fixed. Dearer than walking, so they're taken when they save real time.
	for w in level.windows:
		if not bool(w.ax):
			continue
		var u: float = (float(w.a) + float(w.b)) * 0.5
		var into := 1.0 if float(w.at) < 0.0 else -1.0   # towards the house (z = 0)
		var fl: float = 0.0 if float(w.s0) < 1.0 else float(w.s0) - 0.45
		var wa := _nav_floor(map, Vector3(u, fl, float(w.at) + into * 1.3), Vector3(0, 0, into))
		var wb := _nav_floor(map, Vector3(u, 0.0, float(w.at) - into * (1.5 if fl < 1.0 else 2.5)), Vector3(0, 0, -into))
		if wa == Vector3.INF or wb == Vector3.INF:
			continue
		var lk := NavigationLink3D.new()
		lk.bidirectional = false
		lk.enter_cost = 8.0   # (3 had them in and out of windows four times a minute each, and outside a third of the time)
		add_child(lk)
		lk.start_position = wa
		lk.end_position = wb
		window_links += 1
		if fl < 1.0:   # back in from the lawn (upstairs is a drop: out only); dearer still, so a chase doesn't weave in and out
			var li := NavigationLink3D.new()
			li.bidirectional = false
			li.enter_cost = WINDOW_IN_COST
			add_child(li)
			li.start_position = wb
			li.end_position = wa
			window_links += 1
	await get_tree().physics_frame
	await get_tree().physics_frame

## (the Valley) ledges (Pete, 4 Dec: "bots have total movement freedom, following/tracking you and each other on to
## roofs, cliffs, bridges, houses and zips"): wherever the walkable ground ends at an edge with other walkable ground
## close past it, a link joins them, as a person would see a way: down if it's lower (a drop: no fall damage), up if
## its top is within a jump and a pull-up (fighter.gd _mantle; bot_brain jumps at it). One of each kind per 4 m of
## edge. Found from the baked mesh's own outline: each edge only one polygon has, looked past 0.7–1.9 m.
const LEDGE_UP := 2.9          # the most a jump (2 m) and a pull-up (1.25) climb, less a margin
const LEDGE_DROP := 0.9        # a smaller drop is a step the mesh already walks
const LEDGE_CELL := 4.0
## (Pete, 11 Dec: "Ensure that bots climb/jump and scale all areas a human can") and the rest of what a person does at
## an edge, each link marked with its move (meta "jump": bot_brain._path_dir reads it off its route):
## - "up2": a ledge too high for one jump, up to what a double jump adds: jump, and again at the top of it;
## - "step" / "hop": ground about level with this (0.9 down to 0.6 up) that the mesh doesn't join: walked across if
##   nothing is in the way and there's floor all the way, else jumped (a hole between, or something low to clear);
## - "leap": the same further off (2.7 to 4.3 m past the edge, up to 3 m lower): run at it and jump, twice if short.
## The new kinds only join pieces of the mesh that aren't joined edge to edge already (a roof and the rock beside it),
## and each is tested for a clear way: up over the edge, across, down. On a map without the pull-up (the Mansion) a
## ledge up is one jump high at most, a drop over a parapet is a hop, and every link is tested.
const LEDGE_LOOK: Array[float] = [0.7, 1.3, 1.9, 2.7, 3.5, 4.3]
const LEDGE_UP_BARE := 1.7     # what a jump alone climbs (2 m), less a margin
const LEDGE_UP2 := 2.2         # what a double jump adds
const LEAP_DOWN := 3.0
const LEDGE_COST := {"up": 3.0, "up2": 5.0, "drop": 1.0, "step": 1.0, "hop": 2.5, "leap": 4.0}
var clear_links := false        # (the map asks for it) a link only where nothing solid stands between its two ends
var pull_up := false            # the map has the pull-up (level.site.climb_help)
var _isl := PackedInt32Array()  # which piece of the mesh each polygon is in (_ledge_links)

func _root(i: int) -> int:
	while _isl[i] != i:
		_isl[i] = _isl[_isl[i]]
		i = _isl[i]
	return i
func _ledge_links(nm: NavigationMesh) -> void:
	var vs := nm.get_vertices()
	var polys: Array[PackedInt32Array] = []
	for i in nm.get_polygon_count():
		polys.append(nm.get_polygon(i))
	# polygons by 2 m cell, for "which polygon is under this point"
	var cells := {}
	for pi in polys.size():
		var p := polys[pi]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k in p:
			lo = Vector2(minf(lo.x, vs[k].x), minf(lo.y, vs[k].z))
			hi = Vector2(maxf(hi.x, vs[k].x), maxf(hi.y, vs[k].z))
		for cx in range(floori(lo.x / 2.0), floori(hi.x / 2.0) + 1):
			for cz in range(floori(lo.y / 2.0), floori(hi.y / 2.0) + 1):
				var key := Vector2i(cx, cz)
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append(pi)
	# the outline: edges used by one polygon only; and the pieces the mesh is in: polygons joined edge to edge
	var uses := {}
	var first := {}
	_isl.resize(polys.size())
	for pi in polys.size():
		_isl[pi] = pi
	for pi in polys.size():
		var p := polys[pi]
		for k in p.size():
			var a := p[k]
			var b := p[(k + 1) % p.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			uses[key] = int(uses.get(key, 0)) + 1
			if first.has(key):
				_isl[_root(pi)] = _root(int(first[key]))
			else:
				first[key] = pi
	var up_max := LEDGE_UP if pull_up else LEDGE_UP_BARE
	var leap_up := 1.2 if pull_up else 0.5
	var done := {}
	for pi in polys.size():
		var p := polys[pi]
		var mid := Vector3.ZERO
		for k in p:
			mid += vs[k]
		mid /= float(p.size())
		for k in p.size():
			var a := vs[p[k]]
			var b := vs[p[(k + 1) % p.size()]]
			if int(uses[Vector2i(mini(p[k], p[(k + 1) % p.size()]), maxi(p[k], p[(k + 1) % p.size()]))]) != 1:
				continue
			var along := Vector2(b.x - a.x, b.z - a.z)
			if along.length() < 0.3:
				continue
			var out := Vector2(-along.y, along.x).normalized()
			var m := (a + b) * 0.5
			if out.dot(Vector2(m.x - mid.x, m.z - mid.z)) < 0.0:
				out = -out
			var steps := maxi(1, int(along.length() / 2.0))
			var mine := _root(pi)
			for s in steps:
				var e := a.lerp(b, (s + 0.5) / float(steps))
				var first_done := false   # (the nearest ledge up or drop down: one for this bit of edge, as before)
				var linked := {}          # the heights this bit of edge is joined to by now
				for d: float in LEDGE_LOOK:
					var q := Vector2(e.x + out.x * d, e.z + out.y * d)
					var hs := _poly_heights(vs, polys, cells, q)
					if hs.is_empty():
						continue
					var nearest := 0
					for i in hs.size():
						if absf(hs[i].x - e.y) < absf(hs[nearest].x - e.y):
							nearest = i
					for i in hs.size():
						var h: float = hs[i].x
						var dy := h - e.y
						var to := Vector3(q.x, h, q.y)
						var other := _root(int(hs[i].y)) != mine
						# (the mesh nearest in height past the edge is taken as it always was: tested only where the map
						# asks; another floor over or under it always is)
						var strict := clear_links or i != nearest
						var kind := ""
						if d < 2.0:
							if dy > 0.6 and dy <= up_max:
								kind = "up"
							elif dy > up_max and dy <= up_max + LEDGE_UP2:
								kind = "up2" if other else ""
							elif dy < -LEDGE_DROP:
								kind = "drop"
							elif other and dy <= 0.6:
								kind = "across"   # (a step or a hop: _across says which)
						elif other and dy >= -LEAP_DOWN and dy <= leap_up and not linked.has(roundi(h)):
							kind = "leap"
						if kind == "":
							continue
						var old := (kind == "up" or kind == "drop") and i == nearest
						if old and first_done:
							continue
						var key := "%d,%d,%s,%d" % [floori(e.x / LEDGE_CELL), floori(e.z / LEDGE_CELL), kind, roundi(h)]
						if done.has(key):
							linked[roundi(h)] = true
							first_done = first_done or old
							continue
						match kind:
							"up", "up2":
								if (strict or kind == "up2") and not _link_clear(e, to, true):
									continue   # (rock or a roof between the two: Lighthouse Cove's cliff over its cave mouths)
							"drop":
								# (always tested since 11 Dec: the Valley's lofts gave drops out through their walls, and
								# bots that now get up there stood at the wall; and at shin height too: a balcony's rail
								# is under the line _link_clear looks along, and bots walked at it)
								if not _link_clear(e, to, false) or not _ray_clear(e + Vector3(0, 0.35, 0), Vector3(to.x, e.y + 0.35, to.z)):
									if not _over(e, to, 1.6):
										continue
									kind = "hop"   # (over a parapet or a rail, then down)
							"across":
								kind = _across(e, to)
								if kind == "":
									continue
							"leap":
								if not _over(e, to, 1.5):
									continue
						done[key] = true
						linked[roundi(h)] = true
						first_done = first_done or old
						var lk := NavigationLink3D.new()
						lk.bidirectional = false
						lk.enter_cost = float(LEDGE_COST[kind])
						lk.set_meta("jump", kind)
						add_child(lk)
						lk.start_position = e - Vector3(out.x, 0, out.y) * 0.3
						lk.end_position = Vector3(q.x + out.x * 0.4, h, q.y + out.y * 0.4)
						# (the new kinds land on the mesh itself: 0.4 m on, a narrow top has none, and the link joins nothing)
						if not old and not _mesh_at(vs, polys, cells, Vector2(lk.end_position.x, lk.end_position.z), h):
							lk.end_position = to
						match kind:
							"up": ledge_up += 1
							"up2": ledge_up2 += 1
							"drop": ledge_down += 1
							"step": ledge_step += 1
							"hop": ledge_hop += 1
							"leap": ledge_leap += 1

## nothing solid (the world's layer) between two points
func _ray_clear(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 0.0001:
		return true
	var rq := PhysicsRayQueryParameters3D.create(a, b, 1)
	rq.hit_back_faces = true
	return get_world_3d().direct_space_state.intersect_ray(rq).is_empty()

## how a body gets from a to b, two bits of floor about level with each other: "step" walked (nothing in the way at
## shin and head height, floor all the way), "hop" jumped (a hole on the way, or something low to clear), "" no way
func _across(a: Vector3, b: Vector3) -> String:
	var y := maxf(a.y, b.y)
	if _ray_clear(Vector3(a.x, y + 0.6, a.z), Vector3(b.x, y + 0.6, b.z)) and _ray_clear(Vector3(a.x, y + 1.5, a.z), Vector3(b.x, y + 1.5, b.z)):
		for t: float in [0.25, 0.5, 0.75]:
			var p := a.lerp(b, t)
			if _ray_clear(p + Vector3(0, 0.6, 0), p - Vector3(0, 0.75, 0)):
				return "hop"
		return "step"
	return "hop" if _over(a, b, 1.6) else ""

## a clear way from a over to b for a jumping body: up over a to `lift` above the higher of the two, across (at the
## feet and at the chest, down the middle and a body's half width to each side: one line down the middle passed a
## chimney's corner and a branch, and bots jumped into them), and down onto b
func _over(a: Vector3, b: Vector3, lift: float) -> bool:
	var y := maxf(a.y, b.y) + lift
	var a1 := Vector3(a.x, y, a.z)
	var b1 := Vector3(b.x, y, b.z)
	var chest := Vector3(0, 0.9, 0)
	if not (_ray_clear(a + chest, a1 + chest) and _ray_clear(b1, b + Vector3(0, 0.5, 0))):
		return false
	var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized() * 0.4
	for s: Vector3 in [Vector3.ZERO, side, -side]:
		if not (_ray_clear(a1 + s, b1 + s) and _ray_clear(a1 + chest + s, b1 + chest + s)):
			return false
	return true

## (maps that ask for it: level.site.clear_links) nothing solid on the way from a ledge's edge a to the floor b below
## or above it: out level from the higher, then straight down to the lower; and, a way up, room over the lower end to
## jump it (Lighthouse Cove's cellar: a jump onto the stairs' side under the floor above)
func _link_clear(a: Vector3, b: Vector3, up := false) -> bool:
	var hi := a if a.y > b.y else b
	var lo := b if a.y > b.y else a
	var sp := get_world_3d().direct_space_state
	var p0 := hi + Vector3(0, 1.0, 0)
	var p1 := Vector3(lo.x, hi.y + 1.0, lo.z)
	var p2 := lo + Vector3(0, 0.4, 0)
	var segs := [[p0, p1], [p1, p2]]
	if up:
		segs.append([p2, lo + Vector3(0, 2.25 + (hi.y - lo.y) + 0.3, 0)])
	for seg in segs:
		var rq := PhysicsRayQueryParameters3D.create(seg[0], seg[1])
		rq.hit_back_faces = true
		if not sp.intersect_ray(rq).is_empty():
			return false
	return true

## every height of the walkable mesh at q (x, z), each with its polygon: Vector2(height, polygon)
func _poly_heights(vs: PackedVector3Array, polys: Array[PackedInt32Array], cells: Dictionary, q: Vector2) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for pi in cells.get(Vector2i(floori(q.x / 2.0), floori(q.y / 2.0)), []):
		var p: PackedInt32Array = polys[pi]
		for k in range(1, p.size() - 1):   # its fan of triangles
			var a := vs[p[0]]
			var b := vs[p[k]]
			var c := vs[p[k + 1]]
			var v0 := Vector2(b.x - a.x, b.z - a.z)
			var v1 := Vector2(c.x - a.x, c.z - a.z)
			var v2 := q - Vector2(a.x, a.z)
			var den := v0.x * v1.y - v1.x * v0.y
			if absf(den) < 1e-8:
				continue
			var u := (v2.x * v1.y - v1.x * v2.y) / den
			var w := (v0.x * v2.y - v2.x * v0.y) / den
			if u < -0.001 or w < -0.001 or u + w > 1.001:
				continue
			var h := a.y + (b.y - a.y) * u + (c.y - a.y) * w
			var dup := false
			for f in found:
				if absf(f.x - h) < 0.3:
					dup = true
			if not dup:
				found.append(Vector2(h, pi))
			break
	return found

## whether there's walkable mesh at q (x, z) within 0.4 m of height h
func _mesh_at(vs: PackedVector3Array, polys: Array[PackedInt32Array], cells: Dictionary, q: Vector2, h: float) -> bool:
	for m in _poly_heights(vs, polys, cells, q):
		if absf(m.x - h) < 0.4:
			return true
	return false

## the height of the walkable mesh at q (x, z) nearest `near` in height, or NAN if there is none there
func _poly_height(vs: PackedVector3Array, polys: Array[PackedInt32Array], cells: Dictionary, q: Vector2, near: float) -> float:
	var best := NAN
	for pi in cells.get(Vector2i(floori(q.x / 2.0), floori(q.y / 2.0)), []):
		var p: PackedInt32Array = polys[pi]
		for k in range(1, p.size() - 1):   # its fan of triangles
			var a := vs[p[0]]
			var b := vs[p[k]]
			var c := vs[p[k + 1]]
			var v0 := Vector2(b.x - a.x, b.z - a.z)
			var v1 := Vector2(c.x - a.x, c.z - a.z)
			var v2 := q - Vector2(a.x, a.z)
			var den := v0.x * v1.y - v1.x * v0.y
			if absf(den) < 1e-8:
				continue
			var u := (v2.x * v1.y - v1.x * v2.y) / den
			var w := (v0.x * v2.y - v2.x * v0.y) / den
			if u < -0.001 or w < -0.001 or u + w > 1.001:
				continue
			var h := a.y + (b.y - a.y) * u + (c.y - a.y) * w
			if is_nan(best) or absf(h - near) < absf(best - near):
				best = h
			break
	return best

## (Pete, 9 Dec: "Add a reset position option in pause menu that moves you to a safe spot in case you get stuck
## somewhere again") the pause menu's Reset position: you go to the nearest of the floor spots a standing body is known
## to fit on (the stars' and weapons' spots: _find_spots) at least a metre off, the same floor counted first (height
## counts three times over), with nothing in the way there now. Your stars stay.
## (Pete, 9 Dec: "You should be able to reset position whether it thinks you can move or not") it no longer refuses
## while you're down (you're moved, still down), riding a lift or the pole (you're taken off; main.gd lets go of a zip
## first) or once the match is won, and it looks through every spot, not the nearest 40, then the spawn points. The one
## time it does nothing is while you're out waiting to come back: that puts you on a spawn point anyway.
## Returns whether it moved you.
var resets := 0   # (the checks)
func reset_position(f: Node) -> bool:
	if not f.alive:
		return false
	f.ride = -1
	var at: Vector3 = f.global_position
	var all: Array[Vector3] = []
	all.append_array(cand_in)
	all.append_array(cand_out)
	all.append_array(cand_roof)
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _reset_cost(a, at) < _reset_cost(b, at))
	for s in level.spawns:   # (last: only if nowhere else has room)
		all.append(Vector3(float(s.x), float(s.y), float(s.z)))
	var keep: Vector3 = f.global_position
	var to := Vector3.INF
	for p in all:
		if Vector2(p.x - at.x, p.z - at.z).length() < 1.0 and absf(p.y - at.y) < 1.0:
			continue
		if to == Vector3.INF:
			to = p   # (should nowhere have room, the nearest all the same)
		f.global_position = p + Vector3.UP * 0.05
		if not f._squeezed():
			to = p
			break
	f.global_position = keep
	if to == Vector3.INF:
		return false
	f.place(to + Vector3.UP * 0.05, f.yaw)
	resets += 1
	return true

static func _reset_cost(p: Vector3, at: Vector3) -> float:
	return Vector2(p.x - at.x, p.z - at.z).length() + absf(p.y - at.y) * 3.0

## the nearest walkable point at about this height, stepping out along `out` up to 3 m to find one
func _nav_floor(map: RID, p: Vector3, out: Vector3) -> Vector3:
	for k in 7:
		var q := p + out * (k * 0.5)
		var c := NavigationServer3D.map_get_closest_point(map, q)
		if c.distance_to(q) < 0.6:
			return c
	return Vector3.INF

func make_noise(pos: Vector3, radius: float, src: Node) -> void:
	noise.emit(pos, radius, src)

# ---------------------------------------------------------------- floor spots

## a grid of downward rays over the grounds: every floor a standing body fits on becomes a spot
func _find_spots() -> void:
	if level.site:
		# (a map with its own builder: the Valley) stars: anywhere on open ground or inside the buildings (each building
		# spot counted three times, so they turn up indoors more often than the floor space alone would give), and on the
		# tops (the Valley's zip rocks) as the Mansion's roof share; weapons: the same, with the open ground as the "lawn" share
		var vm: Node3D = level.site
		cand_in.assign(vm.ground_spots)
		for k in 3:
			cand_in.append_array(vm.inside_spots)
		cand_roof.assign(vm.top_spots)
		cand_out.assign(vm.ground_spots)
		return
	var space := get_world_3d().direct_space_state
	var h: Dictionary = level.house
	var hx: float = h.get("x", 40.0)
	var hz: float = h.get("z", 27.0)
	var bd: Dictionary = level.layout.get("bounds", {"x0": -60, "x1": 60, "z0": -45, "z1": 45})
	var body := CapsuleShape3D.new()
	body.radius = 0.4
	body.height = 1.8
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = body
	sq.collision_mask = 1
	var x: float = float(bd.x0) + 1.5
	while x < float(bd.x1) - 1.0:
		var z: float = float(bd.z0) + 1.5
		while z < float(bd.z1) - 1.0:
			var inside := absf(x) < hx - 0.5 and absf(z) < hz - 0.5
			var lawn := absf(z) > hz + 1.0 or absf(x) > hx + 1.0   # the garden all round (the sides open since 1 Dec)
			if inside:
				var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 16.0, z), Vector3(x, 9.0, z), 1))
				if r and r.normal.y > 0.8 and r.position.y > 10.5 and not (r.collider as Node).has_meta("glass") and not (r.collider as Node).has_meta("no_spots"):   # (not on a skylight, nor on the roof's tanks, shed and units)
					var rp: Vector3 = r.position
					sq.transform = Transform3D(Basis(), rp + Vector3.UP * 1.05)
					if space.intersect_shape(sq, 1).is_empty():
						cand_roof.append(rp)
				# from just under the roof slab (y 11) down to the first floor, then from under that slab to the ground
				for top in [10.9, 5.4]:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, -1.0, z), 1))
					if hit and hit.normal.y > 0.8 and hit.position.y < 7.0:
						var p: Vector3 = hit.position
						sq.transform = Transform3D(Basis(), p + Vector3.UP * 1.05)
						if space.intersect_shape(sq, 1).is_empty() and not cand_in.has(p):
							cand_in.append(p)
			elif lawn:
				var hit2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 4.0, z), Vector3(x, -1.0, z), 1))
				if hit2 and hit2.normal.y > 0.8 and hit2.position.y < 0.6:
					var p2: Vector3 = hit2.position
					sq.transform = Transform3D(Basis(), p2 + Vector3.UP * 1.05)
					if space.intersect_shape(sq, 1).is_empty():
						cand_out.append(p2)
			z += 2.0
		x += 2.0

## a random spot at least `gap` m from everything in `avoid` (vertical separation over 3 m also counts as clear),
## and, if given, at least `far_d` m from `far_from`
func pick_spot(list: Array[Vector3], avoid: Array[Vector3], gap: float, far_from := Vector3.INF, far_d := 0.0) -> Variant:
	if list.is_empty():
		return null
	for t in 120:
		var p: Vector3 = list[randi() % list.size()]
		if far_d > 0.0 and p.distance_to(far_from) < far_d:
			continue
		var ok := true
		for a in avoid:
			if absf(a.y - p.y) < 3.0 and Vector2(a.x - p.x, a.z - p.z).length() < gap:
				ok = false
				break
		if ok:
			return p
	return null

func _avoid_list(skip: Node = null) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in pickups:
		if p != skip and p.active:
			out.append(p.global_position)
	for s in stars + bonus:
		if s != skip and s.active:
			out.append(s.global_position)
	for f in fighters:
		if f.alive:
			out.append(f.global_position)
	return out

func _avoid_for_star(s: Node) -> Array[Vector3]:
	return _avoid_list(s)

# ---------------------------------------------------------------- weapon pickups

func place_pickup(p: Node) -> void:
	var r := randf()
	var list: Array[Vector3] = cand_in
	if r > INDOOR_SHARE + ROOF_SHARE and not cand_out.is_empty():
		list = cand_out
	elif r > INDOOR_SHARE and not cand_roof.is_empty():
		list = cand_roof
	var spot: Variant = null
	var avoid := _avoid_list(p)
	for t in 10:   # (Pete, 10 Dec: "crates should never appear inside rocks") a spot with room for the crate
		spot = pick_spot(list, avoid, PICK_GAP)
		if spot == null or crate_room(spot):
			break
		spot = null
	if spot == null:
		p.wait(3.0)   # nowhere free right now: try again shortly
		return
	var id := ""
	if p.kind == "gun":
		id = gun_roll()   # (Splat Snipers: a sniper in every gun crate; Kill Race: any gun, each as likely)
		p.skin = RaceMode.skin_roll() if race else WeaponModel.SKINS.pick_random()   # (Pete, 26 Nov: every gun has a random skin; Kill Race: never gold, its GOLDEN GUN's)
		p.ammo = Weapons.full(id)
	p.show_at(spot, id)

## room for a pickup's crate here: nothing solid where it hovers (0.25 m up, 0.8 m wide and tall, with its bounce).
## The floor spots only kept clear of 1v1's boxes, and the Valley's rocks collide by their own shapes, so crates
## turned up half inside them (Pete, 10 Dec)
var _crate_q: PhysicsShapeQueryParameters3D
func crate_room(at: Vector3) -> bool:
	if _crate_q == null:
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.86, 0.84, 0.86)
		_crate_q = PhysicsShapeQueryParameters3D.new()
		_crate_q.shape = bx
		_crate_q.collision_mask = 1
	_crate_q.transform = Transform3D(Basis(), at + Vector3.UP * 0.72)
	return get_world_3d().direct_space_state.intersect_shape(_crate_q, 1).is_empty()

## a gun swapped for another, lying where it was dropped for 20 s with the bullets it had left
func drop_gun(pos: Vector3, id: String, bullets: int, skin := "classic", life := DROP_LIFE) -> Node:
	var p := Pickup.new()
	p.game = self
	p.kind = "gun"
	p.ammo = bullets
	p.skin = skin
	p.temporary = true
	add_child(p)
	pickups.append(p)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0, 1))
	p.show_at(hit.position if hit else pos, id)
	p.life = life
	return p

func forget_pickup(p: Node) -> void:
	pickups.erase(p)

func feed_pickup(f: Node, p: Node) -> void:
	var sk: String = WeaponModel.SKIN_NAMES.get(p.skin, "")
	var what := "a bat" if p.kind == "bat" else "a %s%s (%d %s)" % [(sk + " ") if sk != "" else "", Weapons.stat(p.id).name, p.ammo, Weapons.unit(p.id)]
	match String(p.kind):
		"mine": what = "a proximity mine"
		"stun": what = "a stun grenade"
		"boost": what = "a speed boost (10 s)"
	_feed(f, "picked up " + what)

func feed_out_of_ammo(f: Node) -> void:
	if f.is_player:
		if f.gun_id != "":   # kept in hand, empty (Pete, 7 Dec)
			feed("Out of %s: refill the %s at the shop" % [Weapons.unit(f.gun_id), Weapons.stat(f.gun_id).name], true)
		else:
			feed("Out of bullets: back to the bat" + ("" if king or race else " (refill it at the shop)"), true)

# ---------------------------------------------------------------- health events

func feed_ammo(f: Node, id: String, took: int) -> void:
	var u: String = Weapons.unit(id)
	_feed(f, "picked up %d %s for the %s" % [took, u if took != 1 else u.trim_suffix("s"), Weapons.stat(id).name])

func _on_down(src: Node, f: Node) -> void:
	cash_t[f] = 0.0
	_feed(f, "are down" if f.is_player else "is down")
	if king:
		king.on_down(f, src)
		return
	if splat:
		return
	lose_stars(f, LOSE)

func _on_up(f: Node) -> void:
	_feed(f, "got back up")

## the net behind the edge walls (review, 2 Dec): anyone who ends up outside the grounds or falls below the world is
## put back where they last stood inside and goes down for good there, so their stars drop where others can reach them
const OUT_MARGIN := 2.0   # (the Valley's walls stand 1 m past its bounds)
const KILL_Y := -6.0
var _safe := {}        # fighter -> the last floor it stood on inside the grounds
var _fell := {}        # fighters going down because they fell out (for the feed)
var _bounds_t := 0.0

func _tick_bounds(dt: float) -> void:
	_bounds_t -= dt
	if _bounds_t > 0.0 or level == null:
		return
	_bounds_t = 0.2
	var bd: Dictionary = level.layout.get("bounds", {})
	if bd.is_empty():
		return
	for f in fighters:
		if not f.alive:
			continue
		var p: Vector3 = f.global_position
		var out: bool = p.y < KILL_Y or p.x < float(bd.x0) - OUT_MARGIN or p.x > float(bd.x1) + OUT_MARGIN \
				or p.z < float(bd.z0) - OUT_MARGIN or p.z > float(bd.z1) + OUT_MARGIN
		if not out:
			if f.is_on_floor():
				_safe[f] = p
			continue
		f.global_position = _safe.get(f, p if p.y > KILL_Y else Vector3(0, 1, 0))
		f.velocity = Vector3.ZERO
		f.teleported()
		if hide_seek:   # (Hide & Seek: nobody is eliminated, they're just put back inside)
			continue
		_fell[f] = true
		f._die(null)   # (a fall isn't anyone's kill)

func _on_died(src: Node, f: Node) -> void:
	# (Pete, 4 Dec: "If a player with a weapon dies their weapon should appear on the ground for 5 seconds which can
	# collect/swap") their gun, with the bullets it had left, lies where they fell
	var dg: Array = f.death_gun
	if not dg.is_empty() and splat and String(dg[0]) == Weapons.RAINBOW:   # (the rainbow sniper is lost on elimination)
		f.death_gun = []
		dg = []
	if not dg.is_empty():
		var dropped := drop_gun(f.global_position, String(dg[0]), int(dg[1]), String(dg[2]), RaceMode.DEATH_GUN_LIFE if race else DEATH_GUN_LIFE)
		dropped.by_choice = true   # you take it only if you choose to (Pete, 7 Dec)
		f.death_gun = []
	if king:
		king.on_died(f, src)
	if splat:
		splat.on_died(f, src)
	if race:
		race.on_died(f, src)
	if gadgets:
		gadgets.owner_died(f)   # (Pete, 8 Dec) your mines go 3 s after you die
	if _fell.has(f):
		_fell.erase(f)
		_feed(f, "fell out of the grounds")
		lose_stars(f, f.stars, DIE_DROP)
		return
	if src and src != f:
		var victim: String = "you" if f.is_player else f.display_name
		feed("%s eliminated %s" % [src.display_name, victim], src.is_player or f.is_player, true)
		kill_ammo(src)
	else:
		_feed(f, "bled out")
	lose_stars(f, f.stars, DIE_DROP)

## a kill tops up the killer's gun by half a load of it (Pete, 7 Dec: "All should get half a mag of ammo of their
## current gun when you get a kill. Nothing if you just have a bat"): bots too, the gun you carry (an empty one
## waiting for the shop counts), up to the usual two-load cap
func kill_ammo(src: Node) -> int:
	if not is_instance_valid(src) or not src.has_method("give_ammo") or not src.alive or String(src.gun_id) == "":   # (the dragon's burns kill too)
		return 0
	var id := String(src.gun_id)
	var took: int = src.give_ammo(Weapons.full(id) if race else ceili(Weapons.full(id) / 2.0))   # (Kill Race: a full load)
	if took > 0 and src.is_player:   # (only yours in the feed: eight bots' would crowd it)
		var u: String = Weapons.unit(id)
		_feed(src, "got %d %s for the kill" % [took, u if took != 1 else u.trim_suffix("s")])
	return took

func _feed(f: Node, what: String) -> void:
	feed("%s %s" % [f.display_name, what], f.is_player)

## (Pete, 10 Dec: "There's too many kill feed notifications so just announce kills") the feed shows eliminations only.
## Every other line (stars found and lost, marked, heading for the shop, the shop moving, pickups and ammo, out of ammo,
## refills, downed, back up, bled out, fell out, the win, and King of the Hill's crown, points and clock) stops here;
## the full list is in DESIGN.md's Decision log (10 Dec). False brings them all back.
const FEED_KILLS_ONLY := true
var feed_dropped := 0   # (the checks)
func feed(text: String, mine: bool, kill := false) -> void:
	if kill or not FEED_KILLS_ONLY:
		feed_msg.emit(text, mine)
	else:
		feed_dropped += 1

# ---------------------------------------------------------------- respawn

func respawn(f: Node) -> void:
	if state == "won":
		return
	if f.home != null:
		var h: Array = f.home
		f.respawn_at(h[0], h[1])
		return
	var pick := spawn_pick(f)
	if pick.is_empty():
		f.respawn_at(Vector3(-8, 0.05, -32), 0.0)
		return
	spawn_stats.n += 1
	if pick.seen:
		spawn_stats.seen += 1
	if spawn_compare and spawn_pick(f, false).seen:
		spawn_stats.seen_old += 1
	var best: Dictionary = pick.s
	f.respawn_at(Vector3(float(best.x), float(best.y) + 0.05, float(best.z)), float(best.get("yaw", 0.0)))

## a spawn that someone living can see counts as this much nearer than it is (15 Dec, the review's tier 1; ours)
const SPAWN_SEEN := 0.4
var spawn_stats := {"n": 0, "seen": 0, "seen_old": 0}   # (the checks) respawns; those in someone's sight; with spawn_compare, those the old rule would have put in sight
var spawn_compare := false   # (the checks) count what the furthest-spot rule would have done too

## where f comes back: of the map's spawns (not the roof's), the one furthest from anyone living, a spot one of them has
## a clear line to counting as SPAWN_SEEN of its distance: you come back out of sight unless everything out of sight
## is much nearer someone (15 Dec; the furthest spot till then, which could be at the far end of someone's sights).
## A line is from their eyes to your chest, through nothing solid; someone down doesn't count as looking. sight false:
## the old rule. {} with no spawn, else {"s": the spawn, "d": metres to the nearest of them, "seen": in sight}
## (18 Dec, the review's M8) one of the best three at random, any within SPAWN_NEAR_BEST of the best's score: the single
## best always won, so the same few rooms got most respawns (the Mansion's master bedroom about 29%). sight false: the
## old rule's single best, for the checks' comparison.
const SPAWN_NEAR_BEST := 0.7
func spawn_pick(f: Node, sight := true) -> Dictionary:
	var ranked: Array = []   # [score, {"s", "d", "seen"}]
	for s in level.spawns:
		if float(s.y) > 10.0:
			continue   # not the 3 roof spawns: they always measure furthest, and the game happens indoors
		var p := Vector3(float(s.x), float(s.y) + 0.05, float(s.z))
		var d := 1e9
		var seen := false
		for o in fighters:
			if o == f or not o.alive:
				continue
			d = minf(d, o.global_position.distance_to(p))
			if not seen and not o.downed and _ray_clear(o.eye_pos(), p + Vector3.UP * 1.5):
				seen = true
		ranked.append([d * (SPAWN_SEEN if seen and sight else 1.0), {"s": s, "d": d, "seen": seen}])
	if ranked.is_empty():
		return {}
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	if not sight:
		return ranked[0][1]
	var top: Array = [ranked[0]]
	var first: Dictionary = ranked[0][1]
	for i in range(1, mini(3, ranked.size())):
		var c: Dictionary = ranked[i][1]
		# (and no more in sight, or nearer than 15 m, than the best was)
		if float(ranked[i][0]) >= float(ranked[0][0]) * SPAWN_NEAR_BEST and (first.seen or not c.seen) and float(c.d) >= minf(float(first.d), 15.0):
			top.append(ranked[i])
	return top[randi() % top.size()][1]

# ---------------------------------------------------------------- the world getting hit

## a bullet or punch hitting the level: upright glass and roof skylights break in one hit; everything else gets dust
func hit_world(col: Object, pos: Vector3, normal: Vector3, dir: Vector3, dmg: float = 10.0, melee := false) -> void:
	# (Splat Snipers) a paintball leaves its splat (paint/paint.gd), not chips, dust or a hole
	var marks := melee or paint == null
	if col is RigidBody3D:
		knock(col, dir * clampf(dmg, 5.0, 60.0) * 0.12, pos)
	if col is CollisionObject3D and col.has_meta("prop"):
		damage_prop(int(col.get_meta("prop")), dmg, pos, dir)
		if marks:
			Effects.impact_on(self, pos, normal, surface_of(col, normal))
		return
	if level and level.site and level.site.hit(col, dmg, dir, self):   # (the Valley) a tree trunk: it falls at 320
		if marks:
			Effects.impact_on(self, pos, normal, "wood")
			bullet_hole(col, pos, normal, "wood")
		return
	if col is StaticBody3D and col.has_meta("glass"):
		var body := col as StaticBody3D
		if body.has_meta("rail"):   # (a glass railing stays whole: a little dust off it, as off a wall, no hole: Pete, 18 Dec)
			if marks:
				Effects.impact(self, pos, normal)
			return
		var cs := body.get_child(0) as CollisionShape3D
		var size: Vector3 = (cs.shape as BoxShape3D).size if cs and cs.shape is BoxShape3D else Vector3.ONE
		var upright := minf(size.x, size.z) < size.y or size.y > 0.5
		var skylight := body.global_position.y > 10.0
		if upright or skylight:
			break_glass(body, pos, dir)
			return
	if not marks:
		return
	var surf := surface_of(col, normal)
	Effects.impact_on(self, pos, normal, surf)
	if not melee:   # (fists and the bat don't leave holes)
		bullet_hole(col, pos, normal, surf)
	if randf() < 0.35:
		Sfx.play(self, "impact", pos, -10.0, 1.0, 9.0, 0.1)

## what a shot hit, for its impact and mark (AAA phase 2): the Mansion's walls are plaster, its floors stone-hard;
## props by their kind; the Valley's ground is dirt, its rocks stone, its trunks wood
func surface_of(col: Object, normal: Vector3) -> String:
	if col is Node:
		var n := col as Node
		if n.has_meta("prop") and level and int(n.get_meta("prop")) < level.props.size():
			match String(level.props[int(n.get_meta("prop"))].kind):
				"bush": return "leaves"
				"lamp": return "metal"
				_: return "wood"
		if n.has_meta("tree"):
			return "wood"
		if n is RigidBody3D:
			return "wood"
		if level and level.site:
			var ss: String = level.site.surface(n, normal)
			if ss != "":
				return ss
	return "plaster" if absf(normal.y) < 0.7 else "stone"

# ---------------------------------------------------------------- warm-up

## (AAA phase 8) every effect made once under the loading screen, just in front of the camera so each look is drawn
## (and its shaders built) before the match: made the first time mid-match they hitched it (the first blood spray
## 146 ms, a glass break 106, a muzzle flash 75). The glass shards then go to sleep out of sight for the pool.
## (8 Dec) Godot builds a material's shader when something first uses it and throws it away when the last thing
## using it goes, so a look that comes and goes (the X-ray, a blast's fire and smoke) was built again every time
## (150-265 ms). Each material handed here sits on a tiny triangle far under the map for the match, never drawn,
## keeping its shader (and the pipelines made for it) alive.
var _keeper: Node3D
func keep_shaders(mats: Array) -> void:
	if _keeper == null:
		_keeper = Node3D.new()
		_keeper.name = "ShaderKeeper"
		add_child(_keeper)
		_keeper.position = Vector3(0, -900, 0)
	var am := ArrayMesh.new()
	for m in mats:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0.001, 0, 0), Vector3(0, 0.001, 0)])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_keeper.add_child(mi)

func warm_up() -> void:
	var cam := get_viewport().get_camera_3d()
	var at := Vector3(0, -50, 0)
	var fwd := Vector3.FORWARD
	if cam:
		fwd = -cam.global_transform.basis.z
		at = cam.global_position + fwd * 1.5
	Effects.hit_spray(self, at, fwd, false)
	Effects.hit_spray(self, at, fwd, true)
	Effects.impact(self, at, -fwd)
	Effects.dust_puff(self, at, 0.3)
	Effects.glass_shards(self, at, Vector3(0.3, 0.3, 0.05))
	Effects.downed_wisp(self, at)
	Effects.tracer(self, at - fwd * 1.0, at + fwd * 4.0)
	Effects.streak(self, at - fwd * 1.0, at + fwd * 4.0, Color(0.49, 1.0, 0.6, 0.6), 0.008, 0.1)
	Effects.muzzle_flash(self, at, fwd)
	var fx := Effects.fx(self)   # (15 Dec) the pooled effects: one of each, so no fight builds their look
	fx.ring(at, -fwd, Color(1, 1, 1, 0.5), 0.05, 0.2, 0.1)
	fx.stun(at, 0.6)
	Effects.shell(self, at, Vector3.RIGHT)
	StarBurst.spawn(self, at)   # (10 Dec) a star's burst, its look made now and not at the first star taken
	StarBurst.made -= 1   # (not one the checks count)
	for s in Effects.SURF:
		Effects.impact_on(self, at, -fwd, s)
	bullet_hole(null, at + fwd * 0.5, -fwd, "plaster")
	var holes_before := holes_made - 1
	var shards_before := _shards.size()
	_shatter(at, Vector3(0.4, 0.4, 0.05))
	var rk: Node3D = null   # a rocket, its glow and its smoke (the launcher, 2 Dec)
	if bolts:
		rk = bolts._rocket_mesh()
		add_child(rk)
		rk.global_position = at
	# (8 Dec) every gun, in your hands and on the floor, and every skin: each gun's model was loaded and merged the
	# first time one came out of a crate (60-240 ms mid-match), and its look drawn for the first time
	var rack := Node3D.new()
	add_child(rack)
	rack.global_position = at
	rack.scale = Vector3.ONE * 0.2
	var n := 0
	for id in WeaponModel.GUN_IDS + ["bat", "rainbow"]:
		for view in [false, true]:
			rack.add_child(WeaponModel.make(id, WeaponModel.SKINS[n % WeaponModel.SKINS.size()], view))
			n += 1
	for skin in WeaponModel.SKINS:
		rack.add_child(WeaponModel.make("bat", skin))
	for k in ["mine", "stun", "boost"]:
		rack.add_child(preload("res://gadgets/gadget_model.gd").make(k))
	rack.add_child(preload("res://gadgets/boost_fx.gd").warm_streak())   # a speed boost's streaks
	var bub := preload("res://shield/shield.gd").new()   # (18 Dec) the protection bubble: seen at the first respawn
	rack.add_child(bub)
	bub.tick(0.2, 1.0, false, false, false, 2.25)
	bub.shown = 0
	keep_shaders([preload("res://shield/shield.gd").material()])
	if gadgets and gadgets.has_method("_fireball"):   # (8 Dec) a blast's fire and smoke (gadgets.gd keeps them)
		gadgets.call("_fireball", at + fwd * 0.5, 0.6)
	for k: String in fx.made:   # (not ones the checks count)
		fx.made[k] = 0
	# (8 Dec) the see-through look (Godot's X-ray stencil: marked players in red, your killer in white on the death card)
	# is its own shader: switched on for the first time mid-match it was built then (150-265 ms at a kill), and built
	# again each time after nobody had it. Every fighter wears it under the loading screen, and a spare copy of each
	# material keeps it built for the match (keep_shaders).
	var xray: Array = []
	for f in fighters:
		var fm: Array = [f._body_mat]
		if f.model:
			fm.append_array(f.model._mats)
		for m in fm:
			var keep := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
			keep.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
			xray.append(keep)
			(m as BaseMaterial3D).stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
	keep_shaders(xray)
	for i in 3:
		await get_tree().process_frame
	for f in fighters:
		f.refresh_mark()
	rack.queue_free()
	if rk:
		rk.queue_free()
	for i in range(shards_before, _shards.size()):
		var sh := _shards[i]
		sh.linear_velocity = Vector3.ZERO
		sh.angular_velocity = Vector3.ZERO
		sh.global_position = Vector3(0, -50, 0)
		sh.reset_physics_interpolation()
		sh.sleeping = true
	if not _holes.is_empty():
		_hole_t[_hole_i] = 0.0
		_holes[_hole_i].visible = false
	holes_made = holes_before

# ---------------------------------------------------------------- bullet holes

const HOLES := 80                 # marks kept at once (the oldest is reused)
const HOLE_LIFE := 12.0           # seconds a mark stays, the last 3 fading
var _holes: Array[Decal] = []
var _hole_t: Array[float] = []
var _hole_i := 0
var holes_made := 0

## a small dark mark where a bullet hit something solid that doesn't move (AAA phase 2)
func bullet_hole(col: Object, pos: Vector3, normal: Vector3, surf: String) -> void:
	if col is RigidBody3D or (col is Node and (col as Node).has_meta("glass")):
		return
	var tint: Color = Effects.SURF.get(surf, Effects.SURF.plaster).hole
	if tint.a <= 0.0:
		return
	var d: Decal
	if _holes.size() < HOLES:
		d = Decal.new()
		d.texture_albedo = Effects.hole_texture()
		d.cull_mask = 1   # the level only, not people
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		add_child(d)
		_holes.append(d)
		_hole_t.append(0.0)
		_hole_i = _holes.size() - 1
	else:
		_hole_i = (_hole_i + 1) % HOLES
		d = _holes[_hole_i]
	var s := randf_range(0.07, 0.09) * (1.3 if surf == "dirt" else 1.0)
	d.size = Vector3(s, 0.12, s)
	d.modulate = tint
	d.visible = true
	var up := normal.normalized()
	var ref := Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	var z := x.cross(up)
	d.global_transform = Transform3D(Basis(x, up, z).rotated(up, randf() * TAU), pos)
	_hole_t[_hole_i] = HOLE_LIFE
	holes_made += 1

func _tick_holes(dt: float) -> void:
	for i in _holes.size():
		if _hole_t[i] <= 0.0:
			continue
		_hole_t[i] -= dt
		var d := _holes[i]
		if _hole_t[i] <= 0.0:
			d.visible = false
		elif _hole_t[i] < 3.0:
			d.modulate.a = (Effects.SURF.plaster.hole as Color).a * _hole_t[i] / 3.0

# ---------------------------------------------------------------- glass

## (12 Dec) a broken pane is switched off and kept, not freed: nothing solid (its collision layer 0, the old one kept in
## its "broken" meta) and its look hidden, so the next match puts it back (reset_glass) with every list that names it
## (level.windows, level.bodies, the ziplines' skylights) still right. It used to be freed, which a rebuilt world hid.
var broken_glass: Array = []      # the panes broken this match

func glass_whole(body: Variant) -> bool:
	return is_instance_valid(body) and not (body as Node).has_meta("broken") and not (body as Node).is_queued_for_deletion()

## `pos`: where it was hit from or run into; `dir`: the way the blow went (a shot's, a punch's, a run's), else from
## `pos` through the pane. The shards are thrown that way.
func break_glass(body: StaticBody3D, pos: Vector3, dir := Vector3.ZERO) -> void:
	if not glass_whole(body) or body.has_meta("rail"):   # (railings never break: Pete, 16 Dec)
		return
	var cs := body.get_child(0) as CollisionShape3D
	var size: Vector3 = (cs.shape as BoxShape3D).size if cs and cs.shape is BoxShape3D else Vector3.ONE
	var c: Vector3 = cs.global_position if cs else body.global_position
	var through := Vector3(dir.x, 0.0, dir.z)
	if through.length() < 0.1:
		through = Vector3(c.x - pos.x, 0.0, c.z - pos.z)
	_shatter(c, size, through.normalized() if through.length() > 0.05 else Vector3.ZERO)
	Sfx.play(self, "smash", pos, 0.0, 1.0, 30.0, 0.05)
	_glass_look(body, false)   # a mirror's frame and glass go with it
	body.set_meta("broken", body.collision_layer)
	body.collision_layer = 0
	broken_glass.append(body)
	if body.has_meta("rebuild"):   # (the zipline skylights: back after 5 s)
		get_tree().create_timer(float(body.get_meta("rebuild"))).timeout.connect(_mend_glass.bind(body))

func _glass_look(body: Node, on: bool) -> void:
	# its own pane (level_builder.gd draws a pane's glass on its body): since broken panes were kept, switched off (12
	# Dec), it went on being drawn, so a broken window looked whole (found 16 Dec, Pete: "What happened to breaking
	# windows in Mansion?")
	for k in body.get_children():
		if k is MeshInstance3D:
			(k as MeshInstance3D).visible = on
	if level and body.has_meta("index"):
		var look: Variant = level.box_nodes.get(int(body.get_meta("index")))
		if look is Node3D and is_instance_valid(look):
			(look as Node3D).visible = on

func _mend_glass(body: Variant) -> void:
	if not is_instance_valid(body) or not (body as Node).has_meta("broken"):
		return
	var b := body as StaticBody3D
	b.collision_layer = int(b.get_meta("broken"))
	b.remove_meta("broken")
	_glass_look(b, true)
	broken_glass.erase(b)

func reset_glass() -> void:
	for b in broken_glass.duplicate():
		_mend_glass(b)
	broken_glass.clear()

const SHARD_POOL := 360
## (AAA phase 8) shards and chunks are held still once they've landed: the tiny shards never went to sleep on their
## own, so every pane broken kept 14-40 bodies moving for the rest of the match (155 after a minute of bots, the frame
## rate falling to the 30s)
const SETTLE_MS := 2500
var _settling := {}               # RigidBody3D -> when (ticks msec) it's held still
var _settle_t := 0.0
var _shards: Array[RigidBody3D] = []
var _shard_i := 0
var _shard_mesh: Mesh
var _shard_shape: BoxShape3D
## (Pete, 16 Dec: "shatter all over the floor then disappear after a few seconds") each shard lies SHARD_LIFE s, then
## shrinks away over SHARD_GO s and is put by for the pool
const SHARD_LIFE := 4.0
const SHARD_GO := 0.7
var _shard_born := {}             # RigidBody3D -> when (ticks msec) it flew
var shards_gone := 0              # (the checks)

func _tick_shards() -> void:
	if _shard_born.is_empty():
		return
	var now := Time.get_ticks_msec()
	for sh: RigidBody3D in _shard_born.keys():
		var age := float(now - int(_shard_born[sh])) / 1000.0
		if age < SHARD_LIFE:   # (19 Dec) they're kept oldest first (_shatter), so the rest are younger still
			break
		var mi := sh.get_child(1) as Node3D
		var k := (age - SHARD_LIFE) / SHARD_GO
		if k < 1.0:
			mi.scale = Vector3.ONE * float(sh.get_meta("size", 1.0)) * (1.0 - k * k)
			continue
		_shard_born.erase(sh)
		_settling.erase(sh)
		_park_shard(sh)
		shards_gone += 1

## out of sight and still, till the pool throws it again
func _park_shard(sh: RigidBody3D) -> void:
	sh.freeze = true
	sh.linear_velocity = Vector3.ZERO
	sh.angular_velocity = Vector3.ZERO
	sh.global_position = Vector3(0, -900, 0)
	sh.reset_physics_interpolation()

## how many shards are out (thrown and not yet gone)
func shards_out() -> int:
	return _shard_born.size()

## (19 Dec, the fps review) a smashed prop's chunks lie CHUNK_LIFE s, then shrink away and are put by, as the glass's
## shards do: they lay about till the pool of 160 came round again, each one drawn every frame for the rest of the
## match (draw calls crept up over a match)
const CHUNK_LIFE := 6.0
var _chunk_born := {}             # RigidBody3D -> when (ticks msec) it flew, oldest first
var _debris_mats := {}            # colour -> the chunks' material in it
var chunks_gone := 0              # (the checks)
func _tick_chunks() -> void:
	if _chunk_born.is_empty():
		return
	var now := Time.get_ticks_msec()
	for ch: RigidBody3D in _chunk_born.keys():
		var age := float(now - int(_chunk_born[ch])) / 1000.0
		if age < CHUNK_LIFE:
			break
		var k := (age - CHUNK_LIFE) / SHARD_GO
		if k < 1.0:
			(ch.get_child(1) as Node3D).scale = (ch.get_meta("scale0", Vector3.ONE) as Vector3) * (1.0 - k * k)
			continue
		_chunk_born.erase(ch)
		_settling.erase(ch)
		_park_shard(ch)
		chunks_gone += 1

func _tick_settling(dt: float) -> void:
	_settle_t -= dt
	if _settle_t > 0.0 or _settling.is_empty():
		return
	_settle_t = 0.25
	var now := Time.get_ticks_msec()
	for rb in _settling.keys():
		if now >= int(_settling[rb]):
			_settling.erase(rb)
			if is_instance_valid(rb):
				(rb as RigidBody3D).freeze = true

## a pane breaks into clear three-cornered shards, big and small, thrown the way the blow went (`dir`; none: they
## fall both ways), that bounce and skitter across the floor (studio rule), lie a few seconds and shrink away
## (_tick_shards). The oldest shards are reused once 360 are out.
func _shatter(center: Vector3, size: Vector3, dir := Vector3.ZERO) -> void:
	if _shard_mesh == null:
		_shard_mesh = Effects._glass_mesh()
		_shard_shape = BoxShape3D.new()
		_shard_shape.size = Vector3(0.05, 0.02, 0.04)
	var n := clampi(int(maxf(size.x, size.z) * size.y * 9.0), 24, 56)
	for k in n:
		var sh: RigidBody3D
		if _shards.size() < SHARD_POOL:
			sh = RigidBody3D.new()
			sh.collision_layer = 0
			sh.collision_mask = 1
			sh.mass = 0.02
			var pm := PhysicsMaterial.new()   # (slippy and a little bouncy: they skitter on across the floor)
			pm.friction = 0.3
			pm.bounce = 0.3
			sh.physics_material_override = pm
			var cs := CollisionShape3D.new()
			cs.shape = _shard_shape
			sh.add_child(cs)
			var mi := MeshInstance3D.new()
			mi.mesh = _shard_mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh.add_child(mi)
			sh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) smooth between physics ticks
			add_child(sh)
			_shards.append(sh)
		else:
			sh = _shards[_shard_i % SHARD_POOL]
			_shard_i += 1
		var now := Time.get_ticks_msec()
		_settling[sh] = now + SETTLE_MS
		_shard_born.erase(sh)   # (19 Dec) out and in again, so the list stays oldest first (_tick_shards stops at the first young one)
		_shard_born[sh] = now
		var sz: float = randf_range(0.8, 1.4) if randf() < 0.75 else randf_range(1.6, 2.6)   # (most small, a few big)
		sh.set_meta("size", sz)
		(sh.get_child(1) as Node3D).scale = Vector3.ONE * sz
		sh.freeze = false
		sh.sleeping = false
		sh.global_position = center + Vector3(randf_range(-0.5, 0.5) * size.x, randf_range(-0.5, 0.5) * size.y, randf_range(-0.5, 0.5) * size.z)
		sh.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		sh.reset_physics_interpolation()   # (a pooled shard jumps here from its last pane: no slide across)
		var side := Vector3(-dir.z, 0.0, dir.x)
		var v := Vector3(randf_range(-1.2, 1.2), randf_range(0.2, 2.2), randf_range(-1.2, 1.2))
		if dir != Vector3.ZERO:
			# most go on through, fanning out across the floor; a few spring back the way they came
			var fwd := randf_range(1.8, 4.6) if randf() < 0.8 else -randf_range(0.6, 1.8)
			v = dir * fwd + side * randf_range(-1.8, 1.8) + Vector3.UP * randf_range(0.2, 2.2)
		sh.linear_velocity = v
		sh.angular_velocity = Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))

# ---------------------------------------------------------------- smashable props
## Furniture, crates, hedges and lamps take damage like the web's (its hit points: a side table goes in a couple of
## shots, a sofa takes a magazine, a hedge a lot); at zero the piece breaks into chunks of its own colour, stops
## blocking, and grows back 40 s later once nobody is standing in it.

const PROP_BACK := 40.0
const CHUNK_POOL := 160
var _chunks: Array[RigidBody3D] = []
var _chunk_i := 0
var props_broken := 0
var _loose_t := 0.0

func damage_prop(i: int, dmg: float, pos: Vector3, dir: Vector3) -> void:
	if level == null or i < 0 or i >= level.props.size():
		return
	var pr: Dictionary = level.props[i]
	if pr.back > 0.0:
		return
	pr.hp = float(pr.hp) - dmg
	if float(pr.hp) <= 0.0:
		_break_prop(pr, pos, dir)

func _break_prop(pr: Dictionary, pos: Vector3, dir: Vector3) -> void:
	var body: CollisionObject3D = pr.body
	body.collision_layer = 0
	if body is RigidBody3D:   # a loose thing breaks where it is now, and waits there hidden
		var rb := body as RigidBody3D
		pr.box = AABB(rb.global_position - (pr.box as AABB).size * 0.5, (pr.box as AABB).size)
		rb.freeze = true
	pr.back = PROP_BACK
	props_broken += 1
	var col := Color(0.55, 0.45, 0.35)
	var node: Node3D = pr.node
	if node:
		var mi := _first_mesh(node)
		if node.has_meta("debris_color"):   # a Tripo piece (mansion_props.gd): the old look's colour
			col = node.get_meta("debris_color")
		elif mi and mi.mesh and mi.mesh.get_surface_count() > 0:
			var m := mi.get_active_material(0) as BaseMaterial3D
			if m:
				col = m.albedo_color
		node.visible = false
	var box: AABB = pr.box
	var kind: String = pr.kind
	Sfx.play(self, "bush" if kind == "bush" else ("bin" if kind == "lamp" else "crate"), box.get_center(), -2.0, 1.0, 18.0, 0.08)
	debris(box, col, dir, clampi(int(box.size.x * box.size.y * box.size.z * 10.0), 6, 16))

## n chunks of a colour flying out of a box, away from dir (smashed props; the Valley's felled trees' wood chips)
func debris(box: AABB, col: Color, dir: Vector3, n: int) -> void:
	var key := Color(col.r, col.g, col.b)   # (19 Dec, the fps review) one material a colour, not a new one each smash
	var mat: StandardMaterial3D = _debris_mats.get(key)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.albedo_color = key
		mat.roughness = 0.8
		_debris_mats[key] = mat
	var away := Vector3(dir.x, 0, dir.z).normalized()
	var now := Time.get_ticks_msec()
	for k in n:
		var ch := _chunk()
		var mi2 := ch.get_child(1) as MeshInstance3D
		mi2.material_override = mat
		var sz := clampf(minf(box.size.x, minf(box.size.y, box.size.z)) * randf_range(0.25, 0.45), 0.06, 0.3)
		ch.scale = Vector3.ONE   # rigid bodies keep scale 1; the mesh carries the size
		mi2.scale = Vector3(sz * randf_range(0.8, 1.6), sz, sz * randf_range(0.8, 1.6))
		ch.set_meta("scale0", mi2.scale)
		_chunk_born.erase(ch)   # (out and in again: kept oldest first, as the shards)
		_chunk_born[ch] = now
		_settling[ch] = now + SETTLE_MS
		ch.freeze = false
		ch.sleeping = false
		ch.global_position = box.position + Vector3(randf() * box.size.x, randf() * box.size.y, randf() * box.size.z)
		ch.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		ch.reset_physics_interpolation()
		ch.linear_velocity = away * randf_range(1.0, 3.5) + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 3.5), randf_range(-1.5, 1.5))
		ch.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))

func _chunk() -> RigidBody3D:
	if _chunks.size() < CHUNK_POOL:
		var ch := RigidBody3D.new()
		ch.collision_layer = 0
		ch.collision_mask = 1
		ch.mass = 0.3
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.12, 0.12, 0.12)
		cs.shape = sh
		ch.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		(mi.mesh as BoxMesh).size = Vector3.ONE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ch.add_child(mi)
		ch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) smooth between physics ticks
		add_child(ch)
		_chunks.append(ch)
		return ch
	var c := _chunks[_chunk_i % CHUNK_POOL]
	_chunk_i += 1
	return c

func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh(c)
		if m:
			return m
	return null

func _tick_props(dt: float) -> void:
	if level == null:
		return
	if level.wildlife:   # birds on the roofs fly from anyone close or a shot near; butterflies and dragonflies dodge
		level.wildlife.tick(dt, fighters)
	if level.site:   # the map's own moving parts (the Valley: trees, water, grass, pads, bridges, the Fort)
		level.site.tick(dt, fighters, self)
	if level.grass:   # (18 Dec, G9) the Mansion's lawn tufts part round whoever runs through them
		level.grass.tick(fighters)
	_loose_t -= dt
	if _loose_t <= 0.0:   # anything knocked out of the world goes home
		_loose_t = 1.0
		var bd: Dictionary = level.layout.get("bounds", {"x0": -70, "x1": 70, "z0": -60, "z1": 60})
		for l in level.loose:
			var rb: RigidBody3D = l.body
			var q := rb.global_position
			if q.y < -3.0 or q.x < float(bd.x0) - 2.0 or q.x > float(bd.x1) + 2.0 or q.z < float(bd.z0) - 2.0 or q.z > float(bd.z1) + 2.0:
				level.send_home(l)
	for pr in level.props:
		if pr.back <= 0.0:
			if pr.has("grow") and float(pr.grow) < 1.0 and pr.node:
				pr.grow = minf(1.0, float(pr.grow) + dt * 3.0)
				(pr.node as Node3D).scale = pr.sc0 * maxf(0.01, ease(float(pr.grow), 0.4))
			continue
		pr.back = float(pr.back) - dt
		if float(pr.back) > 0.0:
			continue
		var box: AABB = pr.box
		var clear := true
		for f in fighters:
			if f.alive and box.grow(0.5).has_point(f.global_position + Vector3.UP * 0.5):
				clear = false
				break
		if not clear:
			pr.back = 1.0
			continue
		pr.back = 0.0
		pr.hp = pr.hp0
		_unbreak_body(pr)
		if pr.node:
			var nd: Node3D = pr.node
			if not pr.has("sc0"):
				pr.sc0 = nd.scale
			nd.visible = true
			nd.scale = pr.sc0 * 0.01
			pr.grow = 0.0

## a broken prop comes back solid; a loose one comes back home, standing
func _unbreak_body(pr: Dictionary) -> void:
	var body: CollisionObject3D = pr.body
	body.collision_layer = 1
	if body is RigidBody3D:
		var rb := body as RigidBody3D
		rb.freeze = false
		var l: Dictionary = level.loose[int(rb.get_meta("loose"))]
		level.send_home(l)
		var home: Transform3D = l.home
		pr.box = AABB(home.origin - (pr.box as AABB).size * 0.5, (pr.box as AABB).size)

## knock a loose thing: an impulse at a world point (shots, swings, blasts, people running into it)
func knock(rb: RigidBody3D, impulse: Vector3, at: Vector3) -> void:
	if rb.freeze:
		return
	rb.sleeping = false
	rb.apply_impulse(impulse, at - rb.global_position)

func reset_props() -> void:
	if level == null:
		return
	for pr in level.props:
		pr.back = 0.0
		pr.hp = pr.hp0
		_unbreak_body(pr)
		if pr.node:
			(pr.node as Node3D).visible = true
			if pr.has("sc0"):
				(pr.node as Node3D).scale = pr.sc0
		pr.erase("grow")
	level.reset_loose()
	if level.site:
		level.site.reset_match()

## (12 Dec, Pete: Play again and Quit to menu without building the map again; main.gd _reset_match) the match as it
## was when the world was built: on the start screen, nothing broken, everything back where start() put it out (in new
## spots), the modes' things as set_mode left them. The fighters are main.gd's to put back.
var shut_links: Array = []   # the nav links bots shut this match (bot_brain.gd _shut_link)
var reset_ms := 0.0          # (the checks) how long the last reset took
func reset_match() -> void:
	var t0 := Time.get_ticks_usec()
	for f in _cash_snd.keys():
		_cash_sound_stop(f)
	cash_t.clear()
	_cash_seen.clear()
	_cash_snd.clear()
	clock = 0.0
	countdown = COUNTDOWN
	winner = null
	overtime = false
	on_time = false
	_warned = false
	alarm_ten = false
	star_alarm.emit("clear")
	_refilled_at.clear()
	_wait_told.clear()
	_safe.clear()
	_fell.clear()
	_bounds_t = 0.0
	for k in ["alarms", "cash_stops", "refills", "resets", "feed_dropped", "pairs", "props_broken", "holes_made"]:
		set(k, 0)   # (the checks' counts are a match's)
	spawn_stats = {"n": 0, "seen": 0, "seen_old": 0}
	# the world
	reset_props()
	reset_glass()
	get_tree().call_group("match_reset", "reset_match")   # (the jump pads, the Valley's launch pads: nobody mid-flight)
	for i in _holes.size():
		_hole_t[i] = 0.0
		_holes[i].visible = false
	for rb in _shards + _chunks:   # the pools' pieces, held still out of sight till they're used again
		rb.freeze = true
		rb.global_position = Vector3(0, -900, 0)
		rb.reset_physics_interpolation()
	_settling.clear()
	_shard_born.clear()
	_chunk_born.clear()
	if gadgets:
		gadgets.clear_all()
	if bolts:
		bolts.clear_all()
	for lk in shut_links:
		if is_instance_valid(lk):
			(lk as NavigationLink3D).enabled = true
	shut_links.clear()
	dead_links.clear()
	level.remove_meta("shop_legs")
	# what's out: crates in new spots (the dropped and the cave's gone), stars again, the shop opened afresh
	for p in pickups.duplicate():
		if not is_instance_valid(p):
			pickups.erase(p)
		elif p.temporary:
			p._remove()
		else:
			place_pickup(p)
	_stars_on(false)   # (frees the dropped and bonus stars)
	_star_from.clear()
	if mode == "collection":
		_stars_on(true)
	if mode == "collection" or mode == "king":
		_shops_on(true)
	_king_node.reset()
	_hide_node.reset()
	_splat_node.reset()
	_race_node.reset()
	_set_state("menu")
	reset_ms = (Time.get_ticks_usec() - t0) / 1000.0

# ---------------------------------------------------------------- leaderboard

## everyone, most stars (or crown points) first, then most kills
func standings() -> Array:
	var l := fighters.duplicate()
	if hide_seek:   # (Hide & Seek: the team ahead first, then who found most, then who hid longest)
		l.sort_custom(hide_seek.rank)
		return l
	l.sort_custom(func(a, b): return score_of(a) > score_of(b) or (score_of(a) == score_of(b) and a.kills > b.kills))
	return l
