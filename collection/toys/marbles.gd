extends Node3D
## The giant marbles (docs/collection/plan_toybox.md section 4; reusable): every EVERY seconds COUNT glass marbles as
## tall as you roll down a chute and along a lane on the floor, one after another, into whatever stops them at its end.
## A rumble starts as the first drops (DROP seconds before it reaches the floor). One that meets you does HARM and
## knocks you out of the lane to one side; jump it (it takes the second jump) or step out. They are drawn, not solid:
## nothing stands on one or is stopped by one. Plain striped balls for now: the art pass makes them glass.
##   var mb := Marbles.make(chute_top, lane_start, lane_end)   # on the chute's and the floor's surface
##   level.add_child(mb)
##   mb.fighters = fighters
##   mb.knocks = knocks                    # toys/toy_knock.gd

const Sfx := preload("res://audio/sfx.gd")

const R := 1.1             # as tall as you (2.25 m)
const COUNT := 3           # (the plan's)
const EVERY := 30.0        # (the plan's)
const FIRST := 12.0        # seconds into a match before the first lot
const GAP := 1.3           # seconds between one and the next
const DROP := 4.0          # (the plan's) seconds down the chute
const SPEED := 11.0        # m/s along the lane (a run is 8.6)
const HARM := 50.0         # (the plan's)
const CLEAR := 1.7         # feet this high over the lane are over it
const AHEAD := 3.0         # seconds: a bot in the lane gets out when one is this near
const COLOURS := [["#6f8fd0", "#f4f1ea"], ["#9fd0b4", "#f2cf5e"], ["#e79aa9", "#4e73ad"]]

var display_name := "A marble"   # (the kill feed and the elimination card read these off whoever did the damage)
var is_player := false
var top := Vector3.ZERO    # the chute's top, its foot (where the lane starts) and the lane's end
var foot := Vector3.ZERO
var end := Vector3.ZERO
var fighters: Array = []
var knocks: Node           # toys/toy_knock.gd
var t := 0.0
var rolls := 0             # (the checks) lots sent down
var balls: Array = []      # the three, each a Node3D
var _was := -1.0
var _rumble: AudioStreamPlayer3D
var _sound: Node3D

static func make(chute_top: Vector3, lane_start: Vector3, lane_end: Vector3) -> Node3D:
	var mb: Node3D = new()
	mb.top = chute_top
	mb.foot = lane_start
	mb.end = lane_end
	mb._build()
	return mb

func _build() -> void:
	name = "Marbles"
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.3   # (glossy, but its colours and their swirl still read: at 0.12 the room's light washed them out)
	mat.metallic_specular = 0.6
	mat.clearcoat_enabled = true   # (glass: a sharp glint over the colour, which a low roughness alone washed out)
	mat.clearcoat = 0.7
	mat.clearcoat_roughness = 0.08
	for i in COUNT:
		var n := Node3D.new()
		n.name = "Marble%d" % (i + 1)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		var mi := MeshInstance3D.new()
		mi.mesh = _ball(Color(String(COLOURS[i % COLOURS.size()][0])), Color(String(COLOURS[i % COLOURS.size()][1])))
		mi.material_override = mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		n.add_child(mi)
		n.visible = false
		add_child(n)
		balls.append(n)
	_sound = Node3D.new()
	_sound.name = "Rumble"
	add_child(_sound)
	_rumble = Sfx.looping(_sound, "marble_rumble", -3.0, 48.0)

## a ball with a swirl of a second colour, so its roll shows
func _ball(c0: Color, c1: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 16
	const SIDES := 28
	for i in RINGS:
		for j in SIDES:
			var q := []
			for k: Array in [[0, 0], [0, 1], [1, 1], [1, 0]]:
				var lat := PI * (i + int(k[0])) / RINGS
				var lon := TAU * (j + int(k[1])) / SIDES
				q.append(Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon)))
			var mid: Vector3 = (q[0] + q[2]) * 0.5
			var col := c1 if fposmod(atan2(mid.z, mid.x) + mid.y * 2.2, TAU / 3.0) < TAU / 9.0 else c0
			var face: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]) + (q[2] - q[0]).cross(q[3] - q[0])
			for idx in ([0, 2, 1, 0, 3, 2] if face.dot(mid) > 0.0 else [0, 1, 2, 0, 2, 3]):   # (wound to face outwards: Godot's fronts wind clockwise)
				st.set_normal(q[idx])
				st.set_color(col)
				st.add_vertex((q[idx] as Vector3) * R)
	return st.commit()

func _ready() -> void:
	reset()

func reset() -> void:
	t = 0.0
	_was = -1.0
	for n in balls:
		n.visible = false
	if _rumble:
		_rumble.stop()

## how long one lot takes, from the first dropping to the last reaching the lane's end
func busy_secs() -> float:
	return DROP + foot.distance_to(end) / SPEED + GAP * (COUNT - 1)

## seconds into its lot (under 0: not rolling)
func _lot() -> float:
	var u := fposmod(t - FIRST, EVERY)
	return u if t >= FIRST and u < busy_secs() else -1.0

## where marble i is `u` seconds into the lot: [its middle, the way it's rolling, metres rolled], or [] when it isn't out
func _where(i: int, u: float) -> Array:
	var v := u - GAP * i
	if v < 0.0:
		return []
	var chute := top.distance_to(foot)
	if v < DROP:   # down the chute, gathering speed
		var k := (v / DROP) * (v / DROP)
		var dn := (foot - top).normalized()
		var up := dn.cross(Vector3.UP).cross(dn).normalized()   # (off the chute's face)
		return [top.lerp(foot, k) + (up if up.y > 0.0 else -up) * R, dn, chute * k]
	var m := (v - DROP) * SPEED
	var long := foot.distance_to(end)
	if m > long:
		return []
	var dir := (end - foot).normalized()
	return [foot + dir * m + Vector3.UP * R, dir, chute + m]

func _physics_process(dt: float) -> void:
	t += dt
	var u := _lot()
	if u < 0.0:
		if _was >= 0.0:
			for n in balls:
				n.visible = false
			if _rumble:
				_rumble.stop()
		_was = u
		return
	if _was < 0.0:   # a new lot: the rumble up in the tower, felt nearby
		rolls += 1
		_sound.global_position = top
		if _rumble:
			_rumble.play()
		if Sfx.listener.is_valid():
			Sfx.listener.call("marbles_roll", top, 48.0)   # (the subtitles: the rumble is a loop, which they aren't told of)
		for f in fighters:
			if is_instance_valid(f) and f.is_player:
				f.shake(clampf(0.25 * (1.0 - (f.global_position as Vector3).distance_to(top) / 45.0), 0.0, 0.25))
	_was = u
	var lead := Vector3.INF
	for i in COUNT:
		var n: Node3D = balls[i]
		var w := _where(i, u)
		if w.is_empty():
			n.visible = false
			continue
		var at: Vector3 = w[0]
		var dir: Vector3 = w[1]
		var axis := Vector3.UP.cross(dir).normalized()
		var fresh := not n.visible
		n.global_transform = Transform3D(Basis(axis, float(w[2]) / R), at)
		n.visible = true
		if fresh:
			n.reset_physics_interpolation()
		if lead == Vector3.INF:
			lead = at
		if knocks != null and at.y < foot.y + R + 1.5:
			_hit(at, dir)
	if lead != Vector3.INF:
		_sound.global_position = lead

## whoever a marble meets: HARM, and knocked out of the lane to the side they were nearer
func _hit(at: Vector3, dir: Vector3) -> void:
	var side := Vector3(-dir.z, 0.0, dir.x)
	for f in fighters:
		if not is_instance_valid(f) or not f.alive or f.zip_ride:
			continue
		var p: Vector3 = f.global_position
		if Vector2(p.x - at.x, p.z - at.z).length() > R + 0.4 or p.y > at.y - R + CLEAR or p.y < at.y - R - 1.0:
			continue
		var s := side.dot(p - at)
		var out := side * (signf(s) if absf(s) > 0.1 else (1.0 if f.get_instance_id() % 2 == 0 else -1.0))
		if knocks.knock(f, self, HARM, out * 9.0 + dir * 5.0 + Vector3.UP * 7.0, at, 0.4):
			Sfx.play(self, "marble_hit", p + Vector3.UP, 1.0, 1.0, 34.0, 0.06)

## (a bot: the map's escape_for) where to step to when it's in the lane with a marble coming, else INF
func danger_for(f: Node3D) -> Vector3:
	var u := _lot()
	if u < 0.0:
		return Vector3.INF
	var p := f.global_position
	var dir := (end - foot).normalized()
	var m := dir.dot(p - foot)
	var on := foot + dir * m
	var off := Vector3(p.x - on.x, 0.0, p.z - on.z)
	if p.y > foot.y + 1.5 or m < -1.0 or m > foot.distance_to(end) + 1.0 or off.length() > R + 0.9:
		return Vector3.INF
	for i in COUNT:
		var came := (u - GAP * i - DROP) * SPEED   # metres along the lane that marble is (under 0: still on its way down)
		if came < m + R + 0.5 and m - came < SPEED * AHEAD:
			var side := Vector3(-dir.z, 0.0, dir.x)
			return on + (off.normalized() if off.length() > 0.2 else side) * (R + 2.5)
	return Vector3.INF
