extends Node3D
## Hide & Seek (Pete, 6 Dec; answers 8 Dec: 3 rounds of 3 minutes, all extras; docs/collection/plan_modes.md §2,
## DESIGN §13). The match node (collection_game.gd) makes one of these when the mode is "hide" and hands it the
## fight's ticks; stars, shops and every pickup but the speed boosts are off, and nobody takes damage (fighter.gd
## take_damage).
## - (Pete, 14 Dec: "there should be 2 teams ... all seek and all hide at the same time so the teams are clear"; 4 v 4,
##   his pick of the sizes) two teams of TEAM_N, made at the start and kept all match: one team seeks, the other hides,
##   and they swap each round, ROUNDS in all so each hides as often. Which team you're on seeks first as the start
##   screen's Start as row says.
## - Each round: the seeking team counts at the pen, the jail's door in the middle of the map (jail.gd), with a black
##   screen while the other team hides (30 s; 10 s when you're seeking, with the bots put straight in their spots), then
##   hunts them (2:00). A seeker's bat hit catches a hider: no damage, no downing.
## - (Pete, 14 Dec: "Your stun should recharge every minute in this mode") a free hider who's used their stun grenade
##   has it back STUN_BACK s later.
## - (Pete, 14 Dec: in place of caught hiders joining the hunt, which scored them for the other side) the caught go
##   to jail, a cage in the middle of the map. A free hider who punches the gold lock on its door JAIL_HITS times breaks
##   it: everyone inside walks out free, SAFE_T s out of reach. A hider bot sets off to do it once someone's been in
##   there RESCUE_WAIT and no seeker's guarding it (rescuer, _tick_jail); the clanging is heard (seekers come to look).
## - All hiders in jail at once: the seeking team wins the round. The clock runs out with anyone still free (3 of 4
##   found is not enough): the hiding team wins it. 6 s on the round's card, then the next round with the teams swapped,
##   the jail empty and everyone at fresh spots. Best of 3: the first team to 2 rounds wins the match (Pete, 15 Dec: "a
##   collective score so remove the pts completely and make it best out of 3 rounds"). No points.
## - The last REVEAL_T s of a hunt: everyone still free flashes on the minimap, for everyone (Pete, 15 Dec), and seeker
##   bots head for the nearest.
## - What happens (found, spotted, the lock, a jailbreak) pops up big on everyone's screen (game.hide_news, hud.gd) in
##   place of the kill feed (Pete, 15 Dec).
## - Kit: seekers a bat, which right click throws (bat_throw.gd: it lies glowing till its thrower walks over it); hiders
##   nothing in their hands and one stun grenade (a stunned seeker can't swing or throw). Everyone a pair of binoculars
##   (Pete, 13 Dec); a seeker's right click with them up tags the hider it sees through them: where they stood shows on
##   every seeker's minimap for 2 s (tag_look, tags).
## Phase 2 of the plan: the rules, rounds, HUD and the ring. Bots wander as hiders and chase what they see as seekers
## (bot_brain.gd _hide_goal); their hiding spots, and the extras (ball pit, taunt, squeak, the hider's heartbeat, the
## final-minute ping, trip alarms), come in phases 3 and 4.

const Sfx := preload("res://audio/sfx.gd")
const BatThrow := preload("res://game/modes/bat_throw.gd")
const Covers := preload("res://covers/covers.gd")
const Uniform := preload("res://game/modes/uniform.gd")
const Binoculars := preload("res://game/modes/binoculars.gd")
const Jail := preload("res://game/modes/jail.gd")
const Effects := preload("res://weapons/effects.gd")

const ROUNDS := 3              # (Pete, 15 Dec: "best out of 3 rounds"; was 4 for a day, 3 before)
const WIN_ROUNDS := 2          # the first team to this many rounds wins the match
const REVEAL_T := 20.0         # (Pete, 15 Dec) the hunt's last seconds: everyone still hiding flashes on the minimap
const TEAM_BLUE := Color(0.33, 0.66, 1.0)   # (Pete, 15 Dec: "all blue team members names should be blue") your team
const TEAM_RED := Color(1.0, 0.3, 0.26)     # the other
const TEAM_N := 4              # (Pete, 14 Dec: 4 v 4)
const STUN_BACK := 60.0        # a used stun grenade comes back this long after (Pete, 14 Dec)
const HIDE_T := 30.0           # the seekers count this long
# (Pete, 10 Dec: "Hide and seek games feel too long, I think when bots hide we can probably just do a 10 second
# countdown (and they're all hidden). Maybe 2mins a round?") With you seeking, every hider's a bot: they're put
# straight in their spots and you count 10 s. With you hiding, it stays 30 s to find a spot.
const QUICK_HIDE_T := 10.0
const SEEK_T := 120.0          # (was 180)
const CARD_T := 6.0            # the round's card, then the next round
const SIGHT := {"easy": 9.0, "normal": 15.0, "hard": 20.0}   # how far seeker bots see (plan §2)
const FLEE_R := 10.0           # a hider bot runs from a seeker it sees this close
const RED := Color(1.0, 0.16, 0.12)
# (Pete, 13 Dec: "Give Binoculars to both hiders and seekers. If seekers spot someone in through binoculars you can tag
# them (right click) which makes the spot you found them on the mini map for 2 seconds")
const TAG_SHOW := 2.0          # a tag shows on the seekers' minimaps this long
const TAG_FAR := 90.0          # the furthest a hider can be tagged
const TAG_AGAIN := 1.5         # the same hider can't be tagged again for this long
const COVER_LAYER := 1 << 6    # the covers' cloth hides you from a tag too (covers/sheet.gd, as bot_brain.gd _sees)
# (Pete, 14 Dec: "jailed in the pen until another hider comes and unlocks you, they must smash the lock on the pen 10
# times to release everyone")
const JAIL_HITS := Jail.HITS   # punches to break the lock
const SAFE_T := 3.0            # the freed can't be caught again for this long
# (Pete, 15 Dec: "Bots should try and break team mates free from jail less frequently, especially when opposing team are
# stood near it to avoid just standing by it and waiting for them to come") was 6 s, and one went straight after another
const RESCUE_WAIT := 20.0      # a hider bot sets off to break someone out once they've been in this long
const RESCUE_GIVE_UP := 30.0   # it gives up after this long
const RESCUE_REST := 25.0      # and no bot goes again for this long after one gave up or turned back
const GUARD_R := 14.0          # none sets off while a seeker stands this close to the jail; one on its way turns back
const LOCK_REACH := 1.9        # a punch reaches the lock from this close (flat), facing it
# (Pete, 15 Dec: "We need something to do while standing in jail, maybe everyone should get a bat to beat your team mates
# up, you can get downed after 4 hits but only for 2 seconds then get back up. Also you can hit the bars to make cling
# sounds to ask for people to come and find you quicker. You can also still use you recharging stuns & binoculars.")
const BONK_DOWN := 4           # bat hits in jail that down you
const BONK_DOWN_T := 2.0       # and for this long
const BONK_FORGET := 6.0       # the count starts again after this long without a hit (my call)
const BONK_REACH := 2.4        # a swing in jail reaches a team-mate this close (the bat's own 3.6 is most of the cage)
const BAR_REACH := 1.9         # and the bars this close (from the middle of the cage too)
const CALL_T := 8.0            # a clang on the bars calls for this long: the jail rings on the hiders' minimaps
const RESCUE_CALLED := 10.0    # and a hider bot sets off after this long in jail, not RESCUE_WAIT
const CALL_NEWS_GAP := 15.0    # "<NAME> IS BANGING ON THE BARS" at most this often

var game: Node
var on := false                # the fight has started
var phase := "wait"            # wait → hide → seek → card → hide (next round) … → done
var round_i := 0               # 1..ROUNDS
var phase_t := 0.0
var seekers: Array = []        # this round's seeking team
var first_seeker: Node = null  # one of them: you if you're seeking (the messages)
var teams: Array = [[], []]    # the two teams, kept all match; teams[0] seeks in odd rounds
var _stun_t := {}              # hider -> seconds since their stun grenade went
var stun_backs := 0            # (the checks) stun grenades come back
var pen := Vector3.ZERO        # where the counting seekers stand
var pen_yaw := 0.0
var round_win := ""            # "seekers" or "hiders": who took the round just ended
var wins := [0, 0]             # rounds won by each team (Pete, 15 Dec: the score)
var results: Array = []        # the team that won each round so far (the HUD's pips)
var hidden_t := {}             # fighter -> seconds hidden in hunts, all rounds (the tie-break)
var found := {}                # fighter -> hiders caught
var caught := {}               # fighter -> times caught
var _round_hidden := {}        # fighter -> seconds hidden in this round's hunt
var _rings := {}               # seeker -> its red ring
var spots := {}                # hider bot -> the spot it picked this round (bot_brain.gd: they spread out)
var bats: Node                 # the seekers' thrown bats (bat_throw.gd; Pete, 11 Dec)
var covers: Node               # the sheets and covers to hide in (covers/covers.gd; Pete, 11 Dec), made the first time
                               # the mode is on
var tags: Array = []           # [{at: where the hider stood, t: seconds left, who: the hider, by: the seeker}]
var jail: Node3D               # jail.gd (Pete, 14 Dec)
var jailed: Array = []         # hiders in it now
var _safe := {}                # fighter -> seconds left out of reach, just freed
var rescuer: Node = null       # the hider bot sent to break the lock (bot_brain.gd "rescue")
var _jail_t := 0.0             # how long someone's been in jail this time
var _rescue_from := 0.0        # _jail_t when the rescuer set off
var _last_rescuer: Node = null
var _rescue_rest := 0.0        # till a bot may set off for the lock again
var _revealed := false         # the last REVEAL_T s' news given this round
var _bonks := {}               # jailed fighter -> [bat hits taken, when the last was, who by] (Pete, 15 Dec)
var call_t := 0.0              # the jail's still calling (a clang on its bars) this long
var _call_news_at := -100.0
# (the checks)
var bonks := 0
var knockdowns := 0
var clangs := 0
var rescue_turns := 0          # a rescuer turned back, a seeker at the jail
var rescues_sent := 0
var lock_hits := 0
var jailbreaks := 0
var freed := 0
var tags_made := 0
var catches := 0
var rounds_done := 0
var sweeps := 0

## once the floor spots are ready (collection_game.start)
func setup(g: Node) -> void:
	game = g
	jail = Jail.new()
	jail.name = "Jail"
	add_child(jail)
	var at: Array = g.jail_at if not (g.jail_at as Array).is_empty() else Jail.spot(g)
	jail.build(at[0], float(at[1]))
	jail.set_on(false)
	_find_pen()
	bats = BatThrow.new()
	bats.name = "ThrownBats"
	bats.hs = self
	add_child(bats)
	Covers.Sheet.warm()   # (the covers' cloth material, now while the map loads rather than on the start screen)

## (collection_game._hide_on) the mode chosen or put away on the start screen: its covers out or hidden
func set_on(on_: bool) -> void:
	if on_ and covers == null:
		covers = Covers.new()
		covers.name = "Covers"
		add_child(covers)
		covers.build(self)
	if covers:
		covers.set_on(on_)
	jail.set_on(on_)

## (bot_brain.gd) where to hide in the covers
func cover_spots() -> Array:
	return covers.spots() if covers and covers.visible else []

## (12 Dec) a new match in the same world (collection_game.reset_match): no rounds yet, nobody seeking (main.gd hands
## everyone their bat back as it puts them at their spawns)
func reset() -> void:
	for f in _rings:
		if is_instance_valid(_rings[f]):
			(_rings[f] as Node).queue_free()
	_rings.clear()
	for f in seekers:
		if is_instance_valid(f):
			_kit(f, false)
	seekers.clear()
	for f in (game.fighters if game else []):
		_binos(f, false)
	tags.clear()
	tags_made = 0
	_clear_jail()
	lock_hits = 0
	jailbreaks = 0
	freed = 0
	bonks = 0
	knockdowns = 0
	clangs = 0
	on = false
	phase = "wait"
	round_i = 0
	phase_t = 0.0
	first_seeker = null
	round_win = ""
	wins = [0, 0]
	results.clear()
	rescue_turns = 0
	rescues_sent = 0
	hidden_t.clear()
	found.clear()
	caught.clear()
	_round_hidden.clear()
	teams = [[], []]
	_stun_t.clear()
	stun_backs = 0
	spots.clear()
	catches = 0
	rounds_done = 0
	sweeps = 0
	quick_hides = 0
	quick_placed = 0
	if bats:
		bats.clear()

## the fight has started: round 1
func begin() -> void:
	on = true
	for f in game.fighters:
		_binos(f, true)   # (everyone's, for the whole match: Pete, 13 Dec)
		hidden_t[f] = 0.0
		found[f] = 0
		caught[f] = 0
		if f.model:   # (everyone's uniform made now, so being caught doesn't stop the game for it)
			for i in (f.model.meshes as Array).size():
				var mi := f.model.meshes[i] as MeshInstance3D
				if mi and mi.skin:
					Uniform.shell_for(f.model, mi, i)
	make_teams()
	round_i = 0
	_next_round()

## the two teams (Pete, 14 Dec), the bots shared out at random; yours seeks first as the start screen's Start as row
## says (Settings.hide_role; an even chance on Random)
func make_teams() -> void:
	var p: Node = _player()
	var bots: Array = game.fighters.filter(func(f): return f != p)
	bots.shuffle()
	teams = [[], []]
	var role := String(Settings.hide_role)
	var yours: int = 0 if role == "seeker" else (1 if role == "hider" else randi() % 2)
	if p != null:
		teams[yours].append(p)
	var half: int = mini(TEAM_N, ceili(game.fighters.size() / 2.0))
	for b in bots:   # (shuffled: your teammates are any of them)
		teams[yours if (teams[yours] as Array).size() < half else 1 - yours].append(b)

## which team a fighter is on (0 or 1), -1 if none
func team_of(f: Node) -> int:
	return 0 if (teams[0] as Array).has(f) else (1 if (teams[1] as Array).has(f) else -1)

## (the HUD, bots) on the same team
func same_team(a: Node, b: Node) -> bool:
	return team_of(a) >= 0 and team_of(a) == team_of(b)

## (the HUD) seconds till a hider's used stun grenade is back; 0 when it's in hand or they're seeking. It comes back in
## jail too (Pete, 15 Dec: "You can also still use you recharging stuns"; it waited there till then)
func stun_wait(f: Node) -> float:
	if not _stun_t.has(f):
		return 0.0
	return maxf(0.0, STUN_BACK - float(_stun_t[f]))

## (the HUD, the minimap, the news) a fighter's team colour: blue for yours, red for the other (with no you, team 0 blue)
func team_col(f: Node) -> Color:
	var p: Node = _player()
	var mine: int = team_of(p) if p != null else 0
	return TEAM_BLUE if team_of(f) == mine else TEAM_RED

## the last REVEAL_T s of a hunt: everyone still free shows on the minimap (Pete, 15 Dec)
func revealing() -> bool:
	return on and phase == "seek" and phase_t <= REVEAL_T

## (the news) big on everyone's screen: parts are words and fighters (named in their team's colour), sub a smaller line
func news(parts: Array, sub := "") -> void:
	game.hide_news.emit(parts, sub)

func is_seeker(f: Node) -> bool:
	return seekers.has(f)

## the hiders still free (not in jail)
func hiders() -> Array:
	return game.fighters.filter(func(f): return not seekers.has(f) and not jailed.has(f))

func is_jailed(f: Node) -> bool:
	return jailed.has(f)

## whether `by` may catch `f` now: a seeker, in the hunt, on a free hider not just let out
func catchable(by: Node, f: Node) -> bool:
	return on and phase == "seek" and seekers.has(by) and not seekers.has(f) and f != by and not jailed.has(f) \
		and float(_safe.get(f, 0.0)) <= 0.0

## (fighter.gd) whether this fighter is held still: a seeker counting, anyone while the round's card is up
func holds(f: Node) -> bool:
	return on and ((phase == "hide" and seekers.has(f)) or phase == "card" or phase == "done")

## (fighter.gd) a bot in jail stands where it was put, but turns, swings and throws (you can walk about in there)
func penned(f: Node) -> bool:
	return on and jailed.has(f) and (not f.is_player or f.autopilot)

## (fighter.gd) hiders have nothing to swing but a punch at the jail's lock, nor does a seeker whose bat is out (thrown,
## bat_throw.gd), nor one with their binoculars in hand (a weapon of their own since 14 Dec: fighter.gd can_attack). In
## jail everyone has a bat (Pete, 15 Dec): for their team-mates and the bars.
func can_swing(f: Node) -> bool:
	if jailed.has(f):
		return phase == "seek" and f.has_bat and f.slot != "binos"
	if not seekers.has(f):
		return at_lock(f) and f.slot != "binos"
	return phase == "seek" and f.has_bat and f.slot != "binos"

## a free hider at the jail's door, facing its lock, with someone inside to free (Pete, 14 Dec)
func at_lock(f: Node) -> bool:
	if not on or phase != "seek" or jailed.is_empty() or seekers.has(f) or jailed.has(f) or not jail.locked():
		return false
	var lp: Vector3 = jail.lock_pos()
	var flat := Vector2(lp.x - f.global_position.x, lp.z - f.global_position.z)
	if flat.length() > LOCK_REACH or absf(lp.y - Jail.LOCK_Y - f.global_position.y) > 1.2:
		return false
	if jail.to_local(f.global_position).z < Jail.W * 0.5:
		return false   # (round the front, outside)
	return flat.length() < 0.5 or Vector2(sin(f.yaw), cos(f.yaw)).dot(flat.normalized()) > 0.5

## (fighter.gd _melee) a hider's punch: on the lock, a hit; the tenth breaks it and everyone inside walks free
func lock_hit(f: Node) -> void:
	if not at_lock(f):
		return
	lock_hits += 1
	game.make_noise(jail.lock_pos(), 30.0, f)   # (the clanging: seekers come to look, bot_brain.gd _on_noise)
	var p: Node = _player()
	if jail.hit():
		_jailbreak(f)
	elif jail.hits == 1:
		news([f, "IS SMASHING THE JAIL'S LOCK"], "%d hits frees everyone inside" % JAIL_HITS)
		if p != null and seekers.has(p) and f != p:
			Sfx.play_ui(game, "bing", -8.0, 0.8)

## (fighter.gd _melee) a swing in jail (Pete, 15 Dec): the nearest team-mate in jail in front and in reach takes it,
## else the bars ring if they're in reach. Nobody outside the bars is touched.
func jail_swing(f: Node, arc: float) -> void:
	var mates: Array = jailed.filter(func(g): return g != f and is_instance_valid(g) and g.alive and not g.downed)
	mates.sort_custom(func(a, b): return a.global_position.distance_squared_to(f.global_position) < b.global_position.distance_squared_to(f.global_position))
	for g in mates:
		var d: Vector3 = g.global_position - f.global_position
		if Vector2(d.x, d.z).length() > BONK_REACH or absf(d.y) > 1.5:
			continue
		if absf(wrapf(atan2(d.x, d.z) - f.yaw, -PI, PI)) > arc:
			continue
		bonk(f, g)
		return
	var at: Vector3 = jail.bar_hit(f.global_position + Vector3.UP * 1.2, f.forward(), BAR_REACH)
	if at != Vector3.INF:
		clang(f, at)

## a bat hit on a team-mate in jail: no harm, a spray and a shove; the BONK_DOWN-th in a row downs them BONK_DOWN_T s
func bonk(by: Node, g: Node) -> void:
	var now := float(Time.get_ticks_msec()) / 1000.0
	var was: Array = _bonks.get(g, [0, -100.0, null])
	var n: int = (int(was[0]) if now - float(was[1]) < BONK_FORGET else 0) + 1
	_bonks[g] = [n, now, by]
	bonks += 1
	var d: Vector3 = g.global_position - by.global_position
	var hd: Vector3 = Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.01 else by.forward()
	g.velocity += hd * 3.5
	Effects.hit_spray(game, g.global_position + Vector3.UP * 1.4, hd)
	Sfx.play(game, "swordhit", g.global_position + Vector3.UP, -2.0, randf_range(1.05, 1.2), 22.0, 0.06)
	if g.model:
		g.model.hurt(false)
	if g.is_player:
		g.shake(0.35)
	if n >= BONK_DOWN:
		_bonks.erase(g)
		knockdowns += 1
		g.knock_down(by, BONK_DOWN_T)
	by.dealt_hit.emit(g, n, false, n >= BONK_DOWN)   # (your hit marker; the number over them counts to 4)

## who last hit a jailed fighter with the bat, if it was in the last `secs` (a bot hits back: bot_brain.gd)
func bonked_by(g: Node, secs := 3.0) -> Node:
	var was: Array = _bonks.get(g, [0, -100.0, null])
	if float(Time.get_ticks_msec()) / 1000.0 - float(was[1]) > secs or not is_instance_valid(was[2]) or not jailed.has(was[2]):
		return null
	return was[2]

## a bat on the bars: the clang carries across the map (jail.gd clang), and the jail calls the caught's team for
## CALL_T: it rings on their minimaps, hider bots come sooner (_tick_jail), and a free hider you is told who's calling
func clang(f: Node, at: Vector3) -> void:
	clangs += 1
	jail.clang(at)
	call_t = CALL_T
	var p: Node = _player()
	var now := float(Time.get_ticks_msec()) / 1000.0
	if p != null and p != f and not seekers.has(p) and not jailed.has(p) and now - _call_news_at > CALL_NEWS_GAP:
		_call_news_at = now
		news([f, "IS BANGING ON THE BARS"], "Come and smash the jail's lock")

## the jail's calling: someone's banged on its bars in the last CALL_T s
func calling() -> bool:
	return call_t > 0.0 and not jailed.is_empty()

## the lock broken: everyone in jail out of its door, a moment out of reach
func _jailbreak(by: Node) -> void:
	var out: Array = jailed.duplicate()
	jailed.clear()
	jailbreaks += 1
	freed += out.size()
	rescuer = null
	_jail_t = 0.0
	_bonks.clear()
	call_t = 0.0
	for i in out.size():
		var g: Node = out[i]
		_unjail_kit(g)
		_put(g, jail.out_spot(i), jail.rotation.y)
		g.velocity = jail.fwd() * 4.0
		_safe[g] = SAFE_T
		spots.erase(g)
	game.feed("%s broke the jail · %d free" % ["You" if by.is_player else String(by.display_name), out.size()], by.is_player or out.has(_player()), true)
	news([by, "BROKE THE JAIL OPEN"], "%d hider%s free again" % [out.size(), "" if out.size() == 1 else "s"])
	Sfx.play_ui(game, "gong", -8.0, 1.2)
	var p: Node = _player()
	if p != null and out.has(p):
		game.center_msg.emit("FREE!", "%d s head start, run!" % roundi(SAFE_T), 2.0)

## a caught hider into the jail, at the next place inside, facing out
func _jail(f: Node) -> void:
	var from: Vector3 = f.global_position
	jailed.append(f)
	f.set_lying(false, true)
	if f.slot == "binos":
		f.slot = "melee"
	f.has_bat = true   # (Pete, 15 Dec: a bat in jail, for your team-mates and the bars)
	f._refresh_weapon_models()
	_put(f, jail.slot(jailed.size() - 1), jail.rotation.y)
	Effects.dust_puff(game, from + Vector3.UP * 0.8, 0.9)
	Effects.dust_puff(game, f.global_position + Vector3.UP * 0.8, 0.7)
	spots.erase(f)

## out of jail: on their feet, the jail's bat taken back (hiders carry nothing)
func _unjail_kit(g: Node) -> void:
	if not is_instance_valid(g):
		return
	if g.downed and g.alive:
		g._get_up()
	if not seekers.has(g):
		g.has_bat = false
		g.slot = "melee"
		g._refresh_weapon_models()

## the jail emptied and shut (a new round, a new match, the end)
func _clear_jail() -> void:
	for g in jailed:
		_unjail_kit(g)
	jailed.clear()
	_bonks.clear()
	call_t = 0.0
	_safe.clear()
	rescuer = null
	_last_rescuer = null
	_jail_t = 0.0
	_rescue_rest = 0.0
	if jail:
		jail.reset()

## (each tick of the hunt) a hider bot sets off to break the lock once someone's been in RESCUE_WAIT and no seeker
## stands within GUARD_R of the jail: the free one nearest it. It turns back if a seeker turns up there before it does,
## or gives up after RESCUE_GIVE_UP; then none goes for RESCUE_REST (Pete, 15 Dec). The jailed stay in.
func _tick_jail(dt: float) -> void:
	_rescue_rest = maxf(0.0, _rescue_rest - dt)
	call_t = maxf(0.0, call_t - dt)
	for f in _safe.keys():
		_safe[f] = float(_safe[f]) - dt
		if float(_safe[f]) <= 0.0:
			_safe.erase(f)
	for i in jailed.size():   # (nobody slips out: a bump, a lift, a reset)
		var g: Node = jailed[i]
		if is_instance_valid(g) and not jail.inside(g.global_position):
			_put(g, jail.slot(i), jail.rotation.y)
	if phase != "seek" or jailed.is_empty():
		_jail_t = 0.0
		rescuer = null
		return
	_jail_t += dt
	var guarded := jail_guarded()
	if rescuer != null:
		var gone: bool = not is_instance_valid(rescuer) or not hiders().has(rescuer)
		var near_lock: bool = not gone and rescuer.global_position.distance_to(jail.global_position) < 5.0
		if gone or _jail_t - _rescue_from > RESCUE_GIVE_UP or (guarded and not near_lock):
			if guarded and not gone:
				rescue_turns += 1
			_last_rescuer = rescuer
			rescuer = null
			_rescue_rest = RESCUE_REST
	if rescuer == null and _jail_t > rescue_wait() and _rescue_rest <= 0.0 and not guarded:
		var best: Node = null
		var best_d := INF
		for h in hiders():
			if h.is_player or h == _last_rescuer or not h.alive:
				continue
			var d: float = h.global_position.distance_to(jail.global_position)
			if d < best_d:
				best_d = d
				best = h
		if best == null and _last_rescuer != null and hiders().has(_last_rescuer):
			best = _last_rescuer
		rescuer = best
		_rescue_from = _jail_t
		if best != null:
			rescues_sent += 1

## how long someone's in jail before a hider bot sets off for the lock: sooner while it's calling (a clang on its bars)
func rescue_wait() -> float:
	return RESCUE_CALLED if calling() else RESCUE_WAIT

## a seeker standing guard: within GUARD_R of the jail
func jail_guarded() -> bool:
	for s in seekers:
		if is_instance_valid(s) and s.alive and Vector2(s.global_position.x - jail.global_position.x, s.global_position.z - jail.global_position.z).length() < GUARD_R:
			return true
	return false

## (fighter.gd right click, bot_brain.gd) a seeker throws their bat (Pete, 11 Dec), along dir or their aim
func throw_bat(f: Node, dir := Vector3.ZERO) -> bool:
	return bats != null and f.slot != "binos" and bats.throw(f, dir)

## (fighter.gd) left click with the binoculars in hand: up at a seeker's eyes in the hunt, it tags (Pete, 13 Dec); a
## click on nobody is a soft click
func binos_fire(f: Node) -> void:
	if not seekers.has(f) or phase != "seek" or not f.binos.up():
		return
	if tag_look(f) == null and f.is_player:
		Sfx.play_ui(f, "ui_back", -10.0)   # (nobody there)

## (left click, or bot_brain.gd) a seeker with its binoculars up tags the hider it sees through them nearest the middle
## of the view: some of them in the lenses (yours as the HUD draws them; a bot's straight ahead, binoculars.gd CONE), in
## clear sight (no wall or cover's cloth between), within TAG_FAR (a bot's own reach, bot_brain.gd). Returns who, or null.
func tag_look(by: Node, far := TAG_FAR) -> Node:
	if not on or phase != "seek" or not seekers.has(by) or not is_instance_valid(by.binos) or not by.binos.up():
		return null
	var eye: Vector3 = by.eye_pos()
	var aim: Vector3 = by.aim_forward()
	var cam: Camera3D = by.cam if by.is_player else null
	var best: Node = null
	var best_a := INF
	for h in hiders():
		if not h.alive:
			continue
		var low := 0.2 if h.lying else 0.5
		for y in ([0.2, 0.35] if h.lying else ([low, 1.0] if h.crouching else [low, 1.0, 1.5])):
			var pt: Vector3 = h.global_position + Vector3.UP * float(y)
			var a := aim.angle_to(pt - eye)
			if a >= best_a or eye.distance_to(pt) > far or not _in_lens(by, cam, pt, a):
				continue
			var q := PhysicsRayQueryParameters3D.create(eye, pt, 1 | COVER_LAYER)
			if by.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best_a = a
				best = h
	if best != null:
		tag(by, best)
	return best

func _in_lens(by: Node, cam: Camera3D, pt: Vector3, a: float) -> bool:
	if cam == null:
		return a <= acos(by.binos.CONE)
	if cam.is_position_behind(pt):
		return false
	var sz: Vector2 = by.get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(pt)
	var r := minf(sz.x, sz.y) * 0.36   # (hud.gd _draw_binos: two round lenses side by side)
	var c := sz * 0.5
	return sp.distance_to(c - Vector2(r * 0.72, 0)) < r or sp.distance_to(c + Vector2(r * 0.72, 0)) < r

## a hider tagged: where they stand now shows on every seeker's minimap for TAG_SHOW (ui/minimap.gd), and seeker bots
## head there (bot_brain.gd _tag_spot); the tagger hears it and a tagged you is told
func tag(by: Node, h: Node) -> void:
	for t in tags:
		if t.who == h and float(t.t) > TAG_SHOW - TAG_AGAIN:
			return
	tags.append({"at": h.global_position, "t": TAG_SHOW, "who": h, "by": by})
	tags_made += 1
	var p: Node = _player()
	news([by, "SPOTTED", h], "Move!" if h == p else "On the seekers' map for %d s" % roundi(TAG_SHOW))
	if by.is_player:
		Sfx.play_ui(game, "bing", -6.0, 1.3)
	elif p != null and seekers.has(p):
		Sfx.play_ui(game, "bing", -14.0, 1.5)   # (a bot's tag: look at the map)

## (the HUD) the clock: the hiding time, then the hunt's, counting down
func time_left() -> float:
	return maxf(0.0, phase_t) if phase in ["hide", "seek"] else 0.0

func clock_text() -> String:
	var secs := ceili(time_left())
	return "%d:%02d" % [secs / 60, secs % 60]

## (the HUD) seconds left for a counting seeker; -1 when not counting
func counting(f: Node) -> float:
	return phase_t if phase == "hide" and seekers.has(f) else -1.0

# ---------------------------------------------------------------- every tick of the fight

func tick(dt: float) -> void:
	if not on:
		return
	phase_t -= dt
	match phase:
		"hide":
			for s in seekers:   # (they don't drift off the pen while counting)
				if s.global_position.distance_to(pen) > 3.0 and s.is_on_floor():
					_put(s, _pen_spot(seekers.find(s)), pen_yaw)
			if phase_t <= 0.0:
				_start_hunt()
		"seek":
			for f in hiders():
				_round_hidden[f] = float(_round_hidden.get(f, 0.0)) + dt
				hidden_t[f] = float(hidden_t.get(f, 0.0)) + dt
			if revealing() and not _revealed and not hiders().is_empty():
				_revealed = true
				news(["%d SECONDS LEFT" % roundi(REVEAL_T)], "Everyone still hiding shows on the map")
				Sfx.play_ui(game, "bing", -6.0, 0.7)
			if hiders().is_empty():
				_end_round("seekers")
			elif phase_t <= 0.0:
				_end_round("hiders")
		"card":
			if phase_t <= 0.0:
				if decided():
					_finish()
				else:
					_next_round()
	if phase in ["hide", "seek"]:
		_tick_stuns(dt)
	if bats:
		bats.tick(dt)
	jail.tick(dt)
	_tick_jail(dt)
	for t in tags:
		t.t = float(t.t) - dt
	tags = tags.filter(func(t): return float(t.t) > 0.0)
	_tick_rings()

## a hider's used stun grenade back STUN_BACK s later (Pete, 14 Dec); in jail too since 15 Dec (it stopped there)
func _tick_stuns(dt: float) -> void:
	for f in game.fighters.filter(func(g): return not seekers.has(g)):
		if int(f.stuns) >= 1:
			_stun_t.erase(f)
			continue
		var t: float = float(_stun_t.get(f, 0.0)) + dt
		if t < STUN_BACK:
			_stun_t[f] = t
			continue
		_stun_t.erase(f)
		f.stuns = 1
		stun_backs += 1
		if f.is_player:
			game.center_msg.emit("STUN READY", "%s to throw it" % _key("use_stun"), 1.2)
			Sfx.play_ui(game, "pick_item", -6.0)

func _next_round() -> void:
	round_i += 1
	_revealed = false
	_stun_t.clear()
	_round_hidden.clear()
	spots.clear()
	tags.clear()
	if bats:
		bats.clear()
	_clear_jail()   # (everyone out for the new round, at fresh spots: _place_all)
	for f in seekers.duplicate():
		_set_seeker(f, false)
	var team: Array = (teams[(round_i - 1) % 2] as Array).filter(func(f): return is_instance_valid(f))   # (the teams swap)
	for f in team:
		_set_seeker(f, true)
	var p0: Node = _player()
	first_seeker = p0 if team.has(p0) else (team[0] if not team.is_empty() else null)
	_place_all()
	for f in game.fighters:
		f.has_bat = seekers.has(f)        # hiders carry nothing
		f.stuns = 0 if seekers.has(f) else 1   # but one stun grenade (plan §2)
		f.mines = 0
		f.gun_id = ""
		f.ammo = 0
		f.empty_gun = []
		f.slot = "melee"
		f.boost_t = 0.0
		f.daze_t = 0.0
		f.hp = f.HP_MAX
		f._refresh_weapon_models()
	phase = "hide"
	start_count()
	var p: Node = _player()
	var you_seek: bool = p != null and seekers.has(p)
	var mates: Array = []   # (your team, named, so it's clear who's with you)
	for f in (teams[team_of(p)] if p != null and team_of(p) >= 0 else []):
		if f != p:
			mates.append(String(f.display_name))
	var w_mates := (" with " + ", ".join(mates)) if not mates.is_empty() else ""
	game.center_msg.emit("ROUND %d · YOUR TEAM %s" % [round_i, "SEEKS" if you_seek else "HIDES"], ("Count to %d%s" % [roundi(phase_t), w_mates]) if you_seek else ("Hide%s! Hold %s to lie flat" % [w_mates, _key("crouch")]), 2.8)
	Sfx.play_ui(game, "gong", -8.0)

## the count: 10 s with you seeking, the bot hiders put straight in the spots they'd have run to (bot_brain.gd
## hide_spot_now); else 30 s for you to find one
var quick_hides := 0   # (the checks) rounds counted the short way
var quick_placed := 0  # (the checks) bots put straight in their spots
func start_count() -> void:
	var p: Node = _player()
	if p == null or not seekers.has(p):
		phase_t = HIDE_T
		return
	phase_t = QUICK_HIDE_T
	quick_hides += 1
	for f in hiders():
		for c in f.get_children():
			if c.has_method("hide_spot_now"):
				var s: Vector3 = c.hide_spot_now(self)
				if s != Vector3.INF:
					_put(f, s + Vector3.UP * 0.05, randf() * TAU)
					quick_placed += 1
				break

func _start_hunt() -> void:
	phase = "seek"
	phase_t = SEEK_T
	Sfx.play_ui(game, "count_go", -6.0)
	var p: Node = _player()
	if p != null and seekers.has(p):
		game.center_msg.emit("READY OR NOT", "Find all %d · a hit with the bat jails them · guard the jail" % hiders().size(), 2.2)
	else:
		# (the HUD shouts HERE THEY COME!! over the whole screen first: hud.gd _tick_shout, Pete, 14 Dec; this line after)
		game.center_msg.emit("", "Stay hidden · smash the jail's lock to free your team", 4.2)

## a seeker's bat hit on a hider (fighter.gd _melee, bat_throw.gd): caught, and off to jail (Pete, 14 Dec)
func catch(f: Node, by: Node) -> void:
	if not catchable(by, f):
		return
	catches += 1
	found[by] = int(found.get(by, 0)) + 1
	caught[f] = int(caught.get(f, 0)) + 1
	var secs: int = int(float(_round_hidden.get(f, 0.0)))
	Sfx.play(game, "swordhit", f.global_position + Vector3.UP, -4.0, 1.3, 18.0)
	Sfx.play(game, "bing", f.global_position + Vector3.UP, -6.0, 1.2, 18.0)
	_jail(f)
	# the feed's line (the checks, the log; the HUD shows the news in its place in this mode, Pete, 15 Dec)
	game.feed("%s found %s (hidden %d:%02d)" % [String(by.display_name), "you" if f.is_player else String(f.display_name), secs / 60, secs % 60], by.is_player or f.is_player, true)
	var left := hiders().size()
	news([by, "FOUND", f], ("Off to jail · %d still hiding" % left) if left > 0 else "Off to jail · that's everyone")
	if f.is_player:
		f.flash_a = maxf(float(f.flash_a), 0.6)
		game.center_msg.emit("", "In jail till a hider smashes the lock", 2.6)

## the round over: the seeking team's if everyone's in jail, else the hiding team's (Pete, 15 Dec: "if 4 players each,
## only 3 were found then hiders win"); the round's card says who and the score
func _end_round(who: String) -> void:
	round_win = who
	rounds_done += 1
	var seek_t: int = team_of(seekers[0]) if not seekers.is_empty() else -1
	var won_t: int = seek_t if who == "seekers" else (1 - seek_t if seek_t >= 0 else -1)
	if won_t >= 0:
		wins[won_t] = int(wins[won_t]) + 1
	results.append(won_t)
	if who == "seekers":
		sweeps += 1
	phase = "card"
	phase_t = CARD_T
	Sfx.play_ui(game, "gong", -6.0)
	var left: Array = hiders()
	var sub := ""
	if who == "seekers":
		sub = "Every hider found"
	else:
		var names: Array = left.map(func(f): return String(f.display_name))
		sub = "%d of %d found · still hidden: %s" % [(teams[1 - seek_t] as Array).size() - left.size() if seek_t >= 0 else 0, (teams[1 - seek_t] as Array).size() if seek_t >= 0 else 0, ", ".join(names)]
	var more := "  ·  that's the match" if decided() else "  ·  teams swap"
	var p: Node = _player()
	var title := "SEEKERS WIN THE ROUND" if who == "seekers" else "HIDERS WIN THE ROUND"
	if p != null and won_t >= 0 and team_of(p) >= 0:
		title = ("YOUR TEAM" if won_t == team_of(p) else "THEIR TEAM") + " WINS THE ROUND"
	game.center_msg.emit(title, sub + more + ("\n" + score_line() if score_line() != "" else ""), CARD_T - 0.4)

## the match is settled: a team has WIN_ROUNDS, or ROUNDS are played
func decided() -> bool:
	return int(wins[0]) >= WIN_ROUNDS or int(wins[1]) >= WIN_ROUNDS or round_i >= ROUNDS

func _finish() -> void:
	phase = "done"
	if bats:
		bats.clear()
	for f in seekers.duplicate():
		_set_seeker(f, false)
	for f in game.fighters:
		_binos(f, false)
	tags.clear()
	_clear_jail()
	game._win(best())

## the winner's place on the podium: the winning team's best (rank: most found, then longest hidden); with no teams
## yet, the best of all
func best() -> Node:
	var t := winning_team()
	var l: Array = (teams[t] as Array).filter(func(f): return is_instance_valid(f)) if t >= 0 else []
	if l.is_empty():
		l = game.fighters.duplicate()
	l.sort_custom(rank)
	return l[0]

## (the standings, the podium) a before b: the winning team (the one ahead) first, then most found, then longest hidden
func rank(a: Node, b: Node) -> bool:
	var w := winning_team()
	var ta: bool = team_of(a) == w
	var tb: bool = team_of(b) == w
	if ta != tb:
		return ta
	var fa := int(found.get(a, 0))
	var fb := int(found.get(b, 0))
	if fa != fb:
		return fa > fb
	return float(hidden_t.get(a, 0.0)) > float(hidden_t.get(b, 0.0))

## the rounds a team has won
func team_wins(t: int) -> int:
	return int(wins[t]) if t >= 0 and t < 2 else 0

func _team_hidden(t: int) -> float:
	var s := 0.0
	for f in (teams[t] as Array):
		s += float(hidden_t.get(f, 0.0))
	return s

## (Pete, 15 Dec) the team with more rounds won wins the match (best of 3); level, the team hidden longest in all; -1
## with no teams
func winning_team() -> int:
	if (teams[0] as Array).is_empty() and (teams[1] as Array).is_empty():
		return -1
	if int(wins[0]) != int(wins[1]):
		return 0 if int(wins[0]) > int(wins[1]) else 1
	return 0 if _team_hidden(0) >= _team_hidden(1) else 1

## whether f's team won (the end of the match)
func won_by(f: Node) -> bool:
	return f != null and team_of(f) >= 0 and team_of(f) == winning_team()

## "Rounds: your team 1 · theirs 0", for you (the round cards); "" with no teams
func score_line() -> String:
	var p: Node = _player()
	var t: int = team_of(p) if p != null else -1
	if t < 0:
		return ""
	return "Rounds: your team %d · theirs %d" % [team_wins(t), team_wins(1 - t)]

# ---------------------------------------------------------------- roles and places

func _set_seeker(f: Node, on_: bool) -> void:
	if on_ and not seekers.has(f):
		seekers.append(f)
		f.has_bat = true
		_rings[f] = _make_ring(f)
		_kit(f, true)
	elif not on_ and seekers.has(f):
		seekers.erase(f)
		f.has_bat = false   # (hiders carry nothing)
		if _rings.has(f) and is_instance_valid(_rings[f]):
			(_rings[f] as Node).queue_free()
		_rings.erase(f)
		_kit(f, false)
	f._refresh_weapon_models()

## (Pete, 12 Dec: "make it so the seekers in the hide and seek mode have a red uniform") the red uniform over their
## clothes (uniform.gd)
func _kit(f: Node, on_: bool) -> void:
	Uniform.dress(f.model, on_)
	f._shown_weapon = ""   # (your first-person sleeves go red with the uniform, and back)

## the binoculars round their neck (binoculars.gd): seekers' first (Pete, 12 Dec), everyone's for the match since 13 Dec
func _binos(f: Node, on_: bool) -> void:
	if on_ == is_instance_valid(f.binos):
		return
	if is_instance_valid(f.binos):
		f.binos.queue_free()
	f.binos = null
	if f.slot == "binos":   # (in hand as they're taken back: the bat again)
		f.slot = "melee"
		f._refresh_weapon_models()
	if on_:
		var b := Binoculars.new()
		b.setup(f)
		f.add_child(b)
		f.binos = b

## the seekers' mark (plan §2): a small glowing red ring over the head, seen only in sight (no through-walls look)
func _make_ring(f: Node) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.19
	t.outer_radius = 0.24
	t.rings = 28
	t.ring_segments = 10
	m.mesh = t
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = RED
	mat.emission_enabled = true
	mat.emission = RED
	mat.emission_energy_multiplier = 2.0
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(0, 2.25, 0)
	f.add_child(m)
	return m

func _tick_rings() -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	for f in _rings:
		var r: Node3D = _rings[f]
		if not is_instance_valid(r):
			continue
		r.visible = not (f.is_player and (f.first_person() or f.binos_k() > 0.5))   # (your own would sit over your eyes)
		r.position.y = (0.95 if f.lying else (1.75 if f.crouching else 2.25)) + sin(t * 3.0) * 0.03
		r.rotation.y = t * 1.5

## everyone back at fresh spots: the seeker at the pen, the hiders at spawns spread round the map, away from the pen
func _place_all() -> void:
	var spots: Array = []
	for s in game.level.spawns:
		var p := Vector3(float(s.x), float(s.y) + 0.05, float(s.z))
		if p.distance_to(pen) > 8.0:
			spots.append([p, float(s.get("yaw", 0.0))])
	spots.shuffle()
	var i := 0
	for f in game.fighters:
		if seekers.has(f):
			_put(f, _pen_spot(seekers.find(f)), pen_yaw)
			continue
		if spots.is_empty():
			game.reset_position(f)
			continue
		var s: Array = spots[i % spots.size()]
		i += 1
		_put(f, s[0], s[1])

func _put(f: Node, p: Vector3, yaw: float) -> void:
	var zips: Node = game.get_parent().get_node_or_null("Ziplines") if game.get_parent() else null
	if zips and zips.has_method("drop"):
		zips.drop(f)
	if not f.alive:
		f.respawn_at(p, yaw)
		return
	f.stop_lying()
	f.ride = -1
	f.velocity = Vector3.ZERO
	f.place(p, yaw)
	f.teleported()

## the counting spots: side by side on the pen, a metre apart
func _pen_spot(k: int) -> Vector3:
	var side := Vector3(cos(pen_yaw), 0, -sin(pen_yaw))
	return pen + side * (float(k % 4) - 1.5) * 1.1 + Vector3.UP * 0.05

## the pen (plan §2), where the seekers count: in front of the jail's door in the middle of the map, facing away from
## it (Pete, 14 Dec: "jailed in the pen ... in a visible place in the middle of the map"; it was the Mansion's porch
## and the maps' own pen_at)
func _find_pen() -> void:
	var space := get_world_3d().direct_space_state
	var c: Vector3 = jail.global_position + jail.fwd() * (Jail.W * 0.5 + 2.6)
	pen_yaw = jail.rotation.y
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 4.0, c + Vector3.DOWN * 4.0, 1))
	pen = hit.position if not hit.is_empty() else c

## the key bound to an action, for a hint ("crouch" with none)
static func _key(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return action

func _player() -> Node:
	for f in game.fighters:
		if f.is_player:
			return f
	return null
