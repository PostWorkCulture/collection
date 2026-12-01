extends Node3D
## The start screen's backdrop (AAA phase 6): a slow camera through the Mansion, one shot after another, dipping to
## black between them. main.gd starts it with the start screen and stops it on Play.

## each shot: camera from, camera to, looking at (from), looking at (to), seconds
const SHOTS := [
	[Vector3(-15, 1.9, -35), Vector3(-8, 2.3, -34.5), Vector3(0, 4.5, -27), Vector3(2, 4.5, -27), 11.0],     # front lawn and the house
	[Vector3(-6.5, 1.6, -7.5), Vector3(-4.0, 2.0, -7.8), Vector3(2, 3.6, 4), Vector3(3, 3.9, 4), 10.0],       # grand hall
	[Vector3(22.5, 1.7, -7.5), Vector3(21.0, 1.9, -8.2), Vector3(12, 0.2, 2), Vector3(11, 0.2, 1), 10.0],      # indoor pool
	[Vector3(-20.8, 1.7, 12.6), Vector3(-19.2, 1.85, 12.3), Vector3(-12, 1.3, 22), Vector3(-11.5, 1.3, 21.5), 10.0],  # ballroom
	[Vector3(-36.8, 1.7, 12.6), Vector3(-35.0, 1.85, 12.4), Vector3(-28, 1.4, 22), Vector3(-27, 1.4, 21.5), 10.0],    # bar
	[Vector3(27.2, 1.7, -23.4), Vector3(28.8, 1.85, -23.6), Vector3(36, 1.4, -14), Vector3(36.5, 1.4, -14.5), 10.0],  # conservatory
	[Vector3(10, 2.0, 35), Vector3(3, 2.3, 34.5), Vector3(0, 4.5, 27), Vector3(-2, 4.5, 27), 11.0],              # back lawn
]
var shots: Array = SHOTS   # (the Valley gives its own: level/valley.gd backdrop_shots())
const DIP := 0.9   # seconds to fade out and back in at each cut

var cam: Camera3D
var running := false
var _black: ColorRect
var _i := 0
var _t := 0.0

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.05
	add_child(cam)
	var cl := CanvasLayer.new()
	cl.layer = 9   # over the 3D view, under the menu (10)
	add_child(cl)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_black)
	_black.visible = false

func start() -> void:
	running = true
	_i = randi() % shots.size()
	_t = 0.0
	_black.visible = true
	_place()
	cam.current = true

## go straight to shot i, part way (0-1) through it (the checks' pictures)
func jump(i: int, at: float) -> void:
	_i = i % shots.size()
	_t = float(shots[_i][4]) * at
	_place()

func stop() -> void:
	running = false
	_black.visible = false
	cam.current = false

func _process(dt: float) -> void:
	if not running:
		return
	_t += dt
	if _t >= float(shots[_i][4]):
		_t = 0.0
		_i = (_i + 1) % shots.size()
	_place()

func _place() -> void:
	var s: Array = shots[_i]
	var secs: float = s[4]
	var u := _t / secs
	var e := u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65   # mostly steady, a little ease at the ends
	cam.global_position = (s[0] as Vector3).lerp(s[1], e)
	cam.look_at((s[2] as Vector3).lerp(s[3], e), Vector3.UP)
	var a := maxf(1.0 - _t / DIP, (_t - (secs - DIP)) / DIP)
	_black.color.a = clampf(a, 0.0, 1.0)
