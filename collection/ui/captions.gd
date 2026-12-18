extends CanvasLayer
## Subtitles (AAA phase 6 settings extras; Settings → Sound → Subtitles, off by default). The game has no speech, so
## they name the sounds you'd otherwise only hear, and which way they are: gunfire, a shotgun, a crossbow, a rocket
## launched, bat hits, an explosion (a mine or a rocket), a stun grenade, glass breaking, someone going down or eliminated, a star humming nearby, the gong (by what it marks),
## the alarm, the crown, the jail's bars, the ping (NAMES). Low in the
## middle, above the controls line, up to four lines in the menus' look; each fades 2.4 s after its sound, and the same
## sound from the same way just stays up. Your own shots and swings aren't captioned.

const Sfx := preload("res://audio/sfx.gd")
const UI := preload("res://ui/ui_style.gd")
const STAY := 2.4
const BASE := 186.0        # px up from the bottom: clear of the cash-in bar's top (178); lifted over Hide & Seek's news cards
                           # while any are up (16 Dec, review: they sat on each other)
const MAX_LINES := 4
const HEARD := 0.75        # captioned within this share of a sound's range (where it's still plainly heard)
const NAMES := {
	"smgnova": "Gunfire", "shot_mp5": "Gunfire", "shot_uzi": "Gunfire", "shot_vector": "Gunfire", "shot_p90": "Gunfire", "shot_ump": "Gunfire", "shot_sting": "Gunfire", "shot_aug": "Gunfire", "pistol": "Gunfire", "pistol_shot": "Gunfire", "revolver_shot": "Gunfire", "akm": "Gunfire", "m4": "Gunfire", "hdr": "Sniper shot", "kar": "Sniper shot", "paint_shot": "Paint shot", "crossbow": "Crossbow", "swordhit": "Bat hit", "fisthit": "Punch",
	"spas": "Shotgun", "rpg": "Rocket launched", "explode": "Explosion", "stun": "Stun grenade", "smash": "Glass breaking", "down": "Someone going down",
	"kill": "Someone eliminated", "gong": "Gong", "stun_ring": "Ears ringing",
	# (18 Dec, the review's S3) the gong by what it marks (audio/sfx.gd gong())
	"gong_minute": "Gong: one minute left", "gong_overtime": "Gong: overtime", "gong_marked": "Gong: someone has 8 stars",
	"gong_shop": "Gong: the shop moved", "gong_hill": "Gong: the Hill moved", "gong_win": "Gong: match won",
	"gong_round": "Gong: round starts", "gong_round_end": "Gong: round over", "gong_jail": "Gong: the jail broken open",
	"gong_crate": "Gong: the golden crate is out",
	"paint_splat": "Paint splat",   # (18 Dec, the review's S4)
	"star_last": "Tenth star taken", "cash_in": "Cashing in", "cash_fail": "Cash-in stopped",
	"aim_a": "Aimed at", "aim_b": "Aimed at", "aim_c": "Aimed at", "aim_d": "Aimed at",
	"dragon_roar": "Dragon roaring", "dragon_fire": "Dragon breathing fire", "dragon_snore": "Snoring",
	# (17 Dec, a review: these carried news with no caption) the 10-star and 90-point siren, King of the Hill's crown,
	# Hide & Seek's jail bars, and the ping (a refill, a tag, a catch, the jail's lock under attack, the reveal). Not
	# the countdown's beats, which the big 3-2-1 shows, nor the Hill's tick, which only the king hears, over their points
	"alarm_ten": "Alarm", "crown_take": "Crown taken", "crown_lost": "Crown dropped", "crown_home": "Crown appears",
	"bar_clang1": "Jail bars clanging", "bar_clang2": "Jail bars clanging", "bing": "Ping",
	"nearmiss": "Bullet whizzing past",   # (18 Dec)
	"stars_dropped": "Stars dropped",     # (18 Dec: told by collection_game.gd _drop_run; its dings alone are a star taken)
	# (18 Dec) Toybox's toys that harm: each one's warning, and its hit. Not the robot's footfalls (once a second)
	"robot_raise": "Robot about to stamp", "robot_stamp": "Robot stamping", "jack_tune": "Jack-in-the-box winding up",
	"jack_pop": "Jack-in-the-box springing", "truck_hit": "Truck hitting someone", "marble_hit": "Marble hitting someone",
	"marbles_roll": "Marbles rolling",   # (told by toys/marbles.gd as a lot sets off: its rumble is a loop)
}

var player: Node
var game: Node
var lines: Array = []       # [key, Label panel, time left] (also read by the checks)
var _box: VBoxContainer
var _hum_t := 0.0

func _ready() -> void:
	layer = 2
	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.add_theme_constant_override("separation", 6)
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -300
	_box.offset_right = 300
	_box.offset_top = -BASE - 30.0
	_box.offset_bottom = -BASE
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_box)
	Sfx.listener = _heard

func _exit_tree() -> void:
	if Sfx.listener == Callable(self, "_heard"):
		Sfx.listener = Callable()

func setup(p: Node, g: Node) -> void:
	player = p
	game = g

## a sound just played (audio/sfx.gd): pos is Vector3.INF for a sound that isn't anywhere (the gong)
func _heard(snd: String, pos: Vector3, range: float) -> void:
	if not Settings.subtitles or not NAMES.has(snd) or player == null:
		return
	if game and String(game.get("state")) == "won":   # (the results are up: the win's own sting isn't news)
		return
	var dir := ""
	if pos != Vector3.INF:
		var me: Vector3 = player.global_position
		if pos.distance_to(me) < 2.5:   # (you, or right on top of you: you can see it)
			return
		if pos.distance_to(_ear()) > range * HEARD:
			return
		dir = _way(pos)
	show_line(String(NAMES[snd]), dir)

## put up a caption (or keep the same one up)
func show_line(what: String, dir: String) -> void:
	var key := what + "|" + dir
	for l in lines:
		if l[0] == key:
			l[2] = STAY
			(l[1] as Control).modulate.a = 1.0
			return
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.015, 0.015, 0.02, 0.72)
	s.set_corner_radius_all(3)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 5
	s.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	_label(h, what, 16, UI.WHITE, UI.text(500))
	if dir != "":
		_label(h, dir.to_upper(), 11, Color(1, 1, 1, 0.55), UI.spaced(UI.text(600), 2)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_box.add_child(p)
	lines.append([key, p, STAY])
	while lines.size() > MAX_LINES:
		(lines[0][1] as Node).queue_free()
		lines.remove_at(0)

func _process(dt: float) -> void:
	visible = Settings.subtitles and (player == null or player.alive)   # (out: the "who got you" card is in that spot)
	var news := get_tree().get_first_node_in_group("hud_news") as Control
	var lift := BASE
	if news and news.is_visible_in_tree() and news.get_child_count() > 0:
		lift = maxf(BASE, 150.0 + news.size.y + 12.0)
	_box.offset_bottom = -lift
	_box.offset_top = -lift - 30.0
	for i in range(lines.size() - 1, -1, -1):
		var l: Array = lines[i]
		l[2] -= dt
		(l[1] as Control).modulate.a = clampf(l[2] / 0.4, 0.0, 1.0)
		if l[2] <= 0.0:
			(l[1] as Node).queue_free()
			lines.remove_at(i)
	# a star humming close by (the hum loops, so it's checked here rather than as it plays)
	_hum_t -= dt
	if _hum_t <= 0.0 and Settings.subtitles and game and player and player.alive:
		_hum_t = 0.5
		var best: Node3D = null
		var bd := 9.0   # (the hum carries 11 m and is faint past about 9)
		for s in game.stars + game.drops + game.bonus:
			if is_instance_valid(s) and s is Node3D and s.visible and bool(s.active):
				var d: float = (s as Node3D).global_position.distance_to(_ear())
				if d < bd:
					bd = d
					best = s
		if best:
			show_line("Star humming", _way(best.global_position + Vector3.UP))

## where you hear from: the camera
func _ear() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else (player.global_position as Vector3)

## which way a sound is from where you're looking: ahead, behind, left, right, above or below
func _way(pos: Vector3) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return ""
	var to := pos - cam.global_position
	if to.y > 3.5 and Vector2(to.x, to.z).length() < absf(to.y) * 2.5:
		return "above"
	if to.y < -3.5 and Vector2(to.x, to.z).length() < absf(to.y) * 2.5:
		return "below"
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	var a := atan2(to.dot(right), to.dot(Vector3(fwd.x, 0, fwd.z).normalized()))
	if absf(a) < PI * 0.25:
		return "ahead"
	if absf(a) > PI * 0.75:
		return "behind"
	return "right" if a > 0.0 else "left"

func _label(parent: Node, text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
