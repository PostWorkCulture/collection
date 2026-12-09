extends CanvasLayer
## "Who got you" and the kill-cam (AAA phase 6; Pete, 25 Nov: a kill-cam or "who got you" card). When you're
## eliminated, the camera stays on your body a moment, then swings round from where you fell to whoever got you and
## zooms in on them (drawn through walls in white while it does) until you respawn. A card low in the middle says who:
## "Eliminated by", their name, what they got you with, their stars and health, and a gold line filling to the respawn.
## With nobody to blame (your own mine, bleeding out) it just says Eliminated. In the menus' look (ui/ui_style.gd).

const UI := preload("res://ui/ui_style.gd")
const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const RED := Color(1.0, 0.36, 0.32)
const CAM_AFTER := 0.8      # seconds on your body before the camera turns to them
const SEE_THROUGH := Color(1, 1, 1, 0.75)

var player: Node
var game: Node
var on := false
var killer: Node = null
var _t := 0.0
var _respawn := 3.0
var _cam: Camera3D
var _cam_on := false
var _box: PanelContainer
var _eyebrow: Label
var _name: Label
var _facts: HBoxContainer
var _weapon: Label
var _stars: Label
var _hp: Label
var _hp_bar: ColorRect
var _fill: ColorRect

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
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_box.add_child(v)
	_eyebrow = _label(v, "", 13, RED, UI.spaced(UI.text(600), 3))
	_gap(v, 6)
	_name = _label(v, "", 64, UI.WHITE, UI.tight(UI.title(), -12, -9))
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
		_eyebrow.text = "ELIMINATED BY"
		_eyebrow.add_theme_color_override("font_color", UI.col("them"))
		_name.text = String(src.display_name).to_upper()
		_weapon.text = ""
	elif killer:
		_eyebrow.text = "ELIMINATED BY"
		_eyebrow.add_theme_color_override("font_color", UI.col("them"))
		_name.text = String(killer.display_name).to_upper()
		var id: String = killer.current_weapon()
		var skin: String = killer.bat_skin if id == "bat" else killer.gun_skin
		var sk: String = String(WeaponModel.SKIN_NAMES.get(skin, "")) if id != "fists" else ""
		_weapon.text = (((sk + " ") if sk != "" else "") + String(Weapons.stat(id).name)).to_upper()
		_weapon.add_theme_color_override("font_color", UI.GOLD if skin == "gold" and sk != "" else UI.WHITE)
	else:
		_eyebrow.text = "YOU WERE"
		_name.text = "ELIMINATED"
	_facts.visible = killer != null
	_refresh()
	_box.modulate.a = 0.0
	var tw := _box.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_box, "modulate:a", 1.0, 0.3)

## their stars and health as they are now, and the line to the respawn
func _refresh() -> void:
	_fill.anchor_right = clampf(1.0 - float(player.respawn_t) / _respawn, 0.0, 1.0)
	if killer and is_instance_valid(killer):
		_stars.text = ("%d PTS" % int(game.score_of(killer))) if game and game.get("king") else "★ %d" % int(killer.stars)
		var hp: float = float(killer.hp) if killer.alive and not killer.downed else 0.0
		_hp.text = "HP %d" % ceili(hp) if killer.alive and not killer.downed else ("DOWN" if killer.alive else "OUT")
		_hp_bar.size.x = 90.0 * clampf(hp / 100.0, 0.0, 1.0)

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
