extends Node3D
## King of the Hill (Pete, 6 Dec; docs/collection/plan_modes.md §1, DESIGN §13). The match node (collection_game.gd)
## makes one of these when the mode is "king" and hands it the fight's ticks, downs and deaths; stars are off, and the
## shop stands open for refills only (Pete, 8 Dec).
## - One crown, on a stand in the middle of the map (the Mansion's grand hall, the Valley's Fort roof). Run into it to
##   wear it: you score 1 point a second, 2 while you stand in the Hill. First to 100 wins, or the most points when the
##   6-minute clock runs out (Pete, 6 Dec); a tie there goes to overtime, played on till one of them is ahead.
## - The king is marked: outlined through walls and pinned on every minimap.
## - Going down or dying knocks the crown off: it flies a metre or two, bursts into sparkles as it lands and turns up
##   somewhere else on the map, picked at random (Pete, 14 Dec). Anyone can take it there, but it only shows on the
##   minimap (and by its screen marker) 10 s after it was dropped. It no longer goes back to its stand.
## - The Hill: a gold ring 8 m across, one of six open spots spread over the map, moving every 60 s (Pete, 6 Dec: kept).
## - No hiding with it: a king who stays within 4 m of one place for 20 s outside the Hill has the crown slip off.
## - From 80 the heartbeat plays while that king wears it; at 90 the alarm lights flash and the siren sounds, once each.
## - (Pete, 12 Dec) Only the king can be downed or killed (fighter.gd untouchable): everyone else is out of harm's way.
##   Taking the crown gives a 2 s shield, then double health (200, filled) and 1.25x speed for as long as it's worn.

const Sfx := preload("res://audio/sfx.gd")
const ShopOutline := preload("res://shop/shop_outline.gd")
const StarBurst := preload("res://stars/star_burst.gd")

const WIN := 100              # points to win (Pete, 6 Dec)
const TIME := 360.0           # or the most points when this runs out (Pete, 6 Dec: "8 minutes is still too long so let's try 6")
const LAST_MINUTE := 60.0     # the gong and "1 minute left"
const HILL_R := 4.0           # the Hill's ring: 8 m across
const HILL_UP := 3.0          # how far above its floor still counts as in it (and 1 m below)
const HILL_MOVE := 60.0       # it moves on after this long
const HILL_SPOTS := 6
const HILL_GAP := 12.0        # Hill spots at least this far from the crown's stand
const REVEAL := 10.0          # (Pete, 14 Dec) a dropped crown shows on the minimap and by its marker this long after the drop
const FLASH := 3.0            # and flashes on the minimap for this long as it does
const MOVE_GAP := 18.0        # it turns up at least this far from where it was dropped
const MOVE_CLEAR := 16.0      # and this far from anyone, where there's such a spot (further than SPOT_R: nobody sees it land)
const SPOT_R := 14.0          # (bots) one this near a crown not yet shown, with a clear line to it, has seen it and goes for it
const FLY_MAX := 1.5          # a knocked crown still in the air after this long moves anyway
const SLIP := 20.0            # no hiding with it: this long within SLIP_R of one place, outside the Hill
const SLIP_R := 4.0
const GRAB_R := 1.3           # reach to take it, across
const GRAB_UP := 2.2          # and up (the stand's crown floats at about 1.2 m)
const BLOCK := 1.0            # the one who lost it can't take it back for this long
const STAND_H := 1.0          # the stand's top
const FLOAT := 0.25           # the crown floats this far over the stand's top (or over the floor when loose)
const GRAVITY := 14.0
const HEART_AT := 80
const ALARM_AT := 90
const CHASE := {"easy": 3, "normal": 5, "hard": 7}   # bots after the king at once (plan §1)
const GUARDS := 2             # (Hard) bots that go and wait at the Hill's next spot
const GUARD_T := 25.0         # from this long before the Hill moves
const CROWN_SHIELD := 2.0     # (Pete, 12 Dec) a new king's shield, then:
const KING_HP := 2.0          # double health
const KING_SPEED := 1.25      # and 1.25x speed (Pete, 18 Dec: 1.5x outran every chaser)

var game: Node
var holder: Node = null
var crown_at := Vector3.INF   # the crown's spot when nobody wears it (on its stand, flying or lying), else INF
var home := Vector3.ZERO      # the stand's foot
var loose := false            # off a head and not on its stand
var pts := {}                 # fighter -> points (float)
var reign_best := {}          # fighter -> longest reign, seconds
var knocks := {}              # fighter -> crowns knocked off others
var hill_spots: Array[Vector3] = []
var hill_areas: Array = []   # (the Mansion, the checks) the areas its spots were seeded from
var hill_i := -1
var hill_next := -1           # where it goes next (picked as it moves)
var hill_t := HILL_MOVE
var guarded_moves := 0        # (the checks) Hill moves with a Hard guard already there
var on := false               # the fight has started: the crown and the Hill are out
var overtime := false         # the clock ran out on a tie at the top
var on_time := false          # (how_won) the match was won when the clock ran out, not at 100
var _warned := false          # (the last minute's gong)
# (the checks)
var takes := 0
var drops := 0
var homes := 0
var slips := 0
var hill_moves := 0
var moves := 0                # dropped crowns that turned up somewhere else (crown.gd pops it in again on each)
var reveals := 0              # and came onto the minimap, nobody having found them first

var _vel := Vector3.ZERO
var _flying := false
var _fly_t := 0.0
var _hide_t := 0.0            # seconds before a dropped crown shows on the minimap; 0 once it does (and on its stand)
var _shown_t := 99.0          # seconds since it came onto the minimap (the flash)
var _block := {}              # fighter -> seconds before they can take it back
var _reign_t := 0.0
var _power_t := -1.0          # the new king's shield time left before the power comes; < 0 once it has
var kinged := 0               # (the checks) kings who got the power
var _anchor := Vector3.ZERO
var _still_t := 0.0
var _alarmed := {}
var _last_int := 0
var _chasers: Array = []
var _guards: Array = []
var _chase_t := 0.0
var _t := 0.0
var _stand: Node3D
var _hill: Node3D
var _hill_mat: ShaderMaterial
var _halo: MeshInstance3D     # the soft gold disc under a loose crown

const GOLD := Color("#ffc83a")

## once the floor spots and navigation are ready (collection_game.start)
func setup(g: Node) -> void:
	game = g
	for f in game.fighters:
		pts[f] = 0.0
	home = _find_home()
	_build_stand()
	hill_spots = _pick_hill_spots()
	_build_hill()
	_build_halo()
	visible = false

## (12 Dec) a new match in the same world (collection_game.reset_match): as setup left it, the crown and Hill away
func reset() -> void:
	on = false
	overtime = false
	on_time = false
	_warned = false
	holder = null
	crown_at = Vector3.INF
	loose = false
	_flying = false
	_vel = Vector3.ZERO
	_fly_t = 0.0
	_hide_t = 0.0
	_shown_t = 99.0
	pts.clear()
	for f in game.fighters:
		pts[f] = 0.0
		_power(f, false)
	_power_t = -1.0
	kinged = 0
	reign_best.clear()
	knocks.clear()
	_block.clear()
	_alarmed.clear()
	_chasers.clear()
	_guards.clear()
	hill_i = -1
	hill_next = -1
	hill_t = HILL_MOVE
	_reign_t = 0.0
	_still_t = 0.0
	_last_int = 0
	_chase_t = 0.0
	_t = 0.0
	takes = 0
	drops = 0
	homes = 0
	slips = 0
	hill_moves = 0
	moves = 0
	reveals = 0
	guarded_moves = 0
	_hill.visible = false
	_halo.visible = false
	visible = false

## the fight has started: the crown on its stand, the Hill out
func begin() -> void:
	on = true
	visible = true
	crown_at = _stand_top()
	if not hill_spots.is_empty():
		_move_hill(randi() % hill_spots.size(), false)
		_pick_next()

## where the Hill goes next is picked when it moves, a spot other than the one it's on, so Hard bots can be waiting
## there (plan §1; nothing shows it)
func _pick_next() -> void:
	var others: Array = []
	for i in hill_spots.size():
		if i != hill_i:
			others.append(i)
	hill_next = others.pick_random() if not others.is_empty() else -1

func next_hill_pos() -> Vector3:
	return hill_spots[hill_next] if hill_next >= 0 else Vector3.INF

## (bot_brain.gd) whether this bot is one of those waiting at the Hill's next spot for the king (Hard only)
func guarding(f: Node) -> bool:
	return _guards.has(f)

func points(f: Node) -> int:
	return int(floorf(float(pts.get(f, 0.0))))

## (the HUD's and pause's clock) seconds left; 0 in overtime
func time_left() -> float:
	return maxf(0.0, TIME - float(game.clock))

## where the crown is: on its king's head, or wherever it lies or floats
func crown_pos() -> Vector3:
	if holder != null and is_instance_valid(holder):
		return holder.global_position
	return crown_at

## (the minimap, the HUD's marker and banner, the bots) whether everyone is told where a crown nobody wears is: on its
## stand always; after a drop only once REVEAL has passed (Pete, 14 Dec)
func crown_shown() -> bool:
	return holder == null and crown_at != Vector3.INF and _hide_t <= 0.0

## seconds before a dropped crown shows (the HUD's banner counts them)
func hide_left() -> float:
	return maxf(0.0, _hide_t)

## seconds since it came onto the minimap (it flashes for the first FLASH)
func shown_for() -> float:
	return _shown_t

func hill_pos() -> Vector3:
	return hill_spots[hill_i] if hill_i >= 0 else Vector3.INF

func in_hill(f: Node) -> bool:
	if hill_i < 0:
		return false
	var d: Vector3 = f.global_position - hill_spots[hill_i]
	return Vector2(d.x, d.z).length() < HILL_R and d.y > -1.0 and d.y < HILL_UP

## (heartbeat.gd) the king's stage: 0 (silent), 8 from 80 points, 9 from 90, 10 from 95
func heart_stage() -> int:
	if holder == null or not on:
		return 0
	var p := points(holder)
	return 10 if p >= 95 else (9 if p >= ALARM_AT else (8 if p >= HEART_AT else 0))

## (bot_brain.gd) whether this bot is one of those going after the king right now (the nearest few, by difficulty)
func chasing(f: Node) -> bool:
	return _chasers.has(f)

# ---------------------------------------------------------------- every tick of the fight

func tick(dt: float) -> void:
	if not on:
		return
	_t += dt
	for k in _block.keys():
		_block[k] = float(_block[k]) - dt
		if float(_block[k]) <= 0.0:
			_block.erase(k)
	if holder != null:
		_tick_king(dt)
		if game.state != "fight":
			return   # (won at 100)
	else:
		if _hide_t > 0.0:
			_hide_t -= dt
			if _hide_t <= 0.0:
				_reveal()
		else:
			_shown_t += dt
		if _flying:
			_fly(dt)
		if crown_at != Vector3.INF and not _flying:
			_try_grab()
	hill_t -= dt
	if hill_t <= 0.0 and hill_spots.size() > 1:
		_move_hill(hill_next, true)
		_pick_next()
	_chase_t -= dt
	if _chase_t <= 0.0:
		_chase_t = 1.0
		_pick_chasers()
	_tick_looks(dt)
	_tick_clock()

## the 6-minute clock: the gong with a minute left; at 0:00 the most points wins, or a tie at the top goes to overtime
## (plan §1), which ends the moment one of them is ahead
func _tick_clock() -> void:
	var left := time_left()
	if not _warned and left <= LAST_MINUTE:
		_warned = true
		Sfx.gong(game, "minute", -6.0)
		game.center_msg.emit("1 MINUTE LEFT", "The most points at 0:00 wins", 2.2)   # (17 Dec: the feed only shows kills)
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
		if holder != null:
			_end_reign()
		game._win(top[0])
	elif not overtime:
		overtime = true
		Sfx.gong(game, "overtime", -4.0)
		game.center_msg.emit("OVERTIME", "A tie at %d · the next point wins" % best, 2.5)
		game.feed("Time's up: a tie at %d. Overtime" % best, false)

func _tick_king(dt: float) -> void:
	var f := holder
	if not is_instance_valid(f) or not f.alive:
		_knock(f, null, "")
		return
	if f.downed:
		return   # (on_down knocks it off; this is only the frame between)
	if _power_t >= 0.0:
		_power_t -= dt
		if _power_t < 0.0:
			_power(f, true)
			kinged += 1
			if f.is_player:
				game.feed("You're the king: double health, 1.25x speed", true)
	var hill := in_hill(f)
	pts[f] = float(pts.get(f, 0.0)) + dt * (2.0 if hill else 1.0)
	_reign_t += dt
	var now := points(f)
	if now != _last_int:
		if hill and f.is_player:
			Sfx.play_ui(game, "hill_tick", -12.0)   # heard only by the king (plan §1)
		if now >= ALARM_AT and _last_int < ALARM_AT and not _alarmed.has(f):
			_alarmed[f] = true
			game.star_alarm.emit("nine")   # the rooms' alarm lights flash
			Sfx.play_ui(game, game.ALARM_SOUND, -6.0)
			game.feed("%s %s %d: %d to go" % ["You" if f.is_player else f.display_name, "have" if f.is_player else "has", now, WIN - now], f.is_player)
		_last_int = now
	if now >= WIN:
		_end_reign()
		game._win(f)
		return
	# no hiding with it
	if hill or f.global_position.distance_to(_anchor) > SLIP_R:
		_anchor = f.global_position
		_still_t = 0.0
	else:
		_still_t += dt
		if _still_t >= SLIP:
			slips += 1
			_knock(f, null, "slip")

func _try_grab() -> void:
	for f in game.fighters:
		if not f.alive or f.downed or _block.has(f):
			continue
		var d: Vector3 = crown_at - f.global_position
		if Vector2(d.x, d.z).length() < GRAB_R and d.y > -1.0 and d.y < GRAB_UP:
			_take(f)
			return

func _take(f: Node) -> void:
	holder = f
	loose = false
	_flying = false
	_hide_t = 0.0
	crown_at = Vector3.INF
	_chase_t = 0.0   # (pick who goes after the new king straight away)
	_reign_t = 0.0
	_anchor = f.global_position
	_still_t = 0.0
	_last_int = points(f)
	f.set_marked(true)
	f.shield_gold = f.shield_t <= 0.0             # (18 Dec) the crown's bubble is gold (a spawn's, still up, stays blue)
	f.shield_t = maxf(f.shield_t, CROWN_SHIELD)   # (the protection bubble shows it: shield/shield.gd)
	_power_t = CROWN_SHIELD
	takes += 1
	# (8 Dec) the new crown_take is short, so it's mixed at +1.5 dB to land about 2.5 dB under the old one (Pete: "slightly quieter")
	Sfx.play(game, "crown_take", f.global_position + Vector3.UP * 1.6, 1.5, 1.0, 40.0)
	if f.is_player:
		game.feed("You took the crown", true)
		game.center_msg.emit("YOU HAVE THE CROWN", "Shielded 2 s, then double health and speed · only you can be hurt", 2.2)
	else:
		game.feed("%s took the crown" % f.display_name, false)

## the crown comes off f's head and flies (why: "" a down or a death, "slip" no hiding with it); where it lands it
## bursts and turns up somewhere else (_move), unseen on the minimap till REVEAL after this
func _knock(f: Node, src: Node, why: String) -> void:
	if holder != f:
		return
	_end_reign()
	holder = null
	_chase_t = 0.0
	_power_t = -1.0
	if is_instance_valid(f):
		f.set_marked(false)
		_power(f, false)
		_block[f] = BLOCK
	drops += 1
	var at: Vector3 = (f.global_position as Vector3) + Vector3.UP * 1.7 if is_instance_valid(f) else home
	var a := randf() * TAU
	if src is Node3D and is_instance_valid(src) and src != f:   # away from whoever landed it, mostly
		var away: Vector3 = at - (src as Node3D).global_position
		a = atan2(away.z, away.x) + randf_range(-0.9, 0.9)
	_vel = Vector3(cos(a), 0, sin(a)) * randf_range(1.6, 2.6) + Vector3.UP * 4.2
	crown_at = at
	_flying = true
	_fly_t = 0.0
	loose = true
	_hide_t = REVEAL
	Sfx.play(game, "crown_lost", at, -2.0, 1.0, 32.0)
	var who: String = "you" if f.is_player else String(f.display_name)
	if why == "slip":
		game.feed("The crown slipped off %s (keep moving)" % who, f.is_player)
	elif src != null and is_instance_valid(src) and src != f and "display_name" in src:
		knocks[src] = int(knocks.get(src, 0)) + 1
		game.feed("%s knocked the crown off %s" % ["You" if src.is_player else String(src.display_name), who], src.is_player or f.is_player)
	else:
		game.feed("%s lost the crown" % ("You" if f.is_player else String(f.display_name)), f.is_player)
	if f.is_player:
		game.center_msg.emit("CROWN LOST", "It turns up somewhere else · on the minimap in 10 s" if why != "slip" else "Keep moving or lose it", 2.2)

## the king's power on (double health, filled, and 1.25x speed) or off (back to 100 at most, normal speed)
func _power(f: Node, on_: bool) -> void:
	if not is_instance_valid(f):
		return
	f.hp_max = f.HP_MAX * (KING_HP if on_ else 1.0)
	f.speed_mul = KING_SPEED if on_ else 1.0
	if on_:
		f.hp = f.hp_max
	else:
		f.hp = minf(f.hp, f.hp_max)

func _end_reign() -> void:
	if holder != null:
		reign_best[holder] = maxf(float(reign_best.get(holder, 0.0)), _reign_t)
	_reign_t = 0.0

## a knocked crown's flight: an arc under gravity, glancing off walls; on the first floor it meets (or out of the
## grounds, or still in the air after FLY_MAX) it bursts and turns up somewhere else
func _fly(dt: float) -> void:
	_fly_t += dt
	_vel.y -= GRAVITY * dt
	var nxt := crown_at + _vel * dt
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(crown_at, nxt, 1))
	if not hit.is_empty():
		var n: Vector3 = hit.normal
		if n.y > 0.6:
			crown_at = (hit.position as Vector3)
			_move()
			return
		crown_at = (hit.position as Vector3) + n * 0.05
		_vel = _vel.bounce(n) * 0.4
	else:
		crown_at = nxt
	if _out(crown_at) or _fly_t > FLY_MAX:
		_move()

## (Pete, 14 Dec: "when someone drops the crown it should appear somewhere else at random, only flashing up on the
## mini map after 10 seconds") the dropped crown bursts into gold sparkles where it landed and waits at a floor spot
## picked at random somewhere else; it's there to be found and taken at once, but the minimap, the screen marker and
## the bots out of sight of it only learn where REVEAL after the drop
func _move() -> void:
	var from := crown_at
	_flying = false
	_vel = Vector3.ZERO
	if not _out(from):
		StarBurst.spawn(game, from + Vector3.UP * 0.3)
	var to := _pick_spot(from)
	if to == Vector3.INF:   # (a map with no floor spots: back on its stand, where everyone knows it is)
		_go_home()
		return
	crown_at = to
	loose = true
	moves += 1
	_chase_t = 0.0

## a floor spot for the dropped crown: one of the map's own (inside, the roofs, outside), one a bot can walk to, at
## least MOVE_GAP from where it was dropped and MOVE_CLEAR from anyone alive (else the one furthest from everyone)
func _pick_spot(from: Vector3) -> Vector3:
	var pool: Array[Vector3] = []
	pool.append_array(game.cand_in)
	pool.append_array(game.cand_roof)
	pool.append_array(game.cand_out)
	if pool.is_empty():
		return Vector3.INF
	var map := get_world_3d().navigation_map
	var best := Vector3.INF
	var best_clear := -1.0
	for t in 80:
		var p: Vector3 = pool[randi() % pool.size()]
		if Vector2(p.x - from.x, p.z - from.z).length() < MOVE_GAP:
			continue
		if NavigationServer3D.map_get_closest_point(map, p).distance_to(p) > 0.8:
			continue
		var clear := INF
		for f in game.fighters:
			if f.alive:
				clear = minf(clear, (f.global_position as Vector3).distance_to(p))
		if clear >= MOVE_CLEAR:
			return p
		if clear > best_clear:
			best_clear = clear
			best = p
	return best

## REVEAL after the drop and nobody has found it: it comes onto the minimap (flashing) and gets its screen marker
func _reveal() -> void:
	_hide_t = 0.0
	_shown_t = 0.0
	_chase_t = 0.0
	if holder != null or crown_at == Vector3.INF:
		return
	reveals += 1
	Sfx.play_ui(game, "crown_home", -6.0)
	game.feed("The crown is on the map", false)

func _out(p: Vector3) -> bool:
	if p.y < -6.0:
		return true
	var bd: Dictionary = game.level.layout.get("bounds", {})
	if bd.is_empty():
		return false
	return p.x < float(bd.x0) or p.x > float(bd.x1) or p.z < float(bd.z0) or p.z > float(bd.z1)

func _go_home() -> void:
	crown_at = _stand_top()
	loose = false
	_flying = false
	_hide_t = 0.0
	_shown_t = 0.0
	_chase_t = 0.0
	homes += 1
	Sfx.play(game, "crown_home", crown_at, -4.0, 1.0, 30.0)
	game.feed("The crown went home", false)

## on_down / on_died (collection_game.gd): a king going down or dying loses it
func on_down(f: Node, src: Node) -> void:
	if f == holder:
		_knock(f, src, "")

func on_died(f: Node, src: Node) -> void:
	if f == holder:
		_knock(f, src, "")

func _move_hill(i: int, say: bool) -> void:
	hill_i = i
	hill_t = HILL_MOVE
	var p := hill_spots[i]
	if say and not _guards.is_empty():   # (the checks) the Hill came to where Hard bots were waiting
		for g in _guards:
			if is_instance_valid(g) and g.alive and Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length() < HILL_R * 2.0:
				guarded_moves += 1
				break
	_hill.global_position = p
	# a column of light outdoors; indoors only as high as the ceiling
	var space := get_world_3d().direct_space_state
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.UP * 14.0, 1))
	var tall: float = clampf(((roof.position as Vector3).y - p.y - 0.1) if not roof.is_empty() else 12.0, 2.0, 12.0)
	var col := _hill.get_node("Column") as MeshInstance3D
	(col.mesh as CylinderMesh).height = tall
	col.position.y = tall * 0.5
	_hill_mat.set_shader_parameter("tall", tall)
	if say:
		hill_moves += 1
		Sfx.gong(game, "hill", -10.0)
		game.feed("The Hill has moved", false)

func _pick_chasers() -> void:
	# the same few go after a loose crown (or the one on its stand) as after a king: the nearest, not the whole house,
	# so whoever grabs it isn't standing in a crowd of everyone (the first bot matches: reigns of 3 s, 124 hand-overs in 400 s)
	_chasers.clear()
	var bots: Array = []
	for f in game.fighters:
		if f != holder and f.alive and (not f.is_player or f.get("autopilot")):
			bots.append(f)
	# Hard (plan §1: "they guard the Hill's next spot"): in the last GUARD_T before the Hill moves, the two nearest its
	# next spot go and wait for the king there, and stay picked till it moves (a guard that goes down or picks up the
	# crown is replaced); the rest chase
	if String(Settings.bots) == "hard" and hill_next >= 0 and hill_t < GUARD_T:
		_guards = _guards.filter(func(g): return bots.has(g))
		if _guards.size() < GUARDS:
			var nx: Vector3 = hill_spots[hill_next]
			var by_next := bots.filter(func(b): return not _guards.has(b))
			by_next.sort_custom(func(a, b): return a.global_position.distance_to(nx) < b.global_position.distance_to(nx))
			_guards.append_array(by_next.slice(0, GUARDS - _guards.size()))
		bots = bots.filter(func(b): return not _guards.has(b))
	else:
		_guards.clear()
	var kp: Vector3 = holder.global_position if holder != null else crown_at
	if kp == Vector3.INF or (holder == null and _flying):   # (a crown in the air is about to be somewhere else)
		return
	if holder == null and _hide_t > 0.0:   # (14 Dec) not on the minimap yet: only bots near enough to see it, and who can
		var space := get_world_3d().direct_space_state
		var see := kp + Vector3.UP * 0.5
		bots = bots.filter(func(b):
			var eye: Vector3 = (b.global_position as Vector3) + Vector3.UP * 1.5
			return eye.distance_to(see) < SPOT_R and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, see, 1)).is_empty())
	bots.sort_custom(func(a, b): return a.global_position.distance_to(kp) < b.global_position.distance_to(kp))
	_chasers = bots.slice(0, int(CHASE.get(String(Settings.bots), 5)))

# ---------------------------------------------------------------- where things go

## the crown's stand: the Mansion's grand hall (the floor spot nearest the middle of the house), else the map's own
## (its builder's crown_home: the Valley's Fort roof)
func _find_home() -> Vector3:
	var lv: Node3D = game.level
	if lv.site:
		return lv.site.crown_home(get_world_3d().direct_space_state)
	var best := Vector3.ZERO
	var best_d := INF
	for p in game.cand_in:
		if p.y > 1.0:
			continue
		var d := Vector2(p.x, p.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best

func _stand_top() -> Vector3:
	return home + Vector3.UP * (STAND_H + FLOAT)

## six open spots spread over the map (inside both floors, the roof, the lawns; on the Valley the open ground, the
## buildings and the rock tops) that a bot can walk to: furthest-point picks from a sample of the floor spots. On the
## Mansion one from each area first (Pete, 18 Dec, the review's M4): the furthest-point picks alone put the Hill on the
## lawns 49% of the time, the roof 32%, upstairs 15% and the ground floor 4%
func _pick_hill_spots() -> Array[Vector3]:
	var pool: Array[Vector3] = []
	pool.append_array(game.cand_in)
	pool.append_array(game.cand_roof)
	pool.append_array(game.cand_out)
	var roof_from: int = game.cand_in.size()
	var out_from: int = roof_from + game.cand_roof.size()
	var space := get_world_3d().direct_space_state
	var map := get_world_3d().navigation_map
	var ok: Array[Vector3] = []
	var area_of := {}   # spot -> "ground", "upstairs", "roof" or "lawn" (the Mansion's)
	for t in 600:
		if pool.is_empty():
			break
		var at_i := randi() % pool.size()
		var p: Vector3 = pool[at_i]
		if Vector2(p.x - home.x, p.z - home.z).length() < HILL_GAP and absf(p.y - home.y) < 4.0:
			continue
		if NavigationServer3D.map_get_closest_point(map, p).distance_to(p) > 0.8:
			continue
		var by_shop := false   # (8 Dec) the shops stand open for refills in this mode too: no Hill on one
		for sp in game.level.shop_spots:
			if Vector2(p.x - sp.pos.x, p.z - sp.pos.z).length() < HILL_R + 2.0 and absf(p.y - sp.pos.y) < 3.0:
				by_shop = true
		if by_shop:
			continue
		var eye := p + Vector3.UP * 1.0
		var shut := 0
		for i in 12:
			var a := TAU * i / 12.0
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3(cos(a), 0, sin(a)) * HILL_R, 1)).is_empty():
				shut += 1
		if shut <= 2:
			ok.append(p)
			area_of[p] = ("lawn" if at_i >= out_from else ("roof" if at_i >= roof_from else ("upstairs" if p.y > 4.5 else "ground")))
	var out: Array[Vector3] = []
	if ok.is_empty():
		return out
	if game.level.site == null:   # (the Mansion) one from each area, in a random order
		var areas := {}
		for p in ok:
			if not areas.has(area_of[p]):
				areas[area_of[p]] = []
			(areas[area_of[p]] as Array).append(p)
		var names: Array = areas.keys()
		names.shuffle()
		for a in names:
			var some: Array = areas[a]
			out.append(some[randi() % some.size()])
		hill_areas = names
	else:
		out.append(ok[randi() % ok.size()])
	while out.size() < HILL_SPOTS and out.size() < ok.size():
		var far := -1.0
		var pick := Vector3.INF
		for p in ok:
			var dmin := INF
			for q in out:
				dmin = minf(dmin, Vector2(p.x - q.x, p.z - q.z).length() + absf(p.y - q.y) * 3.0)
			if dmin > far:
				far = dmin
				pick = p
		if far < 6.0:
			break
		out.append(pick)
	return out

# ---------------------------------------------------------------- looks

func _gold(energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = GOLD
	m.metallic = 0.8
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color("#a8700a")
	m.emission_energy_multiplier = energy
	return m

## a dark stone plinth with gold rims, the crown floating over it (no collider: you run into the crown to take it)
func _build_stand() -> void:
	_stand = Node3D.new()
	_stand.name = "CrownStand"
	add_child(_stand)
	_stand.global_position = home
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.16, 0.15, 0.17)
	stone.roughness = 0.55
	var body := CylinderMesh.new()
	body.top_radius = 0.26
	body.bottom_radius = 0.34
	body.height = STAND_H - 0.1
	body.radial_segments = 24
	_add_mesh(_stand, body, stone, Vector3(0, 0.1 + (STAND_H - 0.1) * 0.5, 0))
	var foot := CylinderMesh.new()
	foot.top_radius = 0.46
	foot.bottom_radius = 0.5
	foot.height = 0.1
	foot.radial_segments = 28
	_add_mesh(_stand, foot, stone, Vector3(0, 0.05, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.36
	cap.bottom_radius = 0.34
	cap.height = 0.06
	cap.radial_segments = 28
	_add_mesh(_stand, cap, _gold(0.4), Vector3(0, STAND_H - 0.03, 0))
	for y in [0.1, STAND_H - 0.08]:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.33 if y > 0.5 else 0.42
		tm.outer_radius = tm.inner_radius + 0.035
		tm.rings = 32
		tm.ring_segments = 8
		_add_mesh(_stand, tm, _gold(0.5), Vector3(0, y, 0))

const HILL_LOOK := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.78, 0.23, 1.0);
uniform float tall = 12.0;
uniform float t = 0.0;
varying float h;
void vertex() { h = VERTEX.y; }
void fragment() {
	float k = clamp(0.5 - h / tall, 0.0, 1.0);   // 1 at the floor, 0 at the top
	float pulse = 0.85 + 0.15 * sin(t * 2.4);
	ALBEDO = col.rgb;
	ALPHA = 0.16 * k * k * pulse;
}"""

## the Hill: a glowing gold ring on the floor, a faint disc inside it and a soft column of light rising from it
func _build_hill() -> void:
	_hill = Node3D.new()
	_hill.name = "Hill"
	add_child(_hill)
	var ring := TorusMesh.new()
	ring.inner_radius = HILL_R - 0.09
	ring.outer_radius = HILL_R + 0.09
	ring.rings = 96
	ring.ring_segments = 8
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.0, 0.82, 0.3)
	var rmi := _add_mesh(_hill, ring, rm, Vector3(0, 0.06, 0))
	rmi.scale = Vector3(1, 0.35, 1)   # a flat band on the floor
	var disc := CylinderMesh.new()
	disc.top_radius = HILL_R
	disc.bottom_radius = HILL_R
	disc.height = 0.02
	disc.radial_segments = 64
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.8, 0.25, 0.1)
	_add_mesh(_hill, disc, dm, Vector3(0, 0.04, 0))
	var colm := CylinderMesh.new()
	colm.top_radius = HILL_R
	colm.bottom_radius = HILL_R
	colm.height = 12.0
	colm.radial_segments = 64
	colm.cap_top = false
	colm.cap_bottom = false
	_hill_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = HILL_LOOK
	_hill_mat.shader = sh
	var c := _add_mesh(_hill, colm, _hill_mat, Vector3(0, 6.0, 0))
	c.name = "Column"
	_hill.visible = false

## a soft gold disc under a loose crown (as under an open pickup), so it's seen lying on the floor
func _build_halo() -> void:
	var dm := CylinderMesh.new()
	dm.top_radius = 0.7
	dm.bottom_radius = 0.7
	dm.height = 0.02
	dm.radial_segments = 40
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.82, 0.3, 0.3)
	_halo = _add_mesh(self, dm, m, Vector3.ZERO)
	_halo.visible = false

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	parent.add_child(mi)
	return mi

func _tick_looks(_dt: float) -> void:
	_hill.visible = hill_i >= 0
	_hill_mat.set_shader_parameter("t", _t)
	_halo.visible = loose and not _flying and crown_at != Vector3.INF
	if _halo.visible:
		_halo.global_position = crown_at + Vector3.UP * 0.03
		(_halo.material_override as StandardMaterial3D).albedo_color.a = 0.22 + 0.1 * sin(_t * 4.0)
