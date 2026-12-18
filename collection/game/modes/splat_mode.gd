extends Node3D
## Splat Snipers (Pete, 11 Dec: "a fun, timed, snipers only mode where you have to find a sniper (bring snipers over
## from 1v1). Other lethals collectable still ... paintball sniper so each fires tiny colourful balls that splat
## everywhere and if you hit someone it oozes all over them and they stay painted until death"; answers the same day:
## most eliminations in 5 minutes, all four extras, each player's own colour; DESIGN §13, docs/collection/plan_splat.md).
## The match node (collection_game.gd) makes one of these at load and hands it the fight's ticks and deaths while the
## mode is "splat"; stars and shops are off, and every gun crate holds one of 1v1's six snipers (Weapons.random_sniper).
## - A point an elimination; the most when the 5:00 clock runs out wins; a tie at the top goes to overtime, played on
##   till one of them is ahead.
## - Paint: paint/paint.gd (made here), which fighter.gd hands each shot.
## - The rainbow sniper: with 1:00 left one golden crate appears, away from everyone, marked on every minimap and on
##   screen till it's taken. One body hit downs; 5 rounds; lost on elimination.

const Sfx := preload("res://audio/sfx.gd")
const Weapons := preload("res://weapons/weapons.gd")
const Paint := preload("res://paint/paint.gd")

const TIME := 300.0           # the clock (Pete, 11 Dec: "most eliminations, 5 min")
const LAST_MINUTE := 60.0     # the gong and "1 minute left", and the rainbow crate
const RAINBOW_GAP := 18.0     # the rainbow crate this far from everyone, if it can be
const CHASE := {"easy": 2, "normal": 3, "hard": 4}   # bots that go for the rainbow crate

var game: Node
var paint: Node
var on := false               # the fight has started
var overtime := false
var on_time := true           # (how_won) always on time: there's no score to reach
var elims := {}               # fighter -> eliminations
var hits := {}                # fighter -> paint landed on others (hits)
var heads := {}               # fighter -> head shots
var longest := {}             # fighter -> longest hit, m
var rainbow_pick: Node = null # the golden crate's pickup, while it's out
var rainbow_out := false      # (the checks) it has appeared
var rainbow_taken_by: Node = null
var _warned := false
var _chasers: Array = []
var _chase_t := 0.0
var _hooked := {}
var _downer := {}             # (18 Dec) fighter -> who put them down, till they're eliminated

func setup(g: Node) -> void:
	game = g
	paint = Paint.new()
	add_child(paint)
	paint.setup(g)
	visible = false

## the mode picked (or not) on the start screen: its paint on the characters, or off
func set_on(v: bool) -> void:
	paint.set_on(v)
	if v:
		for f in game.fighters:
			if not _hooked.has(f):
				_hooked[f] = true
				f.dealt_hit.connect(_on_hit.bind(f))

## (12 Dec) a new match in the same world (collection_game.reset_match): no scores, no paint (the rainbow crate went with
## the other dropped pickups)
func reset() -> void:
	on = false
	overtime = false
	on_time = true
	_warned = false
	elims.clear()
	_downer.clear()
	hits.clear()
	heads.clear()
	longest.clear()
	rainbow_pick = null
	rainbow_out = false
	rainbow_taken_by = null
	_chasers.clear()
	_chase_t = 0.0
	visible = false
	paint.clear()

func begin() -> void:
	on = true
	visible = true

func points(f: Node) -> int:
	return int(elims.get(f, 0))

## (the HUD's and pause's clock) seconds left; 0 in overtime
func time_left() -> float:
	return maxf(0.0, TIME - float(game.clock))

## (heartbeat.gd) 8 in the last 30 s, 9 in overtime
func heart_stage() -> int:
	if not on:
		return 0
	if overtime:
		return 9
	return 8 if time_left() <= 30.0 else 0

## where the golden crate is, while nobody has taken it (the HUD's marker, the minimap, the bots)
func rainbow_pos() -> Vector3:
	if rainbow_pick != null and is_instance_valid(rainbow_pick) and rainbow_pick.active:
		return rainbow_pick.global_position
	return Vector3.INF

## (bot_brain.gd) whether this bot is one of those going for the golden crate
func chasing(f: Node) -> bool:
	return _chasers.has(f)

func tick(dt: float) -> void:
	if not on:
		return
	if not rainbow_out and time_left() <= LAST_MINUTE:
		_rainbow()
	if rainbow_pick != null and not is_instance_valid(rainbow_pick):
		rainbow_pick = null
	_chase_t -= dt
	if _chase_t <= 0.0:
		_chase_t = 1.0
		_pick_chasers()
	_tick_clock()

## (Pete, 18 Dec: "Sniper Splat! kill goes to who downed them") the elimination is whoever put them down's, not whoever
## finished them off (a bot running up to a body you downed from 80 m took the point); with nobody to credit for the
## down, it's the finisher's as before
func on_died(f: Node, src: Node) -> void:
	var by: Node = _downer.get(f)
	_downer.erase(f)
	if by == null or not is_instance_valid(by) or by == f:
		by = src
	if by != null and by != f and is_instance_valid(by):
		elims[by] = int(elims.get(by, 0)) + 1

func _on_hit(target: Node, _amount: int, head: bool, fin: bool, f: Node) -> void:
	if not on or target == f:
		return
	if fin and target.downed:   # this hit put them down
		_downer[target] = f
	hits[f] = int(hits.get(f, 0)) + 1
	if head:
		heads[f] = int(heads.get(f, 0)) + 1
	var d: float = f.global_position.distance_to(target.global_position)
	if d > float(longest.get(f, 0.0)):
		longest[f] = d
	if f.current_weapon() == Weapons.RAINBOW:
		rainbow_taken_by = f

## 5:00, the gong with a minute left; at 0:00 the most eliminations wins, or a tie at the top goes to overtime, which
## ends the moment one of them is ahead
func _tick_clock() -> void:
	var left := time_left()
	if not _warned and left <= LAST_MINUTE:
		_warned = true
		if rainbow_pick == null:   # (17 Dec) the golden crate comes out the same frame: its gong and card are the minute's
			Sfx.play_ui(game, "gong", -6.0)
			game.center_msg.emit("1 MINUTE LEFT", "The most eliminations at 0:00 wins", 2.2)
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
		game._win(top[0])
	elif not overtime:
		overtime = true
		Sfx.play_ui(game, "gong", -4.0)
		game.center_msg.emit("OVERTIME", "A tie at %d · the next elimination wins" % best, 2.5)
		game.feed("Time's up: a tie at %d. Overtime" % best, false)

## the golden crate: on the floor spot furthest from everyone (of a sample), its sniper the rainbow one
func _rainbow() -> void:
	rainbow_out = true
	var spots: Array[Vector3] = []
	spots.append_array(game.cand_in)
	spots.append_array(game.cand_out)
	spots.append_array(game.cand_roof)
	if spots.is_empty():
		return
	var best := spots[0]
	var best_d := -1.0
	for i in 60:
		var s: Vector3 = spots.pick_random()
		if not game.crate_room(s):
			continue
		var near := INF
		for f in game.fighters:
			if f.alive:
				near = minf(near, f.global_position.distance_to(s))
		if near > best_d:
			best_d = near
			best = s
		if near > RAINBOW_GAP * 2.0:
			break
	# (skin "classic": the model is gold whatever the skin, and a "gold" skin named it the Gold Rainbow Sniper)
	var p: Node = game.drop_gun(best, Weapons.RAINBOW, Weapons.full(Weapons.RAINBOW), "classic", TIME * 4.0)
	p.crated = true
	p.show_at(p.global_position, Weapons.RAINBOW)
	rainbow_pick = p
	Sfx.play_ui(game, "gong", -3.0)
	game.center_msg.emit("RAINBOW SNIPER", "1 minute left · a golden crate is out · one hit downs", 2.5)

## the nearest few bots to the golden crate go for it (by difficulty), the rest play on
func _pick_chasers() -> void:
	_chasers.clear()
	var at := rainbow_pos()
	if at == Vector3.INF:
		return
	var bots: Array = []
	for f in game.fighters:
		if f.alive and not f.downed and not f.is_player:
			bots.append(f)
	bots.sort_custom(func(a: Node, b: Node) -> bool:
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	var n: int = int(CHASE.get(String(Settings.bots), 3))
	_chasers = bots.slice(0, n)
