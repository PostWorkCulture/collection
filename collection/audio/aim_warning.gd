extends Node
## The aim warning's sound (Pete, 3 Dec: "We need a better sound for when someone is aiming at you - give me subtle
## options"). The same test as the HUD's edge glow (someone who can see you, gun out, aim within 0.9 m of your body,
## out to 60 m), but the sound only plays for someone off to the side or behind you: one ahead is on screen. It plays
## once their aim has stayed on you HOLD seconds, 2 m from you on their side so you can tell which way to turn, and
## at most once per person every AGAIN seconds, so a fight doesn't become a stream of cues.
## The four options (made by tools/sfx_synth/make_sfx.py): aim_a focus tick, aim_b low pressure, aim_c glint, aim_d air.

const Sfx := preload("res://audio/sfx.gd")
const SOUND := "aim_b"       # Pete's pick of the four (3 Dec: "Go with aim_b")
const RANGE := 60.0          # metres (as the edge glow)
const NEAR := 0.9            # their aim passes within this of your body, head to feet (as the edge glow)
const HOLD := 0.3            # seconds on you before the cue
const AGAIN := 4.0           # seconds before the same person can set it off again
const AHEAD := PI * 0.25     # within this of where you look they're ahead, on screen: no sound

var player: Node
var game: Node
var played := 0              # (the checks) cues played this match
var _on := {}                # fighter -> seconds their aim has been on you
var _next := {}              # fighter -> when they can set it off again
var _t := 0.0

func setup(p: Node, g: Node) -> void:
	player = p
	game = g

func _physics_process(dt: float) -> void:
	_t += dt
	if player == null or game == null or game.state != "fight" or not player.alive:
		_on.clear()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for f in game.fighters:
		if f == player:
			continue
		if not aiming_at_player(f):
			_on[f] = 0.0
			continue
		_on[f] = float(_on.get(f, 0.0)) + dt
		if _on[f] < HOLD or _t < float(_next.get(f, 0.0)):
			continue
		var rel: Vector3 = cam.global_basis.inverse() * (f.global_position - player.global_position)
		if absf(atan2(rel.x, -rel.z)) <= AHEAD:
			continue
		_next[f] = _t + AGAIN
		var d: Vector3 = f.global_position - player.global_position
		d.y = 0.0
		var at: Vector3 = player.global_position + Vector3.UP * 1.5 + (d.normalized() * 2.0 if d.length() > 0.1 else Vector3.ZERO)
		Sfx.play(game, SOUND, at, -6.0, 1.0, 6.0)
		played += 1

## f has a gun out and its aim passes close to your body, with no wall between
func aiming_at_player(f: Node) -> bool:
	if not f.alive or f.downed or String(f.gun_id) == "" or String(f.slot) != "gun":
		return false
	if not f.can_hurt(player):
		return false   # (16 Dec: their shot would do nothing to you: a non-king in King of the Hill)
	var body: Vector3 = player.global_position + Vector3.UP * 1.0
	var eye: Vector3 = f.eye_pos()
	var to: Vector3 = body - eye
	var dist := to.length()
	if dist > RANGE or dist < 0.5:
		return false
	var dir: Vector3 = f.aim_forward()
	if to.dot(dir) <= 0.0:
		return false
	var near := INF
	for h in [-0.9, -0.45, 0.0, 0.45, 0.75]:
		var p: Vector3 = body + Vector3.UP * h - eye
		near = minf(near, (p - dir * p.dot(dir)).length())
	if near > NEAR:
		return false
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, body, 1)).is_empty()
