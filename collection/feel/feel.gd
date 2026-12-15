extends Node
## Game feel (15 Dec, the whole-game review's tier 1: docs/collection/plan_polish.md). What your own hits do beyond the
## hit marker:
## - **Hit pause.** The game holds for a blink when your bat lands (0.04 s), when you put someone down (0.06 s) and
##   when you eliminate them (0.09 s): everything runs at a twentieth of its speed for that long, then carries on.
##   Never two within a quarter of a second, so a burst that downs two people doesn't stutter.
## - **Your elimination's own sound** (audio/sfx/kill_confirm, made by tools/sfx_synth/make_sfx.py): for you only, on
##   top of the sound the world hears where they fell.
## - **Being put down jolts the view** (fighter.gd shake(); explosions shake it too, gadgets.gd explode()).
## Settings → Display → "Shake and hit pause" turns the pause and the shake off (Settings.shake); the sound has the
## Hit sound setting. The pause is counted in real time and only ever starts from normal speed, so the checks' fast
## runs (Engine.time_scale 3) and a paused game are left alone.

const Sfx := preload("res://audio/sfx.gd")

const STOP_SCALE := 0.05
const STOP_BAT := 0.04      # s, real time
const STOP_DOWN := 0.06
const STOP_KILL := 0.09
const STOP_GAP := 0.25      # s between the end of one pause and the start of the next
const DOWN_JOLT := 0.5      # the shake when you go down (fighter.gd shake)

var game: Node
var player: Node
var stops_on := true        # (main.gd: off in the scripted checks, whose timings are in real time)
var stops := 0              # (the checks) pauses started
var _until := 0             # msec the pause ends at, 0 = none
var _last_end := -100000
var _hooked := {}           # fighters whose signals are connected (instance id -> true)

func setup(g: Node, p: Node) -> void:
	game = g
	player = p
	process_mode = Node.PROCESS_MODE_ALWAYS
	player.dealt_hit.connect(_on_dealt_hit)
	player.went_down.connect(func(_src: Node): player.shake(DOWN_JOLT))

func _process(_dt: float) -> void:
	if _until > 0 and Time.get_ticks_msec() >= _until:
		_release()
	if game and game.fighters.size() != _hooked.size():   # bots and dummies join after you
		for f in game.fighters:
			if f != player and not _hooked.has(f.get_instance_id()):
				_hooked[f.get_instance_id()] = true
				f.went_down.connect(_on_foe_down)
				f.died.connect(_on_foe_died)

func _exit_tree() -> void:
	if _until > 0:
		_release()

func _release() -> void:
	_until = 0
	_last_end = Time.get_ticks_msec()
	Engine.time_scale = 1.0

## hold the game for secs of real time
func stop(secs: float) -> void:
	if not stops_on or not Settings.shake or get_tree().paused:
		return
	var now := Time.get_ticks_msec()
	if _until == 0:
		if not is_equal_approx(Engine.time_scale, 1.0) or now - _last_end < int(STOP_GAP * 1000.0):
			return
		Engine.time_scale = STOP_SCALE
		stops += 1
	_until = maxi(_until, now + int(secs * 1000.0))

func _on_dealt_hit(_target: Node, _amount: int, _head: bool, _finished: bool) -> void:
	if player.slot == "melee":
		stop(STOP_BAT)

func _on_foe_down(src: Node) -> void:
	if src == player:
		stop(STOP_DOWN)

func _on_foe_died(src: Node) -> void:
	if src != player:
		return
	stop(STOP_KILL)
	if Settings.hit_sound:
		Sfx.play_ui(self, "kill_confirm", -5.0)
