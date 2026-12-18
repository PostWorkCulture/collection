extends CanvasLayer
## The first-run tutorial (AAA phase 6; Pete, 25 Nov: a first-run tutorial). Tips through your first match, one card at
## a time on the left, in the menus' look. Four steps in order, each going when you've done it: Move (move and jump),
## Your bat (swing it), Find the stars (take one), then Cash in. Things that happen the first time (a gun, a mine, a stun
## grenade, going down, coming back after dying, someone marked, you marked, ten stars) get a tip of their own as they
## happen, and the step carries on after it. Once the four steps are done, or the match is won, Settings.tips goes off and
## is saved, so it's the first match only; Settings → Gameplay → Tutorial tips turns it back on for the next match.
## King of the Hill has its own (plan_modes.md phase 5), in your first match of it (Settings.tips_king): Move, Your
## bat, Grab the crown (wear it once), Hold it (stand in the gold Hill wearing it); its own tips for someone else
## being king and losing the crown, and the gun, mine, stun, down and back-in tips as in Collection.
## Sniper Splat! has its own too (15 Dec; Settings.tips_splat): Move, Find a sniper (take one from a purple crate),
## Scope and fire (land a hit), Splat them (eliminate someone); its own tips for being hit by paint, the rainbow
## sniper's crate, going down and coming back, and the mine and stun tips as in Collection.

const UI := preload("res://ui/ui_style.gd")
const Maps := preload("res://level/maps.gd")
const Weapons := preload("res://weapons/weapons.gd")
const CORE_COLLECTION := ["move", "bat", "stars", "cash"]
const CORE_KING := ["move", "bat", "crown", "hill"]
const CORE_SPLAT := ["move", "sniper", "scope", "splat"]
const SHOW_FOR := 8.0     # seconds an event tip stays up
const GAP := 0.7          # between one card going and the next coming in
## controller names for the keys (the controls screen's list)
const PAD := {"fire": "RT", "aim": "LT", "jump": "A", "crouch": "B", "interact": "X", "weapon_melee": "RB",
	"weapon_gun": "RB", "use_mine": "D-pad ←", "use_stun": "D-pad →", "emote": "D-pad ↑", "camera_toggle": "Back", "@move": "Left stick"}

var player: Node
var game: Node
var king: Node              # King of the Hill's rules (game.king), or null in Collection
var splat: Node             # Sniper Splat!'s rules (game.splat), or null
var CORE: Array = CORE_COLLECTION
var core_i := 0             # the step you're on (CORE)
var _crowned := false       # (King of the Hill) worn the crown
var _hill_t := 0.0          # seconds in the Hill wearing it
var _was_king := false
var current := ""           # the tip on the card now ("" = none)
var shown: Array[String] = []   # every tip shown so far, in order (for the checks)
var _queue: Array[String] = []  # event tips waiting
var _seen := {}             # event tips already queued once
var _cur_t := 0.0
var _gap_t := 0.0
var _moved := 0.0
var _last := Vector3.INF
var _jumped := false
var _swung := false
var _died := false
var _marked_name := ""
var _finished := false
var _mode_read := false     # the mode's rules read again as the fight starts (see _read_mode)

var _box: PanelContainer
var _eyebrow: Label
var _title: Label
var _body: Label
var _keys: VBoxContainer
var _tw: Tween

func _ready() -> void:
	layer = 2
	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	_box = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.74)
	st.border_color = UI.GOLD   # a gold edge down the left, like the menus' chosen item
	st.border_width_left = 2
	st.set_corner_radius_all(3)
	st.content_margin_left = 24
	st.content_margin_right = 24
	st.content_margin_top = 18
	st.content_margin_bottom = 20
	_box.add_theme_stylebox_override("panel", st)
	_box.custom_minimum_size.x = 400
	_box.anchor_top = 0.5
	_box.anchor_bottom = 0.5
	_box.offset_left = 20
	_box.offset_right = 420
	_box.offset_top = -70
	_box.offset_bottom = -70
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_box.add_child(v)
	_eyebrow = _label(v, "", 11, UI.GOLD, UI.spaced(UI.text(600), 3))
	_gap(v, 6)
	_title = _label(v, "", 40, UI.WHITE, UI.tight(UI.title(), -5, -4))
	_gap(v, 8)
	_body = _label(v, "", 15, Color(1, 1, 1, 0.82), UI.text(400))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 352
	_keys = VBoxContainer.new()
	_keys.add_theme_constant_override("separation", 8)
	v.add_child(_keys)
	_box.modulate.a = 0.0
	_box.visible = false

func setup(p: Node, g: Node) -> void:
	player = p
	game = g
	_read_mode()
	player.hurt.connect(func(_amount, src, _head):
		if splat != null and src != null and src != player:
			_event("painted"))
	player.went_down.connect(func(_src): _event("down"))
	player.died.connect(func(_src): _died = true)
	player.respawned.connect(func():
		if _died:
			_event("respawn"))
	game.leader_marked.connect(func(f: Node):
		if f != player and king == null and splat == null:   # (the king is marked too: that has its own tip)
			_marked_name = String(f.display_name)
			_event("marked_other"))
	game.won.connect(func(_f): _finish())

## which mode's tips these are. Read at setup and again as the fight starts: a match loaded straight into a mode makes
## this before the mode's rules are out (15 Dec: Sniper Splat!'s first match showed Star Hunt's steps).
func _read_mode() -> void:
	king = game.get("king")
	splat = game.get("splat")
	CORE = CORE_KING if king else (CORE_SPLAT if splat else CORE_COLLECTION)

## a tip for something that just happened, once a match
func _event(id: String) -> void:
	if _seen.has(id):
		return
	_seen[id] = true
	_queue.append(id)

func _process(dt: float) -> void:
	if player == null or game == null:
		return
	if not _mode_read and game.state == "fight":
		_mode_read = true
		_read_mode()
	# what you've done towards the steps
	var at: Vector3 = player.global_position
	if _last != Vector3.INF and player.alive:
		var d := Vector2(at.x - _last.x, at.z - _last.z).length()
		if d < 1.0:   # (not a respawn or a portal)
			_moved += d
	_last = at
	if player.in_jump and game.state == "fight":
		_jumped = true
	if float(player.swing_t) > 0.0:
		_swung = true
	if String(player.gun_id) != "" and splat == null:   # (Sniper Splat!: the sniper is a step of its own)
		_event("gun")
	if player.has_mine:
		_event("mine")
	if player.has_stun:
		_event("stun")
	if king:
		if king.holder == player:
			_crowned = true
			if king.in_hill(player):
				_hill_t += dt
		elif _was_king:
			_event("lost")
		_was_king = king.holder == player
		if king.holder != null and king.holder != player and not _seen.has("king_other"):
			_marked_name = String(king.holder.display_name)
			_event("king_other")
	elif splat:
		if splat.rainbow_out and splat.rainbow_taken_by == null:
			_event("rainbow")
	else:
		if int(player.stars) >= 8:
			_event("marked_you")
		if int(player.stars) >= int(game.STARS):
			_event("ten")
	# hidden while you're out (the "who got you" card) and outside the fight
	var up: bool = game.state == "fight" and player.alive
	_box.visible = up and current != ""
	if not up:
		return
	if current != "":
		_cur_t += dt
		if _done(current):
			_close()
		elif current in CORE and not _queue.is_empty():   # something just happened: its tip first, this step after
			_close(false)
		return
	_gap_t -= dt
	if _gap_t > 0.0:
		return
	if not _queue.is_empty():
		_open(_queue.pop_front())
		return
	while core_i < CORE.size() and _done(CORE[core_i], true):   # done while another tip was up
		core_i += 1
	if core_i >= CORE.size():
		_finish()
		return
	_open(CORE[core_i])

## whether a tip has done its job; `ahead` asks before it's shown (steps you've already done are skipped)
func _done(id: String, ahead := false) -> bool:
	match id:
		"move": return (_moved >= 6.0 and _jumped) or (not ahead and _cur_t > 30.0)
		"bat": return _swung or (not ahead and _cur_t > 30.0)
		"stars": return int(player.stars) > 0
		"crown": return _crowned
		"sniper": return Weapons.is_sniper(String(player.gun_id))
		"scope": return int(splat.hits.get(player, 0)) > 0 or (not ahead and _cur_t > 40.0)
		"splat": return int(splat.points(player)) > 0 or (not ahead and _cur_t > 25.0)
		"hill": return _hill_t >= 3.0 or (not ahead and _cur_t > 25.0)
		"cash": return _seen.has("ten") if ahead else _cur_t > 11.0
		"down": return not player.downed and _cur_t > 2.0 or _cur_t > SHOW_FOR
		"ten": return float(game.cash_progress(player)) > 0.0 or _cur_t > 12.0
		_: return _cur_t > SHOW_FOR

func _open(id: String) -> void:
	current = id
	_cur_t = 0.0
	shown.append(id)
	var i := CORE.find(id)
	_eyebrow.text = ("FIRST MATCH · %d / %d" % [i + 1, CORE.size()]) if i >= 0 else "FIRST MATCH · TIP"
	var t: Array = _tip(id)
	_title.text = String(t[0])
	_body.text = String(t[1])
	for c in _keys.get_children():
		_keys.remove_child(c)   # (15 Dec: out now, or the card is sized with the last tip's rows still in it)
		c.queue_free()
	_keys.visible = not (t[2] as Array).is_empty()
	if _keys.visible:
		_gap(_keys, 6)
	for row in t[2]:
		_key_row(row[0], String(row[1]))
	_box.visible = true
	_box.reset_size()
	if _tw:
		_tw.kill()
	_box.modulate.a = 0.0
	_box.position.x = 4.0
	_tw = _box.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_box, "modulate:a", 1.0, 0.35)
	_tw.tween_property(_box, "position:x", 20.0, 0.35)

## the card goes; `step_done` false puts a step back to come again after an event tip
func _close(step_done := true) -> void:
	if step_done and current in CORE and CORE.find(current) == core_i:
		core_i += 1
	current = ""
	_gap_t = GAP
	if _tw:
		_tw.kill()
	_tw = _box.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tw.tween_property(_box, "modulate:a", 0.0, 0.3)
	_tw.tween_property(_box, "position:x", 4.0, 0.3)
	if step_done and core_i >= CORE.size():
		_finish()

## the tutorial's done: off for the next match (saved); event tips still come for the rest of this one
func _finish() -> void:
	if _finished:
		return
	_finished = true
	if king:
		Settings.tips_king = false
	elif splat:
		Settings.tips_splat = false
	else:
		Settings.tips = false
	Settings.save()

## title, text, and rows of [actions, what they do]
func _tip(id: String) -> Array:
	var mp: String = String(game.level.map) if game != null and game.level != null else "mansion"   # (level/maps.gd: each map's own words)
	match id:
		"move" when king != null:
			return ["Move", "The crown waits on its stand " + Maps.text(mp, "crown_where_long") + ". Get there first.",
				[[["@move"], "Move"], [["jump"], "Jump, and again in the air"], [["crouch"], "Crouch"]]]
		"crown":
			return ["Grab the crown", "Run into it to wear it. Knocked off a king, it turns up somewhere else: a gold marker shows where 10 seconds later.", []]
		"hill":
			return ["Hold it", "You score 1 point a second wearing it, 2 in the gold Hill: get in the ring. The Hill moves every minute. Everyone sees you through walls, so keep moving: 20 seconds in one place outside the Hill and it slips off.", []]
		"king_other":
			return ["%s is king" % _marked_name, "They show through walls and on your minimap. Put them down and the crown flies off and turns up somewhere else: find it first.", []]
		"lost":
			return ["Crown lost", "It flew off and turned up somewhere else on the map. Anyone can grab it. After 10 seconds it flashes up on the minimap.", []]
		"down" when king != null:
			return ["You're down", "Crawl to cover: you're back up in 5 seconds unless someone finishes you. A king who goes down loses the crown.", []]
		"respawn" when king != null:
			return ["Back in", "Your points are kept: only the crown is lost. Find it, or follow the gold marker once it shows, and take it back.", []]
		"move" when splat != null:
			return ["Move", "You start with a bat. Every gun crate is purple and holds a paint sniper: find one.",
				[[["@move"], "Move"], [["jump"], "Jump, and again in the air"], [["crouch"], "Crouch"]]]
		"sniper":
			return ["Find a sniper", "Walk into a purple crate to take the paint sniper inside: one of six, each with its own scope and number of rounds. Your bat still works till then.", []]
		"scope":
			return ["Scope and fire", "Hold to bring the scope up, let go to shoot. It never fires from the hip. The mouse wheel zooms in and out.",
				[[["fire"], "Hold to scope, let go to fire"], [["aim"], "Scope without firing"]]]
		"splat":
			return ["Splat them", "A point for every player you eliminate, and the most in 5 minutes wins. Your paint stays on whoever you hit and they leave footprints: follow them. A glint is a scope pointed your way.", []]
		"painted":
			return ["You've been hit", "Their paint stays on you till you're eliminated, and for 8 seconds you leave footprints anyone can follow. Get out of sight.", []]
		"rainbow":
			return ["Rainbow sniper", "A golden crate has dropped: it's on your minimap. Its rainbow paint downs in one hit. 5 rounds, and it's lost if you're eliminated.", []]
		"down" when splat != null:
			return ["You're down", "Crawl to cover: you're back up in 5 seconds unless someone finishes you.", []]
		"respawn" when splat != null:
			return ["Back in", "Your eliminations are kept, but your sniper is gone: you're back with the bat. Find another purple crate.", []]
		"move":
			return ["Move", Maps.text(mp, "tip_move"),
				[[["@move"], "Move"], [["jump"], "Jump, and again in the air"], [["crouch"], "Crouch"]]]
		"bat":
			return ["Your bat", "Four hits put a player down; the gold bat does it in two. With the bat out you run faster.",
				[[["fire"], "Swing"]]]
		"stars":
			return ["Find the stars", "Ten to find. They hum, so you can hear one through a wall. Walk into it to take it.", []]
		"cash":
			return ["Cash in", "With 10 stars, get to the open shop. It's one of four " + Maps.text(mp, "shops_where") + " and only lights up when you're close; once you have 10, your minimap flashes it every 10 seconds. Stand at it to start: a cone goes up, and 5 seconds in it wins. You can fight in the cone; step out or go down and it stops.", []]
		"gun":
			return ["A gun", "No reloading. When it's empty you keep it: take it to the open shop and it's filled again.",
				[[["weapon_melee"], "Bat"], [["weapon_gun"], "Gun"], [["interact"], "Swap for another gun you're standing on"]]]
		"mine":
			return ["A mine", "It arms after a second and goes off when anyone else comes close.", [[["use_mine", "aim"], "Lay it"]]]
		"stun":
			return ["A stun grenade", "Anyone who sees it burst is slowed and can't attack for 2 to 3 seconds.", [[["use_stun", "aim"], "Throw it"]]]
		"down":
			return ["You're down", "You dropped 2 stars where you fell. Crawl to cover: you're back up in 5 seconds unless someone finishes you.", []]
		"respawn":
			return ["Back in", "Dying cost all your stars and dropped up to 5 of them where you fell. They lie there for 5 seconds for anyone to take: go back for them.", []]
		"marked_other":
			return ["%s is marked" % _marked_name, "8 stars or more: they show through walls and as a gold star on your minimap. Take them down and their stars drop.", []]
		"marked_you":
			return ["You're marked", "With 8 stars everyone sees you through walls and on their minimap. Get to 10 and cash in.", []]
		"ten":
			return ["Ten stars", "Get to the open shop: one of the four " + Maps.text(mp, "shops_where_short") + ", lit up only when you're close. Your minimap flashes it every 10 seconds. Stand at it to start, then stay in its cone for 5 seconds: you can fight in there. Going down stops it, and the shop moves every minute.", []]
	return [id, "", []]

## a row of key chips ("Q / RMB") and what they do
func _key_row(actions: Array, what: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_keys.add_child(row)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chips.custom_minimum_size.x = 96
	row.add_child(chips)
	for i in actions.size():
		if i > 0:
			_label(chips, "/", 13, Color(1, 1, 1, 0.4), UI.text(500))
		_chip(chips, _key(String(actions[i])))
	var l := _label(row, what, 14, Color(1, 1, 1, 0.78), UI.text(500))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _chip(parent: Node, text: String) -> void:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.07)
	s.border_color = Color(1, 1, 1, 0.3)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	_label(p, text, 13, UI.WHITE, UI.text(600))

## the key (or controller button, when one is plugged in) for an action, short
func _key(action: String) -> String:
	if not Input.get_connected_joypads().is_empty():
		return String(PAD.get(action, action))
	if action == "@move":
		return " ".join(["move_forward", "move_left", "move_back", "move_right"].map(func(a): return _key(a)))
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton:
			match (ev as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "LMB"
				MOUSE_BUTTON_RIGHT: return "RMB"
				MOUSE_BUTTON_MIDDLE: return "MMB"
				_: return "Mouse %d" % (ev as InputEventMouseButton).button_index
		if ev is InputEventKey:
			var k: InputEventKey = ev
			return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != 0 else k.keycode)
	return "—"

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
