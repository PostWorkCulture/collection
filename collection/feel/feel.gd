extends Node
## Game feel (15 Dec, the whole-game review's tier 1: docs/collection/plan_polish.md). What your own hits do beyond the
## hit marker:
## - **Hit pause.** The game holds for a blink when your bat lands (0.04 s), when you put someone down (0.06 s) and
##   when you eliminate them (0.09 s): everything runs at a twentieth of its speed for that long, then carries on.
##   Never two within a quarter of a second, so a burst that downs two people doesn't stutter.
## - **Your elimination's own sound** (audio/sfx/kill_confirm, made by tools/sfx_synth/make_sfx.py): for you only, on
##   top of the sound the world hears where they fell.
## - **Being put down jolts the view** (fighter.gd shake(); explosions shake it too, gadgets.gd explode()).
## - **Low health** (fighter.gd low_k(): under 30 health, and while you're down): the screen's colour drains, most at
##   the edges, which darken a little (no red: the red edge is someone aiming at you, the red flash a hit), the
##   sound dulls a little (fighter.gd, Sfx.muffle) and one soft low cue plays as you drop into it (low_health).
## - **The win in slow motion:** the game runs at a third of its speed for the first second after a match is won,
##   then eases back, while the title comes up.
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
const WIN_SLOW := 0.3       # the game's speed after the win
const WIN_HOLD := 1.0       # s of it, real time
const WIN_EASE := 0.5       # s back up to full speed
const LOW_CUE_GAP := 4.0    # s between two low-health cues
const LOW_SHADER := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float k = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float edge = smoothstep(0.16, 0.62, length((UV - 0.5) * vec2(1.0, 0.85)));
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(c, vec3(grey) * mix(1.0, 0.7, edge), k * mix(0.4, 1.0, edge)), 1.0);
}
"""

var game: Node
var player: Node
var stops_on := true        # (main.gd: off in the scripted checks, whose timings are in real time)
var stops := 0              # (the checks) pauses started
var _until := 0             # msec the pause ends at, 0 = none
var _last_end := -100000
var _hooked := {}           # fighters whose signals are connected (instance id -> true)
var _seen_n := 0            # how many fighters there were when they were last gone through
var _slow_from := 0         # msec the win's slow motion began, 0 = none
var low := 0.0              # the low-health look now, 0-1 (eased towards player.low_k())
var low_cues := 0           # (the checks)
var _low_cue_at := -100000
var _veil: ColorRect

func setup(g: Node, p: Node) -> void:
	game = g
	player = p
	process_mode = Node.PROCESS_MODE_ALWAYS
	player.dealt_hit.connect(_on_dealt_hit)
	player.went_down.connect(func(_src: Node): player.shake(DOWN_JOLT))
	game.won.connect(_on_won)
	var layer := CanvasLayer.new()   # under the HUD (layer 1), over the world
	layer.layer = 0
	add_child(layer)
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = LOW_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_veil.material = mat
	_veil.visible = false
	layer.add_child(_veil)

func _process(dt: float) -> void:
	var now := Time.get_ticks_msec()
	if _until > 0 and now >= _until:
		_release()
	if _slow_from > 0:
		var e := (now - _slow_from) / 1000.0
		if e >= WIN_HOLD + WIN_EASE:
			_slow_from = 0
			Engine.time_scale = 1.0
		else:
			Engine.time_scale = lerpf(WIN_SLOW, 1.0, smoothstep(WIN_HOLD, WIN_HOLD + WIN_EASE, e))
	# low health: the look eases in and out, and the cue plays as you drop into it on your feet
	var want: float = player.low_k() if is_instance_valid(player) and game.fighting() else 0.0
	if want > 0.0 and low <= 0.0 and not player.downed and now - _low_cue_at > int(LOW_CUE_GAP * 1000.0):
		_low_cue_at = now
		low_cues += 1
		Sfx.play_ui(self, "low_health", -7.0)
	low = move_toward(low, want, dt * (4.0 if want > low else 1.5))
	_veil.visible = low > 0.005
	if _veil.visible:
		(_veil.material as ShaderMaterial).set_shader_parameter("k", low * (0.9 + 0.1 * sin(now * 0.006)))
	if game and game.fighters.size() != _seen_n:   # bots and dummies join after you
		_seen_n = game.fighters.size()
		for f in game.fighters:
			if f != player and not _hooked.has(f.get_instance_id()):
				_hooked[f.get_instance_id()] = true
				f.went_down.connect(_on_foe_down)
				f.died.connect(_on_foe_died)

func _exit_tree() -> void:
	if _until > 0 or _slow_from > 0:
		_slow_from = 0
		_release()

## the match is won: slow motion for a moment (a hit pause under way gives way to it)
func _on_won(_f: Node) -> void:
	if not stops_on or get_tree().paused:
		return
	if _until > 0:
		_release()
	if is_equal_approx(Engine.time_scale, 1.0):
		_slow_from = Time.get_ticks_msec()
		Engine.time_scale = WIN_SLOW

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
