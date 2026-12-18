extends Control
## What came out of the crate (Pete, 4 Dec: pickups in crates "that explode on collection and reveal your item spinning
## round on screen briefly"): when your crate bursts, the item pops up below the crosshair, spinning round, with
## its name under it; after a moment it shrinks away towards your weapon, bottom right. hud.gd makes one and hands it
## the match; it listens for collection_game's item_revealed. (Pete, 18 Dec, the review's P9: smaller and lower, clear of
## what you're aiming at, and not at all if you were hit in the last 2 s: mid-fight it covered the view for 1.5 s.)

const UI := preload("res://ui/ui_style.gd")
const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const ItemView := preload("res://crates/item_view.gd")
const PX := 190             # the picture, on a 1080 p screen (300 until 18 Dec)
const DOWN := 290.0         # its middle this far under the crosshair (150, its top on the crosshair, until 18 Dec)
const HIT_QUIET := 2.0      # none if you were hit this recently
const POP := 0.2            # pops in
const HOLD := 1.25          # then sits, spinning
const AWAY := 0.35          # then shrinks away
const NAMES := {"mine": "PROXIMITY MINE", "stun": "STUN GRENADE", "boost": "SPEED BOOST", "bat": "BAT"}
const GLOW_SHADER := """
shader_type canvas_item;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	COLOR = vec4(0.03, 0.035, 0.045, 0.42 * smoothstep(1.0, 0.2, r));
}
"""

var player: Node = null
var shown := 0              # (the checks) reveals shown
var skipped := 0            # and left out, mid-fight
var _view: SubViewport
var _pic: TextureRect
var _glow: ColorRect
var _name: Label
var _t := -1.0

func setup(game: Node, p: Node) -> void:
	player = p
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow = ColorRect.new()
	var gm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GLOW_SHADER
	gm.shader = sh
	_glow.material = gm
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	_name = Label.new()
	_name.add_theme_font_override("font", UI.spaced(UI.text(600), 2))
	_name.add_theme_font_size_override("font_size", 15)
	_name.add_theme_color_override("font_color", Color(1, 1, 1))
	_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_name.add_theme_constant_override("shadow_offset_y", 1)
	_name.add_theme_constant_override("shadow_outline_size", 3)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	visible = false
	# (8 Dec) one picture kept for the match, drawn once now so its render targets exist before the first crate
	_view = ItemView.new()
	add_child(_view)
	_view.call("build", "bat", "", "classic", 256, true)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.set_process(false)
	if game and game.has_signal("item_revealed"):
		game.item_revealed.connect(_on_revealed)

func _on_revealed(f: Node, kind: String, id: String, skin: String) -> void:
	if f != player:
		return
	if player.has_method("_now") and float(player._now()) - float(player.get("last_hurt")) < HIT_QUIET:
		skipped += 1   # (the weapon card already shows what came out)
		return
	if _view == null:
		_view = ItemView.new()
		add_child(_view)
	_view.call("build", kind, id, skin, 256, true)
	_pic.texture = _view.get_texture()
	var nm: String = NAMES.get(kind, "")
	if nm == "":
		var sk: String = WeaponModel.SKIN_NAMES.get(skin, "")
		nm = ((sk + " ") if sk != "" else "") + String(Weapons.stat(id).name)
	_name.text = nm.to_upper()
	_t = 0.0
	shown += 1
	visible = true

func _process(dt: float) -> void:
	if _t < 0.0:
		return
	_t += dt
	var vs := get_viewport_rect().size
	var u := vs.y / 1080.0
	var s := 1.0
	var a := 1.0
	var c := Vector2(vs.x * 0.5, vs.y * 0.5 + DOWN * u)
	if _t < POP:   # a quick overshoot
		var k := _t / POP
		s = lerpf(0.35, 1.0, k) + sin(k * PI) * 0.18
	elif _t > POP + HOLD:
		var k := clampf((_t - POP - HOLD) / AWAY, 0.0, 1.0)
		k = k * k
		s = lerpf(1.0, 0.3, k)
		a = 1.0 - k
		c = c.lerp(Vector2(vs.x - 220.0 * u, vs.y - 110.0 * u), k)
	var px := PX * u * s
	_pic.size = Vector2(px, px)
	_pic.position = c - _pic.size * 0.5
	_pic.modulate.a = a
	_glow.size = Vector2(px, px) * 1.5
	_glow.position = c - _glow.size * 0.5
	_glow.modulate.a = a
	_name.size = Vector2(400.0 * u, 24.0 * u)
	_name.position = c + Vector2(-200.0 * u, px * 0.42)
	_name.modulate.a = a if _t > POP * 0.5 else 0.0
	if _t > POP + HOLD + AWAY:
		_t = -1.0
		visible = false
		if _view:   # (kept, just not drawn)
			_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_view.set_process(false)
