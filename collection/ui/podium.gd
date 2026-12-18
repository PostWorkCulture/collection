extends "res://ui/studio.gd"
## The win podium (AAA phase 6; Pete, 25 Nov: a win podium). After a cash-in, main.gd cuts from the winner's moment in
## the house to the dark studio (ui/studio.gd): the winner on the tall middle step, celebrating and then dancing, and
## the next two (most stars, then kills) on the steps either side, each in a pose. The steps are dark stone with a gold
## edge and their place on the front. The camera eases in slowly.

const UI := preload("res://ui/ui_style.gd")
const AT := Vector3(60, -300, 0)   # where the podium stands (away from the line-up's spot)
## each place: x, step height, the light on them
const PLACES := [[0.0, 0.9, 20.0], [-1.85, 0.6, 12.0], [1.85, 0.38, 10.0]]
const SHIFT := 1.05                # the camera sits this far left of the middle, so the podium stands right of the text
# (the winner celebrates and dances, second and third pose: each in their own way, CharacterModel.SIGNATURE, 18 Dec)

var running := false
var _stands: Array = []
var _models: Array = []
var _t := 0.0

## put up to three fighters on it (the winner first) and show it from its own camera
func show_for(top: Array) -> void:
	position = AT
	_room(0.0, -5.5, 1.4)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.045, 0.045, 0.05)
	stone.roughness = 0.38
	var gold := StandardMaterial3D.new()
	gold.albedo_color = UI.GOLD
	gold.metallic = 1.0
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = UI.GOLD
	gold.emission_energy_multiplier = 0.25
	for i in mini(top.size(), 3):
		var x: float = PLACES[i][0]
		var h: float = PLACES[i][1]
		var box := BoxMesh.new()
		box.size = Vector3(1.7, h, 1.5)
		_mesh(box, stone, Vector3(x, h * 0.5, 0), Vector3.ZERO)
		var edge := BoxMesh.new()
		edge.size = Vector3(1.7, 0.025, 0.025)
		_mesh(edge, gold, Vector3(x, h - 0.0125, 0.75), Vector3.ZERO)
		var f: Node = top[i]
		_text(str(i + 1), UI.title(), [150, 110, 80][i], Vector3(x, h * 0.5, 0.752), UI.GOLD if i == 0 else Color(1, 1, 1, 0.8))
		var sm := _character(String(f.character), Vector3(x, h, 0.05))
		if sm.is_empty():
			continue
		_stands.append(sm[0])
		_models.append(sm[1])
		var m: CharacterModel = sm[1]
		var sig := CharacterModel.signature(String(f.character))   # (18 Dec, C13) each their own
		if i == 0:
			m.emote(String(sig.cel), String(sig.dance))
		else:
			m.emote(String(sig.pose))
		var spot := _spot(Color(1.0, 0.95, 0.88), float(PLACES[i][2]), 20.0, i == 0)
		_aim(spot, Vector3(x + 1.2, h + 4.4, 3.4), Vector3(x, h + 1.0, 0.0))
	# the winner: a cool rim from behind and a warm glow on the wall behind them
	_aim(_spot(Color(0.82, 0.88, 1.0), 9.0, 18.0, false), Vector3(-0.8, 4.6, -2.4), Vector3(0, 2.2, 0))
	_aim(_spot(Color(1.0, 0.8, 0.52), 16.0, 46.0, false), Vector3(0.3, 0.3, -2.2), Vector3(0.3, 3.6, -5.5))
	_t = 0.0
	running = true
	_place(0.0)
	cam.current = true

## (Hide & Seek, Pete 16 Dec: "win screen should show all winners on an even platform congratulating each other or
## dancing as a team (no 1st/2nd etc)") the winning team side by side on one low stage with the gold edge and no
## numbers: each turns in to the others and cheers (each a different celebration), then turns out and dances (each a
## different dance). One light on each, as the winner's.
const TEAM_GAP := 1.3              # between them
const TEAM_H := 0.45               # the stage's height
const TEAM_TURN := 3.2             # seconds turned in to the team, cheering, before facing out to dance
var _team := false
var _xs: Array = []
func show_team(team: Array) -> void:
	position = AT
	_room(0.0, -5.5, 1.4)
	_team = true
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.045, 0.045, 0.05)
	stone.roughness = 0.38
	var gold := StandardMaterial3D.new()
	gold.albedo_color = UI.GOLD
	gold.metallic = 1.0
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = UI.GOLD
	gold.emission_energy_multiplier = 0.25
	var n := team.size()
	var w := TEAM_GAP * float(maxi(n - 1, 0)) + 1.7
	var stage := BoxMesh.new()
	stage.size = Vector3(w, TEAM_H, 1.5)
	_mesh(stage, stone, Vector3(0, TEAM_H * 0.5, 0), Vector3.ZERO)
	var edge := BoxMesh.new()
	edge.size = Vector3(w, 0.025, 0.025)
	_mesh(edge, gold, Vector3(0, TEAM_H - 0.0125, 0.75), Vector3.ZERO)
	# (18 Dec, C13) each their own celebration and dance, where no one before them on the stage has it already
	var cels: Array = CharacterModel.CELEBRATIONS.duplicate()
	cels.shuffle()
	var dances: Array = CharacterModel.DANCES.duplicate()
	dances.shuffle()
	var own_c: Array = []
	var own_d: Array = []
	for i in n:
		var sig := CharacterModel.signature(String(team[i].character))
		var c := String(sig.cel)
		var d := String(sig.dance)
		if c in own_c:
			c = ""
			for o in cels:
				if not o in own_c:
					c = o
					break
		if d in own_d:
			d = ""
			for o in dances:
				if not o in own_d:
					d = o
					break
		own_c.append(c if c != "" else cels[i % cels.size()])
		own_d.append(d if d != "" else dances[i % dances.size()])
	for i in n:
		var x := (float(i) - float(n - 1) * 0.5) * TEAM_GAP
		var sm := _character(String(team[i].character), Vector3(x, TEAM_H, 0.05))
		if sm.is_empty():
			continue
		_stands.append(sm[0])
		_models.append(sm[1])
		_xs.append(x)
		(sm[1] as CharacterModel).emote(String(own_c[i]), String(own_d[i]))
		_aim(_spot(Color(1.0, 0.95, 0.88), 14.0, 20.0, i == 0), Vector3(x + 1.0, TEAM_H + 4.4, 3.4), Vector3(x, TEAM_H + 1.0, 0.0))
	_aim(_spot(Color(0.82, 0.88, 1.0), 9.0, 18.0, false), Vector3(-0.8, 4.6, -2.4), Vector3(0, 2.2, 0))
	_aim(_spot(Color(1.0, 0.8, 0.52), 16.0, 46.0, false), Vector3(0.3, 0.3, -2.2), Vector3(0.3, 3.6, -5.5))
	_t = 0.0
	running = true
	_place(0.0)
	cam.current = true

## a line of text on the front of a step, on the studio's layer
func _text(t: String, font: Font, px: int, at: Vector3, col: Color) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = font
	l.font_size = px
	l.pixel_size = 0.0022
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.layers = LAYER
	l.position = at
	add_child(l)

func _process(dt: float) -> void:
	if running:
		_place(dt)

func _place(dt: float) -> void:
	_t += dt
	var k := 1.0 - exp(-_t / 6.0)   # eases in over the first several seconds
	if _team:   # (a wider stage: further back, and the middle of the team a touch left, so all of it shows)
		_aim(cam, Vector3(-SHIFT + 0.25, lerpf(2.1, 1.9, k), lerpf(9.4, 8.4, k)), Vector3(-SHIFT + 0.25, 1.3, 0.0))
	else:
		_aim(cam, Vector3(-SHIFT, lerpf(2.05, 1.85, k), lerpf(8.2, 7.0, k)), Vector3(-SHIFT, 1.45, 0.0))
	for j in _stands.size():
		var s: Stand = _stands[j]
		var m: CharacterModel = _models[j]
		var to_cam := cam.position - s.position
		s.yaw = atan2(to_cam.x, to_cam.z) * 0.5
		if _team and _t < TEAM_TURN and _xs.size() == _stands.size() and _xs.size() > 1:
			# (the team) turned in to the middle of the others, cheering them, then out to the camera to dance
			var mid := 0.0
			for x in _xs:
				mid += float(x)
			mid = (mid - float(_xs[j])) / float(_xs.size() - 1)
			s.yaw = (PI * 0.5 if mid > float(_xs[j]) else -PI * 0.5) * 0.75
		m.body_yaw = lerp_angle(m.body_yaw, s.yaw, minf(1.0, maxf(dt, 0.0) * 4.0)) if dt > 0.0 else s.yaw
		if dt > 0.0:
			m.tick(dt, s)
