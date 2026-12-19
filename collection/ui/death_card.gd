extends CanvasLayer
## "Who got you" and the kill-cam (AAA phase 6; Pete, 25 Nov: a kill-cam or "who got you" card). When you're
## eliminated, the camera stays on your body a moment, then swings round from where you fell to whoever got you and
## zooms in on them (drawn through walls in white while it does) until you respawn. A card low in the middle says who:
## a line (see below; "Eliminated by" until 10 Dec), their name, what they got you with, their stars and health, and a
## gold line filling to the respawn.
## With nobody to blame (your own mine, bleeding out) it just says Eliminated. In the menus' look (ui/ui_style.gd).
## (Pete, 10 Dec: "show what weapons/throwables they have as well as how many kills they have and what the current
## kills score is between you") under that, what they carry (the bat, their gun and its ammo, mines and stun grenades),
## their kills this match, and the head-to-head: how many times you've got them against how many they've got you.
## (Pete, 10 Dec: "Instead of eliminated, alternate kill msgs to: ...") the card's line is one of his thirteen, never the
## same one twice running: seven ending in "by" sit over their name ("YOU GOT COOKED BY / KITTY"), two follow it
## ("KITTY / TURNED IT UP A NOTCH"), and four with no name in them sit over it; those four are also what it says over
## ELIMINATED when there's nobody to blame. "Was one shot, you were 0" only comes up when it's true (ONE_SHOT_HP).
## (Pete, 10 Dec: "Death cards should have your opponents face profile on it too") their face in a round red-rimmed
## frame left of the line and name: the HUD's own kind of portrait (ui/portrait.gd), made the first time each
## opponent gets you and kept for the match. No face for the dragon or with nobody to blame.

const UI := preload("res://ui/ui_style.gd")
const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const Portrait := preload("res://ui/portrait.gd")
const Hud := preload("res://ui/hud.gd")
const FACE_PX := 92
const RED := Color(1.0, 0.36, 0.32)
const CAM_AFTER := 0.8      # seconds on your body before the camera turns to them
const SEE_THROUGH := Color(1, 1, 1, 0.75)
const LINES_BY: Array[String] = ["YOU GOT COOKED BY", "YOU GOT CRUSHED BY", "YOU GOT CAUGHT LACKING BY", "YOU GOT SMASHED BY",
	"YOU GOT DEALT WITH BY", "PREPPED, COOKED & SERVED BY", "YOU GOT OWNED BY"]
const LINES_OPEN: Array[String] = ["YOU TRIED, YOU FAILED...", "WHAT EVEN WAS THAT?", "I MEAN, YOU TRIED RIGHT?", "FEEL THE BURN"]
const LINES_AFTER: Array[String] = ["TURNED IT UP A NOTCH", "WAS ONE SHOT, YOU WERE 0"]
const ONE_SHOT_HP := 30.0   # "was one shot" needs them this low or lower when they got you
static var _line_last := ""

var player: Node
var game: Node
var on := false
var killer: Node = null
var _t := 0.0
var _respawn := 3.0
var _cam: Camera3D
var _cam_on := false
var _box: PanelContainer
var line := ""             # the line it's showing (the checks)
var line_after := false    # whether that line follows their name
var _face: TextureRect
var _faces := {}           # character id → its Portrait, made the first time they get you
var face_of := ""          # whose face it's showing ("" for none; the checks)
var _eyebrow: Label
var _eyebrow_box: VBoxContainer
var _after: Label
var _after_box: VBoxContainer
var _name: Label
var _facts: HBoxContainer
var _weapon: Label
var _stars: Label
var _hp: Label
var _hp_bar: ColorRect
var _fill: ColorRect
var _more: VBoxContainer   # what they carry, their kills and the head-to-head (Pete, 10 Dec)
var _kit: Label
var _kills: Label
var _h2h_you: Label
var _h2h_them: Label

func _ready() -> void:
	layer = 3
	_cam = Camera3D.new()
	_cam.near = 0.05
	add_child(_cam)
	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	_box = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.84)
	st.border_color = Color(1, 1, 1, 0.08)
	st.border_width_top = 1
	st.set_corner_radius_all(3)
	st.content_margin_left = 30
	st.content_margin_right = 30
	st.content_margin_top = 20
	st.content_margin_bottom = 0
	_box.add_theme_stylebox_override("panel", st)
	_box.custom_minimum_size.x = 520
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -260
	_box.offset_right = 260
	_box.offset_top = -268
	_box.offset_bottom = -132
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH   # (a long name with the face widens it evenly)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_box.add_child(v)
	var head := HBoxContainer.new()   # their face, then the line and their name
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(FACE_PX, FACE_PX)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_SCALE
	_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	var fsh := Shader.new()
	fsh.code = Hud.FACE_SHADER
	fm.shader = fsh
	_face.material = fm
	_face.visible = false
	head.add_child(_face)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(hv)
	_eyebrow_box = VBoxContainer.new()
	_eyebrow_box.add_theme_constant_override("separation", 0)
	hv.add_child(_eyebrow_box)
	_eyebrow = _label(_eyebrow_box, "", 15, RED, UI.spaced(UI.text(600), 3))
	_gap(_eyebrow_box, 6)
	_name = _label(hv, "", 64, UI.WHITE, UI.tight(UI.title(), -12, -9))
	_after_box = VBoxContainer.new()   # a line that follows their name
	_after_box.add_theme_constant_override("separation", 0)
	hv.add_child(_after_box)
	_gap(_after_box, 11)
	_after = _label(_after_box, "", 15, RED, UI.spaced(UI.text(600), 3))
	_gap(v, 10)
	_facts = HBoxContainer.new()
	_facts.add_theme_constant_override("separation", 26)
	v.add_child(_facts)
	_weapon = _label(_facts, "", 14, UI.WHITE, UI.spaced(UI.text(600), 2))
	_stars = _label(_facts, "", 14, UI.GOLD, UI.spaced(UI.text(600), 2))
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	_facts.add_child(hp_row)
	_hp = _label(hp_row, "", 14, Color(1, 1, 1, 0.8), UI.spaced(UI.text(600), 2))
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.16)
	track.custom_minimum_size = Vector2(90, 3)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(track)
	_hp_bar = ColorRect.new()
	_hp_bar.color = UI.WHITE
	_hp_bar.size = Vector2(90, 3)
	track.add_child(_hp_bar)
	# (Pete, 10 Dec) what they carry, their kills and your score against each other, under a hairline
	_more = VBoxContainer.new()
	_more.add_theme_constant_override("separation", 0)
	v.add_child(_more)
	_gap(_more, 14)
	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.1)
	rule.custom_minimum_size = Vector2(0, 1)
	_more.add_child(rule)
	_gap(_more, 12)
	var kit_row := HBoxContainer.new()
	kit_row.add_theme_constant_override("separation", 14)
	_more.add_child(kit_row)
	_label(kit_row, "CARRYING", 11, UI.DIM, UI.spaced(UI.text(600), 3)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kit = _label(kit_row, "", 14, UI.WHITE, UI.spaced(UI.text(600), 2))
	_gap(_more, 10)
	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 14)
	_more.add_child(score_row)
	_label(score_row, "KILLS", 11, UI.DIM, UI.spaced(UI.text(600), 3)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kills = _label(score_row, "", 14, UI.WHITE, UI.spaced(UI.text(600), 2))
	var sp := Control.new()
	sp.custom_minimum_size.x = 14
	score_row.add_child(sp)
	_label(score_row, "YOU V THEM", 11, UI.DIM, UI.spaced(UI.text(600), 3)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_h2h_you = _label(score_row, "", 14, UI.col("you"), UI.spaced(UI.text(600), 2))
	_label(score_row, "–", 14, UI.DIM, UI.spaced(UI.text(600), 2))
	_h2h_them = _label(score_row, "", 14, UI.col("them"), UI.spaced(UI.text(600), 2))
	_gap(v, 18)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	_label(foot, "RESPAWNING", 11, Color(1, 1, 1, 0.5), UI.spaced(UI.text(600), 3))
	_gap(v, 10)
	var line := ColorRect.new()   # the gold line filling to the respawn, along the bottom edge of the card
	line.color = Color(1, 1, 1, 0.1)
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	_fill = ColorRect.new()
	_fill.color = UI.GOLD
	_fill.anchor_bottom = 1.0
	line.add_child(_fill)
	visible = false

func _label(parent: Node, text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _gap(parent: Node, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

func setup(p: Node, g: Node) -> void:
	player = p
	game = g
	player.died.connect(_on_died)
	player.respawned.connect(_end)

func _on_died(src: Node) -> void:
	killer = src if src != null and is_instance_valid(src) and src != player and src.has_method("current_weapon") else null
	_t = 0.0
	_respawn = maxf(0.5, float(player.respawn_t))
	_cam_on = false
	on = true
	visible = true
	if killer == null and src != null and is_instance_valid(src) and src != player and "display_name" in src:
		# not a player: the Fort cave's dragon (its name, no stars, health or kill cam)
		_pick_line(true, INF)
		_name.text = String(src.display_name).to_upper()
		_weapon.text = ""
	elif killer:
		_pick_line(true, float(killer.hp) if killer.alive and not killer.downed else 0.0)
		_name.text = String(killer.display_name).to_upper()
		var id: String = killer.current_weapon()
		var skin: String = killer.bat_skin if id == "bat" else killer.gun_skin
		var sk: String = String(WeaponModel.SKIN_NAMES.get(skin, "")) if id != "fists" else ""
		_weapon.text = (((sk + " ") if sk != "" else "") + String(Weapons.stat(id).name)).to_upper()
		_weapon.add_theme_color_override("font_color", UI.GOLD if skin == "gold" and sk != "" else UI.WHITE)
	else:
		_pick_line(false, 0.0)
		_name.text = "ELIMINATED"
	for l: Label in [_eyebrow, _after]:
		l.add_theme_color_override("font_color", UI.col("them"))
	_show_face()
	_eyebrow.text = "" if line_after else line
	_eyebrow_box.visible = not line_after
	_after.text = line if line_after else ""
	_after_box.visible = line_after
	_facts.visible = killer != null
	_more.visible = killer != null
	if killer:
		_h2h_you.add_theme_color_override("font_color", UI.col("you"))
		_h2h_them.add_theme_color_override("font_color", UI.col("them"))
	_refresh()
	_box.modulate.a = 0.0
	var tw := _box.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_box, "modulate:a", 1.0, 0.3)

## their face, when it was a player with a model: their portrait is built the first time (it settles and freezes in
## under half a second, as the card fades in) and kept
func _show_face() -> void:
	face_of = ""
	if killer and killer.get("model") != null and String(killer.model.get("id")) != "":
		var cid := String(killer.model.get("id"))
		var pt: Portrait = _faces.get(cid)
		if pt == null:
			pt = Portrait.new()
			add_child(pt)
			pt.build(cid)
			_faces[cid] = pt
		if pt.ok:
			_face.texture = pt.get_texture()
			(_face.material as ShaderMaterial).set_shader_parameter("ring", UI.col("them"))
			face_of = cid
	_face.visible = face_of != ""

## this death's line: any of the thirteen with someone to name (`hp`: what they had left), else one of the four with no
## name in them; not the one shown last time
func _pick_line(named: bool, hp: float) -> void:
	var pool: Array[String] = []
	pool.append_array(LINES_OPEN)
	if named:
		pool.append_array(LINES_BY)
		pool.append(LINES_AFTER[0])
		if hp <= ONE_SHOT_HP:
			pool.append(LINES_AFTER[1])
	pool.erase(_line_last)
	line = pool.pick_random()
	_line_last = line
	line_after = line in LINES_AFTER

## their stars and health as they are now, and the line to the respawn
func _refresh() -> void:
	_fill.anchor_right = clampf(1.0 - float(player.respawn_t) / _respawn, 0.0, 1.0)
	if killer and is_instance_valid(killer):
		_stars.text = ("%d PTS" % int(game.score_of(killer))) if game and game.get("king") else "★ %d" % int(killer.stars)
		if game and game.get("splat"):   # (Splat Snipers: their eliminations)
			_stars.text = "%d ELIMS" % int(game.score_of(killer))
		elif game and game.get("race"):   # (Kill Race: their points of 20, and their streak if they're on one)
			var st: int = int(killer.streak)
			_stars.text = "%d / %d PTS" % [int(game.score_of(killer)), int(game.score_goal())] + (("  ·  STREAK %d" % st) if st >= 2 else "")
		var hp: float = float(killer.hp) if killer.alive and not killer.downed else 0.0
		_hp.text = "HP %d" % ceili(hp) if killer.alive and not killer.downed else ("DOWN" if killer.alive else "OUT")
		_hp_bar.size.x = 90.0 * clampf(hp / 100.0, 0.0, 1.0)
		_kit.text = kit_text(killer)
		_kills.text = str(int(killer.kills))
		_h2h_you.text = str(int(killer.killed_by.get(player.get_instance_id(), 0)))     # you got them
		_h2h_them.text = str(int(player.killed_by.get(killer.get_instance_id(), 0)))    # they got you

## what someone carries, for the card: "BAT · LAVA UMP 46 · 2 MINES · 1 STUN" (an emptied gun kept for the shop reads 0)
static func kit_text(f: Node) -> String:
	var bits: Array[String] = []
	if bool(f.has_bat):
		bits.append("BAT")
	var gid: String = f.gun_id
	var gammo: int = int(f.ammo)
	var gskin: String = f.gun_skin
	if gid == "" and not (f.empty_gun as Array).is_empty():
		gid = String(f.empty_gun[0])
		gskin = String(f.empty_gun[1])
		gammo = 0
	if gid != "":
		var sk: String = String(WeaponModel.SKIN_NAMES.get(gskin, ""))
		bits.append((((sk + " ") if sk != "" else "") + String(Weapons.stat(gid).name)).to_upper() + " %d" % gammo)
	if int(f.mines) > 0:
		bits.append("%d MINE%s" % [int(f.mines), "S" if int(f.mines) > 1 else ""])
	if int(f.stuns) > 0:
		bits.append("%d STUN%s" % [int(f.stuns), "S" if int(f.stuns) > 1 else ""])
	return "  ·  ".join(bits) if not bits.is_empty() else "NOTHING"

func _process(dt: float) -> void:
	if not on:
		return
	_t += dt
	_refresh()
	if killer == null or not is_instance_valid(killer) or game == null or game.state != "fight":
		return
	if not _cam_on and _t >= CAM_AFTER:
		var from := get_viewport().get_camera_3d()
		if from:
			_cam.global_transform = from.global_transform
			_cam.fov = from.fov
		_cam.current = true
		_cam_on = true
		_see_through(true)
	if _cam_on:
		# from where you fell, looking at them; closer in the further off they are, so they fill about 60% of the height,
		# framed above the card (the view is aimed low on them, so they stand in its upper part)
		var aim: Vector3 = (killer.global_position as Vector3) + Vector3.UP * 0.65
		# (a little above and behind where you fell, so the stars you dropped there don't fill the view)
		var at: Vector3 = player.global_position
		var back := Vector3(at.x - aim.x, 0.0, at.z - aim.z).normalized() * 0.9
		var eye: Vector3 = at + back + Vector3.UP * 2.0
		var d := eye.distance_to(aim)
		if d < 2.6:
			eye = aim + (eye - aim).normalized() * 2.6 if d > 0.01 else aim + Vector3(0, 0.5, 2.6)
			d = 2.6
		var want := Transform3D(Basis(), eye).looking_at(aim, Vector3.UP)
		var k := 1.0 - exp(-dt * 4.0)
		_cam.global_transform = _cam.global_transform.interpolate_with(want, k)
		_cam.fov = lerpf(_cam.fov, clampf(rad_to_deg(2.0 * atan(1.85 / d)), 12.0, 60.0), k)

## while the camera is on them they show through walls, in white (marked players are red); put back afterwards
func _see_through(yes: bool) -> void:
	if killer == null or not is_instance_valid(killer) or killer.model == null:
		return
	if yes:
		for m in killer.model._mats:
			var mat := m as BaseMaterial3D
			mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
			mat.stencil_color = SEE_THROUGH
	else:
		killer.model.set_marked(bool(killer.marked))   # back to red through walls if they're marked, else nothing

func _end() -> void:
	if not on:
		return
	on = false
	_see_through(false)
	if _cam_on and _cam.current and player.is_inside_tree():
		player.cam.current = true
	_cam_on = false
	var tw := _box.create_tween()
	tw.tween_property(_box, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func(): visible = on)
