extends Node
## What a toy that harms does to whoever it hits (Toybox's truck, robot, jack-in-the-boxes and marbles; reusable):
## the harm, the red spray, and the throw. One of these serves every toy on a map; each toy is handed it as `knocks`.
##   var kn := ToyKnock.new()
##   site.add_child(kn)
##   truck.knocks = kn
##   kn.knock(fighter, truck, 60.0, velocity, where_it_hit)     # harm (if the mode lets them be hurt) and a throw
##   kn.lift(fighter, a_high_place, 2.0)                        # thrown up onto somewhere, unhurt (a jack's lid)
## A toy is the hit's `src`: it carries display_name ("The truck") and is_player (false), as the Valley's dragon does,
## so the kill feed and the elimination card name it and nobody scores it. Whoever can't be hurt just now (a spawn
## shield, Hide & Seek, anyone but the king in King of the Hill) is still thrown.

const Effects := preload("res://weapons/effects.gd")

const GRAV := 36.0          # fighter.gd: going up; 1.2 x coming down
const COOL := 0.8           # seconds before the same person can be hit again (thrown clear by then)

var game: Node              # the match (the map sets it): Sniper Splat!'s tally must not count a toy
var hits := {}              # (the checks) a toy's display_name -> hits that hurt
var throws := {}            # a toy's display_name -> people thrown, hurt or not
var lifts := 0              # people thrown up off a lid
var _cool := {}             # fighter id -> seconds
var _fly := {}              # fighter id -> {f, t, p0, vh, t0, T, aimed}
var _srcs := {}             # toys that have hit someone

func reset() -> void:
	_cool.clear()
	_fly.clear()

## `src` hit f: dmg of harm, thrown at `vel` and carried along it for `carry` seconds (the air steering would stop
## them short). `from`: where the hit came from (the flinch and the body's fall go away from it). False when it did
## nothing (they were hit a moment ago, or aren't there to hit).
func knock(f: Node, src: Node, dmg: float, vel: Vector3, from: Vector3, carry := 0.45) -> bool:
	if not is_instance_valid(f) or not f.alive:
		return false
	var id: int = f.get_instance_id()
	if _cool.has(id):
		return false
	_cool[id] = COOL
	var nm := String(src.get("display_name"))
	throws[nm] = int(throws.get(nm, 0)) + 1
	if dmg > 0.0 and f.hurtable():
		_srcs[src] = true
		hits[nm] = int(hits.get(nm, 0)) + 1
		Effects.hit_spray(f.get_parent(), (f.global_position as Vector3) + Vector3.UP * 1.1, vel.normalized(), dmg >= 40.0)   # (§10: red spray and mist)
		f.hit_from = from
		f.take_damage(dmg, src)
		f.hit_from = Vector3.INF
	if f.is_player:
		f.shake(0.55)
		f.rumble(0.5, 0.8, 0.22)
	if not f.alive or f.downed or f.zip_ride or int(f.ride) >= 0:
		return true
	f.on_ladder = false
	f.velocity = vel
	_fly[id] = {"f": f, "t": 0.0, "p0": f.global_position, "vh": Vector3(vel.x, 0.0, vel.z), "t0": 0.0, "T": carry, "aimed": false}
	return true

## f is thrown up and set down on `land`, unhurt: straight up first, then across once it's above the landing (so a
## ledge's edge is cleared), `over` metres over it at the top. With no landing (Vector3.INF): straight up `rise` metres.
func lift(f: Node, land: Vector3, over := 2.0, rise := 12.0) -> void:
	if not is_instance_valid(f) or not f.alive or f.downed:
		return
	var id: int = f.get_instance_id()
	_cool[id] = COOL
	lifts += 1
	var p: Vector3 = f.global_position
	f.on_ladder = false
	if land == Vector3.INF:
		f.velocity = Vector3(0.0, sqrt(2.0 * GRAV * rise), 0.0)
		f.air_jumps = 1
		return
	var apex := land.y + over
	var vy := sqrt(2.0 * GRAV * maxf(apex - p.y, 0.5))
	var t0 := (vy - sqrt(maxf(vy * vy - 2.0 * GRAV * maxf(land.y + 0.4 - p.y, 0.0), 0.0))) / GRAV   # when it's above the landing
	var T := vy / GRAV + sqrt(2.0 * over / (GRAV * 1.2))
	f.velocity = Vector3(0.0, vy, 0.0)
	f.air_jumps = 0
	_fly[id] = {"f": f, "t": 0.0, "p0": p, "vh": Vector3(land.x - p.x, 0.0, land.z - p.z) / maxf(T - t0, 0.1), "t0": t0, "T": T, "aimed": true}

func flying(f: Node) -> bool:
	return _fly.has(f.get_instance_id())

func _physics_process(dt: float) -> void:
	for id in _cool.keys():
		_cool[id] = float(_cool[id]) - dt
		if float(_cool[id]) <= 0.0:
			_cool.erase(id)
	for id in _fly.keys():
		_step(id, _fly[id], dt)
	# (Sniper Splat! counts an elimination for whoever did it, a toy included: modes/splat_mode.gd on_died. A toy
	# scores nothing, so its count is taken back out)
	if game != null and not _srcs.is_empty() and game.get("splat") != null:
		for s in _srcs:
			game.splat.elims.erase(s)

func _step(id: int, s: Dictionary, dt: float) -> void:
	var f: Node = s.f
	if not is_instance_valid(f):
		_fly.erase(id)
		return
	s.t = float(s.t) + dt
	var t: float = s.t
	var T: float = s.T
	if (t > 0.15 and f.is_on_floor()) or f.downed or not f.alive or f.zip_ride or t > T + (1.0 if bool(s.aimed) else 0.0):
		_fly.erase(id)
		if bool(s.aimed):
			f.air_jumps = 1
		return
	var vh: Vector3 = s.vh
	if not bool(s.aimed):
		f.velocity.x = vh.x
		f.velocity.z = vh.z
		return
	# an aimed throw: held over where it started till it's above the landing, then carried across (the jump pad's way)
	var k := clampf(t - float(s.t0), 0.0, T - float(s.t0))
	var want: Vector3 = (s.p0 as Vector3) + vh * k
	var at: Vector3 = f.global_position
	var v := vh if t >= float(s.t0) and t < T else Vector3.ZERO
	f.velocity.x = v.x + (want.x - at.x) * 5.0
	f.velocity.z = v.z + (want.z - at.z) * 5.0
