extends Node3D
## Kill Race (Pete, 18 Dec: "Develop a new mode called kill race - first to X amount of kills in a set time, find
## weapons at random, double the usual gun availability/likelihood of finding ... insane chaotic fun"; his answers the
## same day: first to 20 in 6:00, out at once at 0 HP, a bat and a random pistol each spawn; DESIGN §13,
## docs/collection/plan_killrace.md). The match node (collection_game.gd) makes one of these at load and hands it the
## fight's ticks and deaths while the mode is "race"; stars and shops are off, the gun crates and gadgets are doubled
## and come back in half the time, every gun as likely as any other.
## - A point an elimination, to whoever put them out; first to WIN wins, or the most when the clock runs out; a tie at
##   the top goes to overtime, played on till one of them is ahead.
## - No downs: at 0 HP you're out (fighter.gd take_damage), back in RESPAWN s with a SHIELD s shield (fighter.gd).
## - Everyone spawns with the bat and a Pistol or a Revolver, a full load.
## The chaos (phase 2, 19 Dec; plan §2 B to F, Pete: "Race track + streaks", "Bounty, match point, frenzy"):
## - Streaks in one life: ON FIRE at 3 (a flame trail, game/modes/race_fire.gd, and you show on the minimap), GOLDEN GUN
##   at 5 (your gun gold and 1.5x till you're out: fighter.gd shot_mul), RAMPAGE at 8 (a rocket launcher, 8 rockets).
## - Ending someone's streak of 3 or more is a SHUTDOWN: +1, and a sting for everyone.
## - Eliminations within MULTI_GAP of the one before: DOUBLE, TRIPLE, QUAD, then CHAOS!, slammed across your screen.
## - The leader wears the crown (crown/crown.gd): taking them out is worth BOUNTY.
## - At WIN - 1 you're at match point: outlined through walls (the 8-star look), the alarm lights flash once, the
##   heartbeat starts (audio/heartbeat.gd heart_stage).
## - FRENZY in the last 30 s: every elimination counts double, the clock goes red, the heartbeat quickens.
## So points (the race) and eliminations (the awards) part: points() is the race, elims the eliminations.

const Sfx := preload("res://audio/sfx.gd")
const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const RaceFire := preload("res://game/modes/race_fire.gd")

signal shout(f: Node, word: String, sub: String, col: Color, level: int)   # f's own moment (the HUD slams yours)

const FIRE_AT := 3            # ON FIRE (plan §2 B; ours, as all of these numbers)
const GOLD_AT := 5            # GOLDEN GUN
const RAMPAGE_AT := 8         # RAMPAGE
const GOLD_MUL := 1.5         # the golden gun's hits
const RAMPAGE_ROCKETS := 8
const SHUTDOWN_AT := 3        # ending a streak this long: +1
const MULTI_GAP := 4.0        # s between eliminations to keep a multi-kill going
const BOUNTY := 2             # the crowned leader is worth this
const FRENZY := 30.0          # the last this many seconds count double
const MULTI_WORDS := {2: "DOUBLE", 3: "TRIPLE", 4: "QUAD"}   # 5 and on: CHAOS!
const FIRE_COL := Color("#ff7a1a")
const GOLD_COL := Color("#ffc83a")
const RED_COL := Color("#ff3b3b")

const WIN := 20               # (Pete, 18 Dec: "20 in 6:00")
const TIME := 360.0
const LAST_MINUTE := 60.0     # the gong and "1 minute left"
const RESPAWN := 1.5          # s dead (3 in the other modes; ours)
const SHIELD := 2.0           # s of spawn shield (4; ours), gone when you fire as ever
const PICK_BACK := 7.5        # a crate comes back this long after it's taken (15: "double the usual gun availability")
const DEATH_GUN_LIFE := 10.0  # an eliminated player's gun lies this long (5)
const PISTOLS: Array[String] = ["pistol", "revolver"]   # (Pete: "Bat + random pistol")
## (collection_game.gd) on top of the usual 12 gun crates and 2 of each gadget, in this mode only: twice as many
const EXTRA_GUNS := 12
const EXTRA_GADGETS := {"mine": 2, "stun": 2, "boost": 2}

var game: Node
var on := false               # the fight has started
var overtime := false
var on_time := false          # (how_won) won on the clock, not by reaching WIN
var elims := {}               # fighter -> eliminations
var pts := {}                 # fighter -> points (the race): eliminations with the bounty, shutdowns and frenzy
var best_streak := {}         # fighter -> the most in one life
var kits := 0                 # (the checks) spawn pistols handed out
var crowned: Node = null      # the leader, wearing the crown: worth BOUNTY
var frenzy := false
var shutdowns := {}           # fighter -> streaks they ended (the awards)
var multis := {}              # fighter -> multi-kills (two or more)
var best_multi := {}          # fighter -> the biggest
var counts := {"fire": 0, "gold": 0, "rampage": 0, "shutdown": 0, "bounty": 0, "frenzy_pts": 0, "match_point": 0,
	"multi2": 0, "multi3": 0, "multi4": 0, "multi5": 0, "crowns": 0}   # (the checks)
var _multi := {}              # fighter -> [in this run, when the last was]
var _at_mp := {}              # fighters announced at match point
var _warned := false
var _hooked := {}
var _fire: Node3D

func setup(g: Node) -> void:
	game = g
	visible = false
	_fire = RaceFire.new()
	_fire.name = "Fire"
	add_child(_fire)
	_fire.setup(g)

## the mode picked (or not) on the start screen
func set_on(v: bool) -> void:
	if v:
		for f in game.fighters:
			if not _hooked.has(f):
				_hooked[f] = true
				f.respawned.connect(_on_respawned.bind(f))

## a new match in the same world (collection_game.reset_match)
func reset() -> void:
	on = false
	overtime = false
	on_time = false
	frenzy = false
	_warned = false
	elims.clear()
	pts.clear()
	best_streak.clear()
	shutdowns.clear()
	multis.clear()
	best_multi.clear()
	_multi.clear()
	_at_mp.clear()
	crowned = null
	for k in counts:
		counts[k] = 0
	for f in game.fighters:
		_clear(f)
	visible = false

func begin() -> void:
	on = true
	visible = true
	kit_all()

## the race: points (an elimination is 1, the crowned leader 2, a shutdown +1, all doubled in the frenzy)
func points(f: Node) -> int:
	return int(pts.get(f, 0))

## (the HUD's and pause's clock) seconds left; 0 in overtime
func time_left() -> float:
	return maxf(0.0, TIME - float(game.clock))

## (the minimap, the leaderboard) one elimination from the win
func at_match_point(f: Node) -> bool:
	return on and points(f) >= WIN - 1

## (audio/heartbeat.gd) silent; 9 at match point or in the frenzy; 10 with both
func heart_stage() -> int:
	if not on or game.state != "fight":
		return 0
	var mp := false
	for f in game.fighters:
		if f.alive and at_match_point(f):
			mp = true
	if mp and frenzy:
		return 10
	return 9 if mp or frenzy else 0

## everyone alive with no gun gets their pistol (the countdown, GO)
func kit_all() -> void:
	for f in game.fighters:
		if f.alive:
			kit(f)

## the bat and a Pistol or a Revolver, a full load, unless they already hold a gun
func kit(f: Node) -> void:
	if game.get("race") != self or not f.alive or String(f.gun_id) != "":
		return
	var id: String = PISTOLS.pick_random()
	f.give_gun(id, Weapons.full(id), skin_roll())
	kits += 1

## a gun's skin in this mode: any but gold, which means the GOLDEN GUN here
static func skin_roll() -> String:
	var s: String = WeaponModel.SKINS.pick_random()
	while s == "gold":
		s = WeaponModel.SKINS.pick_random()
	return s

func _on_respawned(f: Node) -> void:
	if game.get("race") == self and game.state != "won":
		kit(f)

func tick(_dt: float) -> void:
	if not on:
		return
	for f in game.fighters:
		if points(f) >= WIN:
			game._win(f)
			return
	_tick_crown()
	for f in game.fighters:   # (the 8-star look while at match point, alive or back from the dead)
		f.set_marked(f.alive and at_match_point(f))
	_tick_clock()

## the crown: the most points, kept by its wearer while level; a new wearer among equals has more eliminations
func _tick_crown() -> void:
	var best := 0
	for f in game.fighters:
		best = maxi(best, points(f))
	var want: Node = null
	if best > 0:
		if crowned != null and is_instance_valid(crowned) and points(crowned) == best:
			want = crowned
		else:
			for f in game.fighters:
				if points(f) == best and (want == null or int(elims.get(f, 0)) > int(elims.get(want, 0))):
					want = f
	if want != crowned:
		crowned = want
		if want != null:
			counts.crowns += 1
			if want.is_player:
				Sfx.play_ui(game, "crown_take", -8.0)

## (crown/crown.gd) who wears it now: the leader while alive
func crown_on() -> Node:
	return crowned if crowned != null and is_instance_valid(crowned) and crowned.alive else null

func on_died(f: Node, src: Node) -> void:
	var lost: int = int(f.get("lost_streak"))
	_clear(f)
	_multi.erase(f)
	best_streak[f] = maxi(int(best_streak.get(f, 0)), 0)
	if src == null or src == f or not is_instance_valid(src) or not game.fighters.has(src):
		return   # (a fall, the dragon or a toy: nobody's point)
	var worth := 1
	var why: Array[String] = []
	if f == crowned:
		worth = BOUNTY
		why.append("BOUNTY")
		counts.bounty += 1
	var shut := lost >= SHUTDOWN_AT
	if shut:
		worth += 1
		why.append("SHUTDOWN")
		counts.shutdown += 1
		shutdowns[src] = int(shutdowns.get(src, 0)) + 1
	if frenzy:
		counts.frenzy_pts += worth
		worth *= 2
		why.append("FRENZY ×2")
	elims[src] = int(elims.get(src, 0)) + 1
	pts[src] = points(src) + worth
	var st: int = int(src.get("streak"))
	best_streak[src] = maxi(int(best_streak.get(src, 0)), st)
	var me: bool = src.is_player
	var plus := "+%d" % worth + (("  ·  " + "  ·  ".join(why)) if not why.is_empty() else "")
	# the shutdown: a sting for everyone, the feed
	if shut:
		Sfx.play_ui(game, "crown_lost", -4.0, 1.15)
		game.feed("%s shut down %s streak of %d" % [_who(src), _whose(f), lost], me or f.is_player, true)
		_shout(src, "SHUTDOWN", "%s STREAK OF %d  ·  %s" % [_whose(f).to_upper(), lost, plus], RED_COL, 2)
	# a multi-kill: within MULTI_GAP of the last (its callout carries the bounty and the frenzy too)
	var now := Time.get_ticks_msec() / 1000.0
	var m: Array = _multi.get(src, [0, -99.0])
	var n: int = int(m[0]) + 1 if now - float(m[1]) <= MULTI_GAP else 1
	_multi[src] = [n, now]
	if not shut and n < 2 and (f == crowned or frenzy):
		_shout(src, "BOUNTY" if f == crowned else "FRENZY", plus, GOLD_COL, 1)
	if n >= 2:
		var word: String = MULTI_WORDS.get(n, "CHAOS!")
		counts["multi%d" % mini(n, 5)] += 1
		if n == 2:
			multis[src] = int(multis.get(src, 0)) + 1
		best_multi[src] = maxi(int(best_multi.get(src, 0)), n)
		_sting(src, "bing", -3.0, 0.92 + 0.12 * mini(n - 2, 4))
		_shout(src, word, "%d IN A ROW" % n if n >= 5 else plus, Color(1, 1, 1).lerp(RED_COL, clampf((n - 2) / 3.0, 0.0, 1.0)), n)
	# the streak's rewards, at 3, 5 and 8 in one life
	if st == FIRE_AT:
		src.race_fire = true
		counts.fire += 1
		_sting(src, "dragon_fire", -10.0, 1.3)
		_shout(src, "ON FIRE", "3 IN ONE LIFE  ·  EVERYONE CAN SEE YOU ON THE MAP" if me else "", FIRE_COL, 3)
		game.feed("%s %s ON FIRE" % [_who(src), "are" if me else "is"], me, true)
	elif st == GOLD_AT:
		src.golden = true
		src.gun_skin = "gold"
		src.refresh_weapons()
		counts.gold += 1
		_sting(src, "crown_take", -4.0, 0.85)
		_shout(src, "GOLDEN GUN", "5 IN ONE LIFE  ·  HITS 1.5×  ·  TILL YOU'RE OUT", GOLD_COL, 4)
		game.feed("%s %s the GOLDEN GUN" % [_who(src), "have" if me else "has"], me, true)
	elif st == RAMPAGE_AT:
		src.give_gun("rocket", RAMPAGE_ROCKETS, "gold")
		counts.rampage += 1
		Sfx.gong(game, "rampage", -6.0)
		_shout(src, "RAMPAGE", "8 IN ONE LIFE  ·  A ROCKET LAUNCHER", RED_COL, 5)
		game.feed("%s: RAMPAGE" % _who(src), me, true)
	# one from the win
	if at_match_point(src) and points(src) < WIN and not _at_mp.has(src):
		_at_mp[src] = true
		counts.match_point += 1
		game.star_alarm.emit("nine")   # the rooms' alarm lights flash once
		Sfx.play_ui(game, game.ALARM_SOUND, -8.0)
		game.center_msg.emit("MATCH POINT", ("You're one from the win" if me else "%s is one from the win · seen through walls" % src.display_name), 2.4)
		game.feed("%s %s at match point" % [_who(src), "are" if me else "is"], me, true)

## f's streak rewards gone (out, or a new match)
func _clear(f: Node) -> void:
	if f.get("race_fire") != null:
		f.race_fire = false
		f.golden = false

func _who(f: Node) -> String:
	return "You" if f.is_player else String(f.display_name)

func _whose(f: Node) -> String:
	return "your" if f.is_player else String(f.display_name) + "'s"

## the HUD slams it if it's yours (ui/race_callout.gd)
func _shout(f: Node, word: String, sub: String, col: Color, level: int) -> void:
	shout.emit(f, word, sub, col, level)

## heard as yours (flat) if it's you, else from where they are
func _sting(f: Node, name: String, db: float, rate: float) -> void:
	if f.is_player:
		Sfx.play_ui(game, name, db, rate)
	else:
		Sfx.play(game, name, f.global_position, db - 4.0, rate, 35.0)

## 6:00, the gong with a minute left, the frenzy at 0:30; at 0:00 the most points wins, or a tie at the top goes to
## overtime, which ends the moment one of them is ahead
func _tick_clock() -> void:
	var left := time_left()
	if not _warned and left <= LAST_MINUTE:
		_warned = true
		Sfx.gong(game, "minute", -6.0)
		game.center_msg.emit("1 MINUTE LEFT", "First to %d, or the most at 0:00" % WIN, 2.2)
		game.feed("1 minute left", false)
	if not frenzy and left <= FRENZY:
		frenzy = true
		Sfx.gong(game, "frenzy", -4.0)
		game.center_msg.emit("FRENZY", "Every elimination counts double", 2.4)
		game.feed("FRENZY: every elimination counts double", false, true)
	if left > 0.0:
		return
	var best := -1
	var top: Array = []
	for f in game.fighters:
		var p := points(f)
		if p > best:
			best = p
			top = [f]
		elif p == best:
			top.append(f)
	if top.size() == 1:
		on_time = true
		game._win(top[0])
	elif not overtime:
		overtime = true
		Sfx.gong(game, "overtime", -4.0)
		game.center_msg.emit("OVERTIME", "A tie at %d · the next elimination wins" % best, 2.5)
		game.feed("Time's up: a tie at %d. Overtime" % best, false)
