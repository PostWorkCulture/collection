extends CanvasLayer
## Over the win podium (AAA phase 6), in the menus' look (ui/ui_style.gd): down the left, "Victory" (or who won), the
## gold rule and "cashed in 10 stars", the standings in a dark glass panel, then PLAY AGAIN, NEXT MAP (the map after
## this one, straight into its countdown; Pete, 10 Dec), RESULTS and MENU, with the Enter /
## Esc hints along the bottom. It comes in through a short dip to black, at the bottom of which main.gd swaps the
## house for the podium. RESULTS opens the results screen over the podium, blurred: the match in a line, four awards
## and everyone's numbers (game/match_stats.gd); Back (Esc) returns to the podium.

signal again
signal next_map   # (Pete, 10 Dec) straight into a match on the map after this one
signal to_menu

const UI := preload("res://ui/ui_style.gd")
const BLUR := preload("res://ui/menu_blur.gdshader")
const ITEM_DIM := 0.55
## the awards: what, the number counted, how it reads (one, more)
const AWARDS := [["Top collector", "found", "%d star found", "%d stars found"], ["Most eliminations", "kills", "%d elimination", "%d eliminations"],
	["Hardest hitter", "damage", "%d damage", "%d damage"], ["Sharpshooter", "heads", "%d headshot", "%d headshots"]]

var _black: ColorRect
var _root: Control
var _first: Button
var _page: Control          # the results screen, once opened
var _page_first: Button
var _winner: Node
var _rows: Array = []
var _stars := 10
var map_name := "The Mansion"   # set by main.gd
var next_map_name := ""         # (main.gd) the map Next map goes to; no Next map item without one
var game: Node = null           # (main.gd) the match: its mode's score and how it was won
## King of the Hill's awards (plan_modes.md §1): the longest single reign and the most crowns knocked off
const KING_AWARDS := [["Longest reign", "reign", "%d second", "%d seconds"], ["Crown breaker", "knocks", "%d knock-off", "%d knock-offs"],
	["Most eliminations", "kills", "%d elimination", "%d eliminations"], ["Hardest hitter", "damage", "%d damage", "%d damage"]]

func _king() -> bool:
	return game != null and game.get("king") != null

## Hide & Seek's rules (game/modes/hide_mode.gd), or null
func _hs() -> Node:
	return game.get("hide_seek") if game != null else null

## (Hide & Seek, plan_modes.md §2 Results) the best hider (longest hidden in all) and the top seeker (most catches):
## [title, fighter, how it reads]; the cheekiest (taunts) comes with the taunt
func _hide_awards() -> Array:
	var hs := _hs()
	var out: Array = []
	for a in [["Best hider", hs.hidden_t, true], ["Top seeker", hs.found, false]]:
		var d: Dictionary = a[1]
		var best: Node = null
		for f in d:
			if is_instance_valid(f) and (best == null or float(d[f]) > float(d[best])):
				best = f
		if best == null or float(d[best]) <= 0.0:
			continue
		var v: float = float(d[best])
		var how := ("hidden %d:%02d in all" % [int(v) / 60, int(v) % 60]) if a[2] else ("%d catch%s" % [int(v), "" if int(v) == 1 else "es"])
		out.append([a[0], best, how])
	return out

## Splat Snipers' rules (game/modes/splat_mode.gd), or null
func _sp() -> Node:
	return game.get("splat") if game != null else null

## (Splat Snipers, DESIGN §13 Results) Top splatter (eliminations), Sharpshooter (head shots), Longest shot, Most paint
## (hits landed): [title, fighter, how it reads], as Hide & Seek's
func _splat_awards() -> Array:
	var sp := _sp()
	var out: Array = []
	for a in [["Top splatter", sp.elims, "%d elimination", "%d eliminations"], ["Sharpshooter", sp.heads, "%d head shot", "%d head shots"],
			["Longest shot", sp.longest, "%d m", "%d m"], ["Most paint", sp.hits, "%d hit", "%d hits"]]:
		var d: Dictionary = a[1]
		var best: Node = null
		for f in d:
			if is_instance_valid(f) and (best == null or float(d[f]) > float(d[best])):
				best = f
		if best == null or float(d[best]) <= 0.0:
			continue
		var v := roundi(float(d[best]))
		out.append([a[0], best, String(a[2] if v == 1 else a[3]) % v])
	return out

## Kill Race's rules (game/modes/race_mode.gd), or null
func _rc() -> Node:
	return game.get("race") if game != null else null

## (Kill Race, plan_killrace.md §4) Top racer (eliminations), Longest streak (the most in one life), Shutdowns (streaks
## ended) and Chaos king (multi-kills, phase 2), as Sniper Splat!'s
func _race_awards() -> Array:
	var rc := _rc()
	var out: Array = []
	for a in [["Top racer", rc.elims, "%d elimination", "%d eliminations"], ["Longest streak", rc.best_streak, "%d in one life", "%d in one life"],
			["Shutdowns", rc.shutdowns, "%d streak ended", "%d streaks ended"], ["Chaos king", rc.multis, "%d multi-kill", "%d multi-kills"]]:
		var d: Dictionary = a[1]
		var best: Node = null
		for f in d:
			if is_instance_valid(f) and (best == null or float(d[f]) > float(d[best])):
				best = f
		if best == null or float(d[best]) <= 0.0:
			continue
		var v := roundi(float(d[best]))
		out.append([a[0], best, String(a[2] if v == 1 else a[3]) % v])
	return out

func _score(f: Node) -> int:
	return int(game.score_of(f)) if game else int(f.stars)

func _how() -> String:
	return String(game.how_won()) if game else "cashed in %d stars" % _stars
var _stats: Node = null     # game/match_stats.gd
var _clock := 0.0
var page_open := false
var how_line := ""   # (the checks) the line under the winner: how they won and the match's length

## the match's length, "4:32" (the results page's too)
static func match_length(secs: float) -> String:
	var s := int(secs)
	return "%d:%02d" % [s / 60, s % 60]

func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)

## dip to black, call at_black there (the swap to the podium), then fade up on the podium with this over it
func play(winner: Node, rows: Array, stars: int, at_black: Callable, stats: Node = null, clock := 0.0) -> void:
	_winner = winner
	_rows = rows
	_stars = stars
	_stats = stats
	_clock = clock
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		at_black.call()
		_build(winner, rows, stars))
	tw.tween_interval(0.15)
	tw.tween_property(_black, "color:a", 0.0, 0.6)

## Esc (or B) goes back to the menu, or from the results screen back to the podium; Enter (or A) presses the item in
## focus, Play again unless you moved
func _input(e: InputEvent) -> void:
	if _root and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		if page_open:
			close_results()
		else:
			to_menu.emit()

func _build(winner: Node, rows: Array, stars: int) -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	move_child(_black, -1)   # the dip stays on top
	var scrim := TextureRect.new()
	scrim.texture = UI.gradient([[0.0, Color(0, 0, 0, 0.82)], [0.36, Color(0, 0, 0, 0.5)], [0.6, Color(0, 0, 0, 0.0)], [1.0, Color(0, 0, 0, 0.0)]])
	_full(scrim)
	_root.add_child(scrim)
	var floor_shade := TextureRect.new()
	floor_shade.texture = UI.gradient([[0.0, Color(0, 0, 0, 0)], [0.78, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.6)]], false)
	_full(floor_shade)
	_root.add_child(floor_shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [["left", 96], ["right", 96], ["top", 64], ["bottom", 34]]:
		margin.add_theme_constant_override("margin_" + String(side[0]), int(side[1]))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.custom_minimum_size.x = 560
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	margin.add_child(col)
	var you_won: bool = winner.is_player
	var top := "You win" if you_won else "Winner"
	var title := "Victory" if you_won else String(winner.display_name) + " wins"
	var hs := _hs()
	if hs and hs.winning_team() >= 0:   # (Hide & Seek: the winning team wins, Pete, 14 Dec)
		you_won = hs.won_by(hs._player())
		top = "Your team wins" if you_won else "The other team wins"
		title = "Victory" if you_won else "Defeat"
	_label(col, top.to_upper(), 13, UI.GOLD, UI.spaced(UI.text(600), 3))
	_gap(col, 10)
	var size := 124 if title.length() <= 9 else (100 if title.length() <= 13 else 82)
	_label(col, title.to_upper(), size, UI.WHITE, UI.tight(UI.title(), -roundi(size * 0.18), -roundi(size * 0.14)))
	_gap(col, 6)
	var rule := ColorRect.new()
	rule.color = UI.GOLD
	rule.custom_minimum_size = Vector2(64, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	_gap(col, 18)
	# and how long the match took, whatever the mode (Pete, 10 Dec: "The length of the game should always show at the end
	# of the game (for non timed games) too")
	how_line = (_how() if game else "Cashed in %d stars" % stars) + "   ·   " + match_length(_clock)
	_label(col, how_line.to_upper(), 15, UI.GREY, UI.spaced(UI.text(500), 2))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	col.add_child(_standings(rows))
	_gap(col, 26)
	_first = _item(col, "Play again", func(): again.emit(), 60)
	_gap(col, 4)
	if next_map_name != "":
		_item(col, "Next map: " + next_map_name, func(): next_map.emit(), 34)
	if _stats:
		_item(col, "Results", open_results, 34)
	_item(col, "Menu", func(): to_menu.emit(), 34)
	_gap(col, 22)
	col.add_child(_hints())
	_root.modulate.a = 0.0
	var tw := _root.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(_root, "modulate:a", 1.0, 0.5)
	_first.grab_focus.call_deferred()

## the results screen over the podium (built the first time it's opened)
func open_results() -> void:
	if _stats == null:
		return
	if _page == null:
		_build_results()
	page_open = true
	_root.visible = false
	_page.visible = true
	_page.modulate.a = 0.0
	_page.create_tween().tween_property(_page, "modulate:a", 1.0, 0.25)
	_page_first.grab_focus.call_deferred()

func close_results() -> void:
	page_open = false
	if _page:
		_page.visible = false
	_root.visible = true
	_first.grab_focus.call_deferred()

func _build_results() -> void:
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	move_child(_black, -1)
	var blur := ColorRect.new()   # the podium behind, blurred and darkened (as behind the settings)
	blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = BLUR
	mat.set_shader_parameter("lod", 3.0)
	mat.set_shader_parameter("darken", 0.62)
	blur.material = mat
	_page.add_child(blur)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [["left", 96], ["right", 96], ["top", 64], ["bottom", 34]]:
		margin.add_theme_constant_override("margin_" + String(side[0]), int(side[1]))
	_page.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	margin.add_child(col)
	_label(col, "RESULTS", 13, UI.GOLD, UI.spaced(UI.text(600), 3))
	_gap(col, 10)
	_label(col, "THE MATCH", 96, UI.WHITE, UI.tight(UI.title(), -17, -13))
	_gap(col, 6)
	var rule := ColorRect.new()
	rule.color = UI.GOLD
	rule.custom_minimum_size = Vector2(64, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	_gap(col, 18)
	var who := "You" if _winner.is_player else String(_winner.display_name)
	var bits := [match_length(_clock), map_name, "%s %s" % [who, _how()],
		"Bots: %s" % String(Settings.bots).capitalize()]
	if _king():
		bits.insert(1, "King of the Hill")
		bits.append("the crown changed heads %d time%s" % [game.king.takes, "" if game.king.takes == 1 else "s"])
	elif _hs():
		var wt: int = _hs().winning_team()
		if wt >= 0:   # (the winning team, Pete, 14 Dec)
			bits[2] = "%s won, %d rounds to %d" % ["Your team" if _hs().won_by(_hs()._player()) else "The other team", _hs().team_wins(wt), _hs().team_wins(1 - wt)]
		bits.insert(1, "Hide & Seek")
		bits.append("%d found in %d rounds" % [int(_hs().catches), int(_hs().rounds_done)])
	elif _sp():
		bits.insert(1, "Sniper Splat!")
		var shots := 0
		for f in _sp().hits:
			shots += int(_sp().hits[f])
		bits.append("%d paint hits" % shots + (", overtime" if _sp().overtime else ""))
	elif _rc():
		bits.insert(1, "Kill Race")
		var el := 0
		for f in _rc().elims:
			el += int(_rc().elims[f])
		bits.append("%d eliminations" % el + (", overtime" if _rc().overtime else ""))
	elif int(_stats.shop_moves) > 0:
		bits.append("the shop moved %d time%s" % [_stats.shop_moves, "" if _stats.shop_moves == 1 else "s"])
	_label(col, "   ·   ".join(bits).to_upper(), 15, UI.GREY, UI.spaced(UI.text(500), 2))
	_gap(col, 30)
	var awards := HBoxContainer.new()
	awards.add_theme_constant_override("separation", 14)
	col.add_child(awards)
	if _hs() or _sp() or _rc():
		for a in (_hide_awards() if _hs() else (_splat_awards() if _sp() else _race_awards())):
			var v := _glass(awards, 22)
			v.get_parent().custom_minimum_size.x = 260
			_label(v, String(a[0]).to_upper(), 12, UI.GREY, UI.spaced(UI.text(600), 2))
			_gap(v, 8)
			var hf: Node = a[1]
			_label(v, ("You" if hf.is_player else String(hf.display_name)).to_upper(), 34, UI.col("you") if hf.is_player else UI.WHITE, UI.tight(UI.title(), -6, -5))
			_gap(v, 6)
			_label(v, String(a[2]), 14, UI.GOLD, UI.text(500))
	for a in ([] if _hs() or _sp() or _rc() else (KING_AWARDS if _king() else AWARDS)):
		var b: Array = _stats.best(String(a[1]))
		if b.is_empty():
			continue
		var v := _glass(awards, 22)
		v.get_parent().custom_minimum_size.x = 260
		_label(v, String(a[0]).to_upper(), 12, UI.GREY, UI.spaced(UI.text(600), 2))
		_gap(v, 8)
		var f: Node = b[0]
		_label(v, ("You" if f.is_player else String(f.display_name)).to_upper(), 34, UI.col("you") if f.is_player else UI.WHITE, UI.tight(UI.title(), -6, -5))
		_gap(v, 6)
		_label(v, String(a[2] if int(b[1]) == 1 else a[3]) % int(b[1]), 14, UI.GOLD, UI.text(500))
	_gap(col, 22)
	col.add_child(_table())
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	var items := HBoxContainer.new()
	items.add_theme_constant_override("separation", 8)
	col.add_child(items)
	_page_first = _item(items, "Back", close_results, 34)
	_item(items, "Play again", func(): again.emit(), 34)
	if next_map_name != "":
		_item(items, "Next map", func(): next_map.emit(), 34)
	_item(items, "Menu", func(): to_menu.emit(), 34)
	_gap(col, 22)
	col.add_child(_hints(true))

## a dark glass panel (the menus' side cards); returns the box inside it
func _glass(parent: Node, pad: int) -> VBoxContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.66)
	st.border_color = Color(1, 1, 1, 0.08)
	st.border_width_top = 1
	st.set_corner_radius_all(3)
	st.set_content_margin_all(pad)
	pc.add_theme_stylebox_override("panel", st)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	return v

## everyone's numbers: place, player, stars at the end, found, lost, eliminations, downs, deaths, damage, headshots
func _table() -> Control:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.66)
	st.border_color = Color(1, 1, 1, 0.08)
	st.border_width_top = 1
	st.set_corner_radius_all(3)
	st.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", st)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 34)
	g.add_theme_constant_override("v_separation", 9)
	pc.add_child(g)
	var heads := ["", "PLAYER", "★", "FOUND", "LOST", "ELIMS", "DOWNS", "DEATHS", "DAMAGE", "HEADSHOTS"]
	if _king():   # points, the longest reign (seconds) and crowns knocked off in place of the stars' three
		heads = ["", "PLAYER", "PTS", "REIGN", "KNOCKS", "ELIMS", "DOWNS", "DEATHS", "DAMAGE", "HEADSHOTS"]
	var hs := _hs()
	if hs:   # (Hide & Seek: no damage, so the team, time hidden, catches and times caught; no points since 15 Dec)
		heads = ["PLAYER", "TEAM", "HIDDEN", "FOUND", "CAUGHT"]   # (no place column: a team wins, Pete 16 Dec)
		g.columns = heads.size()
	var sp := _sp()
	if sp:   # (Splat Snipers: eliminations are the score; then hits landed and the longest)
		heads = ["", "PLAYER", "ELIMS", "HITS", "LONGEST", "DOWNS", "DEATHS", "DAMAGE", "HEADSHOTS"]
		g.columns = heads.size()
	var rc := _rc()
	if rc:   # (Kill Race: points, eliminations, the best streak, streaks ended; no downs in it)
		heads = ["", "PLAYER", "PTS", "ELIMS", "BEST STREAK", "SHUTDOWNS", "DEATHS", "DAMAGE", "HEADSHOTS"]
		g.columns = heads.size()
	for i in heads.size():
		var l := _label(g, heads[i], 12, UI.GREY, UI.spaced(UI.text(600), 2))
		if i >= (1 if hs else 2):
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in _rows.size():
		var f: Node = _rows[i]
		var s: Dictionary = _stats.of(f)
		var top3 := i < 3
		if not hs:
			_label(g, str(i + 1), 15, UI.GOLD if i == 0 else Color(1, 1, 1, 0.5), UI.text(600)).custom_minimum_size.x = 18
		var nm := _label(g, "You" if f.is_player else String(f.display_name), 15, _name_col(f, top3), UI.text(600 if top3 else 400))
		nm.custom_minimum_size.x = 190
		var first3: Array = [_score(f), s.get("reign", 0), s.get("knocks", 0)] if _king() else [f.stars, s.found, s.lost]
		var rest: Array = [f.kills, s.downs, f.deaths, s.damage, s.heads]
		if hs:
			var ht := int(float(hs.hidden_t.get(f, 0.0)))
			first3 = [_team_word(f), "%d:%02d" % [ht / 60, ht % 60], int(hs.found.get(f, 0)), int(hs.caught.get(f, 0))]
			rest = []
		if sp:
			first3 = [_score(f), int(sp.hits.get(f, 0)), "%d m" % roundi(float(sp.longest.get(f, 0.0)))]
			rest = [s.downs, f.deaths, s.damage, s.heads]
		if rc:
			first3 = [_score(f), int(rc.elims.get(f, 0)), int(rc.best_streak.get(f, 0)), int(rc.shutdowns.get(f, 0))]
			rest = [f.deaths, s.damage, s.heads]
		for x in first3 + rest:
			var c := _label(g, str(x), 15, Color(1, 1, 1, 0.85), UI.text(500))
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return pc

## everyone, the winner first then by stars and kills: place, name (you in blue), stars, kills, deaths
func _standings(rows: Array) -> Control:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.66)
	st.border_color = Color(1, 1, 1, 0.08)
	st.border_width_top = 1
	st.set_corner_radius_all(3)
	st.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size.x = 470
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 7)
	pc.add_child(g)
	var hs := _hs()   # (Hide & Seek: found and caught in place of K and D)
	var sp := _sp()   # (Splat Snipers: eliminations, then hits landed in place of K)
	if hs:   # (Hide & Seek: the team and times caught; names in their team's colour, Pete, 15 Dec; no places, Pete 16 Dec)
		g.columns = 3
	var rc := _rc()   # (Kill Race: points, then the best streak)
	for h in (["PLAYER", "TEAM", "CAUGHT"] if hs else (["", "PLAYER", "ELIMS", "HITS", "D"] if sp else (["", "PLAYER", "PTS", "STREAK", "D"] if rc else ["", "PLAYER", "PTS" if _king() else "★", "K", "D"]))):
		var l := _label(g, h, 12, UI.GREY, UI.spaced(UI.text(600), 2))
		if h != "PLAYER" and h != "":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in rows.size():
		var f: Node = rows[i]
		var top3 := i < 3
		if not hs:   # (Hide & Seek: a team wins, so no 1st, 2nd …: Pete, 16 Dec)
			_label(g, str(i + 1), 15, UI.GOLD if i == 0 else Color(1, 1, 1, 0.5), UI.text(600)).custom_minimum_size.x = 18
		var nm := _label(g, ("You" if f.is_player else String(f.display_name)), 15, _name_col(f, top3), UI.text(600 if top3 else 400))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for v in ([_team_word(f), int(hs.caught.get(f, 0))] if hs else ([_score(f), int(sp.hits.get(f, 0)), f.deaths] if sp else ([_score(f), int(rc.best_streak.get(f, 0)), f.deaths] if rc else [_score(f), f.kills, f.deaths]))):
			var c := _label(g, str(v), 15, Color(1, 1, 1, 0.85), UI.text(500))
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			c.custom_minimum_size.x = 28
	return pc

## a name's colour in the tables: Hide & Seek's team colour (Pete, 15 Dec), else you blue and the top three brighter
func _name_col(f: Node, top3: bool) -> Color:
	var hs := _hs()
	if hs and hs.team_of(f) >= 0:
		return hs.team_col(f)
	return UI.col("you") if f.is_player else (UI.WHITE if top3 else Color(1, 1, 1, 0.78))

## (Hide & Seek) "BLUE" or "RED"
func _team_word(f: Node) -> String:
	var hs := _hs()
	return "BLUE" if hs and hs.team_col(f) == hs.TEAM_BLUE else "RED"

func _hints(back := false) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	var pad := not Input.get_connected_joypads().is_empty()
	var list: Array = ([["A", "Play again", true], ["B", "Menu", true]] if pad else [["Enter", "Play again", false], ["Esc", "Menu", false]])
	if back:
		list = ([["A", "Select", true], ["B", "Back", true]] if pad else [["Enter", "Select", false], ["Esc", "Back", false]])
	for hint in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		var cap := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.06)
		st.border_color = Color(1, 1, 1, 0.5)
		st.set_border_width_all(1)
		st.set_corner_radius_all(11 if hint[2] else 4)
		st.content_margin_left = 6 if hint[2] else 8
		st.content_margin_right = 6 if hint[2] else 8
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		st.anti_aliasing = true
		cap.add_theme_stylebox_override("panel", st)
		cap.custom_minimum_size = Vector2(22, 22)
		_label(cap, String(hint[0]), 12, UI.WHITE, UI.text(600)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cap)
		_label(row, String(hint[1]).to_upper(), 12, Color(1, 1, 1, 0.62), UI.spaced(UI.text(600), 2)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(row)
	return h

## a menu item as in ui/menu.gd: big condensed capitals, dim until it has focus, then white with a gold bar
func _item(parent: Node, text: String, cb: Callable, size: int) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", UI.tight(UI.title(), -roundi(size * 0.1), -roundi(size * 0.08)))
	b.add_theme_font_size_override("font_size", size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(UI.GOLD, 0.0)
	sb.border_width_left = 4
	sb.content_margin_right = 26
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_ink(b, Color(1, 1, 1, ITEM_DIM))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func(): _glide(b, sb, 1.0))
	b.focus_exited.connect(func(): _glide(b, sb, 0.0))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _glide(b: Button, sb: StyleBoxFlat, to: float) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var from: float = b.get_meta("k", 0.0)
	var tw := b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float):
		if not is_instance_valid(b):
			return
		b.set_meta("k", k)
		sb.content_margin_left = 22.0 * k
		sb.border_color = Color(UI.GOLD, k)
		_ink(b, Color(1, 1, 1, lerpf(ITEM_DIM, 1.0, k)))
		b.update_minimum_size(), from, to, 0.16)

func _ink(b: Button, col: Color) -> void:
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, col)

func _label(parent: Node, text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _gap(parent: Node, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	parent.add_child(c)

func _full(t: TextureRect) -> void:
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
