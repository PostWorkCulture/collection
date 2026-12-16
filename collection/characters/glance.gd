extends RefCounted
## Where the head glances when she isn't aiming (Pete, 6 Dec): at whoever just hit her or is aiming at her, else now and
## then at someone close by in front of her, held a second or two and then back to looking ahead. Only people she can
## see (a wall in between, she doesn't know they're there). The head and neck turn; the chest stays where it was.

const RANGE := 14.0          # m: people further off than this aren't worth a look (unless they're a threat)
const THREAT_RANGE := 30.0   # m: ... someone aiming at her or who just hit her
const CONE := deg_to_rad(105.0)   # how far round from where the body faces she'll look
const NECK := deg_to_rad(70.0)    # the most the head turns against the chest
const PICK_EVERY := 0.25     # s between looks round
const HIT_MEMORY := 3.0      # s she keeps an eye on whoever hit her
const TURN_RATE := 9.0       # per second: how fast the head gets there (a glance is quick)

var yaw := 0.0      # radians, eased: the head's turn against the chest, + = to her left
var up := 0.0       # radians, eased: how far up (+) the look is
var w := 0.0        # 0..1, eased: how much the look takes over the head's pitch
var target: Node = null   # who she's looking at (for the checks)

var _pick_t := 0.0
var _hold := 0.0     # s left on this look at someone who isn't a threat
var _rest := 1.0     # s left looking ahead before she'll look at someone again
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

## once a frame from the model; on = she's free to look about (alive, not aiming or fighting, not on a ladder)
func update(dt: float, f, body_yaw: float, chest_yaw: float, on: bool) -> void:
	_pick_t -= dt
	_hold -= dt
	_rest -= dt
	if on and (f.get("game") == null or not f.has_method("eye_pos")):
		on = false   # a stand-in (the menus' line-up, the podium, portraits): nobody about to look at
	if not on:
		target = null
	elif _pick_t <= 0.0:
		_pick_t = PICK_EVERY + _rng.randf() * 0.1
		_pick(f, body_yaw)
	var want_yaw := 0.0
	var want_up := 0.0
	var want_w := 0.0
	if on and target != null and is_instance_valid(target):
		var d: Vector3 = (target as Node).call("eye_pos") - f.eye_pos()
		var rel := wrapf(atan2(d.x, d.z) - body_yaw, -PI, PI)
		if absf(rel) < CONE + 0.2:
			want_yaw = clampf(rel - chest_yaw, -NECK, NECK)
			want_up = clampf(atan2(d.y, Vector2(d.x, d.z).length()) * 0.75, -0.5, 0.45)   # the eyes do the rest
			want_w = 1.0
	var k := 1.0 - exp(-dt * TURN_RATE)
	yaw = lerpf(yaw, want_yaw, k)
	up = lerpf(up, want_up, k)
	w = lerpf(w, want_w, k)

func _pick(f, body_yaw: float) -> void:
	var game: Node = f.game
	var me: Vector3 = f.eye_pos()
	var now: float = f._now()   # (the time last_hurt is kept in)
	var best: Node = null
	var best_s := 0.0
	var best_threat := false
	for o in game.fighters:
		if o == f or not o.alive:
			continue
		var d: Vector3 = o.eye_pos() - me
		var dist := d.length()
		if dist < 0.5 or dist > THREAT_RANGE:
			continue
		var rel := absf(wrapf(atan2(d.x, d.z) - body_yaw, -PI, PI))
		if rel > CONE:
			continue
		var threat := false
		var s := 0.0
		if f.last_by == o and now - float(f.last_hurt) < HIT_MEMORY:
			threat = true
			s += 3.0
		var o_aim: Vector3 = o.aim_forward()
		if (o.ads or o.current_weapon() not in ["fists", "bat", "binos"]) and o_aim.dot(-d / dist) > 0.96:
			threat = true   # pointing a gun at her
			s += 2.0 if o.ads else 1.0
		if not threat and dist > RANGE:
			continue
		s += 1.0 - dist / THREAT_RANGE
		s += (1.0 - rel / CONE) * 0.5   # someone in front of her more than at the edge
		if o == target:
			s += 0.4   # (stays on who she's looking at rather than flicking between two)
		if s > best_s:
			best_s = s
			best = o
			best_threat = threat
	# a wall in between: she doesn't know they're there
	if best != null:
		var q := PhysicsRayQueryParameters3D.create(me, best.eye_pos(), 1)
		if not f.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			best = null
	if best == null:
		if target != null:
			_rest = _rng.randf_range(0.6, 1.6)
		target = null
		return
	if best_threat:
		target = best
		_hold = 0.0
		return
	# someone who isn't a threat: a look now and then, held a second or two, then back to looking ahead
	if target == best and _hold > 0.0:
		return
	if target != null and _hold <= 0.0:
		target = null
		_rest = _rng.randf_range(1.0, 3.0)
		return
	if target == null and _rest <= 0.0:
		target = best
		_hold = _rng.randf_range(1.2, 2.8)
