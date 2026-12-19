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

const Sfx := preload("res://audio/sfx.gd")
const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")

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
var best_streak := {}         # fighter -> the most in one life
var kits := 0                 # (the checks) spawn pistols handed out
var _warned := false
var _hooked := {}

func setup(g: Node) -> void:
	game = g
	visible = false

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
	_warned = false
	elims.clear()
	best_streak.clear()
	visible = false

func begin() -> void:
	on = true
	visible = true
	kit_all()

func points(f: Node) -> int:
	return int(elims.get(f, 0))

## (the HUD's and pause's clock) seconds left; 0 in overtime
func time_left() -> float:
	return maxf(0.0, TIME - float(game.clock))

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
	f.give_gun(id, Weapons.full(id), WeaponModel.SKINS.pick_random())
	kits += 1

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
	_tick_clock()

func on_died(f: Node, src: Node) -> void:
	best_streak[f] = maxi(int(best_streak.get(f, 0)), 0)
	if src == null or src == f or not is_instance_valid(src) or not game.fighters.has(src):
		return   # (a fall, the dragon or a toy: nobody's point)
	elims[src] = int(elims.get(src, 0)) + 1
	best_streak[src] = maxi(int(best_streak.get(src, 0)), int(src.get("streak")))

## 6:00, the gong with a minute left; at 0:00 the most eliminations wins, or a tie at the top goes to overtime, which
## ends the moment one of them is ahead
func _tick_clock() -> void:
	var left := time_left()
	if not _warned and left <= LAST_MINUTE:
		_warned = true
		Sfx.gong(game, "minute", -6.0)
		game.center_msg.emit("1 MINUTE LEFT", "First to %d, or the most at 0:00" % WIN, 2.2)
		game.feed("1 minute left", false)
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
