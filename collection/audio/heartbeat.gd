extends Node
## The endgame heartbeat (Pete, 4 Dec: "heartbeat, deep bass sounds that can start slow then get faster and faster
## the closer we get to the end"). In place of music: one recorded beat (music/heartbeat.mp3: "heartbeat.wav" by
## PollyannaMedia on Freesound, sound 541434, CC0; its first lub-dub, bass boosted) played on a timer. Silent until
## someone has 8 stars; then it beats for everyone, faster and louder at 9, at 10, and fastest while a cash-in runs.
## Within each stage it speeds up over RAMP seconds, so it keeps quickening. Stops when nobody has 8, or the match
## ends. On its own bus, Heartbeat, under the Effects volume (18 Dec, the review's S9: it was on the Music bus, so turning
## the music off lost the warning and gunfire ducked it).

const Sfx := preload("res://audio/sfx.gd")
const STREAM := "res://audio/music/heartbeat.mp3"
const RAMP := 20.0   # seconds to go from a stage's first speed to its last
# leader's stars -> [beats a minute at first, after RAMP, volume dB at first, after RAMP]
const STAGES := {8: [60.0, 68.0, -14.0, -12.0], 9: [78.0, 95.0, -11.0, -9.0], 10: [100.0, 120.0, -8.0, -6.0]}
const CASH := [130.0, 170.0, -5.0, -3.0]   # over the cash-in (5 s)

var game: Node
var beats := 0          # (the checks) beats played this match
var bpm := 0.0          # the speed right now (0: silent)
var _stage := 0
var _since := 0.0       # seconds in this stage
var _next := 0.0        # seconds until the next beat
var _players: Array[AudioStreamPlayer] = []
var _turn := 0

func setup(_p: Node, g: Node) -> void:
	game = g
	var s: AudioStream = load(STREAM) if ResourceLoader.exists(STREAM) else AudioStreamMP3.load_from_file(STREAM)
	Sfx.setup()
	for i in 3:   # beats overlap at speed: take turns
		var a := AudioStreamPlayer.new()
		a.stream = s
		a.bus = Sfx.HEART
		add_child(a)
		_players.append(a)

## the stage now: 0 (silent), 8, 9, 10, or 11 (someone is cashing in), and how far through a cash-in
func stage_now() -> Array:
	if game == null or game.state != "fight":
		return [0, 0.0]
	if game.get("race") != null:   # Kill Race: at match point or in the frenzy, faster with both (game/modes/race_mode.gd)
		return [game.race.heart_stage(), 0.0]
	if game.get("king") != null:   # King of the Hill: from 80 points while that king wears the crown (plan_modes.md §1)
		return [game.king.heart_stage(), 0.0]
	var top := 0
	var cash := 0.0
	for f in game.fighters:
		if f.alive:
			top = maxi(top, int(f.stars))
			cash = maxf(cash, game.cash_progress(f))
	if cash > 0.0:
		return [11, cash]
	return [mini(top, 10) if top >= 8 else 0, 0.0]

func _process(dt: float) -> void:
	var now := stage_now()
	var st: int = now[0]
	if st != _stage:
		if _stage == 0 or st > _stage:
			_next = 0.0   # starting or rising: beat at once
		_stage = st
		_since = 0.0
	if st == 0:
		bpm = 0.0
		return
	_since += dt
	var row: Array = CASH if st == 11 else STAGES[st]
	var k: float = now[1] if st == 11 else clampf(_since / RAMP, 0.0, 1.0)
	bpm = lerpf(row[0], row[1], k)
	_next -= dt
	if _next <= 0.0:
		var a := _players[_turn]
		_turn = (_turn + 1) % _players.size()
		a.volume_db = lerpf(row[2], row[3], k)
		a.play()
		beats += 1
		_next += 60.0 / bpm
