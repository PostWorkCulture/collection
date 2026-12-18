extends "res://ui/studio.gd"
## Character select's 3D line-up (AAA phase 6; Pete, 25 Nov: character select with a 3D line-up). The whole cast
## stand in a row in the dark studio (ui/studio.gd). The one you're on steps forward into the light and strikes a pose,
## and the camera glides along the row to them. main.gd builds it while the game loads (when the start screen will
## show), shows it from the menu's character select and frees it on Play.

const AT := Vector3(0, -300, 0)    # where the studio is
const GAP := 1.8                   # metres between characters
const STEP := 0.6                  # how far the chosen one steps forward
const SHIFT := 0.62                # the camera sits this far left of the chosen one, so they stand right of the text
## (30 Nov, simplified after the character review: the hand-on-hip pose and the pick celebrations, flex, arms back and
## cheer, put arms overhead or behind the head, where these blocky models' sleeves, hair and shoulders stretch worst,
## and they were seen closest here. The row stands easy and the one you're on steps out into the happy idle.)
const IDLE_POSES := ["", "pose_happy_idle", "pose_bored"]   # the rest of the row, each its own way

var running := false
var ids: PackedStringArray = []
var sel := 0
var _stands: Array = []
var _models: Array = []
var _idle: Array = []      # each one's pose while they aren't chosen
var _cam_x := 0.0
var _hold := INF           # being dragged (menu.gd): the camera follows this (fractional) character instead
var _pick_t := -1.0        # below 0 until the chosen one has arrived at the front and started their pose
var _key: SpotLight3D
var _rim: SpotLight3D
var _wash: SpotLight3D
var _pool: SpotLight3D

func build(cast: Array) -> void:
	position = AT
	_room((cast.size() - 1) * 0.5 * GAP, -6.5, 1.8)   # the room's middle is the row's
	# the light: a warm key from above and in front, a cool rim from behind, a soft pool on the floor and a warm wash on
	# the wall behind, all following the chosen one
	_key = _spot(Color(1.0, 0.95, 0.88), 15.0, 22.0, true)   # (20 till 16 Dec: pale faces were lit till they were all white)
	_rim = _spot(Color(0.82, 0.88, 1.0), 9.0, 18.0, false)
	_pool = _spot(Color(1.0, 0.93, 0.82), 12.0, 26.0, false)
	_wash = _spot(Color(1.0, 0.8, 0.52), 14.0, 44.0, false)
	for i in cast.size():
		var cid := String(cast[i][0]).to_lower().replace(" ", "")
		var sm := _character(cid, Vector3(float(ids.size()) * GAP, 0, 0))
		if sm.is_empty():
			continue
		ids.append(cid)
		_stands.append(sm[0])
		_models.append(sm[1])
		_idle.append(IDLE_POSES.pick_random())
	stop()

## open on character i (the start screen's character select)
func show_at(i: int) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	running = true
	sel = clampi(i, 0, ids.size() - 1)
	_cam_x = sel * GAP
	for j in _stands.size():
		(_stands[j] as Stand).position.z = STEP if j == sel else 0.0
		if j != sel:
			_rest(j)
	(_models[sel] as CharacterModel).stop_emote()
	_pick_t = -1.0   # their pose starts on the first frame
	_place(0.0)
	cam.current = true

## the chosen one: the old one steps back into the row, the new one steps out
func pick(i: int) -> void:
	if i == sel or ids.is_empty():
		return
	_rest(sel)
	sel = clampi(i, 0, ids.size() - 1)
	var m: CharacterModel = _models[sel]
	m.stop_emote()
	_pick_t = -1.0

## dragging the row: the camera follows the finger (INF: let go, it settles on the chosen one)
func hold(at: float) -> void:
	_hold = at

## the character in the row under this screen point (a tap on them chooses them), or -1
func index_at(p: Vector2) -> int:
	if not running or cam == null:
		return -1
	var best := -1
	var best_d := INF
	for j in _stands.size():
		var s: Node3D = _stands[j]
		var feet := cam.unproject_position(s.global_position)
		var head := cam.unproject_position(s.global_position + Vector3.UP * 1.9)
		var half: float = maxf(40.0, (feet.y - head.y) * 0.22)
		if p.y < head.y - 20.0 or p.y > feet.y + 20.0 or absf(p.x - feet.x) > half:
			continue
		var d := absf(p.x - feet.x)
		if d < best_d:
			best_d = d
			best = j
	return best

## the screen point `h` metres above the floor over the one you're on, where they'll be once the camera has settled on
## them (the menu hangs its Random button there); (-1, -1) when the line-up isn't showing
func above_chosen(h: float) -> Vector2:
	if cam == null or not running:
		return Vector2(-1, -1)
	# the camera only slides along the row, so against the camera the chosen one always ends up in the same place
	return cam.unproject_position(cam.global_position + Vector3(SHIFT, h - 1.42, STEP - 5.4))

func _rest(j: int) -> void:
	var m: CharacterModel = _models[j]
	m.stop_emote()
	if _idle[j] != "":
		m.emote(_idle[j])

func stop() -> void:
	running = false
	visible = false
	if cam:
		cam.current = false
	process_mode = Node.PROCESS_MODE_DISABLED   # its animation trees stop too

func _process(dt: float) -> void:
	if running:
		_place(dt)

func _place(dt: float) -> void:
	var x := float(sel) * GAP
	if _hold != INF:   # dragged: follow the finger closely
		_cam_x = lerpf(_cam_x, _hold * GAP, 1.0 - exp(-dt * 18.0)) if dt > 0.0 else _hold * GAP
	else:
		_cam_x = lerpf(_cam_x, x, 1.0 - exp(-dt * 4.5)) if dt > 0.0 else x
	_aim(cam, Vector3(_cam_x - SHIFT, 1.42, 5.4), Vector3(_cam_x - SHIFT, 1.12, 0.0))
	var lx := _cam_x
	_aim(_key, Vector3(lx + 1.6, 4.4, 3.6), Vector3(lx, 1.1, STEP))
	_aim(_rim, Vector3(lx - 0.9, 4.0, -2.6), Vector3(lx, 1.5, STEP))
	_aim(_pool, Vector3(lx, 6.0, STEP + 0.2), Vector3(lx, 0.0, STEP))
	_aim(_wash, Vector3(lx + 0.4, 0.2, -2.4), Vector3(lx + 0.4, 3.2, -6.5))
	for j in _stands.size():
		var s: Stand = _stands[j]
		var m: CharacterModel = _models[j]
		var want := STEP if j == sel else 0.0
		var z := move_toward(s.position.z, want, dt * 1.3)
		# stepping out they walk; stepping back they ease back without turning round
		s.velocity = Vector3(0, 0, (z - s.position.z) / dt) if dt > 0.0 and z > s.position.z else Vector3.ZERO
		s.position.z = z
		# each turns a little towards the camera
		var to_cam := cam.position - s.position
		s.yaw = atan2(to_cam.x, to_cam.z) * (0.55 if j == sel else 0.35)
		if s.velocity == Vector3.ZERO:
			m.body_yaw = lerp_angle(m.body_yaw, s.yaw, minf(1.0, dt * 4.0))
		if dt > 0.0:
			m.tick(dt, s)
	if dt > 0.0 and _pick_t < 0.0 and absf((_stands[sel] as Stand).position.z - STEP) < 0.01:
		_pick_t = 0.0
		var cm := _models[sel] as CharacterModel
		cm.emote(String(CharacterModel.signature(cm.id).pose))   # (18 Dec, C13) each steps out in their own pose
