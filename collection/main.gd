extends Node3D
## Entry point: builds the lighting, the grey-box Mansion, the match ("Game"), you, seven bots (8 players) and the
## HUD, and sets up the controls. Everyone's first spawn is out on the front and back lawns, facing the house.
## The start screen comes first (Play, Bots, Settings, Quit); Esc pauses; F3 shows what each bot is doing; after a
## win, Enter plays again and Esc goes back to the start screen. Graphics quality, volumes and key bindings come from
## the saved settings. If autotest.json says "enabled": true, it runs the scripted checks and
## screenshots instead: "combat" and "stars" use seven standing test dummies; "bots_match" plays a full 8-bot match
## (you on autopilot too) and reports how it went.

const SKY_SHADER := preload("res://level/sky.gdshader")
const Fighter := preload("res://fighter/fighter.gd")
const LevelBuilder := preload("res://level/level_builder.gd")
const ShopCover := preload("res://shop/shop_cover.gd")
const MansionFeatures := preload("res://level/mansion_features.gd")
const AimWarning := preload("res://audio/aim_warning.gd")
const Heartbeat := preload("res://audio/heartbeat.gd")
const Ziplines := preload("res://ziplines/ziplines.gd")
const Crown := preload("res://crown/crown.gd")
const Star := preload("res://stars/star.gd")
const MansionLights := preload("res://level/mansion_lights.gd")
const Lightmap := preload("res://level/lightmap.gd")
const CollectionGame := preload("res://game/collection_game.gd")
const DummyBrain := preload("res://fighter/dummy_brain.gd")
const CharacterModel := preload("res://characters/character_model.gd")
const BotBrain := preload("res://fighter/bot_brain.gd")
## the cast: imok 1v1's ten playable characters and their colours, then the four made from the template (Pete, 4 Dec;
## DESIGN §5), then six more from three templates, two on each body (Pete, 18 Dec); 7 are drawn at random as bots
## each match. The order is character select's row (Pete, 18 Dec: "Mix characters up that have the same body shape in
## the menu so they don't stand next to each other looking the same too much"): the seven on Glitch's body (G) every
## third place, Puffa's three (P) and North West's three (N) six apart, the seven with bodies of their own (-) between
const CAST := [
	["Wednesday", "#d0202a"], ["Glitch", "#1fd6ff"], ["Lil Pink", "#ff6fae"], ["Puffa", "#ffd21a"],         # - G - P
	["Riptide", "#19c2bd"], ["North West", "#2e8bff"], ["Johnny Rotten", "#e0202a"], ["Jinx", "#ff3fa4"],  # G N - G
	["Frost", "#7cc4ec"], ["Emo Bunny", "#b79cff"], ["Cosmo", "#ff6a55"], ["Mint", "#5fe3b0"],           # P - G N
	["Kitty", "#a77bff"], ["Hex", "#d02cc4"], ["Blaze", "#ff8c1a"], ["Raven", "#d0202a"],                # - G P -
	["Rust", "#9fb04e"], ["Nova", "#6a5cff"], ["Toxic", "#5dff3a"], ["Mocha", "#c8874a"],                # G N - G
]
const PLAYER_CHARACTER := "wednesday"   # who you play until you pick someone in character select (Settings.character)
const Hud := preload("res://ui/hud.gd")
const Feel := preload("res://feel/feel.gd")
const Menu := preload("res://ui/menu.gd")
const MenuBackdrop := preload("res://ui/menu_backdrop.gd")
const LoadingScreen := preload("res://ui/loading_screen.gd")
const LineUp := preload("res://ui/line_up.gd")
const Studio := preload("res://ui/studio.gd")
const Podium := preload("res://ui/podium.gd")
const WinScreen := preload("res://ui/win_screen.gd")
const DeathCard := preload("res://ui/death_card.gd")
const MatchStats := preload("res://game/match_stats.gd")
const Tutorial := preload("res://ui/tutorial.gd")
const UI := preload("res://ui/ui_style.gd")
const Captions := preload("res://ui/captions.gd")
const Version := preload("res://ui/version.gd")
const Sfx := preload("res://audio/sfx.gd")
const Weapons := preload("res://weapons/weapons.gd")
const Uniform := preload("res://game/modes/uniform.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")

## standing test dummies for the scripted combat and star checks (they never attack or collect): name, spot, facing, strafes?
const DUMMIES := [
	["Wednesday", Vector3(-9, 0.05, -31), PI, false],
	["Lil Pink", Vector3(-13, 0.05, -33), PI, true],
	["North West", Vector3(3, 0.05, -33.5), -PI * 0.5, false],
	["Johnny Rotten", Vector3(0, 0.05, -18), PI, true],
	["Emo Bunny", Vector3(-30, 0.05, -15), 1.2, false],
	["Glitch", Vector3(13, 5.85, 1), -2.4, false],
	["Kitty", Vector3(6, 0.05, 34), PI, true],
]

var level: Node3D
var features: Node3D
var ziplines: Node3D
var crown: Node3D             # the gold crown over whoever has the most stars (crown/crown.gd)
var lights: Node3D
var game: Node3D
var player: CharacterBody3D
var dummies: Array = []
var feel: Node
var bots: Array = []
var hud: CanvasLayer
var menu: CanvasLayer
var backdrop: Node3D        # the start screen's slow camera through the house (ui/menu_backdrop.gd)
var aim_warn: Node          # audio/aim_warning.gd
var heartbeat: Node         # audio/heartbeat.gd
var loading: CanvasLayer    # the loading screen while everything is built (ui/loading_screen.gd)
var _random_pick := ""      # this run's draw when Random is the saved map (_map_choice)
var line_up: Node3D         # character select's 3D line-up (ui/line_up.gd), until Play
var podium: Node3D          # the win podium (ui/podium.gd) and what's over it (ui/win_screen.gd), after a win
var win_screen: CanvasLayer
var stats: Node             # the match's numbers for the results screen (game/match_stats.gd)
var tutorial: CanvasLayer   # the first-run tutorial's tips (ui/tutorial.gd), in your first match only
var death_card: CanvasLayer # "who got you" and the kill-cam (ui/death_card.gd)
const PODIUM_AFTER := 2.2   # seconds of the winner's moment in the house before the cut to the podium
var music: AudioStreamPlayer
var _env: Environment
var _sun: DirectionalLight3D
var _probes: Node3D
var _lightmap: LightmapGI    # the baked lighting, when level/lightmap/ has a bake
var _bake_coming := false    # the Mansion is being built and its bake will go in (no real-time bounce meanwhile)
var _key_defaults := {}

var _t_start := 0
var load_ms := 0
var load_steps: PackedStringArray = []
var _test_no_pause := false   # set while the scripted checks run (after the menu checks)

func _ready() -> void:
	_t_start = Time.get_ticks_msec()
	print(Version.report())   # (18 Dec, the review's T7) which build, card and renderer, first in the log
	# physics interpolation is on in project.godot for the fighters and their cameras only (fighter.gd turns it on for
	# itself); everything else here moves the way it always has
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	UI.thread_safe_default()   # before any text is drawn (8 Dec, the drawing thread)
	# (Pete, 15 Dec: the loading screen's photo cards "a little bit rough around the white edges") 4x MSAA on everything
	# 2D: the cards' tilted edges, and every shape the HUD, minimap and menus draw (arrows, diamonds, the stun badge's
	# bolt, the title's marks, the PLAY arrow) come out smooth. Measured live at 1600x900: about 0.05 ms of GPU a frame.
	get_tree().root.msaa_2d = Viewport.MSAA_4X
	# the loading screen goes up first and is drawn before the heavy building starts (AAA phase 6)
	loading = LoadingScreen.new()
	loading.map = _map_choice()
	loading.mode = _mode_choice()
	loading.hold = not bool(_autotest().get("enabled", false)) and not Settings.quick_load   # (the checks don't wait to read the rules; nor does a map switch)
	loading.quick = Settings.quick_load
	Settings.quick_load = false
	add_child(loading)
	await loading.shown()
	_inputs()
	Sfx.setup()
	_bake_coming = _map_choice() == "mansion" and Lightmap.available()
	_environment()
	_apply_display()
	level = LevelBuilder.new()
	level.name = "Level"
	level.map = _map_choice()
	Settings.map_next = ""
	await loading.step(0.06, level.text("building"))
	add_child(level)
	get_tree().paused = true   # (9 Dec) the map builds over a few frames (level_builder.gd breathe): nothing in it moves half built
	await level.build()
	await _unpause()
	await loading.step(0.55, "Lighting the rooms")
	if level.dressed and level.layout.has("rooms"):
		_add_lightmap()
		lights = MansionLights.new()
		lights.name = "MansionLights"
		add_child(lights)
		lights.setup(level.layout, String(Settings.shadows), _lightmap != null)
		lights.level_ref = level
	else:
		_house_lights()
	if _bake_coming:   # (no bake after all: the real-time bounce on, as before)
		_bake_coming = false
		if _lightmap == null:
			_apply_quality()
	game = CollectionGame.new()
	game.name = "Game"
	game.level = level
	game.mode = _mode_choice()
	Settings.mode_next = ""
	add_child(game)
	if lights:
		game.star_alarm.connect(lights.on_star_alarm)   # the rooms' yellow lights (Pete, 3 Dec)
	features = MansionFeatures.new()
	features.name = "MansionFeatures"
	add_child(features)
	if level.map == "mansion":
		features.setup(game, level)
	else:
		features.set_process(false)
	ziplines = Ziplines.new()
	ziplines.name = "Ziplines"
	add_child(ziplines)
	ziplines.setup(game, level)
	await loading.step(0.68, "Bringing in the players")
	player = Fighter.new()
	player.name = "Player"
	player.character = String(Settings.character) if CharacterModel.exists(String(Settings.character)) else PLAYER_CHARACTER
	if dev_character() != "":
		player.character = dev_character()
	player.ladders = level.ladders
	player.ladder_normals = level.ladder_normals
	player.lifts = level.lifts
	player.game = game
	add_child(player)
	game.add_fighter(player)
	# first spawn of the game: out on the front lawn, facing the house (as in Collection); on a map with its own builder
	# (the Valley), its first spawn
	if level.site:
		var s0: Dictionary = level.spawns[0]
		player.place(Vector3(float(s0.x), float(s0.y) + 0.05, float(s0.z)), float(s0.yaw))
	else:
		player.place(Vector3(-8, 0.05, -32), 0.0)
	var auto := _autotest()
	var testing: bool = auto.get("enabled", false)
	# (frame rate, 15 Dec) bodies out of the picture aren't animated (fighter.gd _in_view); the checks look at bodies
	# the camera isn't on, so there it's off, but for the bots' whole matches
	Fighter.view_cull = not testing or bool(auto.get("bots_match", false))
	Fighter.view_skips = 0
	if testing and auto.has("difficulty"):
		Settings.bots = auto.difficulty   # for this run only (not saved)
	var use_dummies: bool = testing and (auto.get("combat", false) or auto.get("stars", false) or auto.get("colours", false) or auto.get("captions", false) or auto.get("crown", false) or auto.get("king", false) or auto.get("hide_seek", false) or auto.get("dummies", false)) and not auto.get("bots_match", false)
	if use_dummies:
		_add_dummies()
	elif not (testing and not auto.get("bots", true) and not auto.get("bots_match", false)):   # "bots": false = an empty house for preview shots
		_add_bots()
	if testing and auto.get("bots_match", false):
		player.autopilot = true   # you play as a bot too, so the whole match runs by itself
		_add_brain(player, "duelist")
	death_card = DeathCard.new()   # "who got you" and the kill-cam (AAA phase 6)
	death_card.name = "DeathCard"
	add_child(death_card)
	death_card.setup(player, game)
	# the controller rumbles for you (Settings → Vibration; controller pass, AAA phase 6)
	player.hurt.connect(func(amount: int, _src: Node, _head: bool): player.rumble(0.3, clampf(amount / 60.0, 0.15, 0.8), 0.16))
	player.dealt_hit.connect(func(_t: Node, _a: int, _h: bool, fin: bool): player.rumble(0.35 if fin else 0.22, 0.4 if fin else 0.1, 0.12 if fin else 0.07))
	player.went_down.connect(func(_src: Node): player.rumble(0.6, 0.9, 0.4))
	player.died.connect(func(_src: Node): player.rumble(0.5, 1.0, 0.5))
	feel = Feel.new()   # the hit pause, your elimination's sound, the jolt when you go down (15 Dec)
	feel.name = "Feel"
	feel.stops_on = not testing   # (the checks time things in real time; _feel_checks turns it on for itself)
	add_child(feel)
	feel.setup(game, player)
	var cap := Captions.new()   # subtitles: the sounds you hear, when they're on (AAA phase 6)
	cap.name = "Captions"
	add_child(cap)
	cap.setup(player, game)
	_match_ui()
	menu = Menu.new()
	menu.defaults = _key_defaults
	menu.game = game
	menu.player = player
	add_child(menu)
	menu.play.connect(_on_play)
	menu.build_first = _build_first
	menu.resume.connect(_on_resume)
	menu.quit_to_menu.connect(_on_quit_to_menu)
	menu.reset_position.connect(_on_reset_position)
	menu.settings_changed.connect(_on_settings_changed)
	# (18 Dec, the review's T10) a controller you were playing with comes unplugged: the match pauses, as on losing focus
	Input.joy_connection_changed.connect(func(_d: int, connected: bool):
		if not connected and player != null and player.get("_pad_used"):
			_pause_for_focus())
	menu.select_shown.connect(func(i: int):
		backdrop.stop()
		if line_up:
			line_up.show_at(i))
	menu.select_pick.connect(func(i: int):
		if line_up:
			line_up.pick(i))
	menu.select_back.connect(func():
		if line_up:
			line_up.hold(INF)
			line_up.stop()
		backdrop.fighters = game.fighters
		backdrop.start())
	menu.select_drag.connect(func(at: float):
		if line_up:
			line_up.hold(at))
	menu.pick_at = func(p: Vector2) -> int: return line_up.index_at(p) if line_up else -1
	menu.above_at = func(h: float) -> Vector2: return line_up.above_chosen(h) if line_up else Vector2(-1, -1)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)
	music.finished.connect(func() -> void:   # (a menu song ran out: on to another)
		if music_kind == "menu":
			_music("menu"))
	backdrop = MenuBackdrop.new()
	if level.site:
		backdrop.shots = level.site.backdrop_shots()
	backdrop.name = "MenuBackdrop"
	add_child(backdrop)
	await loading.step(0.8, "Hiding the stars")
	# (AAA phase 8) every sound made once now, under the loading screen, and each effect's look at the end (warm_up,
	# below): made the first time in a match they hitched it (the first blood spray 146 ms, a glass break 106, a
	# muzzle flash 75)
	Sfx.preload_all()
	game.won.connect(func(f):
		# (18 Dec, the review's S7) the match-end music with the podium, after the win's sting and its "win"/"lose": all
		# three and the music started in one frame
		create_tween().tween_callback(func() -> void:
			if game.state == "won":
				_music("matchend")).set_delay(PODIUM_AFTER)
		# the winner celebrates, then dances on the spot; a moment later the podium (AAA phase 6). Arms out wide, not the
		# overhead cheer: raised right up, these models' sleeves twist and pinch (30 Nov)
		if f.model:
			var sig := CharacterModel.signature(String(f.character))   # (18 Dec, C13) their own celebration and dance
			f.model.emote(String(sig.cel), String(sig.dance))
		hud.show_results = false
		create_tween().tween_callback(_show_podium.bind(f)).set_delay(PODIUM_AFTER))
	var skip_menu: bool = (testing and not auto.get("menu", false)) or Settings.play_now or dev_character() != ""
	Settings.play_now = false
	if not skip_menu:   # character select's line-up, built now so PLAY opens it at once
		await loading.step(0.86, "Lining up the cast")
		line_up = LineUp.new()
		line_up.name = "LineUp"
		add_child(line_up)
		line_up.build(CAST)
		menu.cast = CAST
	await loading.step(0.9, "Mapping the paths")
	await game.start(skip_menu)
	_lawn_spawns()
	_add_probes()
	# (8 Dec) last, with the room probes in and the match set up: warmed before them, every look was built again in
	# the match (the warm-up's shaders were made for a scene without them)
	await loading.step(0.95, "Warming up")
	await game.warm_up()
	load_ms = Time.get_ticks_msec() - _t_start   # everything built and the nav ready
	load_steps = loading.times
	_keep_loaded()
	if not skip_menu:
		backdrop.fighters = game.fighters   # (nobody stands in the start screen's picture)
		backdrop.start()
	loading.finish()
	if testing:
		if not skip_menu:
			hud.visible = false
			menu.show_start()
			if Settings.open_select:
				Settings.open_select = false
				menu.show_select()
		if Settings.has_meta("map_play_t0"):   # (the checks' Play with another map: built, now say how it went)
			_map_play_result()
			return
		if Settings.has_meta("next_map_from"):   # (the checks' Next map from the win screen: built, now say how it went)
			_next_map_result()
			return
		_run_autotest(auto)
	elif skip_menu:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		hud.visible = false
		menu.show_start()
		_music("menu")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if Settings.open_select:   # (Play pressed with this map chosen: on to character select)
			Settings.open_select = false
			menu.show_select()
		_read_other_map()

## a faster map switch (Pete, 3 Dec: "Switching between maps in the menu is hella slow"). A switch rebuilds the world
## (reload_current_scene), which read every model, texture and the lightmap from disk again (6-7 s), then held the
## rules screen ~7 s more (its minimum counts frames, and the build is a few long ones): about 13.5 s in all. Now the
## switch skips the rules (Settings.quick_load), everything this load read is kept in Settings.kept (the autoload
## outlives the reload) so the next build finds it in memory, and while the start screen is up the other map's files
## are read in the background: 3-4.5 s a switch (the first to the Valley in a session longer: its first draw).
## Since 6 Dec (Pete: "really needs to be instant") the Map row only chooses; the build waits for Play (_build_first).
## Both maps stay in memory once read (about 150 MB of files).
const KEEP_DIRS := ["res://level/", "res://props/", "res://characters/", "res://weapons/", "res://stars/", "res://crown/", "res://ui/", "res://audio/"]
const KEEP_EXT := ["glb", "scn", "res", "tres", "png", "jpg", "exr", "lmbake", "mp3", "wav", "ttf", "otf", "gdshader"]

func _keep_loaded() -> void:
	for p in _res_files(KEEP_DIRS):
		if not Settings.kept.has(p) and ResourceLoader.has_cached(p):
			Settings.kept[p] = load(p)

static func _res_files(dirs: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for d in dirs:
		for f in ResourceLoader.list_directory(d):
			if f.ends_with("/"):
				out.append_array(_res_files([d + f]))
			elif KEEP_EXT.has(f.get_extension()):
				out.append(d + f)
	return out

## the other map's look, lightmap and props, one file at a time on a loading thread, while the start screen is up (the
## next one round level/maps.gd's list, Next map's: with two maps, the other one)
func _read_other_map() -> void:
	var other := next_map()
	var info: Dictionary = LevelBuilder.Maps.INFO[other]
	var skip: Array = []   # every other map's own folder, where the next map's folders hold it (the Mansion's res://level/)
	for m in LevelBuilder.Maps.ORDER:
		var od := String(LevelBuilder.Maps.INFO[m].own_dir)
		if m != other and od != "":
			skip.append(od)
	# textures before the models: a model asked for first, with its textures not yet read, never finished on the thread
	var files := _res_files(info.files)
	var order: Array = Array(files).filter(func(f: String): return f.get_extension() != "glb") + Array(files).filter(func(f: String): return f.get_extension() == "glb")
	for p in order:
		if skip.any(func(d: String) -> bool: return p.begins_with(d)):
			continue
		if Settings.kept.has(p) or ResourceLoader.has_cached(p):
			continue
		if game.state != "menu" or ResourceLoader.load_threaded_request(p) != OK:
			return
		while ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not is_inside_tree():
				return   # (switched map meanwhile: the new build picks the file up from the loader)
			await get_tree().process_frame
		if not is_inside_tree():
			return
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			Settings.kept[p] = ResourceLoader.load_threaded_get(p)

## a dev run as any character in characters/, the generic template too (godot --path collection -- --character=template):
## straight into the match as them, past the start screen; nothing is saved and the bots are still the cast of ten
static func dev_character() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--character="):
			var cid := a.trim_prefix("--character=")
			return cid if CharacterModel.exists(cid) else ""
	return ""

func _on_play() -> void:
	backdrop.stop()
	if line_up:
		line_up.queue_free()   # not needed again this match
		line_up = null
	_use_character(dev_character() if dev_character() != "" else String(Settings.character))
	player.cam.current = true
	hud.visible = true
	_music_out()
	game.begin_countdown()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## the win podium (AAA phase 6): a dip to black, then the winner and the next two (most stars, then kills) on the podium
## with the standings beside them; Play again or back to the menu from there
func _show_podium(winner: Node) -> void:
	if game.state != "won" or podium != null:
		return
	var rows: Array = [winner]
	for f in game.standings():
		if f != winner:
			rows.append(f)
	var hs_t: Node = game.hide_seek
	if hs_t != null and hs_t.winning_team() >= 0:   # (Hide & Seek, Pete 16 Dec) the winning team first, then the other
		var wt: int = hs_t.winning_team()
		rows = rows.filter(func(g): return hs_t.team_of(g) == wt) + rows.filter(func(g): return hs_t.team_of(g) != wt)
	win_screen = WinScreen.new()
	win_screen.map_name = level.text("name")
	win_screen.next_map_name = LevelBuilder.map_text(next_map(), "name")
	win_screen.game = game
	add_child(win_screen)
	win_screen.again.connect(_play_again)
	win_screen.next_map.connect(func(): _play_again(next_map()))
	win_screen.to_menu.connect(_on_quit_to_menu)
	win_screen.play(winner, rows, game.STARS, func():
		hud.visible = false
		podium = Podium.new()
		podium.name = "Podium"
		add_child(podium)
		var hs_w: Node = game.hide_seek
		if hs_w != null and hs_w.winning_team() >= 0:   # (Pete, 16 Dec) Hide & Seek: the winning team on one stage, no places
			podium.show_team(rows.filter(func(g): return hs_w.team_of(g) == hs_w.winning_team()))
		else:
			podium.show_for(rows.slice(0, 3)), stats, float(game.clock))

## the map after this one, round the maps in order (level/maps.gd: the Mansion, the Valley, the Mansion again)
func next_map() -> String:
	return LevelBuilder.Maps.next(String(level.map))

## from the win screen, straight into the next match's countdown: Play again on this map, or Next map on the one after
## (Pete, 10 Dec: "Add a next map option after the game is finished, under Rematch"); the same mode, bots and character.
## The map picked is kept as the start screen's, as if chosen there (not by the checks: they share Pete's settings file).
## Play again keeps this world (12 Dec: _reset_match); Next map builds the next one
func _play_again(map := "") -> void:
	if map == "" or map == String(level.map):
		await _reset_match(true)
		return
	Settings.map_next = map
	Settings.mode_next = game.mode   # (the mode played: Random doesn't draw again)
	if map != "" and not bool(_autotest().get("enabled", false)) and String(Settings.map) != "random":   # (Random stays chosen)
		Settings.map = map
		Settings.save()
	Settings.play_now = true
	get_tree().reload_current_scene()

## back to the house's camera and HUD (the checks carry on after a win)
func _end_podium() -> void:
	if podium:
		podium.queue_free()
		podium = null
	if win_screen:
		win_screen.queue_free()
		win_screen = null
	hud.visible = true
	player.cam.current = true

func _on_resume() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _unpause()

## (9 Dec) Godot's physics can't be unpaused half way through one of its steps (from a deferred call, a physics-frame
## timer or `_physics_process`): the bodies it queued before the pause are still queued, the step queues them again and
## it logs 'Condition "p_elem->_root" is true' once for every awake body. A click or a key never lands there, but
## code can, so that case waits for the frame proper. DESIGN.md, Known issues, "Drawing on its own thread" (3).
func _unpause() -> void:
	if Engine.is_in_physics_frame():
		await get_tree().process_frame
	get_tree().paused = false

## (9 Dec) pause → Reset position: back in the game on the nearest open floor (collection_game.gd reset_position)
func _on_reset_position() -> void:
	await _on_resume()
	if game and player:
		if ziplines and player.alive:
			ziplines.drop(player)   # (Pete, 9 Dec: it works whatever you're doing; off a zip first)
		if game.reset_position(player):
			game.center_msg.emit("POSITION RESET", "", 1.2)
		else:   # (only while you're out, waiting to come back)
			game.center_msg.emit("YOU'RE OUT", "You come back at a new spot", 1.6)

func _on_quit_to_menu() -> void:
	await _reset_match(false)

## (12 Dec, Pete's pick of the loading-time fixes: "Rematch without reload") Play again on this map and Quit to menu keep
## the world. It was built all over again (8 s on the Mansion and 11.5 s on the Valley in the Windows build, the rules
## panels held); now it's set back as it was built, behind a quick dip to black: the match (collection_game.gd
## reset_match: nothing broken, the stars, crates and shop out afresh, the modes' things away), everyone at their first
## spawn as at load (fighter.gd reset_match) with a fresh bot brain, the zips' handles home, and the HUD and the match's
## other pieces made anew (_match_ui). Another map (Next map, or one chosen on the start screen) is still built anew.
const VEIL_IN := 0.18
const VEIL_OUT := 0.35
var _resetting := false
var resets_done := 0   # (the checks)
var reset_ms := 0      # (the checks) how long the last one took, under the black
func _reset_match(play: bool) -> void:
	if _resetting:
		return
	_resetting = true
	var veil := CanvasLayer.new()   # the dip to black, over everything (the loading screen is 20)
	veil.layer = 30
	veil.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(black)
	add_child(veil)
	var tw := black.create_tween()
	tw.tween_property(black, "color:a", 1.0, VEIL_IN)
	_music_out(VEIL_IN)   # (going with the picture)
	await tw.finished
	var t0 := Time.get_ticks_msec()
	get_tree().paused = true   # (still, while everything's put back)
	menu.hide_menu()
	_end_podium()
	music_kind = ""
	music.stop()
	music.volume_db = 0.0
	if ziplines:
		ziplines.reset_match()
	if String(Settings.bots) == "random":   # (Random bots: their levels dealt again, as each match does)
		_mix = bot_mix(7)
	for f in game.fighters:
		_fresh_brain(f)
	_place_everyone()
	game.reset_match()
	_match_ui()
	reset_ms = Time.get_ticks_msec() - t0
	resets_done += 1
	await get_tree().physics_frame   # (the bodies moved home before anything moves again)
	await _unpause()
	if play:
		_on_play()
	else:
		_start_screen()
	tw = black.create_tween()
	tw.tween_property(black, "color:a", 0.0, VEIL_OUT)
	tw.tween_callback(veil.queue_free)
	_resetting = false

## everyone at their first spawn, as _ready put them: you at the first, the bots at the next (the Mansion: spread over
## the lawns, _lawn_spawns), the checks' dummies at their own spots
func _place_everyone() -> void:
	if level.site:
		var s0: Dictionary = level.spawns[0]
		player.reset_match(Vector3(float(s0.x), float(s0.y) + 0.05, float(s0.z)), float(s0.yaw))
	else:
		player.reset_match(Vector3(-8, 0.05, -32), 0.0)
	for f in dummies:
		f.reset_match(f.home[0], f.home[1])
	for i in bots.size():
		if level.site:
			var s: Dictionary = level.spawns[(i + 1) % level.spawns.size()]
			bots[i].reset_match(Vector3(float(s.x), float(s.y) + 0.05, float(s.z)), float(s.yaw))
		else:
			bots[i].reset_match(Vector3(-24.0 + i * 8.0, 0.05, -32.0), 0.0)
	_lawn_spawns()

## a bot's brain made again, so it remembers nothing of the last match (who got it, where it saw things)
func _fresh_brain(f: Node) -> void:
	for c in f.get_children():
		if c.get_script() == BotBrain and not c.is_queued_for_deletion():
			var style: String = c.style
			for n in [c.agent, c._label, c._path_mesh]:   # (what it put on the fighter goes with it)
				if n != null and is_instance_valid(n):
					(n as Node).queue_free()
			c.name = "OldBrain"
			c.queue_free()
			_add_brain(f, style, bots.find(f) if bots.has(f) else bots.size())
			return

## the match's own pieces on screen and in your ears, made anew for every match in this world (_reset_match): the HUD,
## the crown over the leader, the results' numbers, the aim warning, the endgame heartbeat and the first-match tips
func _match_ui() -> void:
	for n in [hud, crown, stats, aim_warn, heartbeat, tutorial]:
		if n != null and is_instance_valid(n):
			n.name = String(n.name) + "Old"   # (the new one takes its name)
			n.queue_free()
	tutorial = null
	hud = Hud.new()
	hud.player = player
	hud.game = game
	add_child(hud)
	hud.death_card = death_card
	crown = Crown.new()
	crown.name = "Crown"
	add_child(crown)
	crown.setup(game, player)
	stats = MatchStats.new()   # the numbers for the results screen (AAA phase 6)
	stats.name = "MatchStats"
	add_child(stats)
	stats.setup(game)
	aim_warn = AimWarning.new()   # someone aiming at you: a quiet cue from their side (Pete, 3 Dec)
	aim_warn.name = "AimWarning"
	add_child(aim_warn)
	aim_warn.setup(player, game)
	heartbeat = Heartbeat.new()   # the endgame heartbeat from 8 stars, quickening to the cash-in (Pete, 4 Dec)
	heartbeat.name = "Heartbeat"
	add_child(heartbeat)
	heartbeat.setup(player, game)
	# the first-run tutorial (AAA phase 6): until a match has shown it; the checks only with "tutorial"
	var auto := _autotest()
	var testing: bool = auto.get("enabled", false)
	if (_tips_on(game.mode) and not testing) or (testing and auto.get("tutorial", false)):   # (each mode its own: plan_modes.md phase 5)
		tutorial = Tutorial.new()
		tutorial.name = "Tutorial"
		add_child(tutorial)
		tutorial.setup(player, game)

## the start screen, as at the end of a load: character select's line-up made ready, the camera through the map, the
## menu's music
func _start_screen() -> void:
	if line_up == null:
		line_up = LineUp.new()
		line_up.name = "LineUp"
		add_child(line_up)
		line_up.build(CAST)
	menu.cast = CAST
	backdrop.fighters = game.fighters
	backdrop.start()
	hud.visible = false
	Settings.set_meta("checks", bool(_autotest().get("enabled", false)))   # (the start screen's rows aren't remembered for them: ui/menu.gd _done)
	menu.show_start()
	if not bool(_autotest().get("enabled", false)):   # (the song heard is saved: not by the checks, they share Pete's settings)
		_music("menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_read_other_map()

func _on_settings_changed(what: String) -> void:
	match what:
		"quality":
			_apply_quality()
			if lights:
				lights.set_quality(String(Settings.shadows))
		"display":
			_apply_display()
		"all":   # Reset all settings
			_apply_quality()
			if lights:
				lights.set_quality(String(Settings.shadows))
			_apply_display()
			player.apply_camera_mode()
			Sfx.apply_volumes()
			set_bot_difficulty(Settings.bots)
		"view":
			player.apply_camera_mode()
		"audio":
			Sfx.apply_volumes()
		"bots":
			set_bot_difficulty(Settings.bots)
		"mode":   # another mode, at once (Pete, 6 Dec: "Change maps or modes in the menu really needs to be instant"): the
			# rules' own things swapped in this world, no rebuild; Random's is drawn at Play (_build_first)
			_switch_mode(String(Settings.mode))
			menu.refresh_start()
		"map":   # another map: chosen at once, built when Play is pressed (_build_first)
			menu.map_picked = String(Settings.map)
			menu.refresh_start()
			# and its pictures behind the menu till it's built (Pete, 8 Dec); the built one's own camera again
			backdrop.preview("" if menu.map_picked == String(level.map) or menu.map_picked == "random" else menu.map_picked)
		"colours":   # marked players' see-through colour (the HUD reads the palette each frame)
			for f in game.fighters:
				f.refresh_mark()

## the start screen's Mode row: the match node swaps stars and shops for the crown and the Hill (or back) in the
## world as it is; the HUD's words, the start screen's blurb and the first-run tips follow
func _switch_mode(m: String) -> void:
	if not MODES.has(m) or m == game.mode:
		return
	game.set_mode(m)
	hud.refresh_mode()
	menu.refresh_start()
	if tutorial:   # (each mode's own tips: plan_modes.md phase 5)
		tutorial.queue_free()
		tutorial = null
	if _tips_on(m) and not bool(_autotest().get("enabled", false)):
		tutorial = Tutorial.new()
		tutorial.name = "Tutorial"
		add_child(tutorial)
		tutorial.setup(player, game)

## whether a mode's first-run tips are still to show (each mode has its own, once: plan_modes.md phase 5)
func _tips_on(m: String) -> bool:
	if m == "hide" or m == "race":   # (Hide & Seek's and Kill Race's own tips aren't made; Collection's would talk about stars)
		return false
	if m == "splat":   # (15 Dec: Sniper Splat!'s own)
		return Settings.tips_splat
	return Settings.tips_king if m == "king" else Settings.tips

## Play on the start screen with another map chosen on its Map row: that map is built now (the loading screen without
## the rules, 3-4.5 s with its files already read in the background) and character select opens on it. True when
## it's building.
func _build_first() -> bool:
	# (Pete, 11 Dec: Random last on the Mode row) one of the modes drawn now and swapped in, and kept if a map is built
	var drawn := ""
	if String(Settings.mode) == "random":
		drawn = random_mode()
		_switch_mode(drawn)
	if menu.map_picked == "random":   # (Pete, 10 Dec) Random: one of the maps drawn now; the one built here plays at once
		var pick := random_map()
		if pick == level.map:
			return false
		Settings.map_next = pick
		Settings.mode_next = drawn
		Settings.save()
		Settings.quick_load = true
		Settings.open_select = true
		get_tree().reload_current_scene.call_deferred()
		return true
	if menu.map_picked == "" or menu.map_picked == level.map:
		return false
	Settings.mode_next = drawn
	Settings.save()
	Settings.quick_load = true
	Settings.open_select = true
	get_tree().reload_current_scene.call_deferred()
	return true

## the music, on the Music bus: "menu" is one of the menu's four songs, "matchend" the web game's match-end music,
## looping
## The menu's songs (Pete, 10 Dec: "Let's alternate between 5, 6, 7 and 8", of ten from Pixabay; DESIGN.md §8): each time
## the menu opens it plays one that isn't the one heard last (kept between runs, Settings.menu_song), and when a song
## ends another follows. A map switch from the start screen builds the menu again: that keeps the song it had.
const MENU_SONGS := ["menu1", "menu2", "menu3", "menu4"]
var music_kind := ""   # "menu", "matchend" or "" (none)
var music_song := ""   # the file playing (the checks)

func _music(which: String) -> void:
	var file := which
	if which == "menu":
		var last := int(Settings.menu_song)
		var n := last
		if not (Settings.open_select and last >= 1 and last <= MENU_SONGS.size()):
			var left: Array = range(1, MENU_SONGS.size() + 1).filter(func(i: int) -> bool: return i != last)
			n = int(left[randi() % left.size()])
			Settings.menu_song = n
			Settings.save_one("menu_song")
		file = MENU_SONGS[n - 1]
	var path := "res://audio/music/%s.mp3" % file
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else (AudioStreamMP3.load_from_file(path) if FileAccess.file_exists(path) else null)
	if s == null:
		return
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = which != "menu"
	music_kind = which
	music_song = file
	if _music_tw:
		_music_tw.kill()
	music.volume_db = 0.0
	music.stream = s
	music.play()

## (18 Dec, the review's S7) the music fades out over `secs` and stops (it was cut dead at Play and at a reset)
var _music_tw: Tween
func _music_out(secs := 0.7) -> void:
	music_kind = ""
	if not music.playing:
		return
	if _music_tw:
		_music_tw.kill()
	_music_tw = create_tween()
	_music_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tw.tween_property(music, "volume_db", -40.0, secs).set_ease(Tween.EASE_IN)
	_music_tw.tween_callback(func() -> void:
		if music_kind == "":
			music.stop()
		music.volume_db = 0.0)

func _add_dummies() -> void:
	for d in DUMMIES:
		var f := _new_fighter(d[0])
		f.home = [d[1], d[2]]
		f.place(d[1], d[2])
		var brain := DummyBrain.new()
		brain.strafe = d[3]
		f.add_child(brain)
		dummies.append(f)

## seven bots, each with a style from the web game's Rumble pool (picked at random, no repeats until all are used)
func _add_bots() -> void:
	var styles: Array = BotBrain.STYLES.keys()
	styles.shuffle()
	var cast: Array = CAST.filter(func(c): return c[0].to_lower().replace(" ", "") != player.character)
	cast.shuffle()
	_mix = bot_mix(7)
	for i in 7:
		var f := _new_fighter(cast[i][0], Color(cast[i][1]))
		if level.site:
			var s: Dictionary = level.spawns[(i + 1) % level.spawns.size()]
			f.place(Vector3(float(s.x), float(s.y) + 0.05, float(s.z)), float(s.yaw))
		else:
			f.place(Vector3(-24.0 + i * 8.0, 0.05, -32.0), 0.0)   # spread out on the front lawn until the real spawns are picked
		_add_brain(f, styles[i % styles.size()])
		bots.append(f)

## you play as cid (character select): if a bot is already them, that bot takes over who you were (or, if someone else
## is that too, whoever nobody is), so nobody's in the match twice
func _use_character(cid: String) -> void:
	if cid == "" or cid == player.character or not CharacterModel.exists(cid):
		return
	var was: String = player.character
	player.switch_character(cid)
	var used := {}
	for f in game.fighters:
		used[f.character] = true
	for f in game.fighters:
		if f == player or f.character != cid:
			continue
		var to := was if not used.has(was) else ""
		for c in CAST:
			var id := String(c[0]).to_lower().replace(" ", "")
			if to == "" and not used.has(id):
				to = id
		for c in CAST:
			if String(c[0]).to_lower().replace(" ", "") == to:
				f.display_name = c[0]
				f.band_color = Color(c[1])
				f.switch_character(to)
				used[to] = true
				for c2 in f.get_children():   # its personality goes with the character (AAA phase 7)
					if c2.has_method("set_personality"):
						c2.set_personality(to)

func _new_fighter(nm: String, col := Color(0.91, 0.27, 0.23)) -> CharacterBody3D:
	var f := Fighter.new()
	f.name = "Fighter_" + nm.replace(" ", "")
	f.is_player = false
	f.display_name = nm
	f.band_color = col
	f.ladders = level.ladders
	f.ladder_normals = level.ladder_normals
	f.lifts = level.lifts
	f.game = game
	add_child(f)
	game.add_fighter(f)
	return f

## (i: the bot's place in `bots`, for its level from Random's mix; -1 while they're being added)
func _add_brain(f: Node, style: String, i := -1) -> void:
	var b := BotBrain.new()
	b.game = game
	b.style = style
	b.difficulty = _level_for(bots.size() if i < 0 else i)
	f.add_child(b)

## the start screen's Random bots (Pete, 11 Dec: "a random mixture of bots, some hard, some easy"): a level each, dealt
## at the match's start, at least one Easy and one Hard among them; the rest drawn from all three
var _mix: Array = []
static func bot_mix(n: int) -> Array:
	var m: Array = ["easy", "hard"]
	for i in n - 2:
		m.append(["easy", "normal", "hard"].pick_random())
	m.shuffle()
	return m

## the level of bot i: the saved one, or its own from the mix when Bots is Random
func _level_for(i: int) -> String:
	if String(Settings.bots) != "random":
		return String(Settings.bots)
	if _mix.is_empty():
		_mix = bot_mix(7)
	return String(_mix[i % _mix.size()])

## the map for this run: `--map=valley` / `--map=mansion`, an autotest file's "map" (the Mansion when it names none, so
## the checks never run on whichever map was last picked on the start screen), else the start screen's choice
func _map_choice() -> String:
	if Settings.map_next != "":   # (the win screen's Play again, on this map, or Next map: it wins, in the checks too)
		return Settings.map_next
	if Settings.open_select:   # (Play pressed with this map chosen on the start screen: it wins, in the checks too)
		return String(Settings.map)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			return a.trim_prefix("--map=")
	var auto := _autotest()
	if auto.get("enabled", false):
		return String(auto.get("map", "mansion"))
	if String(Settings.map) == "random":   # (Random saved: the game opens on one of the maps, drawn now)
		# (drawn once: this is asked again for the build and the map's look, and a fresh draw each time showed one map's
		# loading cards while it built another, under a third map's sky; seen 15 Dec, "THE VALLEY" over "BUILDING THE COVE")
		if _random_pick == "":
			_random_pick = random_map()
		return _random_pick
	return String(Settings.map) if LevelBuilder.Maps.has(String(Settings.map)) else "mansion"

## the start screen's Random map (Pete, 10 Dec): any of the maps, each as likely
static func random_map() -> String:
	return String(LevelBuilder.Maps.ORDER.pick_random())

## the game mode for this run, the same way: `--mode=king`, an autotest file's "mode" (Collection when it names none),
## else the start screen's choice (DESIGN §13)
const MODES := ["collection", "hide", "king", "splat", "race"]
func _mode_choice() -> String:
	if Settings.mode_next != "":   # (Random's draw, or Play again's mode: it wins, as map_next does)
		return Settings.mode_next
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			return a.trim_prefix("--mode=")
	var auto := _autotest()
	if auto.get("enabled", false):
		return String(auto.get("mode", "collection"))
	if String(Settings.mode) == "random":   # (Random saved: drawn once for this load; the loading screen and game agree)
		Settings.mode_next = random_mode()
		return Settings.mode_next
	return String(Settings.mode) if MODES.has(String(Settings.mode)) else "collection"

## the start screen's Random mode (Pete, 11 Dec): any of the modes, each as likely
static func random_mode() -> String:
	return String(MODES.pick_random())

## first spawn of the match: everyone out on the front and back lawns, spread out, facing the house; on the Valley,
## at its spawns all round the valley, facing the middle (1v1's): any map with its own builder, at its spawns
## (18 Dec, the review's B6) a fresh deal each match: you started at the map's first spawn (the Mansion: by the front
## door) and bot i at the next ones every time, so a map's first seconds always went the same way (King of the Hill's
## first race to the crown, on the Cove you 78 m from it and a bot 36 m). Now everyone gets a spawn of the map's at
## random, 8 m apart where there are enough; on the Mansion a lawn spot each, all facing the house (§2). The checks
## keep you at the first spawn (they set things up round it).
func _lawn_spawns() -> void:
	var testing: bool = _autotest().get("enabled", false)
	if level.site:
		var order: Array = level.spawns.duplicate()
		order.shuffle()
		if testing:
			order.erase(level.spawns[0])
			order.push_front(level.spawns[0])
		var picked: Array = []
		for s in order:   # 8 m apart first, then the rest
			var far := true
			for q in picked:
				if Vector2(float(s.x) - float(q.x), float(s.z) - float(q.z)).length() < 8.0:
					far = false
					break
			if far:
				picked.append(s)
		for s in order:
			if not picked.has(s):
				picked.append(s)
		var everyone: Array = [player] + bots
		for i in everyone.size():
			var s: Dictionary = picked[i % picked.size()]
			everyone[i].place(Vector3(float(s.x), float(s.y) + 0.05, float(s.z)), float(s.yaw))
		return
	var taken: Array[Vector3] = []
	var who: Array = bots.duplicate()
	if testing:
		taken.append(player.global_position)
	else:
		who.push_front(player)
	for f in who:
		var spot: Variant = game.pick_spot(game.cand_out, taken, 8.0)
		if spot == null:
			continue
		var p: Vector3 = spot
		taken.append(p)
		f.place(p + Vector3(0, 0.05, 0), atan2(-p.x, -p.z))   # (facing the house's middle; it was along the wall at the sides)

func set_bot_difficulty(d: String) -> void:
	Settings.bots = d
	Settings.save()
	if d == "random":
		_mix = bot_mix(7)
	for f in game.fighters:
		for c in f.get_children():
			if c.has_method("set_difficulty"):
				c.set_difficulty(_level_for(bots.find(f)) if d == "random" and bots.has(f) else ("normal" if d == "random" else d))

func _inputs() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "crouch": [KEY_C], "camera_toggle": [KEY_V], "pause": [KEY_ESCAPE, KEY_P],
		"weapon_melee": [KEY_1], "weapon_gun": [KEY_2],
		"fire": [], "aim": [], "weapon_next": [], "weapon_fists": [], "interact": [KEY_E], "use_mine": [KEY_Q], "use_stun": [KEY_G],
		"emote": [KEY_B],   # (15 Dec) a dance where you stand (fighter.gd emote_now)
		"scoreboard": [KEY_TAB],   # (15 Dec) held: everyone's score, big (ui/hud.gd)
		"look_left": [], "look_right": [], "look_up": [], "look_down": [],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		else:
			# (18 Dec, the review's B12) built again (a map switch loads the game again, and the input map outlives it): start
			# from nothing, so the defaults read below are the defaults, not your own keys, and nothing is added twice
			InputMap.action_erase_events(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	# mouse: left attacks, right aims, wheel up swaps weapon, wheel down goes to the bat (as on the web)
	for pair in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["weapon_next", MOUSE_BUTTON_WHEEL_UP], ["weapon_fists", MOUSE_BUTTON_WHEEL_DOWN]]:
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
	# controller: left stick moves, right stick looks, RT attacks, LT aims, RB swaps, A jumps, B crouches, X swaps guns
	# on a pickup, D-pad left lays a mine, D-pad right throws a stun grenade, Back camera
	var pad := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0], "move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0], "look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "aim": [JOY_AXIS_TRIGGER_LEFT, 1.0]}
	# the sticks' deadzones (controller pass, AAA phase 6): small, so a light push already moves you; the look stick's own
	# deadzone and curve are in fighter.gd (pad_look)
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		InputMap.action_set_deadzone(a, 0.18)
	for a in ["look_left", "look_right", "look_up", "look_down"]:
		InputMap.action_set_deadzone(a, 0.05)
	for a in ["fire", "aim"]:
		InputMap.action_set_deadzone(a, 0.2)
	for a in pad:
		var m := InputEventJoypadMotion.new()
		m.axis = pad[a][0]
		m.axis_value = pad[a][1]
		InputMap.action_add_event(a, m)
	for pair in [["jump", JOY_BUTTON_A], ["crouch", JOY_BUTTON_B], ["camera_toggle", JOY_BUTTON_BACK], ["pause", JOY_BUTTON_START], ["weapon_next", JOY_BUTTON_RIGHT_SHOULDER], ["interact", JOY_BUTTON_X], ["use_mine", JOY_BUTTON_DPAD_LEFT], ["use_stun", JOY_BUTTON_DPAD_RIGHT], ["scoreboard", JOY_BUTTON_DPAD_DOWN], ["emote", JOY_BUTTON_DPAD_UP]]:
		var b := InputEventJoypadButton.new()
		b.button_index = pair[1]
		InputMap.action_add_event(pair[0], b)
	# remember the default key/mouse binding of each action (for "reset"), then apply the saved rebinds
	for a in InputMap.get_actions():
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey or ev is InputEventMouseButton:
				_key_defaults[a] = ev
				break
	for a in Settings.keys:
		if not InputMap.has_action(a):
			continue
		var code: String = Settings.keys[a]
		var ev2: InputEvent = null
		if code.begins_with("k:"):
			var k := InputEventKey.new()
			k.physical_keycode = int(code.substr(2))
			ev2 = k
		elif code.begins_with("m:"):
			var mb2 := InputEventMouseButton.new()
			mb2.button_index = int(code.substr(2))
			ev2 = mb2
		if ev2:
			for old in InputMap.action_get_events(a):
				if old is InputEventKey or old is InputEventMouseButton:
					InputMap.action_erase_event(a, old)
			InputMap.action_add_event(a, ev2)

## lighting (DESIGN plan, "Visuals"): afternoon sun with soft shadows, sky light, filmic (AgX) tonemapping, and by
## quality setting: bounce light through the windows (SDFGI), ambient occlusion (SSAO) and indirect light (SSIL),
## screen-space reflections, a reflection probe per room, light shafts and haze (volumetric fog), glow on lamps and
## the SHOP sign, gentle colour grading. No vignette: the design stays minimal and clean.
const EXPOSURE_MIN := 70.0    # ISO-style: 100 is the fixed exposure the house was lit for
const EXPOSURE_MAX := 200.0
## (Pete, 18 Dec, the review's G1) where the glow starts: at 1.1 sunlit pale walls, the water's crests and pale clothes
## haloed white; what is made to glow carries level/materials.gd GLOW_LIFT more light, so it glows as before
const GLOW_FROM := 1.8

func _environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()   # blue sky with soft fair-weather clouds and the sun (level/sky.gdshader)
	sm.shader = SKY_SHADER
	sky.sky_material = sm
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.05
	_env.adjustment_saturation = 1.04
	we.environment = _env
	# eye adaptation (visual review 3 Dec, quick win 1): coming in off the sunny lawn the eye opens up, so the darkest rooms
	# (cinema, games, garage, observatory) read instead of going near black; outside it settles back. Held to about
	# -0.5 / +1 stop so a room's own mood stays
	var ca := CameraAttributesPractical.new()
	ca.auto_exposure_enabled = true
	ca.auto_exposure_min_sensitivity = EXPOSURE_MIN
	ca.auto_exposure_max_sensitivity = EXPOSURE_MAX
	ca.auto_exposure_scale = 0.4
	ca.auto_exposure_speed = 0.9
	we.camera_attributes = ca
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-48, 35, 0)
	_sun.light_energy = 1.6
	_sun.light_color = Color(1.0, 0.96, 0.9)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.light_cull_mask = 0xFFFFF & ~Studio.LAYER & ~(1 << 18)   # not the studio of character select and the podium, nor the Valley fort's cave (valley_fort.gd CAVE_LAYER)
	add_child(_sun)
	_apply_quality()

## Low / Medium / High (Settings → Graphics)
func _apply_quality() -> void:
	# (the preset's base quality sets the ambient light and the real-time bounce; each effect has its own setting since
	# the graphics presets, AAA phase 6)
	var q: String = Settings.quality
	var low := q == "low"
	var sh: String = Settings.shadows
	# Low has no bounce light, so it uses a neutral warm ambient instead of the blue sky's
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if low else Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_color = Color(0.66, 0.64, 0.6)
	_env.ambient_light_energy = 1.0 if low else 0.8
	# with the bake in, its light and probes replace the real-time bounce; (18 Dec, the review's B15) and on the Mansion
	# it's off from the start: it ran all through the build, before the bake went in, for nothing. (Pete, 18 Dec, the
	# review's G6) Medium has none on the big open maps either (maps.gd "medium_bounce": false): Medium is meant for a
	# GTX 1660 at 60, and there the sky's own light does (the shade a little paler; less sky light, tried at 0.35 and
	# 0.62, changed nothing that showed: the exposure takes it back)
	var lk: Dictionary = LevelBuilder.Maps.look(String(level.map) if level else _map_choice())
	var med_flat: bool = q == "medium" and not bool(lk.get("medium_bounce", true))
	_env.sdfgi_enabled = not low and not med_flat and _lightmap == null and not _bake_coming
	_indoors = -1   # _process sets the reflections again
	_env.sdfgi_use_occlusion = true
	_env.sdfgi_energy = 1.2
	_env.ssao_enabled = Settings.ssao
	_env.ssao_intensity = 1.6
	_env.ssil_enabled = Settings.ssil
	_env.ssil_intensity = 0.8
	var ultra := sh == "ultra"   # Ultra: ambient occlusion and indirect light at full resolution, softer shadow edges
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if ultra else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, not ultra, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH if ultra else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, not ultra, 0.5, 4, 50.0, 300.0)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if ultra else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if ultra else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	_env.ssr_enabled = Settings.ssr
	_env.ssr_max_steps = 48
	_env.ssr_fade_out = 2.5
	_env.volumetric_fog_enabled = Settings.fog
	_env.volumetric_fog_density = 0.0012   # a touch of haze for the light shafts, not a mist over the house (Pete, 25 Nov)
	_env.volumetric_fog_albedo = Color(1.0, 0.96, 0.9)
	_env.volumetric_fog_ambient_inject = 0.05
	_env.glow_enabled = Settings.glow
	_env.glow_intensity = 0.4
	_env.glow_bloom = 0.0                   # bloom lifted the whole picture: only bright lamps and signs glow now
	_env.glow_hdr_threshold = GLOW_FROM
	_sun.light_volumetric_fog_energy = 0.8
	_sun_far = {"low": 60.0, "ultra": 160.0}.get(sh, 120.0)
	_sun.directional_shadow_max_distance = _sun_far
	# (AAA phase 8) every cascade draws the shadow casters again, and sun shadows were 80% of what the slow rooms drew:
	# two cascades up to High, four on Ultra
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if ultra else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.shadow_blur = 1.0 if sh == "low" else 1.5
	_apply_aa()
	if _probes:
		_probes.visible = Settings.ssr
	Star.gold_plain(_indoors == 1 and not Settings.ssr)   # (18 Dec, G2: _process)
	# (Pete, 4 Dec: "Valley looks washed out and not as sharp as Mansion and I prefer Mansions look for that aspect")
	# The Mansion is lit by its bake, which keeps shadows deep; the Valley has none, and the real-time bounce at full
	# strength over an open valley under a blue sky filled every shadow to a milky grey (its darkest 2% sat at 30-40%
	# brightness, the Mansion's at 5-25%). Less bounce and a touch more contrast and colour give it the house's depth.
	# Each map's numbers are in level/maps.gd ("look"): the Valley's bounce 0.4, contrast 1.1, colour 1.08; the Mansion's
	# 1.2 (when it isn't baked), 1.05, 1.04.
	_env.sdfgi_energy = float(lk.bounce)
	if low:   # (18 Dec, the review's G5) Low's flat ambient is the map's own: the house's warm grey washed the others out
		var la: Array = lk.get("low_ambient", ["#a8a399", 1.0])
		_env.ambient_light_color = Color(String(la[0]))
		_env.ambient_light_energy = float(la[1])
	_env.adjustment_contrast = float(lk.contrast)
	_env.adjustment_saturation = float(lk.saturation)
	# the map's sun (Lighthouse Cove's golden hour: low, warm, from over the sea); the others keep the house's
	var sd: Array = lk.get("sun", [-48.0, 35.0])
	_sun.rotation_degrees = Vector3(float(sd[0]), float(sd[1]), 0)
	_sun.light_color = Color(String(lk.get("sun_colour", "#fff5e6")))
	_sun.light_energy = float(lk.get("sun_energy", 1.6))
	# the haze (volumetric fog) is the house's, for its light shafts; over the Cove's open bay, lit by a low sun behind it,
	# the same haze turned every view over the water milky (its own "fog" in maps.gd)
	_env.volumetric_fog_density = float(lk.get("fog", 0.0012))
	_env.volumetric_fog_albedo = Color(String(lk.get("fog_colour", "#fff5e6")))
	# (Lighthouse Cove) the low sky warmed round the sun; none on the others
	var skm := _env.sky.sky_material as ShaderMaterial
	if skm:
		skm.set_shader_parameter("warm", Color(String(lk.get("sky_warm", "#ffd0a0"))))
		skm.set_shader_parameter("warm_amt", float(lk.get("sky_warm_amt", 0.0)))

## anti-aliasing (Settings → Graphics): off, FXAA, SMAA, MSAA 2× / 4×, TAA or FSR 2. FSR 2 is AMD's temporal
## upscaler: it smooths edges itself (at 100% it's anti-aliasing only), so it takes over from TAA and MSAA and from FSR 1
## below 100%. Debanding is always on: it breaks up the steps in the sky's, fog's and glow's smooth gradients for next
## to nothing (Godot comparison, 5 Dec).
func _apply_aa() -> void:
	var vp := get_viewport()
	var aa: String = Settings.aa
	var fsr2 := aa == "fsr2"
	vp.msaa_3d = Viewport.MSAA_2X if aa == "msaa2" else (Viewport.MSAA_4X if aa == "msaa4" else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" else (Viewport.SCREEN_SPACE_AA_SMAA if aa == "smaa" else Viewport.SCREEN_SPACE_AA_DISABLED)
	vp.use_taa = aa == "taa"
	vp.use_debanding = true
	if fsr2:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if int(Settings.render_scale) < 100 else Viewport.SCALING_3D_MODE_BILINEAR

## Settings → Display and Graphics: window mode, v-sync, frame-rate limit, the 3D view's resolution, brightness,
## anti-aliasing and the size of the HUD and menus
func _apply_display() -> void:
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_WINDOWED
		match String(Settings.window_mode):
			"borderless": mode = DisplayServer.WINDOW_MODE_FULLSCREEN
			"fullscreen": mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		# (played inside the editor's Game tab, the editor owns the window: leave it be)
		if not Engine.is_embedded_in_editor() and DisplayServer.window_get_mode() != mode and not (mode == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(Settings.max_fps)
	var vp := get_viewport()
	vp.scaling_3d_scale = clampf(float(Settings.render_scale) / 100.0, 0.5, 1.0)   # (the upscaler: _apply_aa)
	_fit_ui()
	if not get_window().size_changed.is_connected(_fit_ui):
		get_window().size_changed.connect(_fit_ui)
		# (15 Dec) the game's own icon on its window and the taskbar, in place of Godot's (tools/icon/make_icon.py)
		if DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor() and ResourceLoader.exists("res://icon.png"):
			DisplayServer.set_icon((load("res://icon.png") as Texture2D).get_image())
	if _env:
		_env.adjustment_brightness = clampf(float(Settings.brightness) / 100.0, 0.5, 1.5)
	_apply_aa()

## (15 Dec) the HUD and menus are laid out for a 1080-high screen and scale with the window, times Settings → HUD and
## menu size. They kept their pixel size before: a 900-high window cut the start screen's last rows off, and on a 4K
## screen everything was half the size. A narrow window goes by its width (1600 across shows everything).
const UI_BASE := Vector2(1600.0, 1080.0)

static func ui_fit(window: Vector2) -> float:
	return clampf(minf(window.y / UI_BASE.y, window.x / UI_BASE.x), 0.5, 3.0)

func _fit_ui() -> void:
	var win := get_window()
	# (a headless run has no real window: its size is a few pixels, and the checks' clicks are placed for no fit)
	var fit := 1.0 if DisplayServer.get_name() == "headless" else ui_fit(Vector2(win.size))
	var k := clampf(float(Settings.ui_scale) / 100.0, 0.75, 1.5) * fit
	if absf(win.content_scale_factor - k) > 0.001:
		win.content_scale_factor = k

## Settings → Sound → Mute in the background; and (15 Dec) clicking away from the game pauses a match
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if Settings.mute_unfocused:
			AudioServer.set_bus_mute(0, true)
		# (not when run from the editor: the bridge plays the game with its window in the background)
		if not OS.has_feature("editor"):
			_pause_for_focus()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, false)

## the match pauses, as Esc does, when the window loses focus: the bots played on without you (15 Dec). True if it did
func _pause_for_focus() -> bool:
	if not is_inside_tree() or menu == null or game == null or menu.visible or _resetting or _test_no_pause or get_tree().paused:
		return false
	if not game.state in ["fight", "countdown"]:
		return false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_pause()
	return true

## baked surfaces get no reflections from the real-time bounce light, so indoors the glossy floors reflected the open
## blue sky (white tiles went blue): with the bake in and the camera inside the house, reflections come from the room
## probes and the screen only; outside, the sky is reflected as before
var _indoors := -1
var _sun_far := 120.0
## (AAA phase 8) inside the house the sun only reaches you through windows, and the lawn you see through them is near:
## its shadows stop at 45 m there, so the rooms beyond don't all get drawn into the sun's shadow map
const SUN_FAR_INSIDE := 45.0

func _process(_dt: float) -> void:
	if _lightmap == null or _env == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var inside := 1 if absf(p.x) < 40.0 and absf(p.z) < 27.0 and p.y < 11.3 else 0
	if inside != _indoors:
		_indoors = inside
		Star.gold_plain(inside == 1 and not Settings.ssr)   # (18 Dec, G2: nothing for the gold to reflect)
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if inside == 1 else Environment.REFLECTION_SOURCE_BG
		_sun.directional_shadow_max_distance = minf(_sun_far, SUN_FAR_INSIDE) if inside == 1 else _sun_far

## baked lighting (AAA phase 3, level/lightmap.gd): the sun's and sky's bounce light and the steady lamps, baked in the
## editor, on every quality setting; what moves is lit by the bake's probes. Without a bake the game lights as before.
func _add_lightmap() -> void:
	if not Lightmap.available():
		return
	var data := load(Lightmap.DATA_PATH) as LightmapGIData
	if data == null or data.get_user_count() == 0:
		return   # not baked yet
	Lightmap.prepare(level)
	_lightmap = Lightmap.make_node()
	_lightmap.light_data = data
	level.add_child(_lightmap)
	_apply_quality()

## one reflection probe per room (5 × 3 a floor), captured once, so glossy floors and glass show the room around
## them; High only
func _add_probes() -> void:
	var h: Dictionary = level.house
	if h.is_empty():
		return
	_probes = Node3D.new()
	_probes.name = "Probes"
	add_child(_probes)
	var hx: float = float(h.x)
	var hz: float = float(h.z)
	var cw := hx * 2.0 / 5.0
	var cd := hz * 2.0 / 3.0
	for fl in 2:
		for i in 5:
			for j in 3:
				var p := ReflectionProbe.new()
				p.update_mode = ReflectionProbe.UPDATE_ONCE
				p.size = Vector3(cw, 5.6, cd)
				p.box_projection = true
				p.interior = true
				p.enable_shadows = false
				p.intensity = 0.8
				p.position = Vector3(-hx + cw * (i + 0.5), (0.0 if fl == 0 else 5.8) + 2.8, -hz + cd * (j + 0.5))
				_probes.add_child(p)
	_probes.visible = Settings.ssr

## soft ceiling lights through the house on both floors (no shadows, so 100-odd of them stay cheap), so rooms
## away from the windows aren't black; the art pass replaces these with the real lamps
func _house_lights() -> void:
	var h: Dictionary = level.house
	if h.is_empty():
		return
	var hx: float = h.x
	var hz: float = h.z
	for fy in [4.6, 10.2]:
		var x := -hx + 4.5
		while x < hx:
			var z := -hz + 4.0
			while z < hz:
				var l := OmniLight3D.new()
				l.position = Vector3(x, fy, z)
				l.light_energy = 1.15
				l.light_color = Color(1.0, 0.95, 0.86)
				l.omni_range = 9.5
				l.omni_attenuation = 1.2
				l.shadow_enabled = false
				level.add_child(l)
				z += 8.0
			x += 9.0

func _unhandled_input(e: InputEvent) -> void:
	if menu == null or game == null or menu.visible or _resetting:   # (still loading, a menu open, or a new match being set out)
		return
	if _test_no_pause and e.is_action_pressed("pause"):
		return   # the checks are running: a key pressed on the PC mustn't freeze them

	# after a win, nothing until the win screen is up: in the 2.2 s winner's moment a jump (Space / A are ui_accept too)
	# restarted the match and Esc quit, skipping the podium and results (review, 2 Dec)
	var win_up: bool = win_screen != null and win_screen._root != null
	if e.is_action_pressed("pause"):
		if game.state == "won":
			if win_up:
				_on_quit_to_menu()   # results: Esc goes back to the start screen
		elif game.state in ["fight", "countdown"]:
			get_tree().paused = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			menu.show_pause()
	elif e.is_action_pressed("ui_accept") and game.state == "won":
		if win_up:
			_play_again()   # play again, straight into the countdown
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and game.state != "won":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()   # the click that grabs the mouse doesn't also punch
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3 and Settings.dev_tools():
		game.debug = not game.debug   # (dev only: its labels name the open shop, which §6 keeps hidden; review 2 Dec)

# ---------------- scripted checks (autotest.json) ----------------
## autotest.json, or another checks file named on the command line (godot --path collection -- --autotest=<file>),
## which writes shots/autotest_<file>.txt instead, so two runs can go side by side
var _log_name := "autotest.txt"
func _autotest() -> Dictionary:
	var path := "res://autotest.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			path = a.trim_prefix("--autotest=")
			if not path.begins_with("res://") and not path.is_absolute_path():
				path = "res://" + path
			_log_name = "autotest_%s.txt" % path.get_file().get_basename()
	if not FileAccess.file_exists(path):
		return {}
	var t = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
	return t if t is Dictionary else {}

var _logf: FileAccess
func _log(t: String) -> void:
	print(t)
	if _logf == null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
		FileAccess.open("res://shots/.gdignore", FileAccess.WRITE)   # keep the editor from importing test screenshots
		var lp := "res://shots/" + _log_name
		if Settings.has_meta("hour_t0") and FileAccess.file_exists(lp):   # ("hour_secs") match after match: one log
			_logf = FileAccess.open(lp, FileAccess.READ_WRITE)
			_logf.seek_end()
		else:
			_logf = FileAccess.open(lp, FileAccess.WRITE)
	_logf.store_line(t)
	_logf.flush()

## the sound cues added 3 Dec ("sounds": true, with the dummies): the 10th star's chime, the cash-in's depositing sound
## and the one for a cash-in cut short, and the aim warning's sound from behind but not from ahead
func _sound_checks() -> void:
	var heard: Array = []
	var was_listener := Sfx.listener
	Sfx.listener = func(nm: String, _at: Vector3, _r: float): heard.append(nm)
	var lawn := Vector3(0, 0.05, -31)
	# the 10th star
	player.place(lawn, 0.0)
	game.add_stars(player, game.STARS - 1 - player.stars)
	var st: Node = game.stars.filter(func(s): return s.active)[0]
	game._take_star(player, st)
	var tenth := heard.has("star_last")
	heard.clear()
	game.add_stars(player, -2)
	game._take_star(player, game.stars.filter(func(s): return s.active)[0])
	var ninth := heard.has("star_b") and not heard.has("star_last")   # (the pluck since 6 Dec; it was "bing")
	var ding := heard.has("star_ding")   # (10 Dec) and the ding over it, a step higher each star held
	var rates: Array = []
	for k in [1, 2, 5, 9]:
		rates.append("%d: %.2f" % [k, game.ding_rate(k)])
	_log("AUTOTEST star ding: played=%s, rates by stars held %s (want true, rising from 1.00; the HUD's pop: the star_burst check)" % [ding, ", ".join(rates)])
	# depositing, then stepping off half way
	game.add_stars(player, game.STARS - player.stars)
	var face: Vector3 = level.shop_spots[game.shop_i].face
	heard.clear()
	player.place(game.cash_point + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(1.0)
	var depositing := heard.has("cash_in")
	# (Pete, 10 Dec) with 10 stars the open shop pings on your minimap at once and every 10 s
	var mm: Node = hud.minimap if hud else null
	if mm:
		_log("AUTOTEST shop ping: 1 s after the 10th star showing=%.2f, pings %d, the shop %s (want over 0, 1 or more)" % [mm.shop_ping(), mm.shop_pings, level.shop_spots[game.shop_i].name])
	var snd_on: bool = game._cash_snd.has(player) and is_instance_valid(game._cash_snd[player])
	player.place(game.cash_point + face * 6.0 + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.2)
	var failed := heard.has("cash_fail")
	var snd_off: bool = not game._cash_snd.has(player)
	var bed_buses := {}
	for n in find_children("*", "AudioStreamPlayer3D", true, false):
		var sp := n as AudioStreamPlayer3D
		if sp.stream is AudioStreamOggVorbis and (sp.stream as AudioStreamOggVorbis).loop:
			bed_buses[String(sp.bus)] = int(bed_buses.get(String(sp.bus), 0)) + 1
	var hb_bus := "-"
	if heartbeat:
		for c in heartbeat.get_children():
			if c is AudioStreamPlayer:
				hb_bus = String((c as AudioStreamPlayer).bus)
	_log("AUTOTEST mix: %s; looping beds by bus %s; the heartbeat on %s (want Beds sends to SFX, ducked by Weapons; Music ducked by Weapons; Heartbeat sends to SFX, not ducked; Master limited at -0.8 dB; every bed on Beds; the heartbeat on Heartbeat)" % [Sfx.mix_report(), str(bed_buses), hb_bus])
	var shot_of := {}      # shot sound -> the guns that play it at pitch 1
	var no_file: Array = []
	var off_bus: Array = []
	for id in Weapons.STATS:
		var ws: Dictionary = Weapons.STATS[id]
		if not ws.has("sound"):
			continue
		var sn: String = ws.sound[0]
		if Sfx._stream(sn) == null:
			no_file.append(id)
		if not Sfx.WEAPON_SOUNDS.has(sn):
			off_bus.append(id)
		if not shot_of.has(sn):
			shot_of[sn] = []
		shot_of[sn].append(id)
	var shared: Array = []
	for sn in shot_of:
		if shot_of[sn].size() > 1:
			shared.append("%s: %s" % [sn, ", ".join(shot_of[sn])])
	_log("AUTOTEST gun sounds: %d guns, %d shot files; no file %s, not on the Weapons bus %s; shared by more than one gun: %s (want none missing, none off the bus; only the Splat snipers share hdr and kar)" % [Weapons.STATS.size() - 2, shot_of.size(), str(no_file), str(off_bus), "; ".join(shared)])
	_log("AUTOTEST sounds: 10th star chime=%s, 9th the usual=%s; cash-in depositing=%s (playing %s), stepped off: fail=%s, depositing stopped=%s (want all true)" % [tenth, ninth, depositing, snd_on, failed, snd_off])
	# the aim warning: a dummy with a gun behind you, then ahead
	var live: Array = dummies.filter(func(d): return d.alive and not d.downed)
	var dm: Node = live[0] if not live.is_empty() else dummies[2]   # (the earlier checks may have taken some down)
	var res := []
	for c in [[Vector3(-5, 0, -4), atan2(5.0, 4.0), "behind"], [Vector3(7, 0, 0), -PI / 2, "side"], [Vector3(0, 0, 7), PI, "ahead"]]:   # (not straight back: a hedge)
		player.place(lawn, 0.0)
		dm.place(lawn + c[0], c[1])
		dm.gun_id = "mp5"
		dm.slot = "gun"
		aim_warn._next.clear()   # (one dummy for all three: no 4 s gap between cases)
		var n0: int = aim_warn.played
		await _wait(0.8)
		res.append("%s %d" % [c[2], aim_warn.played - n0])
		dm.place(lawn + Vector3(20, 0, 0), 0.0)
		await _wait(0.1)
	dm.gun_id = ""
	dm.slot = "melee"
	_log("AUTOTEST aim sound (%s): %s (want behind 1, side 1, ahead 0)" % [AimWarning.SOUND, ", ".join(res)])
	Sfx.listener = was_listener
	game.add_stars(player, -player.stars)

## (4 Dec) ladders climb themselves: a stand-in ladder on the lawn (the Mansion has none since 29 Nov), walked into for
## a moment then let go; and stepped onto from the top with no key held. Then kills speeding up health coming back.
func _ladder_regen_checks() -> void:
	var was_ladders: Array[AABB] = player.ladders
	var was_normals: Array[Vector3] = player.ladder_normals
	var foot := Vector3(-8, 0.05, -31)
	var box := AABB(foot + Vector3(-0.5, -0.05, 1.0), Vector3(1.0, 4.0, 0.3))
	var lads: Array[AABB] = [box]
	var norms: Array[Vector3] = [Vector3(0, 0, -1)]
	player.ladders = lads
	player.ladder_normals = norms
	player.autopilot = true   # (in_move stays as set here)
	player.place(foot, 0.0)   # facing +z, into the ladder
	player.in_move = Vector2(0, 1)
	await _wait(0.25)
	player.in_move = Vector2.ZERO
	var top := 0.0
	var t_end := Time.get_ticks_msec() + 3000   # (4 m at 2 m/s, with time to spare)
	while Time.get_ticks_msec() < t_end:
		await get_tree().physics_frame
		top = maxf(top, player.global_position.y)
	var up_ok := top > box.end.y - 0.7
	# from the top: on the rungs with nothing held you go down at the climb speed, not fall
	player.place(Vector3(foot.x, box.end.y + 0.1, box.get_center().z), PI)
	var vy := 0.0
	for i in 40:
		await get_tree().physics_frame
		if player.on_ladder and not player.is_on_floor():
			vy = player.velocity.y
	var down_ok := absf(vy + player.LADDER_SPEED) < 0.01
	player.ladders = was_ladders
	player.ladder_normals = was_normals
	player.autopilot = false
	_log("AUTOTEST ladder auto-climb: let go at the bottom, reached %.1f of %.1f m (up %s); stepped on at the top, going %.1f m/s (down %s) (want both true)" % [top - foot.y, box.size.y, up_ok, vy, down_ok])
	# kills speed up regen: hurt 1.1 s ago (2 s wait since 10 Dec, 1.5 from a kill), no kills = still waiting; 1 kill =
	# 1.5x, coming back for the last 0.1 s, and in Star Hunt 4 kills the same (capped, Pete 18 Dec; 3x elsewhere)
	# (still_t cleared each time: no standing-still boost here)
	player.place(foot + Vector3(0, 0, -3), 0.0)
	var res := []
	for k in [0, 1, 4]:
		player.streak = k
		player.hp = 50.0
		player.still_t = 0.0
		player.last_hurt = player._now() - 1.1
		await _wait(0.5)
		res.append("%d kills: +%.0f HP (%.1f HP/s after %.1f s)" % [k, player.hp - 50.0, player.regen_rate(), player.regen_delay()])
	_log("AUTOTEST kill regen: %s (want 0 kills +0, 1 kill about +2, 4 kills about +2 in Star Hunt, +4 in the other modes)" % ", ".join(res))
	# (Pete, 10 Dec) standing still: twice as fast after 1 s still
	player.streak = 0
	player.hp = 20.0
	player.last_hurt = player._now() - 5.0
	player.still_t = 0.0
	await _wait(0.6)
	var r_moving_soon: float = player.regen_rate()
	await _wait(0.8)
	_log("AUTOTEST still regen: 0.6 s still %.0f HP/s, 1.4 s still %.0f HP/s (still=%s) (want 15, 30, true)" % [r_moving_soon, player.regen_rate(), player.regen_still()])
	player.hp = 100.0
	player.streak = 0
	player.hp = player.HP_MAX

## (4 Dec) several mines and stuns at once (up to 3 each), and walking over your own gun gives you its ammo
func _carry_checks() -> void:
	var res := []
	player.mines = 0
	player.stuns = 0
	player.daze_t = 0.0   # (the right click check's stun can still have you: stunned, no items, 12 Dec)
	for k in ["mine", "stun"]:
		var pk: Node = null
		for p in game.pickups:
			if p.kind == k:
				pk = p
		if pk == null:
			res.append("%s: no pickup" % k)
			continue
		var took := []
		for i in 4:
			took.append(pk._take(player))
		res.append("%s took %s, carrying %d" % [k, str(took), player.mines if k == "mine" else player.stuns])
	var laid: bool = player.use_mine()
	res.append("one laid=%s, %d left" % [laid, player.mines])
	game.gadgets.clear_all()
	player.mines = 0
	player.stuns = 0
	_log("AUTOTEST lethals: %s (want true x3 then false, 3, then 2 left)" % "; ".join(res))
	player.place(Vector3(-24, 0.05, -32), 0.0)
	player.give_gun("mp5", 6, "gold")
	var lying := func() -> Array: return game.pickups.filter(func(p): return p.temporary and p.active and p.id == "mp5").map(func(p): return p.ammo)
	var before: Array = lying.call()
	await _wait(0.2)
	var mag: int = Weapons.full("mp5")   # (80 since 10 Dec)
	game.drop_gun(player.global_position, "mp5", mag, "lava")
	await _wait(0.3)
	var first := "%s %d %s" % [player.gun_id, player.ammo, player.gun_skin]
	game.drop_gun(player.global_position, "mp5", mag, "lava")
	await _wait(0.3)
	var second := "%d" % player.ammo
	game.drop_gun(player.global_position, "mp5", mag, "lava")
	await _wait(0.3)
	var after: Array = lying.call()
	_log("AUTOTEST same gun ammo: 6 + %d -> %s; + %d more -> %s (cap %d); lying mp5s before %s, after %s (want mp5 86 gold, 160, and one more lying: 80, the one you couldn't take any of; the second went with its spare 6, 7 Dec)" % [mag, first, mag, second, player.ammo_cap("mp5"), str(before), str(after)])
	# (7 Dec) the same gun dropped by someone eliminated isn't offered: walking over it takes its bullets and it goes
	for p in game.pickups.filter(func(p): return p.temporary):
		p._remove()
	player.ammo = 10
	var bc: Node = game.drop_gun(player.global_position, "mp5", 12, "lava")
	bc.by_choice = true
	await _wait(0.3)
	_log("AUTOTEST same gun dropped by the eliminated: 10 + 12 -> %d, gun gone=%s, offered=%s (want 22, true, false)" % [player.ammo, not is_instance_valid(bc) or not bc.active, player.swap_offer != null and is_instance_valid(player.swap_offer)])
	# (7 Dec) a kill gives half a load of the gun you carry; nothing with just the bat
	player.ammo = 5
	var k_half: int = ceili(Weapons.full("mp5") / 2.0)
	var k_gun: int = game.kill_ammo(player)
	var k_after: int = player.ammo
	var k_gid: String = player.gun_id
	player.gun_id = ""
	player.ammo = 0
	var k_bat: int = game.kill_ammo(player)
	player.gun_id = k_gid
	player.ammo = k_after
	_log("AUTOTEST kill ammo: mp5 5 + %d -> %d (want %d); with just the bat +%d (want 0)" % [k_gun, k_after, 5 + k_half, k_bat])
	for p in game.pickups.filter(func(p): return p.temporary):
		p._remove()
	player.gun_id = ""
	player.ammo = 0
	player.select_slot("melee")
	# (5 Dec) run a gun dry, walk into the open shop and it's refilled, with a message
	player.give_gun("uzi", 0, "toxic")
	player._after_shot(game)   # (as if the last bullet was just fired)
	var dry := "%s, waiting %s" % [player.current_weapon(), str(player.empty_gun)]
	var r0: int = game.refills
	var msg := [""]
	var on_msg := func(a: String, b: String, _t: float) -> void: msg[0] = "%s / %s" % [a, b]
	game.center_msg.connect(on_msg)
	# (7 Dec) you keep it in your hands, empty: the trigger only clicks, with a reminder
	player.fire_t = 0.0
	player._attack()
	_log("AUTOTEST empty gun kept: holding %s with %d, a pull says '%s' (want uzi, 0, OUT OF AMMO / Refill it at the shop)" % [player.current_weapon(), player.ammo, msg[0]])
	var sp: Dictionary = level.shop_spots[game.shop_i]
	player.place(sp.pos + sp.face * ShopCover.CENTRE + Vector3(0, 0.1, 0), 0.0)
	await _wait(0.3)
	await _snap("refill.png")
	game.center_msg.disconnect(on_msg)
	_log("AUTOTEST shop refill: dry -> %s; at the open shop -> %s %d %s, refills %d, message '%s' (want uzi, [uzi, toxic]; uzi 80 toxic, 1, AMMO REFILLED)" % [dry, player.gun_id, player.ammo, player.gun_skin, game.refills - r0, msg[0]])
	# (Pete, 10 Dec) a gun that isn't dry is topped up to full too, one refill every 2 minutes; before that the screen
	# says how long is left
	var msg2 := [""]
	var on_msg2 := func(a: String, _b: String, _t: float) -> void: if a.begins_with("NEXT"): msg2[0] = a
	game.center_msg.connect(on_msg2)
	var at_open := func() -> void:   # (the shop moves every minute: stand in whichever is open now)
		game.shop_t = maxf(game.shop_t, 30.0)
		var s2: Dictionary = level.shop_spots[game.shop_i]
		player.place(s2.pos + s2.face * ShopCover.CENTRE + Vector3(0, 0.1, 0), 0.0)
	at_open.call()
	player.ammo = 30
	await _wait(0.3)
	var too_soon: int = player.ammo
	game._refilled_at[player] = game.clock - game.REFILL_EVERY - 0.1   # (as if 2 minutes had gone by)
	await _wait(0.3)
	var due: int = player.ammo
	game._refilled_at[player] = game.clock - game.REFILL_EVERY - 0.1
	player.give_gun("rocket", 3, "classic")
	at_open.call()
	await _wait(0.3)
	game.center_msg.disconnect(on_msg2)
	_log("AUTOTEST shop top-up: uzi on 30 just after a refill -> %d, saying '%s'; 2 minutes on -> %d; launcher on 3 -> %s %d (want 30, NEXT REFILL IN 2:00 or 1:59, 80, rocket %d)" % [too_soon, msg2[0], due, player.gun_id, player.ammo, Weapons.full("rocket")])
	game._refilled_at.clear()   # (the checks after refill again)
	player.gun_id = ""
	player.ammo = 0
	player.select_slot("melee")
	player.place(Vector3(-24, 0.05, -32), 0.0)
	# (4 Dec) an eliminated player's gun lies where they fell for 5 s
	var dv: Node = null
	for o in game.fighters:
		if o != player and o.alive and not o.downed:
			dv = o
			break
	if dv:
		dv.give_gun("uzi", 12, "toxic")
		var dpos: Vector3 = dv.global_position
		for o in game.fighters:   # (nobody standing beside it to take it at once)
			if o != dv and o != player and o.alive and o.global_position.distance_to(dpos) < 3.0:
				o.place(o.global_position + Vector3(6, 0.1, 0), 0.0)
		dv._die(player)
		var lie: Array = game.pickups.filter(func(p): return p.temporary and p.active and p.id == "uzi" and Vector2(p.global_position.x - dpos.x, p.global_position.z - dpos.z).length() < 1.0)
		var lie_s := "%d (%s)" % [lie.size(), ("%d bullets, %s, %.1f s" % [lie[0].ammo, lie[0].skin, lie[0].life]) if lie.size() > 0 else "-"]
		await _wait(5.4)
		var left: int = lie.filter(func(p): return is_instance_valid(p) and p.active).size()
		_log("AUTOTEST death drop: their gun on the ground: %s; still there after 5.4 s: %d (want 1 (12 bullets, toxic, 5.0 s), 0)" % [lie_s, left])
		# (7 Dec) you only take it if you choose to: standing on it offers it, interact picks it up
		var dv2: Node = null
		for o in game.fighters:
			if o != player and o != dv and o.alive and not o.downed:
				dv2 = o
				break
		if dv2:
			player.gun_id = ""
			player.ammo = 0
			player.select_slot("melee")
			dv2.give_gun("vector", 9, "gold")
			var d2pos: Vector3 = dv2.global_position
			for o in game.fighters:
				if o != dv2 and o != player and o.alive and o.global_position.distance_to(d2pos) < 3.0:
					o.place(o.global_position + Vector3(6, 0.1, 0), 0.0)
			dv2._die(player)
			player.place(d2pos + Vector3(0, 0.1, 0), 0.0)
			await _wait(0.4)
			var stood := "%s, offered %s" % [player.current_weapon(), player.swap_offer != null and is_instance_valid(player.swap_offer) and player.swap_offer.id == "vector"]
			if player.swap_offer != null and is_instance_valid(player.swap_offer):
				player.swap_offer.swap(player)
			_log("AUTOTEST death drop by choice: standing on it -> %s; interact -> %s %d %s (want bat, offered true; vector 9 gold)" % [stood, player.current_weapon(), player.ammo, player.gun_skin])
			player.gun_id = ""
			player.ammo = 0
			player.select_slot("melee")
	# (4 Dec) pickups in crates: walk into one and it bursts, and the HUD spins what was in it
	var box: Node = null
	var boxed := 0
	for p in game.pickups:
		if p.active and p.boxed:
			boxed += 1
			if p.kind == "boost" or box == null:
				box = p
	if box == null:
		_log("AUTOTEST crates: no pickup in a crate (%d pickups)" % game.pickups.size())
		return
	var shown0: int = hud.reveal.shown if hud and hud.reveal else -1
	var what := "%s %s" % [box.kind, box.id]
	player.last_hurt = -100.0   # (not hit lately: mid-fight the picture is left out, Pete 18 Dec)
	player.place(box.global_position + Vector3(0.5, 0.1, 0), 0.0)
	await _wait(0.4)
	var shown1: int = hud.reveal.shown if hud and hud.reveal else -1
	_log("AUTOTEST crates: %d of %d pickups in crates; walked into one (%s): burst=%s, taken=%s, reveal on screen %s (want all placed ones boxed, true, true, true)" % [boxed, game.pickups.size(), what, box.bursts > 0, not box.active, shown1 > shown0])
	player.boost_t = 0.0
	player.mines = 0
	player.stuns = 0
	if player.gun_id != "":
		player.gun_id = ""
		player.ammo = 0
		player.select_slot("melee")

func _run_autotest(cfg: Dictionary) -> void:
	await get_tree().create_timer(1.0).timeout
	if cfg.get("menu", false):
		await _menu_checks()
	if cfg.get("map_stills", false):   # (needs a screen) the start screen's pictures of this map, then quit
		await _map_stills(cfg)
		return
	_test_no_pause = true
	# (15 Dec: Star Hunt's 6-minute clock) the scripted checks stand about for longer than a match; only the checks that
	# play one keep it
	game.no_limit = not (cfg.get("bots_match", false) or cfg.get("rematch", false) or cfg.get("quit_menu", false))
	_log("AUTOTEST load: %d ms from start to playable (steps from %d ms: %s; nav bake %d ms)" % [load_ms, _t_start, ", ".join(load_steps), game.nav_ms])
	_log("AUTOTEST load, the map's build in parts (ms): %s" % ", ".join(level.build_parts))
	_log("AUTOTEST boxes=%d ladders=%d roof zips=%d (white ladders taken out: %s) lifts=%d spawns=%d dressed=%s, %d small things with a draw distance, floor furniture %d + %d, deck screens renamed %s (want 3)" % [level.get_child_count(), level.ladders.size(), level.roof_zips.size(), str(level.edits.get("ladders", [])), level.lifts.size(), level.spawns.size(), level.dressed, level.ranged, level.floor_things[0].size(), level.floor_things[1].size(), str(level.edits.get("fm_screens", 0))])
	while game.state != "fight":   # the 3 s countdown
		await get_tree().physics_frame
	if cfg.get("quit_menu", false):   # (ends the run)
		await _quit_menu_check(cfg)
		return
	if cfg.get("rematch", false):   # (ends the run)
		await _rematch_check(cfg)
		return
	if cfg.get("tutorial", false):   # first, while the match is fresh
		await _tutorial_checks()
	if cfg.get("sounds", false):   # (early, while every dummy is still standing)
		await _sound_checks()
	if cfg.get("colours", false):
		await _colour_checks()
	if cfg.get("captions", false):
		await _caption_checks()
	if cfg.get("pad", true):
		_pad_checks()
	if cfg.get("character", false):
		await _character_preview(cfg)
	if cfg.get("movement", true):
		await _movement_checks(cfg)
		await _ladder_regen_checks()
	if cfg.get("mansion", false):
		await _mansion_checks()
	if cfg.get("combat", false):
		_gun_role_checks()
		_spawn_checks()
		await _combat_checks()
		await _feel_checks()
		await _fx_checks()
		_bot_gun_checks()
		await _view_checks()
		await _face_checks()
	if cfg.get("crown", false):
		await _crown_checks()
	if cfg.get("king", false) and game.king:
		await _king_checks()
	if cfg.get("hide_seek", false) and game.hide_seek:
		await _hide_checks()
	if cfg.get("covers_tour", false) and game.hide_seek:
		await _covers_tour(cfg.get("tour_kinds", []))
	if cfg.get("stars", false):
		await _pair_checks()
		await _star_checks()
	if cfg.get("valley_zips", false):
		await _valley_zip_checks()
	if cfg.get("cove_zips", false):   # (Lighthouse Cove: every zip ridden, as the Valley's are)
		await _valley_zip_checks()
	if cfg.get("valley_detail", false) and level.valley_map:
		await _valley_detail_checks()
	if cfg.get("valley_ways", false) and level.valley_map:
		await _valley_ways_checks(cfg)
	if cfg.get("valley_fort", false) and level.valley_map:
		await _fort_checks()
	if cfg.get("valley_ways", false) and level.valley_map:
		await _low_roof_check()
	if cfg.get("lair_corners", false) and level.valley_map and level.valley_map.fort:
		await _lair_corners()
	if cfg.get("toybox_ways", false) and level.site and level.site.has_method("ride_report"):   # (Toybox, phase 2: every ride ridden)
		const ToyboxCheck := preload("res://level/toybox_check.gd")
		await ToyboxCheck.run(self)
	if cfg.get("reset", false):
		await _reset_check()
	if cfg.get("star_burst", false):
		cfg_star_yaw = float(cfg.get("star_yaw", 0.0))
		await _star_burst_check()
	if cfg.get("move_sweep", false):
		cfg_sweep_off = str(cfg.get("move_sweep")) == "both"
		cfg_sweep_edges = str(cfg.get("move_sweep")) == "edges"
		sweep_trace = cfg.get("sweep_trace", false)
		if cfg.has("trace_spots"):   # [[x, y, z, degrees], ...]: only these, frame by frame
			const MoveSweep := preload("res://fighter/move_sweep.gd")
			game.state = "fight"
			player.autopilot = true
			player.invulnerable = true
			for sp in cfg.trace_spots:
				await MoveSweep._trace(self, player, Vector3(sp[0], sp[1], sp[2]), deg_to_rad(float(sp[3])))
			player.autopilot = false
		else:
			await _move_sweep()
	if cfg.get("bots_match", false):
		await _bots_match(cfg)
		while _hour_on(cfg) and not _hour_up(cfg):   # the long test: Play again, as from the results (12 Dec: the world kept, _reset_match)
			await get_tree().create_timer(8.0).timeout   # (the podium)
			Settings.set_meta("hour_n", int(Settings.get_meta("hour_n", 1)) + 1)
			await _play_again()
			_log("AUTOTEST hour: Play again set the match back in %d ms (under the black), %d nodes" % [reset_ms, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
			while game.state != "fight":   # the 3 s countdown, as after a load
				await get_tree().physics_frame
			await _bots_match(cfg)
		if _hour_on(cfg):
			_log("AUTOTEST hour test done: %d matches in %.1f min" % [int(Settings.get_meta("hour_n", 1)), _hour_min()])
	if cfg.get("guns", false):
		await _gun_shots(cfg)
	# screenshots
	if cfg.get("uncapped", false):   # measure the frame rate without v-sync or a cap (this run only, not saved)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	var perf_rows: PackedStringArray = []
	for sh in cfg.get("shots", []):
		player.invulnerable = true   # nobody spoils a screenshot
		if sh.has("quality") and sh.quality != Settings.preset:   # a preset for the shot (low, medium, high, ultra)
			Settings.apply_preset(String(sh.quality))
			_apply_quality()
			if lights:
				lights.set_quality(String(Settings.shadows))
		Settings.camera_mode = sh.get("cam", "third")
		player.apply_camera_mode()
		if not sh.get("stay", false):   # (8 Dec) "stay": true leaves you where the last shot left you (frames of one walk)
			player.place(Vector3(sh.pos[0], sh.pos[1], sh.pos[2]), sh.yaw)
		player.pitch = sh.get("pitch", 0.0)
		if sh.has("move"):   # "move": [right, forward]: you walk that way till the picture (a picture of you wading)
			player.autopilot = true
			player.in_move = Vector2(sh.move[0], sh.move[1])
		if sh.get("boost", false):   # "boost": true: a speed boost taken as the shot starts (its trail, lines and ring)
			player.start_boost()
		if sh.has("tide") and level.site and "tide_t" in level.site:   # (Lighthouse Cove) "tide": seconds into its cycle (90: high water)
			level.site.tide_t = float(sh.tide)
		# "eye" and "look" (with optional "fov"): a fixed camera instead of yours, for overviews; "ground": true puts the
		# eye 1.7 m above the Valley's ground at that x/z
		var eye_cam: Camera3D = null
		if sh.has("eye"):
			eye_cam = Camera3D.new()
			eye_cam.far = 2000.0
			eye_cam.fov = float(sh.get("fov", 60.0))
			add_child(eye_cam)
			var ep := Vector3(sh.eye[0], sh.eye[1], sh.eye[2])
			if sh.get("ground", false) and level.site:
				ep.y = level.site.height(ep.x, ep.z) + 1.7
			eye_cam.global_position = ep
			var lk := Vector3(sh.look[0], sh.look[1], sh.look[2])
			eye_cam.look_at(lk, Vector3.BACK if absf((lk - ep).normalized().y) > 0.99 else Vector3.UP)   # (straight down: north at the top)
			eye_cam.current = true
		if sh.has("fell") and level.valley_map:   # (the Valley) [x, z, dx, dz]: the tree nearest x, z falls towards dx, dz
			var vf: Node3D = level.valley_map.features
			var best := -1
			for i in vf.trees.size():
				var c: Vector3 = (vf.trees[i].box as AABB).get_center()
				if best < 0 or Vector2(c.x - sh.fell[0], c.z - sh.fell[1]).length() < Vector2((vf.trees[best].box as AABB).get_center().x - sh.fell[0], (vf.trees[best].box as AABB).get_center().z - sh.fell[1]).length():
					best = i
			if best >= 0:
				vf.fell(best, Vector3(sh.fell[2], 0, sh.fell[3]), game)
		var hud_was: bool = hud.visible
		if not sh.get("hud", true):   # "hud": false: the frame without the HUD (for drawing new HUD designs over)
			hud.visible = false
		# the loading screen's story panels (ui/loading_screen.gd): "star_ahead": [ahead, right] moves a star there from
		# you; "at_shop" stands "back" m out from the open shop's pad and "side" m to its left, facing it; "go_down" puts
		# you down holding 6, so two drop round you
		if sh.has("star_ahead"):
			_star_ahead(float(sh.star_ahead[0]), float(sh.star_ahead[1]))
		if sh.get("at_shop", false):
			var spd: Dictionary = level.shop_spots[game.shop_i]
			var face: Vector3 = spd.face
			var sp: Vector3 = game.cash_point + face * float(sh.get("back", 2.6)) + Vector3(face.z, 0, -face.x) * float(sh.get("side", 0.0))
			var to_shop: Vector3 = (spd.pos as Vector3) - sp
			player.place(sp, atan2(to_shop.x, to_shop.z))
			player.stars = 9
		if sh.get("throw_aim", false):   # holding a stun grenade's throw: its arc and ring (gadgets/throw_arc.gd)
			player.has_stun = true
			Input.action_press("use_stun")
			player.throw_aim = true
		if sh.get("go_down", false):
			player.stars = 6
			player.shield_t = 0.0
			player.invulnerable = false
			var src := Node3D.new()
			add_child(src)
			src.global_position = player.global_position + player.forward() * 4.0
			player.take_damage(player.hp + 5.0, src)
			player.invulnerable = true
			src.queue_free()
			for d in game.drops:
				d.life = 60.0
		# King of the Hill's panels (plan_modes.md phase 5): "king_crown": [back, side] stands you that far out from the
		# crown's stand, facing it; "king_wear": you wear the crown, stood at "hill_back" m out from the Hill's middle
		# facing in (it reads in third person); "king_knock": [ahead, right] puts a bot wearing it there, facing you, and
		# knocks it down (the crown flies off; give a short "wait")
		if game.king and sh.has("king_crown"):
			var kh: Vector3 = game.king.home
			var to_c := Vector3(float(sh.king_crown[1]), 0, float(sh.king_crown[0]))
			var sp: Vector3 = kh + to_c
			player.place(sp, atan2(kh.x - sp.x, kh.z - sp.z))
		if game.king and sh.get("king_wear", false):
			if sh.has("hill"):   # which of the Hill's spots
				game.king._move_hill(int(sh.hill) % game.king.hill_spots.size(), false)
			var hp: Vector3 = game.king.hill_pos()
			var back := float(sh.get("hill_back", 0.0))
			var a := float(sh.get("yaw", 0.0))
			var sp: Vector3 = hp - Vector3(sin(a), 0, cos(a)) * back
			player.place(sp, a)
			game.king._take(player)
		if game.king and sh.has("king_knock"):
			var bot: Node = null
			for f in game.fighters:   # (not one playing your character: first person hides that model)
				if f != player and f.alive and not f.downed and String(f.display_name).to_lower().replace(" ", "") != String(Settings.character):
					bot = f
					break
			if bot:
				await get_tree().process_frame   # (where the camera looks now)
				var cb: Basis = get_viewport().get_camera_3d().global_basis
				var fw := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
				var bp: Vector3 = player.global_position + fw * float(sh.king_knock[0]) + Vector3(cb.x.x, 0, cb.x.z).normalized() * float(sh.king_knock[1])
				bot.place(bp, atan2(player.global_position.x - bp.x, player.global_position.z - bp.z))
				game.king._take(bot)
				await _wait(0.3)
				bot.shield_t = 0.0
				bot.invulnerable = false
				bot.take_damage(bot.hp + 5.0, player)
				_log("AUTOTEST king knock shot: %s at %s (you at %s), down=%s, crown at %s" % [bot.display_name, bot.global_position, player.global_position, bot.downed, game.king.crown_at])
		# the wait, timing the worst frame on arriving (AAA phase 8: the first sight of a place can hitch)
		var arrive_worst := 0.0
		var wt0 := Time.get_ticks_usec()
		var wlast := wt0
		while Time.get_ticks_usec() - wt0 < int(float(sh.get("wait", 2.5)) * 1000000.0):
			await get_tree().process_frame
			var wnow := Time.get_ticks_usec()
			arrive_worst = maxf(arrive_worst, (wnow - wlast) / 1000.0)
			wlast = wnow
		if sh.has("gun"):   # "gun": id, "fire": seconds held before the picture (mid-burst), "hurt_from": [x, y, z]
			player.give_gun(String(sh.gun), Weapons.AMMO)
			player.select_slot("gun")
			await _wait(0.4)
			if sh.has("hurt_from"):
				var src := Node3D.new()
				add_child(src)
				src.global_position = Vector3(sh.hurt_from[0], sh.hurt_from[1], sh.hurt_from[2])
				player.invulnerable = false
				player.take_damage(12.0, src)
				player.invulnerable = true
				player.hp = 100.0
				get_tree().create_timer(3.0).timeout.connect(src.queue_free)
			if sh.has("fire"):
				player.force_input = true
				Input.action_press("fire")
				await _wait(float(sh.fire))
				if sh.get("hold", false):   # the picture mid-burst, still firing
					await get_tree().process_frame
					if DisplayServer.get_name() != "headless":
						get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/" + String(sh.file).replace(".png", "_firing.png")))
				Input.action_release("fire")
				player.force_input = false
		if sh.get("bat", false):   # mid-swing with the bat
			player.force_input = true
			player.give_bat()
			player.select_slot("melee")
			await _wait(0.3)
			Input.action_press("fire")
			await _wait(0.12)
			Input.action_release("fire")
			player.force_input = false
		if sh.has("stars"):   # a HUD preview: "stars" (the last one arrives now, so its banner shows), "others" (the
			# rest's stars, in order), "hp", "feed": [[text, mine], ...]
			player.stars = int(sh.stars) - 1
			var oi := 0
			for f in game.fighters:
				if f != player and oi < sh.get("others", []).size():
					f.stars = int(sh.others[oi])
					oi += 1
			for fl in sh.get("feed", []):
				hud.add_feed(String(fl[0]), bool(fl[1]))
			await _wait(0.4)
			player.stars = int(sh.stars)
			if sh.has("hp"):
				player.hp = float(sh.hp)
		# performance at this spot: frames over one second, the worst frame, and what was drawn
		var frames := 0
		var worst := 0.0
		var t0 := Time.get_ticks_usec()
		var last := t0
		# ("quick": true takes the picture straight after the wait instead, with no perf row: a splash is over in a second)
		var quick: bool = sh.get("quick", false)
		while not quick and Time.get_ticks_usec() - t0 < 1000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			frames += 1
		var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var vp := get_viewport().get_viewport_rid()   # (AAA phase 8) how many of the draws are the view and how many shadows
		var shadow_draws := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		if DisplayServer.get_name() != "headless":   # no pictures without a screen (the checks still run)
			var img := get_viewport().get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path("res://shots/" + sh.file))
		if sh.has("move"):
			player.autopilot = false
			player.in_move = Vector2.ZERO
		if sh.get("throw_aim", false):
			player.throw_aim = false
			Input.action_release("use_stun")
			player.has_stun = false
		hud.visible = hud_was
		if eye_cam:
			eye_cam.queue_free()
			player.cam.current = true
		_log("AUTOTEST shot %s: %d fps, worst frame %.1f ms (arriving %.0f ms), %d draw calls (%d shadows), %dk triangles%s" % [sh.file, frames, worst, arrive_worst, draws, shadow_draws, tris / 1000, (", bullet holes so far %d" % game.holes_made) if sh.has("gun") else ""])
		if not quick:
			perf_rows.append("%s,%s,%d,%.1f,%d,%d" % [sh.file, Settings.preset, frames, worst, draws, tris])
	if not perf_rows.is_empty() and DisplayServer.get_name() != "headless":
		var pf := FileAccess.open(ProjectSettings.globalize_path("res://shots/perf.csv"), FileAccess.WRITE)
		if pf:
			pf.store_string("shot,quality,fps,worst_ms,draw_calls,triangles\n" + "\n".join(perf_rows) + "\n")
	Settings.camera_mode = "third"
	_smooth_report()
	var heard := {}   # (7 Dec) the sounds added for Pete's "sound effects missing", and how often each played
	for n in ["plank1", "plank2", "plank3", "rope_creak", "ui_move", "ui_ok", "ui_back", "pole_slide", "lift_ride", "zip_end",
			"crown_take", "pistol_shot", "revolver_shot", "hit_soft", "headshot", "count_beat", "count_go",   # (8 Dec) and Pete's new picks
			"pad_boing", "crate_open"]:   # (10 Dec) the pads' boing and the crates opening
		heard[n] = int(Sfx.played.get(n, 0))
	_log("AUTOTEST new sounds played: %s" % str(heard))
	_surface_report()
	await _life_check(cfg)
	_log("AUTOTEST done")
	if cfg.get("quit", true):
		get_tree().quit()

## (5 Dec, smooth motion) what is drawn between physics ticks now, by kind: everything moved at the 120 Hz tick
func _smooth_report() -> void:
	var kinds := {}
	for n in find_children("*", "Node3D", true, false):
		var nd := n as Node3D
		if nd.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
			continue
		var k := "other"
		if nd is RigidBody3D:
			k = "ragdoll part" if nd.collision_layer == 8 else ("loose thing" if nd.has_meta("loose") else "shard or chunk")
		elif nd is CharacterBody3D:
			k = "fighter"
		elif nd is MultiMeshInstance3D:
			k = "ball pit"
		elif String(nd.name) == "JumpPad" or (nd.get_parent() and String(nd.get_parent().name) == "JumpPad"):
			k = "jump pad"
		elif nd.get_script() and String((nd.get_script() as Script).resource_path).ends_with("pickup.gd"):
			k = "pickup"
		elif nd.get_parent() and String(nd.get_parent().name).to_lower().contains("zip"):
			k = "zip handle"
		elif nd.get_parent() and nd.get_parent().get_script() and String((nd.get_parent().get_script() as Script).resource_path).ends_with("rope_bridges.gd"):
			k = "bridge plank"
		elif nd.get_parent() and nd.get_parent().get_script() and String((nd.get_parent().get_script() as Script).resource_path).ends_with("bolts.gd"):
			k = "bolt or rocket"
		kinds[k] = int(kinds.get(k, 0)) + 1
	_log("AUTOTEST smooth motion: drawn between physics ticks %s" % str(kinds))

var _step_n := 0
func _movement_checks(cfg: Dictionary) -> void:
	# movement checks: run forward 1 s on the lawn, jump, double jump
	player.place(Vector3(-30, 0.05, -32), PI * 0.5)
	await get_tree().create_timer(0.3).timeout
	var p0: Vector3 = player.global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_forward")
	_log("AUTOTEST run 1s: moved %.2f m (floor %s)" % [(player.global_position - p0).length(), player.is_on_floor()])
	await get_tree().create_timer(0.5).timeout
	var y0: float = player.global_position.y
	var peak := y0
	Input.action_press("jump")
	for i in 40:
		await get_tree().physics_frame
		peak = max(peak, player.global_position.y)
	Input.action_release("jump")
	_log("AUTOTEST jump height %.2f m" % (peak - y0))
	await get_tree().create_timer(1.0).timeout
	y0 = player.global_position.y
	peak = y0
	Input.action_press("jump")
	for i in 20:
		await get_tree().physics_frame
	Input.action_release("jump")
	for i in 6:
		await get_tree().physics_frame
	Input.action_press("jump")
	for i in 70:
		await get_tree().physics_frame
		peak = max(peak, player.global_position.y)
	Input.action_release("jump")
	_log("AUTOTEST double jump height %.2f m, stamina left %d" % [peak - y0, player.stamina])
	await get_tree().create_timer(1.0).timeout
	# jump forgiveness (15 Dec): lifted off the ground as if you'd run off an edge, a jump 3 ticks later still goes
	# off the ground (no stamina); 18 ticks later it's the double jump; and with no jump left, a press just before
	# landing goes as you touch down
	var stam0: float = player.stamina
	player.global_position.y += 1.0   # (more than the 0.65 m the floor snap pulls you back down)
	player.velocity = Vector3.ZERO
	for i in 3:
		await get_tree().physics_frame
	Input.action_press("jump")
	for i in 3:
		await get_tree().physics_frame
	Input.action_release("jump")
	var late_v: float = player.velocity.y
	var late_ok: bool = player.late_jumps == 1 and player.stamina >= stam0 - 0.01 and player.air_jumps == 1
	await get_tree().create_timer(1.5).timeout
	stam0 = player.stamina
	player.global_position.y += 1.5
	player.velocity = Vector3.ZERO
	for i in 18:
		await get_tree().physics_frame
	Input.action_press("jump")
	for i in 3:
		await get_tree().physics_frame
	Input.action_release("jump")
	var dj_ok: bool = player.late_jumps == 1 and player.air_jumps == 0 and player.stamina < stam0 - 1.0
	y0 = player.global_position.y
	var pressed := false
	var bounced := false
	for i in 240:
		await get_tree().physics_frame
		if not pressed and player.velocity.y < -6.0 and not player.is_on_floor():
			var gap := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 0.3, 0), player.global_position + Vector3(0, -0.9, 0), 1)
			if not get_world_3d().direct_space_state.intersect_ray(gap).is_empty():   # under 0.9 m to go
				pressed = true
				Input.action_press("jump")
				await get_tree().physics_frame
				Input.action_release("jump")
		elif pressed and player.early_jumps == 1 and player.velocity.y > 6.0:
			bounced = true
			break
	_log("AUTOTEST jump forgiveness: just off an edge it jumps=%s (up at %.1f m/s, no stamina, double jump kept), too late it's the double jump=%s, pressed just before landing it jumps on touching down=%s (want true, about 11, true, true)" % [late_ok, late_v, dj_ok, bounced])
	await get_tree().create_timer(1.2).timeout
	# stepping up (Pete, 1 Dec: smooth): run at blocks 0.3 and 0.5 m high on the lawn, over them and off the far side
	if level.map == "mansion":
		for bh in [0.3, 0.5, 0.5, 0.5, 0.7]:   # (0.5 three times from slightly different starts: it must not depend on the frame it's met in)
			_step_n += 1
			var blk := StaticBody3D.new()
			var bcs := CollisionShape3D.new()
			var bsh := BoxShape3D.new()
			bsh.size = Vector3(3.0, bh, 4.0)
			bcs.shape = bsh
			blk.add_child(bcs)
			add_child(blk)
			blk.global_position = Vector3(-22.0, bh * 0.5, -32.0)   # (along the front lawn, which is 9 m deep since 1 Dec)
			player.place(Vector3(-32.0 - 0.07 * _step_n, 0.05, -32), PI * 0.5)
			await _wait(0.3)
			Input.action_press("move_forward")
			var slow := 99.0
			var top := 0.0
			var view_jump := 0.0
			var vy: float = player._pivot.global_position.y
			var ts := 0.0
			while ts < 1.3:
				await get_tree().physics_frame
				ts += get_physics_process_delta_time()
				var hs := Vector2(player.velocity.x, player.velocity.z).length()
				if player.global_position.x > -29.0 and player.global_position.x < -19.5:   # up to speed, to the far edge
					slow = minf(slow, hs)
				top = maxf(top, player.global_position.y)
				view_jump = maxf(view_jump, absf(player._pivot.global_position.y - vy))
				vy = player._pivot.global_position.y
			Input.action_release("move_forward")
			_log("AUTOTEST step up %.1f m block: got on top=%s, slowest over it %.1f m/s, biggest move of the view in one frame %.2f m, ended at x %.1f" % [bh, top > bh - 0.02, slow, view_jump, player.global_position.x])
			blk.queue_free()
			await _wait(0.2)
	# stairs: walk up the first staircase found in the shots list, if given
	for s in cfg.get("walks", []):
		player.place(Vector3(s.from[0], s.from[1], s.from[2]), s.yaw)
		await get_tree().create_timer(0.4).timeout
		Input.action_press("move_forward")
		var pop := 0.0   # the biggest single-frame climb: a smooth staircase stays small
		var py: float = player.global_position.y
		var tw := 0.0
		while tw < float(s.get("secs", 2.0)):
			await get_tree().physics_frame
			tw += get_physics_process_delta_time()
			pop = maxf(pop, player.global_position.y - py)
			py = player.global_position.y
		Input.action_release("move_forward")
		_log("AUTOTEST walk %s: ended at %v, biggest step in one frame %.2f m" % [s.name, player.global_position, pop])
	await _roof_zip_checks()
	await _zip_grab_checks()

## (Pete, 13 Dec: "Ziplines are still quite awkward to use and have to stand perfectly to activate them") the easier
## grab (ziplines.gd _wants): a jump at the edge of the ring, a jump already in the air over it, stopping in it with no
## keys, a jump while the handle's still on its way back down; and none from running past along the wall or from
## standing inside the house just through the wall from a roof zip
func _zip_grab_checks() -> void:
	var roof: Dictionary = {}
	var hall: Dictionary = {}
	for line in ziplines.lines:
		if line.roof and roof.is_empty() and (line.pad as Vector3).y < 1.0 and not line.has("stand"):
			roof = line
		elif not line.roof and hall.is_empty() and line.pane_at != null:
			hall = line
	var res: Array = []
	if not roof.is_empty():
		var n: Vector3 = roof.pad - roof.a
		n.y = 0.0
		n = n.normalized()
		var side := Vector3(n.z, 0, -n.x)
		var at: Vector3 = roof.get("ring_at", roof.pad)
		var rr: float = float(roof.get("ring_r", roof.pad_r))
		res.append(await _zip_try(roof, "roof zip, a jump at the ring's edge", at + side * (rr - 0.15), "jump", true))
		res.append(await _zip_try(roof, "roof zip, a jump in the air over the ring", at - side * (rr - 0.3) + Vector3.UP * 1.3, "jump", true))
		res.append(await _zip_try(roof, "roof zip, a jump as the handle comes back down", at + side * 0.6, "back", true))
		res.append(await _zip_try(roof, "roof zip, stopped in the ring, no keys", at + side * (rr - 0.4), "stand", true))
		res.append(await _zip_try(roof, "roof zip, running past along the wall", roof.pad + side * 5.0, "run", false))
		res.append(await _zip_try(roof, "roof zip, standing inside the house through the wall", roof.pad - n * 1.5, "stand", false))
	if not hall.is_empty():
		var hat: Vector3 = hall.get("ring_at", hall.pad)
		var hr: float = float(hall.get("ring_r", hall.pad_r))
		res.append(await _zip_try(hall, "hall zip, stopped in the ring, no keys", hat + Vector3.RIGHT * (hr - 0.4), "stand", true))
		res.append(await _zip_try(hall, "hall zip, a jump at the ring's edge", hat - Vector3.RIGHT * (hr - 0.15), "jump", true))
	var ok := res.all(func(r): return bool(r[0]))
	_log("AUTOTEST zip grab: %s: %s" % ["PASS" if ok else "FAIL", "; ".join(res.map(func(r): return String(r[1])))])

## one try at a zip: placed at `at`, then a jump, stopping there, a jump with the handle half way back, or a run past
## (along -side, through the ring); [as wanted, what happened]
func _zip_try(line: Dictionary, what: String, at: Vector3, how: String, want: bool) -> Array:
	ziplines.drop(player)
	ziplines.reset_match()
	await _wait(0.2)
	var yaw := float(line.yaw)
	if how == "run":
		var n: Vector3 = (line.pad as Vector3) - (line.a as Vector3)
		n.y = 0.0
		var dir := Vector3(-n.z, 0, n.x).normalized()   # along the wall, back through the ring
		yaw = atan2(dir.x, dir.z)
	player.place(at + Vector3.UP * 0.05, yaw)
	await get_tree().physics_frame
	var p0 := player.global_position
	if how == "back":
		line.t = 0.6   # (the handle part way up, on its way back down)
	if how == "jump" or how == "back":
		Input.action_press("jump")
		await _wait(0.15)
		Input.action_release("jump")
	elif how == "run":
		Input.action_press("move_forward")
	# (18 Dec) in game time: counted in real time, a busy machine at 1-2 fps gave the game a tenth of it and the hall
	# zip's "stopped in the ring" failed
	var took := 0.0
	var secs := 1.0 if how != "run" else 1.8
	while not player.zip_ride and took < secs:
		await get_tree().physics_frame
		took += get_physics_process_delta_time()
	Input.action_release("move_forward")
	var rode: bool = player.zip_ride
	ziplines.drop(player)
	ziplines.reset_match()
	return [rode == want, "%s: grabbed=%s%s (want %s), from %.1f m off the ring's middle, %.1f m up" % [what, rode, (" after %.2f s" % took) if rode else "", want, Vector2(p0.x - line.pad.x, p0.z - line.pad.z).length(), p0.y - (line.pad as Vector3).y]]

## (the Valley) the Fort in the pond: the old island gone, the roof, the cave's goodies (taken), its dragon (always there
## and asleep, even with you in the cave; woken all of a sudden: its fire hurting you in the open but not behind a pillar,
## and out of the crack; asleep again after), where the bots hide from it. Pictures of the cave from a fixed eye
## ("valley_fort": true, with "map": "valley").
## (11 Dec) a weapon in a hand keeps out of a wall its owner stands against (fighter._gun_clear, _hold_bat): run at
## the Fort tower's wall with a gun, then side on to it with the bat (its tip is out past the right shoulder), and
## the line from the body's middle to the weapon's tip has nothing in it
func _held_wall_check(at: Vector3, yaw: float) -> void:
	var gun0: String = player.gun_id
	var said := []
	var ok := true
	for w in ["akm", "bat"]:
		if w == "bat":
			player.select_slot("melee")
		else:
			player.give_gun(w, 30, "classic")
			player.select_slot("gun")
		player.place(at, yaw if w != "bat" else yaw + PI * 0.5)
		await _wait(0.3)
		player.in_move = Vector2(0, 1) if w != "bat" else Vector2(1, 0)
		await _wait(2.5)
		var inside := 0
		var turned := 0.0
		for i in 30:
			await get_tree().physics_frame
			var hm: Node3D = player._held_model
			var tn := hm.find_child("Muzzle", true, false) as Node3D
			if tn == null:
				tn = hm.find_child("Tip", true, false) as Node3D
			var tip := tn.global_position
			var q: Vector3 = player.global_position
			var a := Vector3(q.x, clampf(tip.y, q.y + 0.4, q.y + 1.9), q.z)
			if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, tip, 1)).is_empty():
				inside += 1
			turned = maxf(turned, float(player._held_lift))
		player.in_move = Vector2.ZERO
		ok = ok and inside == 0 and turned > 0.3
		said.append("%s turned up %.2f, its tip in the wall %d of 30 frames" % [w, turned, inside])
	_log("AUTOTEST held weapon at a wall: %s (want turned up, 0 frames): %s" % ["; ".join(said), "PASS" if ok else "FAIL"])
	if gun0 == "":
		player.gun_id = ""
		player.select_slot("melee")

## (11 Dec) the perches (level/valley_perches.gd): a rope ladder up each end wall to a rock top. Walked at and let go,
## the ladder takes you up and sets you on the top; stepped off backwards, it takes you down; the bots' map joins the
## grass to the top; and a star put there comes as two
func _perch_checks() -> void:
	var pc: Node3D = level.valley_map.perches
	var nmap := get_world_3d().navigation_map
	var said := []
	var ok := true
	var was_chance: float = game.pair_chance
	game.pair_chance = 0.0   # (a twin spot doesn't need the dice)
	var was_auto: bool = player.autopilot
	player.autopilot = false   # (the keys move you)
	for q in pc.perches:
		var o: Vector3 = q.out
		var foot: Vector3 = q.foot
		var at: Vector3 = q.at
		var top: float = q.top
		player.place(foot + o * 3.0, atan2(-o.x, -o.z))
		await _wait(0.4)
		player.on_ladder = false
		Input.action_press("move_forward")
		var t := 0.0
		var on_t := -1.0
		while t < 9.0 and not (player.is_on_floor() and player.global_position.y > top - 0.05):
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if on_t < 0.0 and player.on_ladder and not player.is_on_floor():
				on_t = t
				Input.action_release("move_forward")
		Input.action_release("move_forward")
		await _wait(0.3)
		var up: Vector3 = player.global_position
		var up_ok := on_t >= 0.0 and player.is_on_floor() and absf(up.y - top) < 0.1
		# down: step back off the lip onto the rungs and let go
		player.place(at, atan2(-o.x, -o.z))
		await _wait(0.3)
		player.on_ladder = false
		Input.action_press("move_back")
		var d := 0.0
		var took := false
		while d < 9.0 and not (player.is_on_floor() and player.global_position.y < foot.y + 0.6):
			await get_tree().physics_frame
			d += get_physics_process_delta_time()
			if not took and player.on_ladder and not player.is_on_floor():
				took = true
				Input.action_release("move_back")
		Input.action_release("move_back")
		var down_ok := took and player.is_on_floor() and player.global_position.y < foot.y + 0.6
		# the bots' way: from the grass 6 m out to the star's spot
		var way := NavigationServer3D.map_get_path(nmap, foot + o * 6.0, at, true)
		var way_ok: bool = way.size() > 1 and way[way.size() - 1].distance_to(at) < 0.6
		var had: int = game.bonus.size()
		var twin: bool = game._maybe_pair(at)
		for nb in game.bonus.slice(had):
			nb.queue_free()
		game.bonus.resize(had)
		ok = ok and up_ok and down_ok and way_ok and twin
		said.append("%s end: up %.1f m in %.1f s (on the rungs at %.1f s), stood on top=%s; down by the ladder=%s in %.1f s; bots' way to the top=%s; a star there comes as two=%s" % [
			"east" if o.x < 0.0 else "west", top - foot.y, t, on_t, up_ok, down_ok, d, way_ok, twin])
	game.pair_chance = was_chance
	player.autopilot = was_auto
	_log("AUTOTEST perches: %d rope ladders (%d rungs), %d ladder links for the bots; %s: %s" % [pc.perches.size(), pc.rungs, game.ladder_links, "; ".join(said), "PASS" if ok and pc.perches.size() == 2 else "FAIL"])

func _fort_checks() -> void:
	var vm: Node3D = level.valley_map
	var fort: Node3D = vm.fort
	var dragon: Node3D = fort.dragon
	# (10 Dec) the rocks up the south wall: each top no more than a jump (2.0 m; 1.6 wanted) above the one before, from
	# the pond's bed to the roof
	var c0: Vector3 = fort.climb[0]
	var last: float = vm.height(c0.x, c0.z + 2.0)
	var rises: Array = []
	for c: Vector3 in fort.climb:
		rises.append(snappedf(c.y - last, 0.01))
		last = c.y
	rises.append(snappedf(fort.ROOF_Y - last, 0.01))
	_log("AUTOTEST fort climb: %d rocks up the south wall, each step up %s m: %s" % [fort.climb.size(), str(rises), "PASS" if float(rises.max()) <= 1.6 and float(rises.min()) > 0.3 else "FAIL"])
	# (11 Dec) and the bots' way up them: a link a jump, so from the pond beside the first rock their route to the roof
	# goes up the rocks (17 m), not round to a launch pad (37 m)
	var nmap := get_world_3d().navigation_map
	var way := NavigationServer3D.map_get_path(nmap, Vector3(c0.x, vm.height(c0.x, c0.z + 2.3), c0.z + 2.3), Vector3(9.3, fort.ROOF_Y, 12.0), true)
	var way_len := 0.0
	for i in range(1, way.size()):
		way_len += way[i].distance_to(way[i - 1])
	var way_up: bool = way.size() > 1 and way[way.size() - 1].y > fort.ROOF_Y - 0.3
	_log("AUTOTEST fort climb, bots: %d links up the rocks (want 6); their way from the pond beside them to the roof %.1f m, ends on the roof=%s (want under 25 m: up the rocks): %s" % [
		game.step_links, way_len, way_up, "PASS" if game.step_links == 6 and way_up and way_len < 25.0 else "FAIL"])
	# (11 Dec: bots jump where a person does) the boathouse roof, which you reach from the top of the pine at its south
	# end and no other way: the pine's top is where the bots' link says, and their way from the ground ends on the roof
	var via: Array = level.site.via_links()[0]
	var perch: Vector3 = via[1]
	var ph := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(perch + Vector3(0, 1.0, 0), perch - Vector3(0, 0.8, 0), 1))
	var perch_y: float = (ph.position as Vector3).y if not ph.is_empty() else -99.0
	var rq := NavigationPathQueryParameters3D.new()
	rq.map = nmap
	rq.start_position = NavigationServer3D.map_get_closest_point(nmap, (via[0] as Vector3) + Vector3(0, 0, -3.0))
	rq.target_position = Vector3(66.0, 9.5, 19.0)
	rq.path_search_max_polygons = 0
	var rr := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(rq, rr)
	var roof_end: Vector3 = rr.path[rr.path.size() - 1] if rr.path.size() > 0 else Vector3.ZERO
	var on_roof := roof_end.y > 7.5 and absf(roof_end.x - 66.0) < 1.0 and absf(roof_end.z - 19.0) < 1.0
	_log("AUTOTEST boathouse roof, bots: %d link by the pine (want 1); the pine's top at %.2f m (want %.2f); their way from the ground ends on the roof=%s at %.1f m up: %s" % [
		game.via_links, perch_y, perch.y, on_roof, roof_end.y, "PASS" if game.via_links == 1 and absf(perch_y - perch.y) < 0.3 and on_roof else "FAIL"])
	_log("AUTOTEST fort: island faces cut %d, its boxes left out %d; roof at %.2f in the middle (want 6.4), cave floor at %.2f (want -0.2); pads placed %d (want 6), roof landings %s" % [vm.island_faces, vm.island_boxes, vm.floor_at(9.0, 9.0, 100.0), vm.floor_at(9.0, 9.0, 3.0), int(vm.dressing.placed.pads), str(fort.landings)])
	var was: String = game.state
	game.state = "fight"
	player.autopilot = true
	player.invulnerable = false
	player.shield_t = 0.0
	var west := atan2(-1.0, 0.0)
	await _held_wall_check(Vector3(6.5, fort.ROOF_Y + 0.05, 9.0), atan2(-1.0, -1.0))
	await _perch_checks()
	# (5 Dec) walk in: from the pond in front of the crack, straight west, into the cave on foot (Pete: "The entrance to
	# the dragon cave is blocked")
	player.place(fort.exit_out + Vector3(2.0, 0.3, 0), west)
	await _wait(0.4)
	player.autopilot = false
	var walked_in: bool = await _walk_until(func() -> bool: return fort.in_cave(player.global_position), 6.0)
	player.autopilot = true
	_log("AUTOTEST fort walk in: from the pond through the crack into the cave=%s, got to %v (want true)" % [walked_in, player.global_position])
	# goodies on the dais
	player.place(fort.exit_out + Vector3(2.0, 0.2, 0), west)
	await _wait(0.3)
	fort.roll(game, "goodies")
	await _wait(0.4)
	var kinds := []
	for g in fort.goodies:
		kinds.append("star" if "bonus" in g else String(g.kind))
	_log("AUTOTEST fort cave goodies: %s (want a gun, a mine or stun, a star)" % str(kinds))
	await _eye_snap("fort_02_cave_goodies.png", Vector3(12.4, 2.0, 11.8), Vector3(7.0, 0.2, 8.0))
	player.stars = 0
	var gun0: String = player.gun_id
	for g in fort.goodies.duplicate():
		if is_instance_valid(g):
			player.place((g as Node3D).global_position + Vector3(0, 0.2, 0), west)
			await _wait(0.5)
	_log("AUTOTEST fort goodies taken: gun %s -> %s, mines %d, stuns %d, stars %d; left in the cave %d, state %s (want a cave gun, 1 of a gadget, 1 star, 0 left, empty)" % [gun0, player.gun_id, player.mines, player.stuns, player.stars, fort.goodies.size(), fort.state])
	player.stars = 0
	# the dragon: always there, and asleep even with you in the cave
	player.place(Vector3(10.8, -0.1, 9.0), west)
	await _wait(2.0)
	_log("AUTOTEST fort dragon there: present=%s, phase %s, awake=%s with you in the cave 2 s; next wakes in %.0f s (want true, sleep, false, %.0f-%.0f)" % [dragon.present, dragon.phase, dragon.awake, dragon.next_wake, dragon.WAKE_EVERY.x, dragon.WAKE_EVERY.y])
	await _eye_snap("fort_03_dragon_asleep.png", Vector3(11.0, 2.4, 11.6), Vector3(4.0, 1.8, 8.8))
	# all of a sudden: it wakes and blasts fire all round the cave (you in the open)
	var r: Array = await _dragon_blast(dragon, fort, "settle", "fort_04_dragon_fire.png", Vector3(12.8, 2.8, 8.2), Vector3(5.0, 1.6, 9.2), 1.6)
	_log("AUTOTEST fort dragon woke: wakes %d, blasts %d, burns in the cave %d, you lost %.0f health, downed=%s; a bot here would hide at %s (want 1, 1, some, some, -, behind a pillar)" % [dragon.wakes, dragon.fires, r[0], r[2], player.downed, str(r[3])])
	_log("AUTOTEST fort cave smoke: fog %s, extra smoke after the blast %.3f (want true, over 0.02)" % [fort._fog != null and fort._fog.is_inside_tree(), fort.smoke])
	await _eye_snap("fort_04b_smoke_after.png", Vector3(12.4, 2.0, 11.8), Vector3(5.0, 1.0, 8.0))
	# behind a pillar: the fire doesn't reach
	player.downed = false
	var pil := Vector2(6.6, 6.4)
	var mouth: Vector3 = dragon._mouth.global_position
	var away := (pil - Vector2(mouth.x, mouth.z)).normalized()
	player.place(Vector3(pil.x + away.x * 1.4, -0.1, pil.y + away.y * 1.4), west)
	await _wait(0.4)
	r = await _dragon_blast(dragon, fort, "settle", "", Vector3.ZERO, Vector3.ZERO, 0.0)
	_log("AUTOTEST fort behind a pillar at %s: burns %d, you lost %.0f (want 0, 0)" % [str(r[4]), r[0], r[2]])
	# out of the crack: the jet over the step
	player.place(fort.exit_out + Vector3(-1.4, 0.4, 0), west)
	await _wait(0.4)
	var dz: float = fort.exit_out.z
	r = await _dragon_blast(dragon, fort, "settle", "fort_10_door_jet.png", fort.exit_out + Vector3(5.5, 4.8, 7.5), fort.exit_out + Vector3(-3.0, 1.8, 0), 1.2)
	_log("AUTOTEST fort out of the crack at %s: burns from the jet %d, you lost %.0f; a bot here would run to %s (want some, some, off to the side, z not %.1f)" % [str(r[4]), r[1], r[2], str(r[3]), dz])
	# off to the side, behind a boulder: safe
	player.downed = false
	player.place(fort.exit_out + Vector3(0.6, 0.4, 4.6), west)
	await _wait(0.4)
	r = await _dragon_blast(dragon, fort, "settle", "", Vector3.ZERO, Vector3.ZERO, 0.0)
	_log("AUTOTEST fort beside the crack at %s: burns %d %d, you lost %.0f (want 0, 0, 0)" % [str(r[4]), r[0], r[1], r[2]])
	# (8 Dec, Pete: "I also just got stuck in the lair and couldn't move") pressed up against its side while it blasts
	# and sweeps its head, then off: you walk away
	var dbody: Node3D = dragon._body
	var dside: Vector3 = dragon.global_basis.x.normalized()
	var freed := []
	for sg in [1.0, -1.0]:
		var at: Vector3 = dbody.global_position + dside * sg * 1.2
		player.place(Vector3(at.x, -0.1, at.z), atan2(dside.x * sg, dside.z * sg))
		player.invulnerable = true
		await _wait(0.3)
		await _dragon_blast(dragon, fort, "settle", "", Vector3.ZERO, Vector3.ZERO, 0.0)
		var p0 := player.global_position
		var inside: bool = player._squeezed()
		var y: float = atan2(dside.x * sg, dside.z * sg)
		var tw := 0.0
		while tw < 0.6:
			player.yaw = y
			player.in_move = Vector2(0, 1)
			await get_tree().physics_frame
			tw += get_physics_process_delta_time()
		player.in_move = Vector2.ZERO
		freed.append("inside=%s, walked %.1f m" % [inside, Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length()])
	player.invulnerable = false
	_log("AUTOTEST fort beside the dragon while it blasts, then walking off along the shelf: %s (want inside=false, over 1 m each side: the shelf's ends stop a longer walk)" % str(freed))
	# and back to sleep
	var t0 := Time.get_ticks_msec()
	while dragon.phase != "sleep" and Time.get_ticks_msec() - t0 < 4000:
		await get_tree().physics_frame
	_log("AUTOTEST fort dragon after: phase %s, awake=%s, next wakes in %.0f s (want sleep, false, %.0f-%.0f); rolls %s" % [dragon.phase, dragon.awake, dragon.next_wake, dragon.WAKE_EVERY.x, dragon.WAKE_EVERY.y, str(fort.rolls)])
	# the roof
	player.place(Vector3(9.0, 6.6, 9.0), west)
	await _wait(0.6)
	_log("AUTOTEST fort roof: standing at %.2f (want 6.4)" % player.global_position.y)
	player.hp = player.HP_MAX
	player.invulnerable = true
	fort.roll(game, "goodies")
	game.state = was

## the dragon woken now; back when it's at `until` (or after `secs`). Returns [burns in the cave, out of the crack,
## health lost, where a bot would hide], with a picture `snap` from `eye` once the fire has been going `snap_t`
func _dragon_blast(dragon: Node3D, fort: Node3D, until: String, snap: String, eye: Vector3, look: Vector3, snap_t: float) -> Array:
	var t0 := Time.get_ticks_msec()
	while dragon.phase != "sleep" and Time.get_ticks_msec() - t0 < 5000:   # (still settling from the last one)
		await get_tree().physics_frame
	player.hp = player.HP_MAX
	var b0: int = dragon.burns
	var j0: int = dragon.jet_burns
	var f0: int = dragon.fires
	dragon.wake_now()
	var hide := Vector3.INF
	var shot := snap == ""
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 10000:
		await get_tree().physics_frame
		if dragon.phase == "wake" and dragon._t > 0.2 and hide == Vector3.INF:
			hide = fort.escape_for(player)
		if dragon.phase == "fire" and dragon._t > snap_t and not shot:
			shot = true
			await _eye_snap(snap, eye, look)
		if dragon.phase == until and dragon.fires > f0:
			break
	return [dragon.burns - b0, dragon.jet_burns - j0, player.HP_MAX - player.hp, hide, player.global_position]

## a picture from a fixed eye (then back to the player's camera)
func _eye_snap(file: String, eye: Vector3, look: Vector3) -> void:
	var prev := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 1500.0
	add_child(cam)
	cam.global_position = eye
	cam.look_at(look, Vector3.UP)
	cam.current = true
	var hud_was: bool = hud.visible
	hud.visible = false
	await _wait(0.15)
	await _snap(file)
	hud.visible = hud_was
	cam.queue_free()
	if prev:
		prev.make_current()

## (6 Dec) under the footbridge over the river, 2 m above its bed (bots wedged there for whole matches, standing 2.25 m
## tall against the deck): you crouch and can walk out each way, and stand again in the open; getting up from a crawl
## under it leaves you crouched too
## (8 Dec) runs from spots all over the map: how often a run snags on an edge, where you can't get out (fighter/move_sweep.gd)
func _move_sweep() -> void:
	if cfg_sweep_edges:   # runs aimed past rocks', crates' and furniture's edges, gliding off then on
		const MoveSweep := preload("res://fighter/move_sweep.gd")
		for on in [false, true]:
			var r: Dictionary = await MoveSweep.edges(self, on)
			var kinds: Array = []
			for k in r.kinds:
				kinds.append("%s %d/%d" % [k, r.kinds[k][1], r.kinds[k][0]])
			var worst: Array = []
			for w in r.worst.slice(0, 10):
				worst.append("%.2f at (%.1f, %.1f, %.1f) %.0f° %s" % [w[0], w[1].x, w[1].y, w[1].z, w[2], w[3]])
			_log("AUTOTEST edge runs (%s), gliding %s: %d things, %d runs past an edge, caught %d, a run went %.0f%% of a clear run on average, eased %d times; caught/runs by kind: %s (want caught near 0)" % [level.map, "on" if on else "off", r.things, r.runs, r.caught, 100.0 * r.progress / maxf(1.0, r.runs), r.glides, ", ".join(kinds)])
			_log("AUTOTEST edge runs worst: " + "; ".join(worst))
			if r.rock_runs > 0:
				_log("AUTOTEST rock runs (brushing along a rock face), gliding %s: %d runs, under half a clear run %d; worst %s (want few)" % ["on" if on else "off", r.rock_runs, r.rock_caught, str(r.rock_worst.slice(0, 6).map(func(w): return "%.2f at (%.1f, %.1f, %.1f) %.0f°" % [w[0], w[1].x, w[1].y, w[1].z, w[2]]))])
		return
	if cfg_sweep_off:
		await _move_sweep_pass(false)
	await _move_sweep_pass(true)

var cfg_sweep_off := false   # ("move_sweep": "both") a pass with the gliding off first, from the same spots
var cfg_sweep_edges := false # ("move_sweep": "edges") runs aimed past things' edges in place of the sweep
var sweep_trace := false     # ("sweep_trace": true) the worst snags again, frame by frame
func _move_sweep_pass(glide_on: bool) -> void:
	const MoveSweep := preload("res://fighter/move_sweep.gd")
	var r: Dictionary = await MoveSweep.run(self, glide_on)
	_log("AUTOTEST move sweep pass: gliding %s, eased along or round %d times" % ["on" if glide_on else "off", r.glides])
	var worst: Array = []
	for w in r.worst.slice(0, 12):
		worst.append("%.2f at (%.1f, %.1f, %.1f) %.0f° on %s" % [w[0], w[1].x, w[1].y, w[1].z, w[2], w[3]])
	var stuck: Array = []
	for s in r.stuck_at:
		stuck.append("(%.1f, %.1f, %.1f) %s" % [s[0].x, s[0].y, s[0].z, s[1]])
	var corners: Array = []
	for w in r.corner_at.slice(0, 12):
		corners.append("%.2f at (%.1f, %.1f, %.1f) %.0f° on %s" % [w[0], w[1].x, w[1].y, w[1].z, w[2], w[3]])
	_log("AUTOTEST move sweep (%s): %d runs, snags %d, stopped by an edge with a way round %d, left resting on an edge %d %s, stuck %d, a run went %.0f%% of a clear run on average (want snags and edges few, 0 resting, stuck 0)" % [level.map, r.runs, r.snags, r.corners, r.perched, str(r.perched_at.map(func(p): return "(%.1f,%.1f,%.1f)" % [p.x, p.y, p.z])), r.stuck, 100.0 * r.ratio_sum / maxf(1.0, r.runs)])
	_log("AUTOTEST move sweep worst snags: " + "; ".join(worst))
	_log("AUTOTEST move sweep edges with a way round: " + "; ".join(corners))
	_log("AUTOTEST move sweep stuck: " + "; ".join(stuck))
	if r.has("cave"):
		var c: Dictionary = r.cave
		_log("AUTOTEST move sweep the Fort's cave: %d spots, stuck %d %s, slow to leave %d %s (want 0 stuck)" % [c.spots, c.stuck.size(), str(c.stuck.map(func(p): return "(%.1f,%.1f,%.1f)" % [p.x, p.y, p.z])), c.slow.size(), str(c.slow.map(func(p): return "(%.1f,%.1f,%.1f)" % [p.x, p.y, p.z]))])

## (9 Dec, "star_burst": true) a star taken breaks into tiny sparkly stars: one taken 2.6 m in front of you, frames of
## it, and the burst gone again after
func _star_burst_check() -> void:
	const StarBurst := preload("res://stars/star_burst.gd")
	var was: String = game.state
	game.state = "fight"
	player.invulnerable = true
	var s: Node3D = null
	for st in game.stars:
		if st.active:
			s = st
			break
	if s == null:
		_log("AUTOTEST star burst: no map star out")
		return
	var at: Vector3 = s.global_position
	var yaw := float(cfg_star_yaw)
	player.place(at - Vector3(sin(yaw), 0, cos(yaw)) * 2.6, yaw)
	await _wait(0.4)
	var d: Vector3 = at - player.global_position   # (face it from wherever the body settled)
	player.yaw = atan2(d.x, d.z)
	player.pitch = atan2(at.y + 1.05 - (player.global_position.y + 1.9), Vector2(d.x, d.z).length())
	await _wait(0.3)
	var b0: int = StarBurst.made
	var p0: int = int(hud.get("star_pops")) if hud else 0
	game._take_star(player, s)
	var nodes := 0
	var prev := 0.0
	for t in [0.04, 0.12, 0.2, 0.3, 0.42, 0.6, 0.85, 1.2, 1.5]:   # (10 Dec: it lasts about 1.5 s now)
		await _wait(t - prev)
		prev = t
		nodes = maxi(nodes, _bursts(StarBurst))
		await _snap("star_burst_%03d.png" % int(t * 100))
	await _wait(1.0)
	var left := _bursts(StarBurst)
	_log("AUTOTEST star burst: bursts made %d, on show %d, left after 2.5 s %d, the HUD's star plate popped %d (want 1, 1, 0, 1)" % [StarBurst.made - b0, nodes, left, (int(hud.get("star_pops")) if hud else 0) - p0])
	game.state = was
var cfg_star_yaw := 0.0

func _bursts(script: Script) -> int:
	var n := 0
	for c in game.get_children():
		if c.get_script() == script:
			n += 1
	return n

## (9 Dec, "reset": true) pause → Reset position: from a few spots (wedged against a wall, out in the open, riding a
## zip), the menu's signal as the button sends it; where you end up, and whether there's room for you there
func _reset_check() -> void:
	var was: String = game.state
	game.state = "fight"
	player.invulnerable = true
	var tries: Array[String] = []
	var froms: Array[Vector3] = [player.global_position]
	if level.valley_map and level.valley_map.fort:
		var fort: Node = level.valley_map.fort
		froms.append(Vector3(fort.X1 - fort.WALL - 0.3, fort.FLOOR_Y + 0.05, fort.DOOR_Z.x - 0.3))   # the cave's corner by the crack
	elif cand_spot_in() != Vector3.INF:
		froms.append(cand_spot_in())
	for p in froms:
		player.place(p, 0.0)
		await _wait(0.3)
		var p0 := player.global_position
		var r0: int = game.resets
		menu.reset_position.emit()
		await _wait(0.3)
		tries.append("from (%.1f, %.1f, %.1f): moved=%s %.1f m, room=%s" % [p0.x, p0.y, p0.z, game.resets > r0, player.global_position.distance_to(p0), not player._squeezed()])
	# (Pete, 9 Dec: it works whatever you're doing) riding a zip: off it, moved, and not pulled back to it
	var zip := "no zips here"
	if not ziplines.lines.is_empty():
		var line: Dictionary = ziplines.lines[0]
		ziplines._grab(line, player)
		await _wait(0.3)
		var r1: int = game.resets
		menu.reset_position.emit()
		await _wait(0.3)
		var p1 := player.global_position
		await _wait(0.4)
		zip = "moved=%s, off it=%s, drifted %.1f m after" % [game.resets > r1, line.rider == null and not player.zip_ride, player.global_position.distance_to(p1)]
	var lift := "no lifts here"
	if not player.lifts.is_empty():
		player.start_ride(0, 1)
		await _wait(0.1)
		var r2: int = game.resets
		menu.reset_position.emit()
		await _wait(0.3)
		lift = "moved=%s, off it=%s" % [game.resets > r2, player.ride < 0]
	# down, the match won, and out waiting to come back (the one time it does nothing): asked of the game directly
	player.downed = true
	var down: bool = game.reset_position(player)
	player.downed = false
	game.state = "won"
	var won: bool = game.reset_position(player)
	game.state = "fight"
	player.alive = false
	var out: bool = game.reset_position(player)
	player.alive = true
	await _wait(0.2)
	_log("AUTOTEST reset position: %s; on a zip: %s; on a lift: %s; down: moved=%s; match won: moved=%s; out: moved=%s; room after=%s, paused after=%s (want moved, a few m, room true; moved, off it, under 0.5 m; moved, off it; true; true; false; true, false)" % ["; ".join(tries), zip, lift, down, won, out, not player._squeezed(), get_tree().paused])
	game.state = was

func cand_spot_in() -> Vector3:
	return game.cand_in[game.cand_in.size() / 2] if not game.cand_in.is_empty() else Vector3.INF

## (9 Dec, "lair_corners": true, the Valley) runs pushed into the corners round the Fort cave's crack, and out again
func _lair_corners() -> void:
	const MoveSweep := preload("res://fighter/move_sweep.gd")
	var r: Dictionary = await MoveSweep.lair_corners(self)
	var fmt := func(p: Vector3) -> String: return "(%.1f,%.1f,%.1f)" % [p.x, p.y, p.z]
	_log("AUTOTEST lair corners: %d spots, %d runs into the corners round the crack, trapped %d %s, slow to leave %d %s (want 0 trapped)%s" % [r.spots, r.runs, r.trapped.size(), str(r.trapped.map(fmt)), r.slow.size(), str(r.slow.map(fmt)), str(r.get("what", ""))])

const UNDER_BRIDGE := Vector3(41.9, -1.6, 18.3)   # (where they wedged; placed 0.3 m up, the body settles against the deck)
func _low_roof_check() -> void:
	const MoveSweep := preload("res://fighter/move_sweep.gd")
	MoveSweep._keep_playing(self)   # (a bot may have won by now; then nobody moves)
	player.autopilot = true
	var c0: int = player.low_roof_crouches
	var moved: Array[String] = []
	var out := 0
	for i in 8:
		player.place(UNDER_BRIDGE + Vector3(0, 0.3, 0), 0.0)
		player.velocity = Vector3.ZERO
		await _wait(0.4)
		var s := player.global_position
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500:
			player.yaw = TAU * i / 8.0
			player.in_move = Vector2(0, 1)
			await get_tree().physics_frame
		player.in_move = Vector2.ZERO
		var e := player.global_position
		var d := Vector2(e.x - s.x, e.z - s.z).length()
		moved.append("%d: %.1f m" % [i * 45, d])
		if d > 1.5:
			out += 1
	var crouched_under: bool = player.low_roof_crouches > c0
	# out into the open (north-east, 20 m clear): on your feet again
	player.place(UNDER_BRIDGE + Vector3(0, 0.3, 0), 0.0)
	await _wait(0.4)
	var t2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t2 < 2500:
		player.yaw = PI * 0.25
		player.in_move = Vector2(0, 1)
		await get_tree().physics_frame
	player.in_move = Vector2.ZERO
	await _wait(0.3)
	var stood: bool = not player.crouching
	# getting up from a crawl under it
	player.shield_t = 0.0
	player.take_damage(500.0, dummies[0] if not dummies.is_empty() else null)
	await _wait(0.1)
	var was_down: bool = player.downed
	player.place(UNDER_BRIDGE + Vector3(0, 0.3, 0), 0.0)
	await _wait(0.4)
	player._get_up()
	await _wait(0.3)
	var got_up_crouched: bool = player.crouching and not player.downed
	var s2 := player.global_position
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 2500:
		player.yaw = PI * 0.5
		player.in_move = Vector2(0, 1)
		await get_tree().physics_frame
	player.in_move = Vector2.ZERO
	var got_out: float = Vector2(player.global_position.x - s2.x, player.global_position.z - s2.z).length()
	_log("AUTOTEST low roof: under the footbridge crouched=%s, walked out %d of 8 ways (%s), standing again after=%s; downed=%s and got up under it crouched=%s, then walked %.1f m (want true, 7 (north is a pillar), true; true, true, > 1.5)" % [crouched_under, out, ", ".join(moved), stood, was_down, got_up_crouched, got_out])
	player.autopilot = false

func _valley_ways_checks(cfg: Dictionary) -> void:
	# (10 Dec) every zip's ring on the ground is a whole circle: fitted onto open ground inside its grab (ziplines.gd)
	var ring_min := INF
	for zl in ziplines.lines:
		ring_min = minf(ring_min, float(zl.get("ring_r", 0.0)))
	_log("AUTOTEST zip rings: %d of %d fitted onto open ground, %d of them moved or made smaller to stay whole, the smallest %.2f m across: %s" % [
		ziplines.fitted, ziplines.lines.size(), ziplines.fit_changed, ring_min * 2.0,
		"PASS" if ziplines.fitted == ziplines.lines.size() and ring_min >= 0.5 else "FAIL"])
	var vd: Node3D = level.valley_map.dressing
	_log("AUTOTEST valley ways: %s" % str(vd.placed))
	# (Pete, 10 Dec) nothing solid on a launch pad, and no pickup's crate inside a rock or anything else
	var sp := get_world_3d().direct_space_state
	var pq := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.3
	cyl.height = 2.0
	pq.shape = cyl
	pq.collision_mask = 1
	var pad_bad: Array = []
	for pd in vd.pads:
		pq.transform = Transform3D(Basis(), (pd.p as Vector3) + Vector3.UP * 1.08)
		if not sp.intersect_shape(pq, 1).is_empty():
			pad_bad.append("%.0f, %.0f" % [pd.p.x, pd.p.z])
	var placed_n := 0
	var in_rock := 0
	for rnd in 6:
		for p in game.pickups:
			if p.temporary:
				continue
			if rnd > 0:
				game.place_pickup(p)
			if p.active:
				placed_n += 1
				if not game.crate_room(p.global_position):
					in_rock += 1
	_log("AUTOTEST pads clear and crates out of rocks: pads with something on them %d of %d %s, crates inside something %d of %d placed (want 0, 0)" % [pad_bad.size(), vd.pads.size(), str(pad_bad), in_rock, placed_n])
	player.autopilot = true
	for pad in vd.pads:
		var c: Vector3 = pad.p
		var land: Vector3 = pad.land
		var back := Vector3(c.x - land.x, 0, c.z - land.z).normalized() * 2.4
		player.place(c + back + Vector3(0, 0.1, 0), atan2(-back.x, -back.z))   # (yaw 0 faces +z)
		player.velocity = Vector3.ZERO   # (not still flying from the last pad's throw: it steers you on its arc till you land)
		vd._fly.erase(player.get_instance_id())
		await _wait(0.3)
		var t0 := Time.get_ticks_msec()
		var top := -99.0
		var n0: int = vd.launches
		while Time.get_ticks_msec() - t0 < 4500:
			var to := c - player.global_position
			player.in_move = Vector2(0, 1) if vd.launches == n0 else Vector2.ZERO
			player.yaw = atan2(to.x, to.z) if vd.launches == n0 else player.yaw
			await get_tree().physics_frame
			top = maxf(top, player.global_position.y)
			if vd.launches > n0 and player.is_on_floor() and Time.get_ticks_msec() - t0 > 1200:
				break
		player.in_move = Vector2.ZERO
		await _wait(0.6)
		var at := player.global_position
		_log("AUTOTEST launch pad at %.0f, %.0f: launched=%s, highest %.1f m, came down %.1f m from the landing (%.1f, %.1f, %.1f) at height %.1f (want launched, under 2 m, on the rock)" % [c.x, c.z, vd.launches > n0, top - c.y, Vector2(at.x - land.x, at.z - land.z).length(), land.x, land.y, land.z, at.y])
		# (4 Dec) from the side: thrown the way you ran, not onto the rock
		var side := Vector3(-back.z, 0, back.x)
		player.place(c + side + Vector3(0, 0.1, 0), atan2(-side.x, -side.z))
		player.velocity = Vector3.ZERO
		vd._fly.erase(player.get_instance_id())
		await _wait(0.3)
		var f0: int = vd.free_launches
		n0 = vd.launches
		t0 = Time.get_ticks_msec()
		var from := player.global_position
		while Time.get_ticks_msec() - t0 < 4500:
			player.in_move = Vector2(0, 1) if vd.launches == n0 else Vector2.ZERO
			await get_tree().physics_frame
			if vd.launches > n0 and player.is_on_floor() and Time.get_ticks_msec() - t0 > 1200:
				break
		player.in_move = Vector2.ZERO
		await _wait(0.4)
		var went := player.global_position - from
		_log("AUTOTEST launch pad at %.0f, %.0f from the side: launched=%s, free=%s, came down %.1f m away, %.0f° off the way run (want launched, free, about 16 m, under 20°)" % [c.x, c.z, vd.launches > n0, vd.free_launches > f0, Vector2(went.x, went.z).length(), rad_to_deg(Vector2(went.x, went.z).angle_to(Vector2(-side.x, -side.z)))])
	for ty in vd.tyres:
		var c: Vector3 = ty.p
		player.place(c + Vector3(0, 0.3, 0), 0.0)
		var top := -99.0
		var b0: int = vd.bounces
		for i in 90:
			await get_tree().physics_frame
			top = maxf(top, player.global_position.y)
		_log("AUTOTEST tyres at %.0f, %.0f: bounced=%s, %.1f m over the tyres (want about 6)" % [c.x, c.z, vd.bounces > b0, top - c.y])
	for r in vd.RAMPS:
		var foot := Vector3(r[0].x, level.valley_map.height(r[0].x, r[0].y), r[0].y)
		var dir := Vector3(r[1].x - r[0].x, 0, r[1].y - r[0].y).normalized()
		var start := foot - dir * 2.0
		start.y = level.valley_map.floor_at(start.x, start.z, foot.y + 4.0)
		player.place(start + Vector3(0, 0.1, 0), atan2(dir.x, dir.z))
		player.in_move = Vector2(0, 1)
		var past := Vector3(r[1].x, 0, r[1].y) + dir * 1.5   # stop just over the top
		for i in 480:
			await get_tree().physics_frame
			if (player.global_position - past).dot(dir) > 0.0:
				break
		player.in_move = Vector2.ZERO
		await _wait(0.4)
		var want: float = r[3]
		var along: float = (player.global_position - Vector3(r[1].x, 0, r[1].y)).dot(dir)
		var ahead := ""
		if along < 0.0:   # short of the top: what's in the way
			for hy in [0.3, 1.0, 1.6]:
				var qa := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * hy, player.global_position + Vector3.UP * hy + dir * 1.5)
				qa.exclude = [player.get_rid()]
				var ha := get_world_3d().direct_space_state.intersect_ray(qa)
				ahead += " at %.1f m: %s" % [hy, "nothing" if ha.is_empty() else "%s %.2f m on" % [str((ha.collider as Node).get_path()).get_slice("/", 4) + "/../" + str((ha.collider as Node).get_parent().name), (ha.position as Vector3).distance_to(player.global_position + Vector3.UP * hy)]]
		_log("AUTOTEST ramp from %.0f, %.0f: ran up to height %.1f, the rock top is %.1f (the deck's end: want within 1 m, stepping off onto the rock); stopped %+.1f m past the top (want over 0)%s" % [foot.x, foot.z, player.global_position.y, want, along, ahead])
	var bp: Node3D = level.valley_map.barn_pad   # (4 Dec) the barn's jump pad, up to its loft (no ladder)
	if bp:
		var bland: Vector3 = bp.land
		var bc: Vector3 = bp.global_position
		var bdir := Vector3(bland.x - bc.x, 0, bland.z - bc.z).normalized()
		if ziplines:   # (10 Dec: the last ramp's rock top is now in a zip's bigger grab area, which takes you on)
			ziplines.drop(player)
		player.place(bc - bdir * 2.0 + Vector3(0, 0.1, 0), atan2(bdir.x, bdir.z))
		await _wait(0.3)
		var f0: int = bp.fires
		player.in_move = Vector2(0, 1)
		var bt0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - bt0 < 3500:
			await get_tree().physics_frame
			if bp.fires > f0:
				player.in_move = Vector2.ZERO
				if player.is_on_floor() and Time.get_ticks_msec() - bt0 > 1200:
					break
		player.in_move = Vector2.ZERO
		await _wait(0.4)
		var bat := player.global_position
		_log("AUTOTEST barn jump pad: fired=%s, came down %.1f m from the loft spot, at height %.1f (the loft %.1f); ladder look pieces taken out %d, ladder zips %d (want fired, under 1 m, on the loft, 1 or more, 0)" % [bp.fires > f0, Vector2(bat.x - bland.x, bat.z - bland.z).length(), bat.y, bland.y, level.valley_map.ladder_hidden, level.valley_map.zips.filter(func(z): return z.has("stand")).size()])
	var rb: Node3D = level.valley_map.bridges   # (4 Dec) the rope bridges' planks give underfoot
	_log("AUTOTEST rope bridges: %d planks, %d faces lifted out of the look" % [rb.planks, rb.faces])
	var mw: Node3D = level.valley_map.features.mill   # (5 Dec) the mill's water as one flow
	if mw:
		var ax: Vector3 = mw.AXLE * mw.S
		_log("AUTOTEST mill water: 1v1's pieces hidden %d (want 3); the jet meets the wheel %.2f m from the axle (want %.1f) at %.0f deg from the top (want -40 to 40); the buckets' water ends at %.2f m (the race %.2f, want just under); emitters %d (want 6)" % [mw.hidden, Vector2(mw.land.z - ax.z, mw.land.y - ax.y).length(), mw.R, rad_to_deg(mw.land_angle), mw.end_y, level.valley_map.features.water.level_y, mw.emitters])
	var fall: Node = level.valley_map.find_child("Fall", true, false)
	_log("AUTOTEST valley sounds (7 Dec): the waterfall's roar playing=%s, the mill wheel's playing=%s (want true, true)" % [fall != null and fall.roar != null and fall.roar.playing, mw != null and mw.sound != null and mw.sound.playing])
	_log("AUTOTEST armour plates: pieces taken out of the look %d (want 12: two plates, each a plate, rim, two chevrons, label and ring)" % level.valley_map.armour_hidden)
	_log("AUTOTEST shops: 1v1's own kiosk pieces taken out %d (want some), the four shops' looks %s (want the Mansion's kiosk)" % [level.valley_map.kiosk_hidden, ", ".join(level.shop_spots.map(func(sp: Dictionary) -> String: return "kiosk" if (sp.look as Node).find_child("Kiosk", true, false) else "grey box"))])
	for d in rb.spans:
		var ps: Array = d.planks
		var p0: Vector3 = ps[0].rest
		var p1: Vector3 = ps[ps.size() - 1].rest
		var dir := Vector3(p1.x - p0.x, 0, p1.z - p0.z).normalized()
		player.place(p0 + Vector3(0, 0.3, 0), atan2(dir.x, dir.z))
		await _wait(0.3)
		player.in_move = Vector2(0, 1)
		var most := 0.0
		var turn := 0.0   # (5 Dec) the most any plank leaned or twisted while walking
		var k0: int = rb.kicks
		var n0: int = rb.knocks
		var c0: int = rb.creaks
		var mid := (p0 + p1) * 0.5
		for i in 300:
			await get_tree().physics_frame
			most = maxf(most, rb.dip_at(player.global_position))
			for pl in ps:
				turn = maxf(turn, maxf(absf(float(pl.roll)), absf(float(pl.yaw))))
			if (player.global_position - mid).dot(dir) > 0.0:
				break
		player.in_move = Vector2.ZERO
		await _wait(0.5)
		var under: float = rb.dip_at(player.global_position)
		var at := player.global_position
		var gap: float = at.y - rb._top_at(d, at.x if d.axis == "x" else at.z)   # feet over (+) or into (-) the plank under them
		if cfg.get("bridge_shots", false):   # the dip from the side and along the planks, for Pete
			var side := Vector3(dir.z, 0, -dir.x)
			var cam := Camera3D.new()
			add_child(cam)
			cam.fov = 50.0
			cam.current = true
			var hud_was: bool = hud.visible
			hud.visible = false
			for v in [[side * 4.5 + Vector3.UP * 0.5, Vector3.UP * 0.1, "side"], [-dir * 3.2 + side * 0.9 + Vector3.UP * 0.9, dir * 0.8 - Vector3.UP * 0.15, "along"]]:
				cam.global_position = at + v[0]
				cam.look_at(at + v[1])
				await _wait(0.3)
				await _snap("rb_%s_%s.png" % [d.axis, v[2]])
			hud.visible = hud_was
			player.cam.current = true
			cam.queue_free()
		player.place(Vector3(mid.x, level.valley_map.height(mid.x, mid.z) + 0.5, mid.z) + Vector3(dir.z, 0, -dir.x) * 8.0, 0.0)   # off it
		await _wait(1.5)
		var left := 0.0
		for pl in ps:
			left = maxf(left, absf(float(pl.off)))
		_log("AUTOTEST rope bridge %s: walked to the middle (%.1f, %.1f, %.1f); deepest dip under the feet %.3f m, standing %.3f m (want 0.08-0.26); planks knocked by steps %d (want several), most lean or twist %.3f rad (want 0.03-0.15); standing feet off the wood %.3f m (want under 0.05); 1.5 s after getting off the planks are %.4f m from rest (want under 0.005); sounds: plank knocks %d, rope creaks %d (7 Dec: want several, one or more)" % [d.axis, at.x, at.y, at.z, most, under, rb.kicks - k0, turn, gap, left, rb.knocks - n0, rb.creaks - c0])
	await _valley_open_checks()
	player.autopilot = false

## (4 Dec) the buildings' big windows (level/valley_buildings.gd): run at each from both sides and jump through; and
## jumping off a zip part way along (ziplines.gd _jump_off)
func _valley_open_checks() -> void:
	var vb: Node3D = level.valley_map.buildings
	var S: float = vb.S
	_log("AUTOTEST valley buildings: %d faces cut from the look, %d big windows, %d walls walled up, %d things taken out; climbs so far %d" % [vb.faces, vb.windows, vb.walled, vb.taken, player.mantles])
	for w in vb.WALLS:
		for o in w[7]:
			if int(o[4]) != 1:
				continue
			var along_x := int(w[0]) == 1
			var u := (float(o[0]) + float(o[1])) * 0.5
			var mid := (Vector3(u, 0, float(w[1])) if along_x else Vector3(float(w[1]), 0, u)) * S
			var n := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
			var notes: PackedStringArray = []
			for sd in [1.0, -1.0]:
				var from: Vector3 = mid + n * sd * 3.0
				from.y = level.valley_map.floor_at(from.x, from.z, (float(w[5]) + 1.0) * S)
				player.place(from + Vector3(0, 0.1, 0), atan2(-n.x * sd, -n.z * sd))
				await _wait(0.3)
				var m0: int = player.mantles
				var t0 := Time.get_ticks_msec()
				var crossed := false
				while Time.get_ticks_msec() - t0 < 3000:
					player.in_move = Vector2(0, 1)
					var off: float = (player.global_position - mid).dot(n) * sd
					player.in_jump = off < 1.6 and off > 0.2
					await get_tree().physics_frame
					if off < -1.5:
						crossed = true
						break
				player.in_move = Vector2.ZERO
				player.in_jump = false
				await _wait(0.3)
				notes.append("from %s%s, ground %+.1f m to the floor: through=%s, pulled up=%s" % ["+" if sd > 0 else "-", "z" if along_x else "x", from.y - float(w[5]) * S, crossed, player.mantles > m0])
			_log("AUTOTEST valley window at %.0f, %.0f (sill %.1f m over the floor, %.1f m wide, %.1f m tall): %s" % [mid.x, mid.z, float(o[2]) * S, (float(o[1]) - float(o[0])) * S, (float(o[3]) - float(o[2])) * S, "; ".join(notes)])
	# jumping off a zip part way along
	for line in ziplines.lines:
		ziplines._cd.clear()
		ziplines._jcd.clear()
		player.place((line.pad as Vector3) + Vector3(0, 0.05, 0), float(line.yaw))
		await _wait(0.3)
		player.in_jump = true
		await _wait(0.15)
		player.in_jump = false
		var rode: bool = player.zip_ride
		await _wait(0.5 if line.roof else 1.0)
		var j0: int = ziplines.jump_offs
		var at := player.global_position
		player.in_jump = true
		await _wait(0.15)
		player.in_jump = false
		var off: bool = not player.zip_ride
		var top := at.y
		for i in 60:
			await get_tree().physics_frame
			top = maxf(top, player.global_position.y)
		await _wait(1.5)
		_log("AUTOTEST valley zip %s from %v: rode=%s, jumped off=%s (counted %s), rose %.1f m, then on floor=%s %.1f m from where it let go" % ["up" if line.roof else "across", line.pad, rode, off, ziplines.jump_offs > j0, top - at.y, player.is_on_floor(), Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()])

## (the Valley, "valley_zips" in the autotest file) every zip: stand on its pad, jump, ride it; where you end up
func _valley_zip_checks() -> void:
	for line in ziplines.lines:
		player.place(line.pad + Vector3(0, 0.05, 0), float(line.yaw))
		await _wait(0.4)
		Input.action_press("jump")
		await _wait(0.15)
		Input.action_release("jump")
		var rode: bool = player.zip_ride
		var t0 := Time.get_ticks_msec()
		while player.zip_ride and Time.get_ticks_msec() - t0 < 14000:   # (the Cove's long zip: about 90 m)
			await get_tree().physics_frame
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		await _wait(1.0)
		var want: Vector3 = line.over if line.roof and line.has("over") else (line.b as Vector3) - Vector3.UP * Ziplines.HANG
		_log("AUTOTEST valley zip %s from %v: grabbed=%s, ride %.1f s, ended %.1f m from its landing, on floor=%s" % ["up" if line.roof else "across", line.pad, rode, secs, player.global_position.distance_to(want), player.is_on_floor()])
	# as you'd play it: start 4 m back on the real ground, run to the handle and jump
	for line in ziplines.lines:
		var pad: Vector3 = line.pad
		var out: Vector3 = pad - (line.a as Vector3) if line.roof else (line.a as Vector3) - (line.b as Vector3)
		out.y = 0
		out = out.normalized()
		var space := get_world_3d().direct_space_state
		var qp := PhysicsRayQueryParameters3D.create(pad + Vector3.UP * 1.5, pad - Vector3.UP * 8.0)
		qp.exclude = [player.get_rid()]
		var under := space.intersect_ray(qp)
		var notes: PackedStringArray = []
		var grabs := 0
		var tries := 0
		for k in 8:
			var dir := out.rotated(Vector3.UP, k * TAU / 8.0)
			var from := pad + dir * 2.5
			var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 3.0, from - Vector3.UP * 8.0)
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or absf(hit.position.y - pad.y) > 0.5:   # no level ground to come from on this side
				continue
			tries += 1
			from = hit.position
			ziplines._cd.clear()   # (not the 3 s wait after the last ride)
			player.place(from + Vector3(0, 0.05, 0), atan2(-dir.x, -dir.z))
			await _wait(0.3)
			Input.action_press("move_forward")
			var t1 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t1 < 1500:
				await get_tree().physics_frame
				var dd := player.global_position - pad
				if Vector2(dd.x, dd.z).length() < 1.2:
					break
			Input.action_release("move_forward")
			await _wait(0.2)
			var at := player.global_position
			await _wait(0.7)   # no jump: standing on the pad is enough (1v1's way)
			var got: bool = player.zip_ride
			while player.zip_ride and Time.get_ticks_msec() - t1 < 12000:
				await get_tree().physics_frame
			await _wait(2.0)   # the handle comes back
			grabs += 1 if got else 0
			notes.append("%d:%s %.2f m, %+.2f" % [k * 45, "yes" if got else "NO", Vector2(at.x - pad.x, at.z - pad.z).length(), at.y - pad.y])
		_log("AUTOTEST valley zip run-up %s to %v: ground under the pad %+.2f m (%s), grabbed from %d of %d sides [%s]" % ["up" if line.roof else "across", pad, (under.position.y - pad.y) if not under.is_empty() else -99.0, str((under.collider as Node).get_parent().name) + "/" + str((under.collider as Node).name) if not under.is_empty() else "nothing", grabs, tries, "; ".join(notes)])

## the Valley's detail (valley_features.gd): what was found in the export, a window broken by one shot, a tree shot
## down (falls, lies, sinks, its collider gone), and the countdown standing it again
func _valley_detail_checks() -> void:
	var vf: Node3D = level.valley_map.features
	_log("AUTOTEST valley detail: water layers moving %d (flowing surface %s, in place of %d of them), mill wheel %s, grass tufts %d, flowers %d, pebbles %d, trees %d (with a look %d, stand-ins %d), panes %d (looks found %d)" % [vf.water_layers(), vf.water != null and vf.water.surface != null, vf.water.replaced if vf.water else 0, vf._wheel != null, vf.tufts, vf.flowers, vf.pebbles, vf.trees.size(), vf.trees_found(), vf.stand_ins, vf.panes, vf.panes_found])
	# the water thrown about (valley_spray.gd) and the waterfall (valley_fall.gd): drop into the river, wade, watch the bank
	var spr: Node3D = vf.spray
	if spr and spr.drops:
		var spot := Vector3(-26.0, 0.0, -20.0)
		player.autopilot = true
		player.place(spot + Vector3(0, 3.0, 0), 0.2)
		player.velocity = Vector3.ZERO
		var s0: int = spr.splashes
		await _wait(1.4)
		var fell: int = spr.splashes - s0
		var size: float = spr.last_size
		var w0: int = spr.wades
		player.in_move = Vector2(0, 1)
		await _wait(0.8)
		player.in_move = Vector2.ZERO
		var strides: int = spr.wades - w0
		var b0: int = spr.shore_bursts
		await _wait(2.5)
		_log("AUTOTEST valley water effects: dropped 3 m into %.2f m of water: splashes %d, size %.2f (want 1, about 1.5); waded 0.8 s: strides %d (want 2 or more); shore spray in 2.5 s: %d bursts, from %d bank spots (want some); waterfall: sheets redrawn %d, emitters %d, foot at %v, %.1f m wide, lip at %.1f (want 3, 4)" % [vf.water.at(spot.x, spot.z).z, fell, size, strides, spr.shore_bursts - b0, spr.bank_spots, vf.fall.sheets, vf.fall.emitters, vf.fall.foot, vf.fall.half * 2.0, vf.fall.top])
		player.autopilot = false
	var pane: StaticBody3D = null
	for sp in level.valley_map.special:
		if sp.p == "glass" and game.glass_whole(sp.body):
			pane = sp.body
			break
	if pane:
		var look: Variant = level.box_nodes.get(int(pane.get_meta("index")))
		game.hit_world(pane, pane.global_position, Vector3.FORWARD, Vector3.BACK, 10.0)
		await get_tree().physics_frame
		_log("AUTOTEST valley glass: pane broken=%s, its look hidden=%s" % [not game.glass_whole(pane), look != null and not (look as Node3D).visible])
	if vf.trees.is_empty():
		return
	var tr: Dictionary = vf.trees[0]
	var body: StaticBody3D = tr.body
	var c: Vector3 = (tr.box as AABB).get_center()
	for k in 31:   # 31 rifle-ish shots of 10: still standing; the 32nd fells it
		game.hit_world(body, c, Vector3.FORWARD, Vector3.FORWARD, 10.0)
	var stood: bool = tr.st == 0
	game.hit_world(body, c, Vector3.FORWARD, Vector3.FORWARD, 10.0)
	var falling: bool = tr.st == 1
	await _wait(1.5)
	var down: int = tr.st
	await _wait(6.0)
	var piv: Node3D = tr.piv
	_log("AUTOTEST valley tree: standing after 310 damage=%s, falling at 320=%s, lying 1.5 s later=%s, sunk 7.5 s later=%s, collider off=%s, stump=%s" % [stood, falling, down == 2, piv == null or not piv.visible, (tr.cs as CollisionShape3D).disabled, (tr.stump as Node3D).visible])
	game.reset_props()
	await get_tree().physics_frame
	_log("AUTOTEST valley tree: after the countdown standing=%s, visible=%s, collider on=%s" % [tr.st == 0, piv == null or piv.visible, not (tr.cs as CollisionShape3D).disabled])

## the roof zips (Pete, 29 Nov, in place of the roof ladders): stand on the ring, jump, and it pulls you up the wall
## and puts you on the roof (or the terrace's onto the roof) in about a second
func _roof_zip_checks() -> void:
	for line in ziplines.lines:
		if not line.roof:
			continue
		player.place(line.pad + Vector3(0, 0.05, 0), float(line.yaw))
		await _wait(0.4)
		Input.action_press("jump")
		await _wait(0.15)
		Input.action_release("jump")
		var rode: bool = player.zip_ride
		var t0 := Time.get_ticks_msec()
		var gap := 9.0   # nearest the body came to the wall face on the way up
		while player.zip_ride and Time.get_ticks_msec() - t0 < 4000:
			await get_tree().physics_frame
			if float(line.t) < 1.0:   # going up (not the step in over the wall at the top)
				var n: Vector3 = (line.pad - line.a)
				n.y = 0
				gap = minf(gap, (player.global_position - line.a).dot(n.normalized()) + 0.25 + 0.12 - 0.45)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		await _wait(0.8)
		_log("AUTOTEST roof zip at %v: grabbed=%s, ride %.2f s, body at least %.2f m clear of the wall, ended at %v on floor=%s (roof 11.35)" % [line.pad, rode, secs, gap, player.global_position, player.is_on_floor()])
		if line.pad.y < 1.0 and line.pad.x < 0.0 and line.pad.z < 0.0 and DisplayServer.get_name() != "headless":
			player.place(line.pad + Vector3(0, 0.05, 0), float(line.yaw))   # a picture half way up (front left)
			await _wait(0.4)
			Input.action_press("jump")
			await _wait(0.15)
			Input.action_release("jump")
			await _wait(0.35)
			await _snap("p6_14_roof_zip_third.png")
			await _wait(1.5)

# ---------------- phase 6 Mansion feature checks ----------------
func _hold(action: String, secs: float) -> void:
	Input.action_press(action)
	await get_tree().create_timer(secs).timeout
	Input.action_release(action)

## one jump from standing: how high your feet got above where they started (m)
func _jump_peak() -> float:
	await _wait(0.3)
	var y0 := player.global_position.y
	var peak := y0
	Input.action_press("jump")
	for k in 90:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
		if k == 3:
			Input.action_release("jump")
	return peak - y0

func _track(secs: float) -> Array:   # [peak y, end position]
	var peak := player.global_position.y
	var t := 0.0
	while t < secs:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		peak = maxf(peak, player.global_position.y)
	return [peak, player.global_position]

func _mansion_checks() -> void:
	player.invulnerable = true
	var r: Array
	# open stairs (Pete, 30 Nov): walk in under each staircase from its side, three quarters of the way up its run
	for st in level.layout.get("stairs", []):
		var u: float = float(st.u0) + float(st.dir) * float(st.run) * float(st.n) * 0.75
		var mid: float = (float(st.v0) + float(st.v1)) * 0.5
		var w: float = float(st.v1) - float(st.v0)
		var side: float = -1.0 if mid > 0.0 else 1.0   # come in from the side towards the middle of the house
		var from := Vector3(mid + side * (w * 0.5 + 2.0), 0.05, u)
		player.place(from, atan2(-side, 0.0))
		await _wait(0.3)
		Input.action_press("move_forward")
		r = await _track(1.2)
		Input.action_release("move_forward")
		var past_mid: bool = (r[1].x - mid) * side < 0.0
		_log("AUTOTEST under the %s: walked from %v to %v, past its middle=%s, highest %.2f (floor %.1f)" % [st.name, from, r[1], past_mid, r[0], float(st.y0)])
	player.place(Vector3(-32.5, 0.05, 0), PI / 2)
	r = await _track(1.5)
	_log("AUTOTEST pole up: ended at %v (upstairs is 5.8)" % r[1])
	player.place(Vector3(-32.2, 6.6, 0.2), PI / 2)
	r = await _track(1.5)
	_log("AUTOTEST pole down: ended at %v" % r[1])
	player.place(Vector3(-24.0, 0.05, 25.5), PI / 2)
	await _hold("move_forward", 0.5)
	r = await _track(1.0)
	_log("AUTOTEST lift up (ballroom): ended at %v" % r[1])
	player.place(Vector3(-20.9, 5.85, 25.5), -PI / 2)
	await _hold("move_forward", 0.3)
	r = await _track(1.5)
	_log("AUTOTEST lift down (kids' room): ended at %v" % r[1])
	player.place(Vector3(20.0, 0.05, -7.5), PI / 2)
	await _hold("move_forward", 0.25)
	r = await _track(1.0)
	_log("AUTOTEST lift up (pool): ended at %v" % r[1])
	# (4 Dec) walking into the wall at one takes you up with no jump
	await _wait(3.0)   # (the 3 s after a ride before a zip takes you without a jump)
	var walked := "none"
	for line in ziplines.lines:
		if not line.roof:
			continue
		var out: Vector3 = (line.pad - line.a)
		out.y = 0.0
		player.place(line.pad + out.normalized() * 2.5 + Vector3(0, 0.05, 0), float(line.yaw))
		await _wait(0.3)
		Input.action_press("move_forward")
		var t1 := Time.get_ticks_msec()
		while not player.zip_ride and Time.get_ticks_msec() - t1 < 1500:
			await get_tree().physics_frame
		Input.action_release("move_forward")
		walked = "grabbed=%s after %.2f s" % [player.zip_ride, (Time.get_ticks_msec() - t1) / 1000.0]
		await _wait(2.0)
		break
	_log("AUTOTEST roof zip walked into, no jump: %s (want grabbed=true)" % walked)
	player.place(Vector3(32.0, 0.05, 0.0), PI / 2)
	r = await _track(2.5)
	_log("AUTOTEST launch trampoline: peak %.1f, ended at %v (trophy room floor 5.8)" % [r[0], r[1]])
	player.place(Vector3(27.5, 0.05, -5.5), 0.0)
	r = await _track(1.2)
	_log("AUTOTEST where the blue trampoline was (taken out 3 Dec): peak %.1f m (expect ~0)" % r[0])
	player.place(Vector3(-38.4, 0.05, 18.0), -PI / 2)
	await _hold("move_forward", 0.6)
	await get_tree().create_timer(0.3).timeout
	_log("AUTOTEST portal (conservatory -> bar side): now at %v" % player.global_position)
	player.place(Vector3(38.4, 5.85, -18.0), PI / 2)
	await _hold("move_forward", 0.6)
	await get_tree().create_timer(0.3).timeout
	_log("AUTOTEST portal upstairs: now at %v" % player.global_position)
	var runs: Array = []
	for at in [Vector3(-30, 0.05, -35), Vector3(12.6, -0.75, -3.0)]:
		player.place(at, 0.0)
		await get_tree().create_timer(0.6).timeout
		var p0: Vector3 = player.global_position
		await _hold("move_forward", 0.5)
		var d: Vector3 = player.global_position - p0
		runs.append(Vector2(d.x, d.z).length())
	_log("AUTOTEST pool: wading=%s, 0.5 s run %.2f m (lawn %.2f m)" % [player.wading, runs[1], runs[0]])
	player.place(Vector3(10.4, 0.5, -3.0), PI / 2)
	await _hold("move_forward", 0.3)
	r = await _track(1.2)
	_log("AUTOTEST springboard: peak %.1f, ended at %v" % [r[0], r[1]])
	player.place(Vector3(-36.0, 9.5, 5.0), 0.0)
	r = await _track(1.5)
	var moved := 0
	for i in features._pos.size():
		if features._pos[i].distance_to(features._home[i]) > 0.5:
			moved += 1
	_log("AUTOTEST ball pit: landed at %v, %d of %d balls thrown" % [r[1], moved, features._pos.size()])
	# windows: jump at one from inside and crash out; walk back in over the sill without jumping
	var win: Dictionary = {}
	for w in level.windows:
		if float(w.s0) < 1.0 and w.ax and float(w.at) < -20.0 and w.body != null:
			win = w
			break
	if not win.is_empty():
		var u := (float(win.a) + float(win.b)) * 0.5
		var at: float = win.at
		var inside := 1.0 if at < 0.0 else -1.0   # the house is towards z = 0
		player.place(Vector3(u, 0.05, at + inside * 2.2), 0.0 if inside < 0.0 else PI)
		await get_tree().create_timer(0.3).timeout
		Input.action_press("move_forward")
		await get_tree().create_timer(0.12).timeout
		Input.action_press("jump")
		await get_tree().create_timer(0.7).timeout
		Input.action_release("jump")
		Input.action_release("move_forward")
		await get_tree().create_timer(0.4).timeout
		var out_side: bool = (player.global_position.z - at) * inside < 0.0
		_log("AUTOTEST window: jumped through=%s glass broken=%s, now %.1f m outside" % [out_side, not game.glass_whole(win.body), absf(player.global_position.z - at)])
		player.place(Vector3(u, 0.05, at - inside * 1.6), PI if inside < 0.0 else 0.0)
		await get_tree().create_timer(0.3).timeout
		await _hold("move_forward", 1.0)
		_log("AUTOTEST window: walked back in without jumping=%s (at %v, wall at %.1f, sill %.2f)" % [(player.global_position.z - at) * inside > 0.0, player.global_position, at, float(win.s0)])
	# (Pete, 10 Dec) run into a window on foot, no jump, and it smashes; and the upstairs end windows, once an unseen
	# wall, are glass a shot breaks
	var win2: Dictionary = {}
	for w in level.windows:
		if float(w.s0) < 1.0 and not w.ax and w.body != null and game.glass_whole(w.body):
			win2 = w
			break
	var ran := "no ground window left"
	if not win2.is_empty():
		var u2 := (float(win2.a) + float(win2.b)) * 0.5
		var at2: float = win2.at
		var in2 := 1.0 if at2 < 0.0 else -1.0
		player.place(Vector3(at2 + in2 * 2.5, 0.05, u2), -PI * 0.5 if at2 < 0.0 else PI * 0.5)   # (facing the pane: yaw 0 looks along +z)
		await get_tree().create_timer(0.3).timeout
		Input.action_press("move_forward")
		await get_tree().create_timer(0.9).timeout
		Input.action_release("move_forward")
		ran = "broken=%s, jumped=false, now %.1f m past the wall" % [not game.glass_whole(win2.body), (at2 - player.global_position.x) * in2]
	var shot_ok := 0
	var side := 0
	for w in level.windows:
		if float(w.s0) > 6.0 and not w.ax:
			side += 1
			if w.body != null and game.glass_whole(w.body) and (w.body as Node).has_meta("glass"):
				var bp: Vector3 = (w.body as Node3D).global_position
				game.hit_world(w.body, bp, Vector3(signf(float(w.at)), 0, 0), Vector3(-signf(float(w.at)), 0, 0), 10.0)
				await get_tree().process_frame
				if not game.glass_whole(w.body):
					shot_ok += 1
	_log("AUTOTEST windows break: run into on foot %s; upstairs end windows glazed %d, broken by one shot %d of %d (want true, past the wall; 8, 8 of 8)" % [ran, level.glazed, shot_ok, side])
	_log("AUTOTEST glass run through (Pete, 16 Dec): %s" % await _glass_run_check())
	_log("AUTOTEST glass railings (Pete, 16 Dec: \"Railings stay solid\"): %s" % await _rail_check())
	_log("AUTOTEST parachute (Pete, 18 Dec): %s" % await _chute_check())

	# hot tub: jump in and it splashes
	player.place(Vector3(-16, 8.5, 4), 0.0)
	await get_tree().create_timer(1.0).timeout
	var tub: Dictionary = features._tubs[0]
	var rings_on := 0
	for rg in tub.rings:
		if float(rg[1]) < 1.2:
			rings_on += 1
	_log("AUTOTEST hot tub: in it=%s at y %.2f, splash rings %d, water found=%s, jets %d" % [tub.inside.get(player.get_instance_id(), false), player.global_position.y, rings_on, tub.water != null, features.get_children().filter(func(c): return c is GPUParticles3D).size()])
	# the roof terrace's tub, moved into the corner and bigger (Pete, 26 Nov)
	var tub2: Dictionary = features._tubs[1]
	player.place(Vector3(tub2.c.x, 8.5, tub2.c.y), 0.0)
	await get_tree().create_timer(1.0).timeout
	_log("AUTOTEST terrace tub: at (%.1f, %.1f) radius %.2f, in it=%s at y %.2f, water found=%s" % [tub2.c.x, tub2.c.y, tub2.r, tub2.inside.get(player.get_instance_id(), false), player.global_position.y, tub2.water != null])
	await _snap("p6_10_terrace_tub_third.png")
	# walk into each tub and back out without jumping, from six sides (Pete, 27 Nov)
	for tb in [tub, tub2]:
		var sc: float = float(tb.r) / 1.5
		var ctr := Vector3(tb.c.x, 5.85, tb.c.y)
		var ins := 0
		var outs := 0
		var worst := ""
		if tb == tub2:   # the step round the outside and the seat inside, from the deck
			player.place(ctr + Vector3(-6.0, 0.05, -6.0), 0.0)
			var tc := Camera3D.new()
			add_child(tc)
			tc.global_position = ctr + Vector3(-0.8 * sc, 1.9, -3.6 * sc)
			tc.look_at(ctr + Vector3(0, 0.3, 0), Vector3.UP)
			tc.current = true
			await _wait(0.3)
			await _snap("p6_10c_terrace_tub_steps.png")
			player.cam.current = true
			tc.queue_free()
		for k in 6:
			var a := float(k) / 6.0 * TAU
			var dv := Vector3(sin(a), 0, cos(a))
			player.place(ctr + dv * (3.9 if tb == tub else 3.0 * sc), a + PI)
			await _wait(0.3)
			var got_in := await _walk_until(func(): return Vector2(player.global_position.x - ctr.x, player.global_position.z - ctr.z).length() < 0.4 and player.global_position.y < 6.3, 2.0)
			if got_in and k == 0 and tb == tub2:
				await _snap("p6_10b_terrace_tub_walked_in_third.png")
			player.yaw = a
			var got_out := await _walk_until(func(): return Vector2(player.global_position.x - ctr.x, player.global_position.z - ctr.z).length() > 2.7 * sc and player.global_position.y < 6.2, 2.0)
			ins += int(got_in)
			outs += int(got_out)
			if not (got_in and got_out):
				worst += " %d deg: in=%s out=%s at %v;" % [roundi(rad_to_deg(a)), got_in, got_out, player.global_position]
		_log("AUTOTEST tub walk-in (%.1f, %.1f): walked in %d/6, walked out %d/6, no jumping%s" % [ctr.x, ctr.z, ins, outs, worst])
	# the telescope spins when you walk up to it; the Hall of Fame and the star ceiling are there
	var scope: Node3D = features._scope
	if scope:
		player.place(scope.global_position + Vector3(4.0, 0.05, 0), -PI * 0.5)
		await _wait(0.4)
		var r0 := scope.rotation.y
		player.place(scope.global_position + Vector3(2.0, 0.05, 0), -PI * 0.5)
		await _wait(0.6)
		_log("AUTOTEST telescope: turned %.0f deg in 0.6 s after walking up" % rad_to_deg(absf(scope.rotation.y - r0)))
		player.place(scope.global_position + Vector3(6.0, 0.05, 2.0), -PI * 0.6)
		player.pitch = 0.5
		await _wait(0.8)
		await _snap("p6_11_observatory_third.png")
		player.pitch = 0.0
	else:
		_log("AUTOTEST telescope: not found")
	player.place(Vector3(30.0, 5.85, -4.0), -PI * 0.5)
	await _wait(0.8)
	await _snap("p6_12_hall_of_fame_third.png")
	# the ziplines (Pete, 26 Nov): jump on the pad at the top of the stairs, up through the skylight onto the roof
	var zl: Dictionary = ziplines.lines[0]
	player.place(zl.pad + Vector3(0, 0.05, 0), PI)
	await _wait(0.4)
	var had_pane: bool = zl.pane != null
	Input.action_press("jump")
	await _wait(0.15)
	Input.action_release("jump")
	var rode: bool = player.zip_ride
	await _wait(0.7)
	await _snap("p6_13_zipline_third.png")
	var t1 := Time.get_ticks_msec()
	while player.zip_ride and Time.get_ticks_msec() - t1 < 4000:
		await get_tree().physics_frame
	await _wait(0.8)
	var pane_gone: bool = zl.pane == null
	_log("AUTOTEST zipline: pane there=%s, grabbed=%s, ended at %v on floor=%s (roof 11.35), pane broken=%s" % [had_pane, rode, player.global_position, player.is_on_floor(), pane_gone])
	await _wait(5.0)
	_log("AUTOTEST zipline glass: back after 5 s=%s" % [ziplines._pane_near(zl.pane_at) != null])
	_log("AUTOTEST stairs kept clear: garage foot %s, kitchen foot %s, kitchen top %s" % [_clear_at(Vector3(38.2, 0.5, 9.9)), _clear_at(Vector3(-38.2, 0.5, -9.6)), _clear_at(Vector3(-39.2, 6.6, -18.5))])
	# smashable props: shoot one apart, then it grows back once its 40 s are up
	var kinds := {}
	var with_look := 0
	for pr in level.props:
		kinds[pr.kind] = int(kinds.get(pr.kind, 0)) + 1
		if pr.node:
			with_look += 1
	_log("AUTOTEST props: %d smashable %s, %d with their look found" % [level.props.size(), str(kinds), with_look])
	var target: Dictionary = {}
	for pr in level.props:
		if pr.kind == "crate" and pr.node and float(pr.hp0) <= 40.0:
			target = pr
			break
	if not target.is_empty():
		var tb: AABB = target.box
		var shots := 0
		while (target.body as CollisionObject3D).collision_layer != 0 and shots < 20:
			game.hit_world(target.body, tb.get_center(), Vector3.UP, Vector3.FORWARD, 12.0)
			shots += 1
		await get_tree().create_timer(0.5).timeout
		_log("AUTOTEST prop (%.0f hp): broke after %d hits of 12, look hidden=%s, solid=%s" % [target.hp0, shots, not (target.node as Node3D).visible, (target.body as CollisionObject3D).collision_layer != 0])
		target.back = 0.01
		player.place(Vector3(-14, 0.05, -33), 0.0)
		await get_tree().create_timer(0.6).timeout
		_log("AUTOTEST prop grew back: solid=%s visible=%s size %.2f" % [(target.body as CollisionObject3D).collision_layer != 0, (target.node as Node3D).visible, float(target.get("grow", 1.0))])
	# loose things (Pete, 27 Nov): run into one and it's shoved along or falls over; a bat hit knocks one too
	var lz: Dictionary = {}
	var from := Vector3.ZERO
	var space := get_world_3d().direct_space_state
	for l in level.loose:
		if float(l.h) < 0.8 or (l.body as RigidBody3D).freeze:
			continue
		var hp: Vector3 = (l.home as Transform3D).origin
		var fy: float = hp.y - float(l.h) * 0.5
		for dv in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var st: Vector3 = Vector3(hp.x, fy + 0.05, hp.z) + dv * 3.0
			var ok := not space.intersect_ray(PhysicsRayQueryParameters3D.create(st + Vector3.UP * 0.5, st + Vector3.DOWN * 0.3, 1)).is_empty()
			for hy in [0.5, 1.2, 1.7]:
				# (all the way to it, not counting itself: stopping 0.7 m short missed a wall it stands against, 1 Dec)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(st + Vector3.UP * hy, Vector3(hp.x, st.y + hy, hp.z), 1, [(l.body as RigidBody3D).get_rid()])).is_empty():
					ok = false
			var beyond := PhysicsRayQueryParameters3D.create(Vector3(hp.x, fy + 0.5, hp.z), Vector3(hp.x, fy + 0.5, hp.z) - dv * 1.8, 1, [(l.body as RigidBody3D).get_rid()])
			if not space.intersect_ray(beyond).is_empty():
				ok = false   # room for it to go
			if ok:
				lz = l
				from = st
				break
		if not lz.is_empty():
			break
	if lz.is_empty():
		_log("AUTOTEST loose: none with a clear run-up found (%d loose)" % level.loose.size())
	else:
		var rb: RigidBody3D = lz.body
		var home: Vector3 = (lz.home as Transform3D).origin
		var dd: Vector3 = home - from
		player.place(from, atan2(dd.x, dd.z))
		await _wait(0.3)
		await _hold("move_forward", 0.8)
		await _wait(0.8)
		var shoved: float = Vector2(rb.global_position.x - home.x, rb.global_position.z - home.z).length()
		var tilt: float = rad_to_deg(acos(clampf(rb.global_basis.y.normalized().dot(Vector3.UP), -1.0, 1.0)))
		_log("AUTOTEST loose: %d loose things; ran into one %.2f m tall (%.0f kg) at %v from %v: moved %.2f m, tilted %.0f deg" % [level.loose.size(), float(lz.h), rb.mass, home, from, shoved, tilt])
		var lc := Camera3D.new()   # looking at it from where you ran in
		add_child(lc)
		lc.global_position = home + (from - home).normalized() * 2.2 + Vector3.UP * 1.3
		lc.look_at(rb.global_position, Vector3.UP)
		lc.current = true
		await _wait(0.2)
		await _snap("p6_14_loose_knocked.png")
		player.cam.current = true
		lc.queue_free()
		game.reset_props()
		await _wait(0.2)
		_log("AUTOTEST loose: back home after reset=%s" % [rb.global_position.distance_to(home) < 0.05])
	player.invulnerable = false

# ---------------- phase 2 combat checks ----------------
## hold forward (never jump) until done() or the time runs out; true if done() came true
func _walk_until(done: Callable, secs: float) -> bool:
	Input.action_press("move_forward")
	var t := 0.0
	var ok := false
	while t < secs:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if done.call():
			ok = true
			break
	Input.action_release("move_forward")
	await _wait(0.2)
	return ok

## one trigger pull: hold fire until a shot goes off (or a second passes), then let go
func _pull_once() -> void:
	var a0: int = player.ammo
	Input.action_press("fire")
	for i in 60:
		await get_tree().physics_frame
		# (the crossbow and the launcher fire on letting go: hold until they're up)
		if player.ammo < a0 or (Weapons.on_release(player.current_weapon()) and player.ads_k >= 1.0):
			break
	Input.action_release("fire")
	for i in 3:
		await get_tree().physics_frame
		if player.ammo < a0:
			break

func _face(f: Node, target: Vector3) -> void:
	var d: Vector3 = target - f.eye_pos()
	f.yaw = atan2(d.x, d.z)
	f.pitch = atan2(d.y, Vector2(d.x, d.z).length())

## the guns (1v1's models, 1 Dec): each one in first person at the hip and aimed, in your character's hands from the side
## (carried and aimed), and floating as a pickup, on the front lawn. Writes shots/gun_<id>_<n>_<view>.png ("guns": true;
## "gun_ids" picks some; "gun_skins" adds first-person shots in those skins; "gun_at" [x, y, z] and "gun_yaw" stand you
## somewhere else, for the Valley). gun_<id>_6_aimed_shoulder.png is aimed in third person, through your own camera.
func _gun_shots(cfg: Dictionary) -> void:
	var p := player
	p.invulnerable = true
	var at := Vector3(-14, 0.05, -33)
	if cfg.has("gun_at"):
		at = Vector3(cfg.gun_at[0], cfg.gun_at[1], cfg.gun_at[2])
	var gyaw: float = float(cfg.get("gun_yaw", 0.0))
	var ids: Array = cfg.get("gun_ids", Weapons.CO_GUNS)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	for id in ids:
		p.place(at, gyaw)
		p.pitch = -0.02
		Settings.camera_mode = "first"
		p.apply_camera_mode()
		p.give_gun(id)
		await _wait(0.8)
		await _snap("gun_%s_1_hip.png" % id)
		Input.action_press("aim")
		await _wait(0.5)
		await _snap("gun_%s_2_aimed.png" % id)
		_log("AUTOTEST gun %s aimed: view %.0f deg (hip %.0f, the gun's zoom %.0f)" % [id, p.cam.fov, Settings.fov, float(Weapons.stat(id).get("zoom", 0.0))])
		Input.action_release("aim")
		for sk in cfg.get("gun_skins", []):
			p.give_gun(id, Weapons.AMMO, sk)
			await _wait(0.5)
			await _snap("gun_%s_1_hip_%s.png" % [id, sk])
		p.give_gun(id)
		Settings.camera_mode = "third"
		p.apply_camera_mode()
		await _wait(0.6)
		var fw: Vector3 = p.forward()
		var rt: Vector3 = p.right()
		cam.global_position = at + rt * 1.5 + fw * 1.0 + Vector3.UP * 1.45
		cam.look_at(at + fw * 0.3 + Vector3.UP * 1.15)
		cam.current = true
		await _wait(0.4)
		await _snap("gun_%s_3_carried.png" % id)
		Input.action_press("aim")
		await _wait(0.6)
		await _snap("gun_%s_4_aimed_third.png" % id)
		p.cam.current = true
		await _wait(0.2)
		await _snap("gun_%s_6_aimed_shoulder.png" % id)
		cam.current = true
		Input.action_release("aim")
		if not game.pickups.is_empty():
			var pk: Node = game.pickups[0]
			pk.skin = "classic"
			pk.show_at(at + fw * 3.0, id)
			cam.global_position = at + fw * 1.6 + rt * 0.9 + Vector3.UP * 1.35
			cam.look_at(at + fw * 3.0 + Vector3.UP * 0.8)
			await _wait(0.9)
			await _snap("gun_%s_5_pickup.png" % id)
			game.place_pickup(pk)
		p.cam.current = true
	cam.queue_free()
	Settings.camera_mode = "third"
	p.apply_camera_mode()
	_log("AUTOTEST gun shots: %d guns" % ids.size())

## the start screen's stills of this map ("map_stills": true, with "map" for the Valley; ui/menu_backdrop.gd preview):
## the backdrop's shots listed in "still_shots" (all of them if not given), half way through, with nobody in them and
## no menu over them, written to ui/map_preview/<map>_<n>.jpg; then it quits
func _map_stills(cfg: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		_log("AUTOTEST map stills: needs a screen")
		get_tree().quit()
		return
	menu.visible = false
	hud.visible = false
	backdrop.fighters = game.fighters
	backdrop.start()
	backdrop.running = false   # (held on each shot, not moving on)
	backdrop._black.visible = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MenuBackdrop.PREVIEW_DIR))
	var which: Array = cfg.get("still_shots", range(backdrop.shots.size()))
	var n := 0
	for i in which:
		backdrop.jump(int(i), 0.5)
		await _wait(1.5)   # (the lighting and anti-aliasing settle)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		n += 1
		var path := "%s%s_%d.jpg" % [MenuBackdrop.PREVIEW_DIR, String(level.map), n]
		img.save_jpg(ProjectSettings.globalize_path(path), 0.88)
		_log("AUTOTEST map still %s (shot %d, %dx%d)" % [path, int(i), img.get_width(), img.get_height()])
	get_tree().quit()

func _snap(file: String) -> void:
	if DisplayServer.get_name() == "headless":   # no pictures without a screen (the checks still run)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://shots/" + file))
	_log("AUTOTEST shot " + file)

## AAA phase 1: film the player's rigged character doing everything, from the side, the front and over the shoulder.
## Writes shots/char_<action>_<view>_<n>.png ("character": true in autotest.json; "character_actions" picks some;
## "character_bat_step" is the time between frames of a bat swing, 0.07 s unless set).
func _character_preview(cfg: Dictionary) -> void:
	if not player.model:
		_log("AUTOTEST character: the player has no rigged model")
		return
	var p := player
	p.invulnerable = true
	p.autopilot = true
	Settings.camera_mode = "third"
	p.apply_camera_mode()
	for key in cfg.get("env", {}):   # lighting experiments for the preview only
		_env.set(key, cfg.env[key])
	var pc := Camera3D.new()
	pc.fov = 40.0
	add_child(pc)
	var start := Vector3(-34, 0.05, -33)   # the front lawn between the hedges and the house: every action moves east along it
	var acts: Array = cfg.get("character_actions", ["idle", "run", "strafe_right", "strafe_left", "run_back", "diagonal",
			"walk", "crouch_walk", "jump", "punch", "bat", "smg_run", "smg_aim", "pistol", "hit", "downed", "death", "victory", "ladder"])
	var nframes: int = int(cfg.get("character_frames", 10))
	var cids: Array = cfg.get("character_ids", [p.character])
	for cid in cids:
		if String(cid) != p.character:
			p.switch_character(String(cid))
		await _preview_one(p, pc, start, acts, nframes, float(cfg.get("character_bat_step", 0.07)))
	p.in_move = Vector2.ZERO
	p.autopilot = false
	p.invulnerable = false
	p.cam.current = true
	pc.queue_free()
	p.respawn_at(start, 0.0)

## one character doing each action, filmed (shots/char_<id>_<action>_<view>_<n>.png)
func _preview_one(p: Node, pc: Camera3D, start: Vector3, acts: Array, nframes: int, step_bat := 0.07) -> void:
	for act in acts:
		p.respawn_at(start, PI * 0.5)
		p.shield_t = 0.0
		p.in_move = Vector2.ZERO
		p.in_fire = false
		p.in_aim = false
		p.in_jump = false
		p._set_crouch(false)
		p.gun_id = ""
		p.has_bat = act != "punch"   # the punches are kept for later; everyone carries a bat now
		p.slot = "melee"
		p._refresh_weapon_models()
		await _wait(0.4)
		var mv := Vector2.ZERO
		match act:
			"run": mv = Vector2(0, 1)
			"walk": mv = Vector2(0, 0.25)
			"strafe_right": mv = Vector2(1, 0)
			"strafe_left": mv = Vector2(-1, 0)
			"run_back": mv = Vector2(0, -1)
			"diagonal": mv = Vector2(-0.7, 0.7)
			"crouch_walk":
				p._set_crouch(true)
				mv = Vector2(0, 1)
			"jump": mv = Vector2(0, 1)
			"bat":
				p.give_bat()
				p.select_slot("melee")
			"smg_run":
				p.give_gun("mp5")
				mv = Vector2(0, 1)
			"smg_aim":
				p.give_gun("mp5")
				p.in_aim = true
				mv = Vector2(0.6, 0)
			"pistol":
				p.give_gun("pistol")
				mv = Vector2(0, 0.5)
			"ladder":   # the front ladder by the porch (on the lawn side of the front wall): face it and climb
				p.respawn_at(Vector3(-24, 0.05, -28.6), 0.0)
				await _wait(0.3)
				mv = Vector2(0, 1)
			"downed":
				p.invulnerable = false
				p._go_down(null)
				p.invulnerable = true
				mv = Vector2(0, 1)
			"bat_walk", "bat_jog":   # carrying the bat (30 Nov): walking, running
				mv = Vector2(0, 0.3 if act == "bat_walk" else 1.0)
			"bat_run":   # swinging on the run (30 Nov)
				p.give_bat()
				p.select_slot("melee")
				mv = Vector2(0, 1)
			"bat_strafe":   # fighting with the bat, side-stepping at full speed (the rifle legs, 27 Nov)
				p.give_bat()
				mv = Vector2(1, 0)
			"bat_back":
				p.give_bat()
				mv = Vector2(0, -1)
			"stairs", "stairs_stand", "stairs_across":   # up the grand staircase: feet on the steps (27 Nov); or stopping on them
				p.respawn_at(Vector3(0, 0.05, -3.5), 0.0)
				await _wait(0.3)
				mv = Vector2(0, 0.35)
			"death_run":   # killed at a sprint: the body carries on as it falls
				mv = Vector2(0, 1)
			"turn":   # standing and turning: small steps round (27 Nov)
				pass
			"blink":   # face on, close: the lids (27 Nov)
				p.yaw = -PI * 0.5
		p.shield_t = 0.0   # no spawn bubble over the shots (the ladder and the stairs respawn above)
		if mv.length() > 0.01 and act not in ["ladder", "stairs", "stairs_stand", "stairs_across"]:   # face so that the movement goes east, whichever way it is relative to the body
			p.yaw = PI * 0.5 + atan2(mv.x, mv.y)
		p.in_move = mv
		if act in ["strafe_left", "strafe_right", "run_back", "bat_strafe", "bat_back"]:   # squared up to fight (just swung): the strafe set
			p.model._combat = 99.0
		await _wait(1.6 if act in ["stairs", "stairs_stand", "stairs_across"] else (0.7 if act != "jump" else 0.5))
		if act in ["stairs_stand", "stairs_across"]:   # stop part way up and stand there
			p.in_move = Vector2.ZERO
			await _wait(0.8)
		if act == "stairs_across":   # then turn side on to the stairs: one foot on each of two steps
			p.yaw += PI * 0.5
			await _wait(1.2)
		if act == "jump":
			p.in_jump = true
		if act in ["death", "death_run", "death_side"]:
			p._last_dmg = 60
			p._die(null)
			if act == "death_side":   # shot from her right: thrown to her left
				p.model.set_push(-p.right(), 7.4, p.velocity)
		if act == "victory":   # the win: a celebration into a dance
			p.model.emote("cel_victory", "dance_raise_roof")
		var shots := nframes
		var step := 0.07 if act not in ["bat", "bat_run"] else step_bat   # a swing can be filmed with more frames in it
		var every := maxi(3, ceili(0.62 / (step + 0.017)))                  # one swing at a time
		for i in shots:
			if act in ["punch", "bat", "bat_run"]:
				p.in_fire = i % every == 0
			if act == "hit" and i % 3 == 0:
				p.model.hurt()
			if act == "turn":
				p.yaw += 0.35
			if act == "blink" and i == 1:
				p.model._blink_t = 0.0   # starts now: shut in the next frame (this one is already drawn)
			if act == "jump" and i == 1:
				p.in_jump = false
			for view in (["side", "front", "tp"] if i % 3 == 0 else ["side"]):
				var c: Vector3 = p.global_position + Vector3.UP * 1.1
				if act.begins_with("death") and p.model.rag != null and p.model.rag.on and p.model.rag.bodies.has("Hips"):   # follow the body down
					var hb: Vector3 = (p.model.rag.bodies["Hips"] as Node3D).global_position
					c = Vector3(hb.x, maxf(hb.y + 0.3, p.global_position.y + 0.5), hb.z)
				var eyes: Array = p.model.eye_points() if act == "blink" else []
				if act == "blink" and not eyes.is_empty():   # square on to the face, between the eyes
					var mid: Vector3 = ((eyes[0] as Vector3) + (eyes[eyes.size() - 1] as Vector3)) * 0.5
					var hb: Vector3 = p.model.bone_world("Head")
					var fwd: Vector3 = Vector3(mid.x - hb.x, 0.0, mid.z - hb.z).normalized()
					pc.global_position = mid + fwd * 1.5
					pc.look_at(mid, Vector3.UP)
					pc.current = true
				elif act == "stairs_across" and view != "tp":   # face on, at step height: a foot on each step
					var fw: Vector3 = p.forward()
					pc.global_position = c + fw * 3.4 + Vector3.DOWN * 0.45 + (Vector3.UP * 0.6 if view == "front" else Vector3.ZERO)
					pc.look_at(c + Vector3.DOWN * 0.75, Vector3.UP)
					pc.current = true
				elif act in ["stairs", "stairs_stand"] and view != "tp":
					pc.global_position = c + Vector3(4.6, -0.2, -0.6)   # side on, at step height: the feet on the treads
					pc.look_at(c + Vector3.DOWN * 0.5, Vector3.UP)
					pc.current = true
				elif act == "ladder" and view != "tp":   # side on from the east, and from behind over the lawn
					pc.global_position = c + (Vector3(4.4, 0.2, -0.9) if view == "side" else Vector3(2.2, 0.6, -3.8))
					pc.look_at(c, Vector3.UP)
					pc.current = true
				elif view == "side":   # from the house side, square on to the run east (the hedge behind her)
					pc.global_position = c + Vector3(0, 0.3, 4.6)
					pc.look_at(c, Vector3.UP)
					pc.current = true
				elif view == "front":   # ahead of the run, a little towards the house
					pc.global_position = c + Vector3(4.2, 0.45, 1.6)
					pc.look_at(c + Vector3.UP * 0.25, Vector3.UP)
					pc.current = true
				else:
					p.cam.current = true
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/char_%s_%s_%s_%d.png" % [p.character, act, view, i]))
				else:
					await get_tree().process_frame
			await _wait(0.3 if act.begins_with("death") else step)   # the limp fall takes a second or so
		_log("AUTOTEST character %s %s: state %s, speed %.1f, body turn %.0f deg, at %v, wall %s" % [p.character, act, p.model._state, Vector2(p.velocity.x, p.velocity.z).length(), rad_to_deg(wrapf(p.model.body_yaw - p.yaw, -PI, PI)), p.global_position, p.is_on_wall()])

## nothing solid here (a small sphere test)
func _clear_at(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.25
	q.shape = sp
	q.transform = Transform3D(Basis(), p)
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

## (8 Dec, maps that feel alive) the wind and the wildlife on this map (level/wind.gd, level/wildlife.gd); with
## "life": true, a walk up to a bird on a roof (the Valley), which should fly off
func _life_check(cfg: Dictionary) -> void:
	var wl: Node3D = level.wildlife if level else null
	if wl == null:
		_log("AUTOTEST life: none built")
		return
	var line := "flock birds %d, roof birds %d, butterflies %d, dragonflies %d, fish jumps so far %d" % [wl.flock_birds, wl.crows.size(), wl.flies.size(), wl.darts.size(), wl.fish_jumps]
	if level.valley_map:
		var vf: Node3D = level.valley_map.features
		line += "; trees swaying %d of %d, grass and flower materials %d" % [vf.trees_swaying, vf.trees.size(), vf.grass_mats.size()]
		if not vf.grass_mats.is_empty():   # the grass parts round you: you're one of the walkers it bends away from
			var ws: PackedVector4Array = (vf.grass_mats[0] as ShaderMaterial).get_shader_parameter("walkers")
			var me := player.global_position
			var found := false
			for w in ws:
				found = found or (w.w > 0.0 and Vector3(w.x, w.y, w.z).distance_to(me) < 0.5)
			line += ", the grass knows where you are: %s" % ("PASS" if found else "FAIL")
	if not wl.crows.is_empty():
		line += "; roof birds at %s" % str(wl.crows.map(func(c): return Vector3i((c.perch as Vector3).round())))
		line += " (ridges from the look %d, from the colliders %d)" % [int(wl.perch_from.look), int(wl.perch_from.ray)]
	if not wl.flies.is_empty():
		var homes := {}
		for b in wl.flies:
			homes[Vector3i((b.home as Vector3).round())] = true
		line += "; butterflies round %s; dragonflies round %s" % [str(homes.keys()), str(wl.darts.map(func(d): return Vector3i((d.home as Vector3).round())))]
	var am: Node3D = level.ambient   # (the rest of the review) clouds, leaves, dust
	if am:
		line += "; cloud shadows %d, falling on %d meshes; leafy trees %d (the first at %s)" % [am._clouds.size(), am.cloud_meshes, am.leaf_trees.size(),
				str(am.leaf_trees.slice(0, 6).map(func(t): return Vector3i((t.base as Vector3).round())))]
	var ml: Node3D = level.life
	if ml:
		line += "; fans %d (%d pieces turning), sounds %s" % [ml.fans.size(), ml.fan_parts, str(ml.sounds)]
	if level.valley_map:
		var rb: Node3D = level.valley_map.bridges
		line += "; rope bridges: ropes %d drawn again, %d triangles of the old ones taken out, the planks %.3f m off 1v1's curve at most" % [rb.ropes, rb.rope_faces, rb.rope_fit]
	if cfg.get("life", false) and not wl.crows.is_empty():
		var c: Dictionary = wl.crows[0]
		var was := String(c.st)
		player.global_position = (c.perch as Vector3) + Vector3(0, 0.6, 2.0)
		player.velocity = Vector3.ZERO
		await _wait(0.6)
		line += "; walked up to a roof bird: it was %s, now %s (%s)" % [was, String(c.st), "PASS" if String(c.st) != "sit" else "FAIL"]
		await _wait(0.8)
		line += ", wings heard %d" % int(Sfx.played.get("wings", 0))
	# what it costs: the script's time a frame, and the draw calls with the animals shown and hidden
	var t0 := Time.get_ticks_usec()
	for i in 120:
		wl._process(1.0 / 60.0)
		wl.tick(1.0 / 60.0, game.fighters)
	line += "; cost %.3f ms a frame" % (float(Time.get_ticks_usec() - t0) / 120.0 / 1000.0)
	t0 = Time.get_ticks_usec()
	for i in 120:
		if am:
			am._process(1.0 / 60.0)
		if ml:
			ml._process(1.0 / 60.0)
	line += " (clouds, leaves, dust%s %.3f ms more)" % [", the house's fans and fire" if ml else "", float(Time.get_ticks_usec() - t0) / 120.0 / 1000.0]
	var calls := []
	for shown in [true, false]:
		for n in [wl, am, ml]:
			if n:
				(n as Node3D).visible = shown
		for i in 3:
			await get_tree().process_frame
		calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	for n in [wl, am, ml]:
		if n:
			(n as Node3D).visible = true
	line += ", draw calls %d with them, %d without" % [calls[0], calls[1]]
	if am:
		await _wait(2.0)
		line += "; leaves dropped %d, %d falling or lying now" % [am.leaves_dropped, am.leaves.size()]
	if ml and ml.vacuum:
		line += "; the robot vacuum travelled %.1f m, bumped %d times, turned at %d edges, now at %s" % [ml.vacuum.travelled, ml.vacuum.bumps, ml.vacuum.cliffs,
				str(Vector3i((ml.vacuum.global_position as Vector3).round()))]
	if am:
		line += "; clouds now at %s" % str(am._clouds.map(func(c): return Vector2i((c.p as Vector2).round())))
	_log("AUTOTEST life: " + line)

## (8 Dec, footsteps by surface) what a step would sound like at known spots on this map, the Mansion's floor map by
## kind, and the steps everyone took on each kind this run
func _surface_report() -> void:
	const Surfaces := preload("res://audio/surfaces.gd")
	var spots: Array = [["front lawn", Vector3(-24, 0, -33)], ["front path", Vector3(0, 0, -40)], ["kitchen", Vector3(-32, 0, -18)], ["library", Vector3(16, 0, -18)],
			["grand hall", Vector3(-6, 0, -6)], ["pool deck", Vector3(10, 0, -7)], ["cinema", Vector3(-10, 0, -7)],
			["cinema 2", Vector3(-22, 0, 7)], ["master's rug", Vector3(-26.0, 5.8, -15.5)], ["master by the wall", Vector3(-38, 5.8, -25)],
			["gym", Vector3(32, 0, 0)], ["garage", Vector3(32, 0, 18)], ["roof", Vector3(10, 11.4, -7)]]
	if level.valley_map:
		spots = [["meadow", Vector3(0, 0, 0)], ["barn", Vector3(-48 * 1.3, 0, 8 * 1.3)], ["hut 1", Vector3(18 * 1.3, 0, -40 * 1.3)],
				["mill", Vector3(-40 * 1.3, 0, -38 * 1.3)], ["the Fort's roof", Vector3(11.0, 7.0, 12.0)]]   # (valley_fort.gd: its roof spans x 0.8-14.2, z 3.4-14.6 at y 6.4)
	var found := []
	var space := get_world_3d().direct_space_state
	for s in spots:
		var p: Vector3 = s[1]
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * (2.0 if not level.valley_map or p.y > 0.0 else 60.0), p + Vector3.DOWN * 40.0)
		q.exclude = [player.get_rid()]
		var r := space.intersect_ray(q)
		if level.valley_map and s[0] in ["barn", "hut 1", "mill"] and not r.is_empty():   # (inside: down from under the roof)
			var fy: float = level.valley_map.floor_at(p.x, p.z, level.valley_map.height(p.x, p.z) + 1.0)
			q = PhysicsRayQueryParameters3D.create(Vector3(p.x, fy + 1.0, p.z), Vector3(p.x, fy - 1.0, p.z))
			r = space.intersect_ray(q)
		if r.is_empty():
			found.append("%s: nothing under it" % s[0])
			continue
		found.append("%s %s" % [s[0], Surfaces.at(level, r.position, r.collider)])
	var by_kind := {}
	for f in level.step_floors:
		by_kind[f.kind] = int(by_kind.get(f.kind, 0)) + 1
	var steps := {}
	for f in game.fighters:
		for k in f.steps_by_kind:
			steps[k] = int(steps.get(k, 0)) + int(f.steps_by_kind[k])
	_log("AUTOTEST footsteps by surface: %s; the Mansion's floor pieces by kind %s; steps taken %s" % [", ".join(found), str(by_kind), str(steps)])

## (8 Dec) after the out-of-ammo shake: the weapon corner back where it was and the pill white again
func _ammo_box_home() -> bool:
	await _wait(Hud.AMMO_SHAKE + 0.1)
	return absf(hud._wpn_box.position.x - hud._ammo_shake_home) < 0.01 and hud._wpn_pill.self_modulate == Color.WHITE

## (the loading screen's first panel) a star moved to `ahead` m in front of you and `right` m to the right, on the floor
func _star_ahead(ahead: float, right: float) -> void:
	var s: Node3D = null
	for st in game.stars:
		if st.active:
			s = st
			break
	if s == null:
		return
	var p: Vector3 = player.global_position + player.forward() * ahead - player.right() * right
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 3.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		p = hit.position
	s.move_to(p)
	# held still, turned square on to you (it spins, and edge on it's a sliver)
	s.set_process(false)
	var to_you: Vector3 = player.global_position - p
	(s.get_child(0) as Node3D).rotation.y = atan2(to_you.x, to_you.z)
	_log("AUTOTEST star ahead: moved a star to %s" % p)

## hold attack on `target` (re-aiming every tick) until `done` returns true or `secs` pass
func _attack_until(target: Node, done: Callable, secs: float, snap_at_hit := -1, snap_file := "") -> void:
	var hits := [0]
	var cb := func(_t, _a, _h, _f): hits[0] += 1
	player.dealt_hit.connect(cb)
	Input.action_press("fire")
	var t0 := Time.get_ticks_msec()
	var snapped := false
	while Time.get_ticks_msec() - t0 < secs * 1000.0 and not done.call():
		_face(player, target.global_position + Vector3.UP * (0.4 if target.downed else 1.3))
		await get_tree().physics_frame
		if not snapped and snap_at_hit >= 0 and hits[0] >= snap_at_hit:
			snapped = true
			var s0 := Time.get_ticks_msec()
			await _snap(snap_file)
			t0 += Time.get_ticks_msec() - s0   # saving a picture stalls the game: don't count that time
	Input.action_release("fire")
	player.dealt_hit.disconnect(cb)

## the HDR (Pete, 11 Dec: "Add a sniper from the 1v1 roster"; "There should be no hip shot only hold and release to
## shoot for snipers"): a quick tap fires nothing (it isn't up to the eye yet); held, it scopes in and fires nothing
## till it's let go, then one shot; scoped the view is 4x and the scope is drawn; through it a body shot takes 90 and a
## second downs, one to the head downs; a pickup's 10 rounds
func _sniper_checks() -> void:
	var d: Node = dummies[0]
	Settings.camera_mode = "first"
	player.apply_camera_mode()
	player.place(d.global_position + Vector3(10, 0, 0), -PI * 0.5)
	player.give_gun("sniper", Weapons.full("sniper"))
	var full: int = player.ammo
	await _wait(0.6)
	# aimed away from everyone (up at the sky): a quick tap, then fire held down for 1.6 s and let go
	player.pitch = 1.2
	Input.action_press("fire")
	for i in 3:
		await get_tree().physics_frame
	Input.action_release("fire")
	await _wait(0.2)
	var tap_n: int = full - player.ammo
	Input.action_press("fire")
	await _wait(1.6)
	var held_n: int = full - player.ammo - tap_n
	var held_k: float = player.ads_k
	Input.action_release("fire")
	await _wait(0.2)
	var let_n: int = full - player.ammo - tap_n - held_n
	await _wait(1.4)
	# at a fresh dummy 10 m away: held (it scopes in) on the spot a moment, the last shot's climb still coming back
	# down, then let go
	var dealt: Array = []
	var cb := func(_t, amt, head, _f): dealt.append([amt, head])
	player.dealt_hit.connect(cb)
	var shoot := func(at: Vector3) -> void:
		Input.action_press("fire")
		for i in 50:
			_face(player, at)
			await get_tree().physics_frame
		Input.action_release("fire")
		await get_tree().physics_frame
		await _wait(1.4)   # (its bolt: 1.3 s)
	d.respawn_at(d.global_position, d.yaw)
	d.shield_t = 0.0
	await _wait(0.3)
	var body: Vector3 = d.global_position + Vector3.UP * 1.3
	Input.action_press("fire")
	for i in 50:
		_face(player, body)
		await get_tree().physics_frame
	var scoped: bool = player.scoped()
	var fov: float = player.cam.fov
	await _snap("p2_03b_sniper_scoped_first.png")
	_face(player, body)
	Input.action_release("fire")
	await get_tree().physics_frame
	await _wait(1.4)
	var hp1: float = d.hp
	await shoot.call(d.global_position + Vector3.UP * 1.3)
	var down2: bool = d.downed
	d.respawn_at(d.global_position, d.yaw)
	d.shield_t = 0.0
	await _wait(0.3)
	dealt.clear()
	var eye_h: float = d.eye_pos().y - d.global_position.y
	await shoot.call(d.global_position + Vector3.UP * 1.95)   # (where the bots aim for a head)
	var head_hit: Array = dealt[0] if not dealt.is_empty() else [0, false]
	var head_down: bool = d.downed
	# (16 Dec) a crouched dummy, shot where the bots aim for a crouched head: a head shot too (a crouch had no head)
	d.respawn_at(d.global_position, d.yaw)
	d.shield_t = 0.0
	d._set_crouch(true)
	await _wait(0.3)
	dealt.clear()
	await shoot.call(d.global_position + Vector3.UP * 1.95 * d.CROUCH_HEIGHT / d.HEIGHT)
	var crouch_hit: Array = dealt[0] if not dealt.is_empty() else [0, false]
	d._set_crouch(false)
	player.dealt_hit.disconnect(cb)
	_log("AUTOTEST sniper: a quick tap fired %d (want 0: no hip shots); held 1.6 s fired %d, up to the eye %.2f, let go fired %d (want 0, 1.00, 1); held on a dummy: scoped=%s, view %.0f deg (want true, about 28: 4x of %.0f); a body shot left hp %d (want 10), the second downed=%s; a head shot dealt %d head=%s downed=%s (want 180, true, true; its eye %.2f m up); crouched, a head shot dealt %d head=%s (want 180, true); a pickup holds %d %s (want 10 rounds)" % [tap_n, held_n, held_k, let_n, scoped, fov, Settings.fov, roundi(hp1), down2, int(head_hit[0]), head_hit[1], head_down, eye_h, int(crouch_hit[0]), crouch_hit[1], Weapons.full("sniper"), Weapons.unit("sniper")])
	d.respawn_at(d.global_position, d.yaw)

## glancing heads (Pete, 6 Dec): a dummy looks round at you when you come up beside it, and its chest stays put
func _glance_check() -> void:
	var dum: Node = dummies[0]
	if dum.model == null:
		return
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	var by: float = dum.model.body_yaw
	var fw := Vector3(sin(by), 0, cos(by))
	var lt := Vector3(fw.z, 0, -fw.x)   # her left (+ yaw turns to it)
	var cam := Camera3D.new()
	add_child(cam)
	# on her left you point a gun at her (a threat: she looks straight round), on her right you just stand there
	for side in [1.0, -1.0]:
		if side > 0:
			player.give_gun("mp5")
		else:
			player.select_slot("melee")
		player.place(dum.global_position + (fw * 1.6 + lt * 2.6 * side), by + PI)
		_face(player, dum.global_position + Vector3.UP * 1.4)
		await _wait(3.2)
		var g = dum.model.glance
		var who: Node = g.target if g.target else player
		var to: Vector3 = who.global_position - dum.global_position
		var want := rad_to_deg(wrapf(atan2(to.x, to.z) - by, -PI, PI))
		# (the head bone itself can't be read here: the pose read back is the clip's, before the modifiers run)
		_log("AUTOTEST glance (you on her %s%s): looking at %s, %.0f deg round from her body; head and neck turned %.0f deg on a chest turned %.0f deg" % ["left" if side > 0 else "right", ", gun on her" if side > 0 else "", g.target.display_name if g.target else "nobody", want, rad_to_deg(float(g.yaw)), rad_to_deg(float(dum.model.twist.yaw))])
		cam.global_position = dum.global_position + fw * 2.3 + lt * 1.1 * side + Vector3.UP * 1.55
		cam.look_at(dum.global_position + Vector3.UP * 1.45)
		cam.current = true
		await _wait(0.2)
		await _snap("glance_%s.png" % ("left" if side > 0 else "right"))
		player.cam.current = true
	# and back to ahead after a while (a look is held a second or two, not a stare)
	var away := 0.0
	for i in 40:
		await _wait(0.1)
		if dum.model.glance.target == null:
			away += 0.1
	_log("AUTOTEST glance: looked away %.1f s of the next 4 s" % away)
	cam.queue_free()

## the hit pause, your elimination's sound and the shake (15 Dec, feel/feel.gd): a dummy put down and then finished
## by you, and a blast 6 m away, with the setting on and off
func _feel_checks() -> void:
	var live := dummies.filter(func(d): return is_instance_valid(d) and d.alive and not d.downed and d.shield_t <= 0.0)
	if live.is_empty():
		_log("AUTOTEST feel: no dummy standing to try it on")
		return
	var heard: Array = []
	var was_listener := Sfx.listener
	Sfx.listener = func(nm: String, _at: Vector3, _r: float): heard.append(nm)
	var d: Node = live[0]
	var was_shake: bool = Settings.shake
	Settings.shake = true
	feel.stops_on = true
	d.take_damage(500.0, player)
	var held := Engine.time_scale
	await get_tree().create_timer(0.4, true, false, true).timeout   # (real time)
	var back := Engine.time_scale
	d.take_damage(500.0, player)
	var held2 := Engine.time_scale
	await get_tree().create_timer(0.4, true, false, true).timeout
	var stops1: int = feel.stops
	player.trauma = 0.0
	game.gadgets.explode(null, player.global_position + Vector3(6, 0.9, 0), 0.0, 3.4)
	var near: float = player.trauma
	player.trauma = 0.0
	game.gadgets.explode(null, player.global_position + Vector3(20, 0.9, 0), 0.0, 3.4)
	var far: float = player.trauma
	Settings.shake = false
	live = dummies.filter(func(o): return is_instance_valid(o) and o.alive and not o.downed and o.shield_t <= 0.0)
	if not live.is_empty():
		live[0].take_damage(500.0, player)
	game.gadgets.explode(null, player.global_position + Vector3(6, 0.9, 0), 0.0, 3.4)
	var off_ok: bool = is_equal_approx(Engine.time_scale, 1.0) and player.trauma == 0.0 and feel.stops == stops1
	Settings.shake = was_shake
	# low health: the look and the cue at 10 health, gone again at full; and the win's slow motion
	var kill_heard := heard.has("kill_confirm")
	heard.clear()
	var hp_was: float = player.hp
	player.hp = 10.0
	player.last_hurt = player._now()   # (no regen for 2 s)
	await _wait(0.5)
	var low_on: float = feel.low
	var low_seen: bool = feel._veil.visible
	var low_muffle: float = Sfx._muffle_k
	var low_cue := heard.has("low_health")
	player.hp = maxf(hp_was, 100.0)
	await _wait(1.2)
	var low_off: bool = feel.low == 0.0 and not feel._veil.visible and Sfx._muffle_k == 0.0
	feel._on_won(null)
	var slow := Engine.time_scale
	await get_tree().create_timer(1.8, true, false, true).timeout
	var slow_back := Engine.time_scale
	feel.stops_on = false
	Sfx.listener = was_listener
	await _wait(0.3)
	_log("AUTOTEST low health: at 10 health the look is %.2f (shown %s), the sound dulled %.2f, the cue played=%s; back at full it's all gone=%s (want about 0.67, true, about 0.23, true, true); the win runs at %.2f speed, back to %.2f after 1.8 s (want 0.30, 1.00)" % [low_on, low_seen, low_muffle, low_cue, low_off, slow, slow_back])
	_log("AUTOTEST feel: downing a dummy holds the game at %.2f speed, back to %.2f after 0.4 s; finishing it holds at %.2f and plays your sound=%s; %d pauses (want 0.05, 1.00, 0.05, true, 2); a blast 6 m off shakes %.2f, 20 m off %.2f (want about 0.7, 0); with the setting off nothing=%s" % [held, back, held2, kill_heard, stops1, near, far, off_ok])

func _combat_checks() -> void:
	player.force_input = true
	var hits := [0, 0]
	var count := func(_t, _a, head, _f): hits[0] += 1; hits[1] += 1 if head else 0
	player.dealt_hit.connect(count)
	_log("AUTOTEST spots inside=%d lawn=%d roof=%d pickups=%d" % [game.cand_in.size(), game.cand_out.size(), game.cand_roof.size(), game.pickups.size()])
	# collectables spread out (Pete, 26 Nov): the closest two of all the active pickups and stars on one floor
	var things: Array[Vector3] = []
	for p in game.pickups:
		if p.active:
			things.append(p.global_position)
	for st in game.stars:
		if st.active:
			things.append(st.global_position)
	var closest := 1e9
	var where := {"inside": 0, "roof": 0, "lawn": 0}
	for i in things.size():
		var q: Vector3 = things[i]
		where["roof" if q.y > 10.0 else ("inside" if absf(q.x) < 40.0 and absf(q.z) < 27.0 else "lawn")] += 1
		for j in range(i + 1, things.size()):
			var o: Vector3 = things[j]
			if absf(o.y - q.y) < 3.0:
				closest = minf(closest, Vector2(o.x - q.x, o.z - q.z).length())
	_log("AUTOTEST collectables: %d out, closest pair on a floor %.1f m, %s" % [things.size(), closest, where])
	for pk in game.pickups:
		_log("AUTOTEST pickup %s %s at %v" % [pk.kind, pk.id, pk.global_position])
	for d in dummies:
		_log("AUTOTEST dummy %s at %v floor=%s" % [d.display_name, d.global_position, d.is_on_floor()])
	await _glance_check()
	# the bat: two hits put someone down
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	var dum: Node = dummies[0]
	player.place(dum.global_position + Vector3(0, 0, -2.2), 0.0)
	await _wait(0.5)
	hits[0] = 0
	dum.shield_t = 0.0   # (just spawned: its spawn shield would soak the first hits)
	var flashed: int = dum.model.flashes if dum.model else -1
	await _attack_until(dum, func(): return dum.downed, 3.0, 1, "p2_01_punch_third.png")
	_log("AUTOTEST bat: down after %d hits (downed=%s dhp=%d)" % [hits[0], dum.downed, dum.dhp])
	if dum.model:   # (18 Dec, G3) each hit flashes the body, and the flash is gone again
		await _wait(0.3)
		var em: Color = dum.model._mats[0].emission if not dum.model._mats.is_empty() else Color.RED
		_log("AUTOTEST hit flash: %d flashes for %d hits, the body's glow after %.2f (want as many, 0.00)" % [dum.model.flashes - flashed, hits[0], em.r + em.g + em.b])
	await _wait(0.8)
	await _snap("p2_02_downed_third.png")
	# left alone, a downed player gets back up after 5 s with the downed HP they had left
	var t_down := Time.get_ticks_msec()
	while dum.downed and Time.get_ticks_msec() - t_down < 7000:
		await get_tree().physics_frame
	_log("AUTOTEST get up: after %.1f s, hp %d, downed=%s" % [(Time.get_ticks_msec() - t_down) / 1000.0, dum.hp, dum.downed])
	# down again (30 HP: one hit) and finish them
	dum.shield_t = 0.0   # (16 Dec: getting up gives UP_GRACE of cover; swung at through it, the dummy is knocked out of reach)
	await _attack_until(dum, func(): return not dum.alive, 4.0)
	_log("AUTOTEST finish: alive=%s deaths=%d player kills=%d" % [dum.alive, dum.deaths, player.kills])
	# the body goes limp and is shoved by the hit (a ragdoll, 27 Nov)
	await _wait(1.2)
	var rg: Node = dum.model.rag if dum.model else null
	var hb: Node3D = rg.bodies.get("Hips") if rg and rg.on else null
	var hp3: Vector3 = hb.global_position if hb else dum.global_position
	_log("AUTOTEST ragdoll: limp=%s, bodies %d, hips %.2f m off the floor, %.2f m from where it died" % [rg != null and rg.on, rg.bodies.size() if rg else 0, hp3.y - dum.global_position.y, Vector2(hp3.x - dum.global_position.x, hp3.z - dum.global_position.z).length()])
	await _snap("p2_04b_ragdoll_third.png")
	await _wait(3.4)
	_log("AUTOTEST respawn: alive=%s hp=%d at %v shield=%.1f" % [dum.alive, dum.hp, dum.global_position, dum.shield_t])
	# MP5 in first person, aiming down sights, at 10 m
	var still: Node = dummies[0]
	Settings.camera_mode = "first"
	player.apply_camera_mode()
	player.place(still.global_position + Vector3(10, 0, 0), -PI * 0.5)
	player.give_gun("mp5")
	await _wait(0.6)
	_face(player, still.global_position + Vector3.UP * 1.3)
	Input.action_press("aim")
	await _wait(0.4)
	await _snap("p2_03_mp5_aim_first.png")
	hits[0] = 0
	hits[1] = 0
	await _attack_until(still, func(): return player.ammo <= 0, 3.0, 6, "p2_04_mp5_firing_first.png")
	Input.action_release("aim")
	_log("AUTOTEST mp5: 20 bullets, %d hits (%d head), now holding %s, target hp %d downed=%s alive=%s" % [hits[0], hits[1], player.current_weapon(), still.hp, still.downed, still.alive])
	await _sniper_checks()
	# the Pistol in third person, hip fire, inside the house
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	var hall: Node = dummies[3]
	player.place(hall.global_position + Vector3(0, 0, -7), 0.0)
	player.give_gun("pistol")
	await _wait(0.6)
	hits[0] = 0
	await _attack_until(hall, func(): return player.ammo <= Weapons.AMMO - 8, 3.0, 2, "p2_05_pistol_third.png")
	_log("AUTOTEST pistol: 8 shots, %d hits at ~7 m on a strafing target (third person, from the hip)" % hits[0])
	# every gun fires its 20 and is kept, empty (7 Dec; one shot a pull ones: 2, pulled again and again)
	var was_inv: bool = player.invulnerable
	player.invulnerable = true   # (rockets go off close by)
	var shakes0: int = hud.ammo_shakes
	var emptied := 0
	for id in Weapons.CO_GUNS:
		var semi: bool = Weapons.stat(id).get("semi", false)
		# (the slow ones get what they fire in about 4 s: the Pistol 15, the Revolver 8)
		player.give_gun(id, 2 if semi else mini(Weapons.AMMO, int(4.0 / float(Weapons.stat(id).rate))))
		var t1 := Time.get_ticks_msec()
		Input.action_press("fire")
		while player.ammo > 0 and Time.get_ticks_msec() - t1 < 8000:
			await get_tree().physics_frame
			if semi:   # one shot a pull: let go and pull again (for a few frames, so a slow frame still sees it)
				Input.action_release("fire")
				await _wait(0.05)
				Input.action_press("fire")
				await _wait(0.2 if Weapons.ads(id).get("scoped_only", false) else 0.05)   # (the HDR: held till it's up)
		Input.action_release("fire")
		_log("AUTOTEST %s: emptied in %.2f s, still holding %s (want %s)" % [id, (Time.get_ticks_msec() - t1) / 1000.0, player.current_weapon(), id])
		if player.ammo <= 0:
			emptied += 1
		await _wait(0.4)
	# (8 Dec) the ammo box shook once for each gun run dry; one more pull on the empty gun shakes it again
	var shook: int = hud.ammo_shakes - shakes0
	await _wait(0.6)   # (past the last gun's time between shots)
	Input.action_press("fire")
	await _wait(0.1)
	Input.action_release("fire")
	await _wait(0.1)
	_log("AUTOTEST out of ammo shake: %d shakes for %d guns run dry, a pull on the empty gun shook it again=%s, the box back home after=%s (want equal, true, true)" % [
		shook, emptied, hud.ammo_shakes - shakes0 > shook, await _ammo_box_home()])
	player.invulnerable = was_inv
	# the crossbow (Pete, 27 Nov): a bolt at a dummy 15 m off, in the body, then one in the head
	var xd: Node = dummies[4]
	xd.place(Vector3(-2, 0.05, -31), PI * 0.5)   # out on the front path, a clear line 15 m along it
	xd.shield_t = 0.0
	var xhp: int = xd.hp
	player.place(Vector3(13, 0.05, -31), -PI * 0.5)
	player.give_gun("crossbow", Weapons.BOLTS)
	player.select_slot("gun")
	# (in first person: aimed over the shoulder, shots go where the crosshair is, 1.45 m to the side of the eye's line)
	Settings.camera_mode = "first"
	player.apply_camera_mode()
	_face(player, xd.global_position + Vector3.UP * 0.9)
	await _wait(0.5)
	await _pull_once()
	await _wait(0.4)
	var body_dmg: int = xhp - xd.hp
	await _snap("p2_11b_crossbow_first.png")
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	await _wait(0.3)
	await _snap("p2_11_crossbow_third.png")
	Settings.camera_mode = "first"
	player.apply_camera_mode()
	await _wait(1.3)
	xd.hp = 100
	_face(player, xd.global_position + Vector3.UP * (xd.HEIGHT - 0.25))
	await _wait(0.2)
	await _pull_once()
	await _wait(0.4)
	var head_down: bool = xd.downed
	var head_hp: int = xd.hp
	await _wait(1.5)
	await _pull_once()   # (7 Dec: two bolts to down, a headshot too)
	await _wait(0.4)
	_log("AUTOTEST crossbow two to down: head bolt downed=%s (hp %d), a second head bolt downed=%s (want false, 5, true)" % [head_down, head_hp, xd.downed])
	# (10 Dec) aim held straight after a bolt only goes in once it's reloaded (1.8 s)
	Input.action_press("aim")
	await _wait(0.6)
	var aim_reloading: bool = player.ads
	await _wait(1.2)
	var aim_loaded: bool = player.ads
	Input.action_release("aim")
	_log("AUTOTEST crossbow aims when loaded: aimed while reloading=%s, once loaded=%s (want false, true)" % [aim_reloading, aim_loaded])
	_log("AUTOTEST crossbow: body bolt %d damage, after two head bolts downed=%s (hp %d), bolts left %d, stuck bolts on it %d, daze %.2f" % [body_dmg, xd.downed, xd.hp, player.ammo, xd.find_children("*", "Node3D", false, false).filter(func(n): return n.get_child_count() == 3).size(), player.daze_t])
	# hold to aim, let go to shoot (Pete, 2 Dec: the crossbow and the launcher): holding fires nothing, letting go one
	await _wait(1.9)
	var a1: int = player.ammo
	Input.action_press("fire")
	await _wait(0.6)
	var held_shots: int = a1 - player.ammo
	var held_k: float = player.ads_k
	Input.action_release("fire")
	await _wait(0.1)
	_log("AUTOTEST release: crossbow held 0.6 s fired %d (aimed %.2f), let go fired %d, aimed 0.1 s after %.2f (want 0)" % [held_shots, held_k, a1 - player.ammo - held_shots, player.ads_k])
	# right click while it's drawn calls the shot off (Pete, 9 Dec: "like snipers"): it comes down and letting go fires nothing
	await _wait(1.9)
	var a2: int = player.ammo
	Input.action_press("fire")
	await _wait(0.3)
	var aim_ev := InputEventAction.new()
	aim_ev.action = "aim"
	aim_ev.pressed = true
	Input.parse_input_event(aim_ev)
	Input.action_press("aim")
	await _wait(0.2)
	var cancel_k: float = player.ads_k
	Input.action_release("fire")
	await _wait(0.1)
	Input.action_release("aim")
	var aim_up := InputEventAction.new()
	aim_up.action = "aim"
	Input.parse_input_event(aim_up)
	_log("AUTOTEST cancel: right click while drawn, aimed %.2f (want 0), let go fired %d (want 0)" % [cancel_k, a2 - player.ammo])
	# the shotgun (Pete, 2 Dec: 1v1's SPAS-12): one pull at the dummy 6 m off; 9 pellets land as one hit
	var reset_xd := func(p: Vector3) -> void:
		xd.respawn_at(p, PI * 0.5)
		xd.shield_t = 0.0
	reset_xd.call(Vector3(7, 0.05, -31))
	player.give_gun("shotgun", Weapons.full("shotgun"))
	_face(player, xd.global_position + Vector3.UP * 1.2)
	await _wait(0.5)
	var sg_hits := [0, 0]
	var sg_cb := func(_t, a, _h, _f): sg_hits[0] += 1; sg_hits[1] += a
	player.dealt_hit.connect(sg_cb)
	await _pull_once()
	await _wait(0.2)
	player.dealt_hit.disconnect(sg_cb)
	_log("AUTOTEST shotgun: one pull at 6 m, %d hit(s) for %d damage, dummy hp %d downed=%s, shells left %d" % [sg_hits[0], sg_hits[1], xd.hp, xd.downed, player.ammo])
	# hip fire only (Pete, 10 Dec): it fires as you pull, one shell a pull, and never aims, not even with the aim button
	await _wait(0.9)
	var s1: int = player.ammo
	Input.action_press("fire")
	await _wait(0.6)
	var sg_held: int = s1 - player.ammo
	var sg_k: float = player.ads_k
	Input.action_release("fire")
	await _wait(0.1)
	var sg_let: int = s1 - player.ammo - sg_held
	Input.action_press("aim")
	await _wait(0.4)
	var sg_aim: float = player.ads_k
	Input.action_release("aim")
	_log("AUTOTEST shotgun hip fire: held 0.6 s fired %d (aimed %.2f), let go fired %d, aim button aimed %.2f (want 1, 0.00, 0, 0.00)" % [sg_held, sg_k, sg_let, sg_aim])
	# the rocket launcher (Pete, 2 Dec: 2 rockets): a direct hit at 15 m, then one at the ground beside it (the blast)
	reset_xd.call(Vector3(-2, 0.05, -31))
	player.give_gun("rocket", Weapons.full("rocket"))
	_face(player, xd.global_position + Vector3.UP * 1.0)
	await _wait(0.6)
	await _pull_once()
	await _wait(0.8)
	var direct_hp: int = xd.hp
	var direct_down: bool = xd.downed
	reset_xd.call(Vector3(-2, 0.05, -31))
	_face(player, xd.global_position + Vector3(2.0, 0.05, 0.0))   # the path 2 m short of it
	await _wait(1.7)
	await _pull_once()
	await _wait(0.9)
	_log("AUTOTEST rocket: direct hit -> hp %d downed=%s; blast 2 m off -> hp %d downed=%s; rockets left %d, now holding %s" % [direct_hp, direct_down, xd.hp, xd.downed, player.ammo, player.current_weapon()])
	reset_xd.call(Vector3(-2, 0.05, -31))
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	player.gun_id = ""
	player.select_slot("melee")
	xd.place(xd.home[0], xd.home[1])
	# switching weapons with real key and wheel presses
	player.give_gun("mp5")
	await _wait(0.4)
	var seen: Array[String] = [player.current_weapon()]
	for step in [[KEY_1, -1], [KEY_2, -1], [-1, MOUSE_BUTTON_WHEEL_UP], [-1, MOUSE_BUTTON_WHEEL_UP], [-1, MOUSE_BUTTON_WHEEL_DOWN]]:
		var ev: InputEvent
		if step[0] >= 0:
			var k := InputEventKey.new()
			k.physical_keycode = step[0]
			k.keycode = step[0]
			k.pressed = true
			ev = k
		else:
			var mb := InputEventMouseButton.new()
			mb.button_index = step[1]
			mb.pressed = true
			ev = mb
		Input.parse_input_event(ev)
		await _wait(0.4)
		seen.append(player.current_weapon())
	_log("AUTOTEST switching (start, 1, 2, wheel up, wheel up, wheel down): %s" % ", ".join(seen))
	# walk onto a gun pickup
	var pk: Node = null
	for p in game.pickups:
		if p.active and p.kind == "gun":
			pk = p
			break
	if pk:
		var pid: String = pk.id
		var ppos: Vector3 = pk.global_position
		Settings.camera_mode = "first"
		player.apply_camera_mode()
		player.place(ppos + Vector3(0, 0.05, -2.6), 0.0)
		await _wait(0.5)
		_face(player, ppos + Vector3.UP * 0.5)
		await _wait(0.3)
		await _snap("p2_06_pickup_first.png")
		player.ammo = 5   # under 10 bullets left, so the new gun can be taken
		player.place(ppos + Vector3(0, 0.05, 0), 0.0)
		await _wait(0.3)
		_log("AUTOTEST pickup: took %s -> holding %s with %d bullets; pickup active=%s" % [pid, player.gun_id, player.ammo, pk.active])
		# swap: a full gun of another kind is offered on the next pickup, and E swaps (yours drops with its bullets)
		var other: Node = null
		for p in game.pickups:
			if p.active and p.kind == "gun" and p.id != player.gun_id:
				other = p
				break
		if other:
			player.ammo = 14
			var had: String = player.gun_id
			var opos: Vector3 = other.global_position
			player.place(opos + Vector3(0, 0.05, 0), 0.0)
			await _wait(0.3)
			var offered: bool = player.swap_offer == other
			await _snap("p2_06b_swap_offer_first.png")
			var ke := InputEventKey.new()
			ke.physical_keycode = KEY_E
			ke.keycode = KEY_E
			ke.pressed = true
			Input.parse_input_event(ke)
			await _wait(0.3)
			var dropped := 0
			for p in game.pickups:
				if p.active and p.temporary and p.id == had and p.ammo == 14:
					dropped += 1
			_log("AUTOTEST swap: offered=%s, %s (14) -> holding %s with %d bullets, old gun dropped=%d" % [offered, had, player.gun_id, player.ammo, dropped])
		# (Pete, 10 Dec) a launcher with rockets left is offered to swap, not swapped by itself; an empty one is let go
		var gp: Node = null
		for p in game.pickups:
			if p.active and p.kind == "gun" and p.id != "rocket":
				gp = p
				break
		if gp:
			var res := []
			for left in [3, 0]:
				player.give_gun("rocket", left, "classic")
				player.place(gp.global_position + Vector3(0, 0.05, 0), 0.0)
				await _wait(0.3)
				res.append("%d rockets: holding %s, offered %s" % [left, player.gun_id, player.swap_offer == gp])
				player.place(gp.global_position + Vector3(6, 0.05, 0), 0.0)
				await _wait(0.2)
			_log("AUTOTEST launcher walk-over: %s (want rocket, true; then %s, false)" % [", ".join(res), gp.id])
	else:
		_log("AUTOTEST pickup: no gun pickup placed!")
	await _gadget_checks()
	# a pane of upright glass breaks in one hit
	var pane: StaticBody3D = null
	for c in level.get_children():
		if c is StaticBody3D and c.has_meta("glass") and game.glass_whole(c):
			var sz: Vector3 = ((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			if minf(sz.x, sz.z) < sz.y:
				pane = c
				break
	if pane:
		game.hit_world(pane, pane.global_position, Vector3.FORWARD, Vector3.BACK)
		await get_tree().physics_frame
		_log("AUTOTEST glass: pane broken=%s" % (not game.glass_whole(pane)))
	# jumping on a roof skylight breaks it and you drop through (Pete, 30 Nov)
	var sky: StaticBody3D = null
	for c in level.get_children():
		if c is StaticBody3D and c.has_meta("glass") and c.global_position.y > 10.0 and not c.has_meta("rebuild") and game.glass_whole(c):
			var sz: Vector3 = ((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			if minf(sz.x, sz.z) > 1.2:
				sky = c
				break
	if sky:
		var top: float = sky.global_position.y + ((sky.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.y * 0.5
		player.place(Vector3(sky.global_position.x, top + 0.05, sky.global_position.z), 0.0)
		await _wait(0.5)
		var stood: bool = player.is_on_floor() and player.global_position.y > top - 0.2
		Input.action_press("jump")
		await _wait(0.15)
		Input.action_release("jump")
		await _wait(1.6)
		_log("AUTOTEST skylight jump: stood on it=%s, broken=%s, fell through to y=%.1f (skylight %.1f)" % [stood, not game.glass_whole(sky), player.global_position.y, top])
	else:
		_log("AUTOTEST skylight jump: no skylight found!")
	# ...and landing on one from a jump goes straight through it (Pete, 1 Dec)
	var sky2: StaticBody3D = null
	for c in level.get_children():
		if c is StaticBody3D and c.has_meta("glass") and c.global_position.y > 10.0 and not c.has_meta("rebuild") \
				and game.glass_whole(c):
			var sz: Vector3 = ((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			if minf(sz.x, sz.z) > 1.2:
				sky2 = c
				break
	if sky2:
		var top2: float = sky2.global_position.y + ((sky2.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.y * 0.5
		player.place(Vector3(sky2.global_position.x, top2 + 1.6, sky2.global_position.z), 0.0)
		await _wait(2.0)
		_log("AUTOTEST skylight landing: broken=%s, fell through to y=%.1f (skylight %.1f)" % [not game.glass_whole(sky2), player.global_position.y, top2])
	# all ceiling glass breaks when you jump on it (Pete, 7 Dec): every roof pane is found under your feet, and standing
	# across the seam of two panes breaks both
	var panes: Array = []
	for c in level.get_children():
		if c is StaticBody3D and c.has_meta("glass") and c.global_position.y > 10.0 and game.glass_whole(c):
			var sz: Vector3 = ((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			if sz.y < minf(sz.x, sz.z):
				panes.append(c)
	var unfound := 0
	for c in panes:
		var tp: float = c.global_position.y + ((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.y * 0.5
		player.global_position = Vector3(c.global_position.x, tp + 0.02, c.global_position.z)
		if not player._glass_below().has(c):
			unfound += 1
	var pa: Node3D = null
	var pb: Node3D = null
	for c in panes:
		for d in panes:
			if c != d and absf(c.global_position.x - d.global_position.x) < 0.1 and absf(absf(c.global_position.z - d.global_position.z) - 3.8) < 0.1:
				pa = c
				pb = d
		if pa:
			break
	var both := false
	if pa:
		var tp2: float = pa.global_position.y + ((pa.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.y * 0.5
		var mid: Vector3 = (pa.global_position + pb.global_position) * 0.5
		player.place(Vector3(mid.x, tp2 + 0.05, mid.z), 0.0)
		await _wait(0.4)
		Input.action_press("jump")
		await _wait(0.15)
		Input.action_release("jump")
		await _wait(0.3)
		both = not game.glass_whole(pa) and not game.glass_whole(pb)
	_log("AUTOTEST ceiling glass: %d roof panes, %d not found underfoot, seam jump broke both=%s (want 0, true)" % [panes.size(), unfound, both])
	# the glass floor panels upstairs break too (Pete, 8 Dec): jump on one and you drop into the room below
	var fpanes: Array = []
	for c in level.get_children():
		if c is StaticBody3D and c.has_meta("glass") and absf(c.global_position.y - 5.65) < 0.1 and game.glass_whole(c):
			fpanes.append(c)
	var fdrop := -1.0
	var fbroke := false
	var fshot := false
	if not fpanes.is_empty():
		var fp: StaticBody3D = fpanes[0]
		game.hit_world(fpanes[1] if fpanes.size() > 1 else fp, fp.global_position, Vector3.UP, Vector3.DOWN)
		await get_tree().physics_frame
		fshot = fpanes.size() > 1 and not is_instance_valid(fpanes[1])
		player.place(Vector3(fp.global_position.x + 0.7, 5.85, fp.global_position.z - 0.5), 0.0)
		await _wait(0.5)
		Input.action_press("jump")
		await _wait(0.15)
		Input.action_release("jump")
		await _wait(2.0)
		fbroke = not game.glass_whole(fp)
		fdrop = player.global_position.y
	_log("AUTOTEST floor glass: %d panes, export look hidden %s, jump broke it=%s, fell to y=%.1f, a shot broke one=%s (want 6, 1, true, under 2, false)" % [fpanes.size(), str(level.edits.get("floor_glass_looks", 0)), fbroke, fdrop, fshot])
	# out of the grounds (review, 2 Dec): a double jump off the front parapet stays in, and anyone found outside goes down
	# back inside with their stars dropped there
	var bd: Dictionary = level.layout.bounds
	player.place(Vector3(0, 12.6, -26.6), PI)   # on the front parapet, facing out
	await _wait(0.4)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _wait(0.1)
	Input.action_release("jump")
	await _wait(0.25)
	Input.action_press("jump")
	await _wait(0.1)
	Input.action_release("jump")
	await _wait(1.8)
	Input.action_release("move_forward")
	_log("AUTOTEST edge wall: double jump off the front parapet ended at z %.1f (grounds edge %.1f), alive=%s" % [player.global_position.z, float(bd.z0), player.alive])
	await _wait(3.6)
	player.place(Vector3(-6, 0.05, -30), 0.0)
	await _wait(0.4)
	player.stars = 3
	player.global_position = Vector3(-6, 1.0, float(bd.z0) - 6.0)
	await _wait(0.5)
	_log("AUTOTEST out of bounds: alive=%s, put back at (%.1f, %.1f), dropped stars %d" % [player.alive, player.global_position.x, player.global_position.z, game.drops.size()])
	await _wait(3.6)
	player.shield_t = 0.0   # (back from that with a spawn shield; the next check needs to go down)
	# you: go down, get finished, respawn at the spawn point furthest from everyone with a 2 s shield
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	player.place(Vector3(-8, 0.05, -32), 0.0)
	await _wait(0.3)
	player.take_damage(150, dummies[1])
	await _wait(0.6)
	await _snap("p2_07_you_down_third.png")
	player.take_damage(40, dummies[1])
	await _wait(0.5)
	await _snap("p2_08_eliminated.png")
	_log("AUTOTEST you: alive=%s deaths=%d" % [player.alive, player.deaths])
	await _wait(3.0)
	var nearest := 1e9
	for d in dummies:
		nearest = minf(nearest, d.global_position.distance_to(player.global_position))
	player.dealt_hit.disconnect(count)
	_log("AUTOTEST you respawned: alive=%s at %v, nearest dummy %.1f m, shield %.1f, weapon %s" % [player.alive, player.global_position, nearest, player.shield_t, player.current_weapon()])
	player.force_input = false

## auto-aim on firing, mines, stun grenades and the speed boost (Pete, 26 Nov)
func _gadget_checks() -> void:
	var kinds := {}
	for p in game.pickups:
		if p.kind != "gun":
			kinds[p.kind] = int(kinds.get(p.kind, 0)) + 1
	_log("AUTOTEST gadget pickups: %s" % [kinds])
	# firing a gun aims by itself
	player.place(Vector3(-20, 0.05, -32), 0.0)
	player.give_gun("mp5")
	player.select_slot("gun")
	await _wait(0.4)
	Input.action_press("fire")
	await _wait(0.3)
	var aimed: bool = player.ads
	Input.action_release("fire")
	await _wait(0.6)
	_log("AUTOTEST auto aim: aimed while firing=%s, back to the hip after=%s" % [aimed, not player.ads])
	player.select_slot("melee")
	# a mine: laid, armed after 1 s, goes off when someone walks onto it
	var dm: Node = dummies[3]
	dm.shield_t = 0.0
	var hp0: int = dm.hp
	player.place(Vector3(-20, 0.05, -32), 0.0)
	player.has_mine = true
	await _wait(0.2)
	var laid: bool = player.use_mine()
	var mine_at: Vector3 = game.gadgets.mines[0].pos if not game.gadgets.mines.is_empty() else Vector3.ZERO
	player.place(mine_at + Vector3(-7.0, 0.05, -1.5), PI * 0.5)
	_face(player, mine_at + Vector3.UP * 0.5)
	await _wait(1.3)
	dm.place(mine_at + Vector3(0.5, 0.05, 0), 0.0)
	await _wait(0.25)
	await _snap("p2_09_mine_blast_third.png")
	_log("AUTOTEST mine: laid=%s at %v, gone off=%s, dummy hp %d -> %d (downed %s)" % [laid, mine_at, game.gadgets.mines.is_empty(), hp0, dm.hp, dm.downed])
	# (18 Dec, G8) it left a scorch on the lawn, under the blast
	var sc: Decal = game.gadgets._scorches[game.gadgets._scorch_i] if not game.gadgets._scorches.is_empty() else null
	_log("AUTOTEST blast marks: scorches %d, the last %s at %.1f m from the mine, showing %.2f; dust puffs in the open %d (want 1+, visible, under 0.5, 1.00, 1+)" % [game.gadgets.scorches_made, "visible" if sc and sc.visible else "none", sc.global_position.distance_to(mine_at) if sc else -1.0, sc.modulate.a if sc else 0.0, game.gadgets.dusts_made])
	# a stun grenade thrown at a dummy 8 m away
	var dm2: Node = dummies[5]
	var target: Vector3 = dm2.global_position
	player.place(target + Vector3(0, 0.05, -8.0), 0.0)
	_face(player, target + Vector3.UP * 0.4)
	player.has_stun = true
	await _wait(0.3)
	# (4 Dec) held, the arc shows where it'll burst; let go and it's thrown, and bursts there
	Input.action_press("use_stun")
	var held := InputEventAction.new()
	held.action = "use_stun"
	held.pressed = true
	Input.parse_input_event(held)
	await _wait(0.4)
	var arc_pts: int = player._throw_arc.last_points if player._throw_arc else 0
	var arc_at: Vector3 = player._throw_arc.last_at if player._throw_arc else Vector3.INF
	var held_still: bool = player.has_stun and player.throw_aim
	game.gadgets.last_burst = Vector3.INF
	Input.action_release("use_stun")
	var most := 0.0
	var dizzy := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		most = maxf(most, dm2.daze_t)
		dizzy = dizzy or (dm2._dizzy != null and dm2._dizzy.visible)
		await get_tree().physics_frame
	var thrown: bool = not player.has_stun
	_log("AUTOTEST stun: held (arc %d points, not thrown yet %s), thrown on letting go=%s, burst %.2f m from the arc's ring (%.1f m from the dummy), dummy stunned up to %.2f s (want 2.00-3.00, 3 right by it: 12 Dec), dizzy stars shown %s, reach %.1f m (want 11), your flash %.2f" % [arc_pts, held_still, thrown, game.gadgets.last_burst.distance_to(arc_at), game.gadgets.last_burst.distance_to(target), most, dizzy, game.gadgets.STUN_R, player.flash_a])
	# (12 Dec) stunned yourself: the flash holds, you can't jump or throw, the sound dulls, then it all lets go
	player.stun(2.0, 1.0)
	await _wait(0.3)
	var flash_held: float = player.flash_a
	var floor_y: float = player.global_position.y
	Input.action_press("jump")
	await _wait(0.25)
	Input.action_release("jump")
	var jumped: bool = player.global_position.y > floor_y + 0.3
	var muffled: bool = Sfx._muffle_k > 0.5
	await _wait(2.0)
	_log("AUTOTEST stun on you: flash after 0.3 s %.2f (want 1.00, held), jumped while stunned=%s (want false), sound dulled=%s, after it: stunned %.2f, sound clear=%s" % [flash_held, jumped, muffled, player.daze_t, Sfx._muffle_k == 0.0])
	# right click uses your item (Pete, 27 Nov): the one picked up last, then the other, then it aims again
	player.place(Vector3(-24, 0.05, -32), 0.0)
	player.give_gun("mp5", 20)
	player.has_mine = true
	player.has_stun = true
	player.last_item = "stun"
	await _wait(0.5)
	var seen: Array = []
	for k in 3:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
		ev.pressed = true
		Input.parse_input_event(ev)
		for fr in 30:
			await get_tree().physics_frame
		var aiming: bool = player.ads
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_RIGHT
		up.pressed = false
		Input.parse_input_event(up)
		await _wait(0.3)   # (a stun goes on letting go, 4 Dec)
		seen.append("stun %s mine %s aiming %s" % [player.has_stun, player.has_mine, aiming])
	_log("AUTOTEST right click items: 1st (%s), 2nd (%s), 3rd (%s)" % seen)
	game.gadgets.clear_all()
	player.gun_id = ""
	player.select_slot("melee")
	await _carry_checks()
	# a speed boost: half as fast again for 10 s
	player.place(Vector3(-30, 0.05, -32), PI * 0.5)
	await _wait(0.3)
	var a0: Vector3 = player.global_position
	await _hold("move_forward", 1.0)
	var plain := player.global_position.distance_to(a0)
	player.place(Vector3(-30, 0.05, -32), PI * 0.5)
	var jump_plain := await _jump_peak()
	player.place(Vector3(-30, 0.05, -32), PI * 0.5)
	player.start_boost()
	await _wait(0.3)
	a0 = player.global_position
	await _hold("move_forward", 1.0)
	var fx: Node = player.get_node_or_null("BoostFx")
	var trail_n: int = fx.trail_points() if fx else 0
	var humming: bool = fx.humming() if fx else false
	_log("AUTOTEST boost: 1 s run %.2f m, boosted %.2f m, %.0f s left; trail %d points, hum %s" % [plain, player.global_position.distance_to(a0), player.boost_t, trail_n, humming])
	var jump_boost := await _jump_peak()
	_log("AUTOTEST boost jump: plain %.2f m, boosted %.2f m (want about 1.3x)" % [jump_plain, jump_boost])
	player.boost_t = 0.3   # runs out: the hum stops
	await _wait(1.0)
	_log("AUTOTEST boost end: hum %s, boost %.1f" % [fx.humming() if fx else false, player.boost_t])
	player.boost_t = 0.0
	# the six skins on a bat and an SMG each (Pete, 26 Nov), for the preview
	var WM := preload("res://weapons/weapon_model.gd")
	var shelf := Node3D.new()
	add_child(shelf)
	shelf.global_position = Vector3(-20, 1.0, -33)
	var i := 0
	for sk in WM.SKINS:
		var bat: Node3D = WM.make("bat", sk)
		shelf.add_child(bat)
		bat.position = Vector3(-1.5 + i * 0.6, -0.55, 0)
		bat.rotation = Vector3(0, 0, 0)
		var gun: Node3D = WM.make(["mp5", "vector", "ump", "p90", "uzi", "sting"][i], sk)
		shelf.add_child(gun)
		gun.scale = Vector3.ONE * 1.6
		gun.position = Vector3(-1.5 + i * 0.6, 0.75, 0)
		gun.rotation.y = PI * 0.5
		i += 1
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = shelf.global_position + Vector3(0, 0.35, -2.7)
	cam.look_at(shelf.global_position + Vector3(0, 0.15, 0), Vector3.UP)
	cam.current = true
	await _wait(0.6)
	await _snap("p2_10_skins.png")
	player.cam.current = true
	cam.queue_free()
	shelf.queue_free()
	player.bat_skin = "gold"
	var dg: Node = dummies[6]
	dg.shield_t = 0.0
	player.place(dg.global_position + Vector3(0, 0, -2.2), 0.0)
	_face(player, dg.global_position + Vector3.UP)
	player.select_slot("melee")
	await _wait(0.3)
	var hp_g: int = dg.hp
	await _attack_until(dg, func(): return dg.downed or dg.hp < hp_g, 3.0)
	_log("AUTOTEST gold bat: one hit took %d (a bat hit is %d)" % [hp_g - dg.hp if not dg.downed else hp_g, int(Weapons.stat("bat").dmg)])
	# the bigger bat (Pete, 27 Nov): reaches 3.6 m; a swing seen from behind and from your eyes
	player.bat_skin = "classic"
	player._refresh_weapon_models()
	var dr: Node = dummies[5]
	dr.shield_t = 0.0
	dr.hp = 100
	player.place(dr.global_position + Vector3(0, 0, -3.3), 0.0)
	_face(player, dr.global_position + Vector3.UP)
	await _wait(0.4)
	var hp_r: int = dr.hp
	await _attack_until(dr, func(): return dr.downed or dr.hp < hp_r, 1.5)
	_log("AUTOTEST bat reach: hit at 3.3 m=%s (reach %.1f m, arc %.0f deg each side), bat %.2f m long, streak=%s" % [dr.hp < hp_r or dr.downed, float(Weapons.stat("bat").reach), rad_to_deg(float(Weapons.stat("bat").arc)), WeaponModel.BAT_LEN, player._trail != null])
	await _wait(0.7)
	for view in ["third", "first"]:
		Settings.camera_mode = view
		player.apply_camera_mode()
		await _wait(0.4)
		await _snap("p2_12_bat_rest_%s.png" % view)
		Input.action_press("fire")
		await _wait(0.13)
		await _snap("p2_12b_bat_swing_%s.png" % view)
		Input.action_release("fire")
		await _wait(0.7)
	Settings.camera_mode = "third"
	player.apply_camera_mode()

# ---------------- phase 3 Collection rules checks ----------------
func _active_stars() -> Array:
	return game.stars.filter(func(st): return st.active)

## the first-run tutorial (AAA phase 6): each step shows and goes once you've done it, a tip for something that just
## happened comes in between and the step carries on after it, and when the four steps are done it turns itself off
## (the tutorial check, in Sniper Splat!, 15 Dec) after Move: Find a sniper, Scope and fire, Splat them, then being hit
## by paint and the rainbow sniper's crate
func _splat_tutorial_checks(t: Node, tips_before: bool) -> void:
	var sm: Node = game.splat
	var splat_tips_before: bool = Settings.tips_splat
	if t.current == "move":   # (a short walk: Move times out)
		t._cur_t = 99.0
		await _wait(1.6)
	var on_sniper: String = t.current
	await _snap("p6_46_splat_tutorial_sniper.png")
	player.give_gun("scout", 12)
	await _wait(1.6)
	var on_scope: String = t.current
	await _snap("p6_47_splat_tutorial_scope.png")
	sm.hits[player] = 1
	await _wait(1.6)
	var on_splat: String = t.current
	sm.elims[player] = 1
	await _wait(1.6)
	_log("AUTOTEST splat tutorial: after Move on=%s, with a sniper on=%s (no gun tip: %s), after a hit on=%s, after an elimination steps done %d of %d, Splat tips now %s, Collection's still %s (want sniper, scope, true, splat, 4, 4, false, %s)" % [on_sniper, on_scope, not t.shown.has("gun"), on_splat, t.core_i, t.CORE.size(), Settings.tips_splat, Settings.tips, tips_before])
	var other: Node = null
	for f in game.fighters:
		if f != player and f.alive:
			other = f
			break
	var shooter: Node = other if other else Node.new()   # (run with no bots: a stand-in for whoever fired)
	player.hurt.emit(10, shooter, false)
	await _wait(1.2)
	var on_hit: String = t.current
	if other == null:
		shooter.free()
	t._cur_t = 99.0
	await _wait(1.2)
	sm._rainbow()
	await _wait(1.4)
	_log("AUTOTEST splat tutorial events: hit by paint %s, then the golden crate: %s, \"%s\" (want painted, rainbow)" % [on_hit, t.current, t._title.text])
	await _snap("p6_48_splat_tutorial_rainbow.png")
	_log("AUTOTEST tutorial order: %s" % str(t.shown))
	sm.hits.erase(player)
	sm.elims.erase(player)
	player.gun_id = ""
	player.select_slot("melee")
	player.invulnerable = false
	player.place(Vector3(-8, 0.05, -32), 0.0)
	Settings.tips = tips_before
	Settings.tips_splat = splat_tips_before
	Settings.save()
	t.queue_free()

## (the tutorial check, in King of the Hill) after Move and Your bat: Grab the crown, Hold it, then losing it and
## someone else being king
func _king_tutorial_checks(t: Node, tips_before: bool) -> void:
	var kg: Node = game.king
	var king_tips_before: bool = Settings.tips_king
	if t.current == "move":   # (a short walk: Move times out, and Your bat is skipped, as you've swung)
		t._cur_t = 99.0
		await _wait(1.6)
	_log("AUTOTEST king tutorial crown: after a swing, on=%s" % t.current)
	await _snap("p6_42_king_tutorial_crown.png")
	kg._take(player)
	await _wait(1.6)
	_log("AUTOTEST king tutorial hill: wearing it, on=%s" % t.current)
	await _snap("p6_43_king_tutorial_hill.png")
	player.place(kg.hill_pos() + Vector3.UP * 0.05, 0.0)
	await _wait(4.2)
	_log("AUTOTEST king tutorial finished: steps done=%d of %d, King tips now %s, Collection's still %s (want 4, 4, false, %s)" % [t.core_i, t.CORE.size(), Settings.tips_king, Settings.tips, tips_before])
	var other: Node = null
	for f in game.fighters:
		if f != player and f.alive:
			other = f
			break
	kg._knock(player, other, "")
	await _wait(1.0)
	var lost: String = t.current
	t._cur_t = 99.0
	await _wait(1.2)
	if other:
		kg._take(other)
	await _wait(1.4)
	_log("AUTOTEST king tutorial events: on losing it %s, then someone else king: %s, \"%s\" (want lost, king_other)" % [lost, t.current, t._title.text])
	await _snap("p6_45_king_tutorial_other.png")
	_log("AUTOTEST tutorial order: %s" % str(t.shown))
	if other:
		kg._knock(other, null, "")
	player.gun_id = ""
	player.select_slot("melee")
	player.invulnerable = false
	player.place(Vector3(-8, 0.05, -32), 0.0)
	Settings.tips = tips_before
	Settings.tips_king = king_tips_before
	Settings.save()
	t.queue_free()

func _tutorial_checks() -> void:
	if tutorial == null:
		_log("AUTOTEST tutorial: not made")
		return
	var tips_before: bool = Settings.tips
	# a clean start (the menu checks before this hand you a gun and items): just the bat, and a fresh tutorial
	player.gun_id = ""
	player.has_mine = false
	player.has_stun = false
	player.select_slot("melee")
	tutorial.queue_free()
	tutorial = Tutorial.new()
	tutorial.name = "Tutorial2"
	add_child(tutorial)
	tutorial.setup(player, game)
	var t: Node = tutorial
	player.invulnerable = true
	player.place(Vector3(-8, 0.05, -32), 0.0)
	await _wait(1.4)
	_log("AUTOTEST tutorial move: on=%s card=%s" % [t.current, t._box.visible])
	await _snap("p6_40_tutorial_move.png")
	Input.action_press("move_forward")
	await _wait(0.9)
	Input.action_press("jump")
	await _wait(0.15)
	Input.action_release("jump")
	await _wait(0.5)
	Input.action_release("move_forward")
	player.place(Vector3(-8, 0.05, -32), 0.0)   # back where the view of the house is clear
	await _wait(1.6)
	if game.splat:   # Sniper Splat!'s own steps (15 Dec)
		await _splat_tutorial_checks(t, tips_before)
		return
	_log("AUTOTEST tutorial bat: after %.1f m and a jump, on=%s" % [t._moved, t.current])
	await _snap("p6_41_tutorial_bat.png")
	player.force_input = true
	Input.action_press("fire")
	await _wait(0.15)
	Input.action_release("fire")
	player.force_input = false
	await _wait(1.6)
	if game.king:   # King of the Hill's own steps (plan_modes.md phase 5)
		await _king_tutorial_checks(t, tips_before)
		return
	_log("AUTOTEST tutorial stars: after a swing, on=%s" % t.current)
	await _snap("p6_42_tutorial_stars.png")
	player.give_gun("ump")   # a gun mid-step: its tip first
	await _wait(1.6)
	var gun_tip: String = t.current
	await _snap("p6_43_tutorial_gun.png")
	game.add_stars(player, 1)   # (a star found while the gun's tip is up: the stars step is skipped after it)
	t._cur_t = 99.0
	await _wait(1.6)
	_log("AUTOTEST tutorial gun: tip=%s, then on=%s (stars step skipped=%s)" % [gun_tip, t.current, "stars" not in t.shown.slice(t.shown.find("gun"))])
	await _snap("p6_44_tutorial_cash_in.png")
	t._cur_t = 99.0
	await _wait(1.2)
	_log("AUTOTEST tutorial finished: steps done=%d, tips now %s (saved off)" % [t.core_i, Settings.tips])
	var other: Node = null
	for f in game.fighters:
		if f != player and f.alive:
			other = f
			break
	if other:
		game.add_stars(other, 8)
		await _wait(1.4)
		_log("AUTOTEST tutorial marked: on=%s title=%s" % [t.current, t._title.text])
		await _snap("p6_45_tutorial_marked.png")
		other.stars = 0
		game._update_mark(other, 8)
	_log("AUTOTEST tutorial order: %s" % str(t.shown))
	# back as it was for the other checks
	player.stars = 0
	game._update_mark(player, 1)
	player.gun_id = ""
	player.select_slot("melee")
	player.invulnerable = false
	player.place(Vector3(-8, 0.05, -32), 0.0)
	Settings.tips = tips_before
	Settings.save()
	t.queue_free()
	tutorial = null
	await _wait(0.5)

## colour-blind markers (AAA phase 6): a marked player behind the front wall, the leaderboard, low health and a
## headshot number in each palette
func _colour_checks() -> void:
	var other: Node = null
	for f in game.fighters:
		if f != player:
			other = f
			break
	if other == null:
		return
	var was: String = Settings.colour_blind
	player.invulnerable = true
	player.place(Vector3(-2, 0.05, -33), 0.0)
	player.pitch = 0.05
	other.place(Vector3(-11, 0.05, -24), PI)   # in the foyer, behind the front wall
	game.add_stars(other, 8)
	for cb in ["off", "red_green", "blue_yellow"]:
		player.hp = 24.0   # (low health shows the danger colour)
		Settings.colour_blind = cb
		_on_settings_changed("colours")
		hud._on_dealt_hit(other, 42, true, false)
		await _wait(0.25)
		_log("AUTOTEST colours %s: marked see-through %s, them %s, you %s" % [cb, other._body_mat.stencil_color.to_html(false), UI.col("them").to_html(false), UI.col("you").to_html(false)])
		await _snap("p6_50_colours_%s.png" % cb)
		await _wait(0.6)
	Settings.colour_blind = was
	_on_settings_changed("colours")
	other.stars = 0
	game._update_mark(other, 8)
	player.hp = 100.0
	player.invulnerable = false
	player.place(Vector3(-8, 0.05, -32), 0.0)

## subtitles (AAA phase 6): sounds round you named with which way they are, a star humming close by, the gong
func _caption_checks() -> void:
	var cap: Node = get_node_or_null("Captions")
	if cap == null:
		return
	var was: bool = Settings.subtitles
	Settings.subtitles = true
	var star: Node3D = null
	for s in game.stars:
		if s.active:
			star = s
			break
	player.invulnerable = true
	if star:   # 4 m from a star, facing it
		var at: Vector3 = star.global_position + Vector3(0, 0, -4)
		player.place(at, 0.0)
	await _wait(1.2)
	var me: Vector3 = player.global_position
	var yaw_dir := Vector3(sin(player.yaw), 0, cos(player.yaw))
	Sfx.play(game, "smgnova", me + yaw_dir.cross(Vector3.UP) * 14.0 + Vector3.UP, -3.0, 1.0, 45.0)
	Sfx.play(game, "smash", me - yaw_dir * 9.0 + Vector3.UP, 0.0, 1.0, 30.0)
	Sfx.gong(game, "shop", -10.0)
	Sfx.play(game, "smgnova", me + Vector3(0, 1, 0.5), -3.0, 1.0, 45.0)   # your own: not captioned
	await _wait(0.6)
	_log("AUTOTEST subtitles: %s (want Gunfire and Glass breaking with ways, Gong: the shop moved)" % str(cap.lines.map(func(l): return String(l[0]))))
	var g_before := int(Sfx.played.get("gong", 0))
	Sfx.gong(game, "overtime", -40.0)
	await _wait(1.0)
	_log("AUTOTEST gong kinds: overtime struck %d times (want 3); kinds named in the captions %d of %d" % [int(Sfx.played.get("gong", 0)) - g_before, Sfx.GONGS.keys().filter(func(k): return Captions.NAMES.has("gong_" + k)).size(), Sfx.GONGS.size()])
	await _snap("p6_60_subtitles.png")
	Settings.subtitles = false
	Sfx.play(game, "smash", me - yaw_dir * 9.0, 0.0, 1.0, 30.0)
	await _wait(0.1)
	_log("AUTOTEST subtitles off: caption layer shown=%s" % cap.visible)
	# (17 Dec) the sounds that carry news: the siren, the jail's bars, the ping
	Settings.subtitles = true
	for l in cap.lines:
		(l[1] as Node).queue_free()
	cap.lines.clear()
	Sfx.play_ui(game, "alarm_ten", -30.0)
	Sfx.play(game, "bar_clang1", me + yaw_dir * 12.0 + Vector3.UP, -20.0, 1.0, 45.0)
	Sfx.play_ui(game, "bing", -30.0)
	await _wait(0.2)
	_log("AUTOTEST subtitles, the news sounds: %s (want Alarm, Jail bars clanging with a way, Ping)" % str(cap.lines.map(func(l): return String(l[0]))))
	Settings.subtitles = was
	player.invulnerable = false
	player.place(Vector3(-8, 0.05, -32), 0.0)

## the controller pass (AAA phase 6): the sticks' deadzones, the look curve, the controls line for a pad, vibration on
func _pad_checks() -> void:
	var curve: Array = []
	for m in [0.08, 0.2, 0.5, 0.8, 1.0]:
		curve.append("%.2f→%.2f" % [m, Fighter.pad_look(Vector2(m, 0)).x])
	_log("AUTOTEST pad look curve: %s; deadzones move %.2f look %.2f fire %.2f" % [", ".join(curve), InputMap.action_get_deadzone("move_forward"), InputMap.action_get_deadzone("look_left"), InputMap.action_get_deadzone("fire")])
	_log("AUTOTEST pad controls line: %s" % hud.help_text(true))
	_log("AUTOTEST keys controls line: %s" % hud.help_text(false))
	_log("AUTOTEST vibration setting: %s (pads connected %d)" % [Settings.vibration, Input.get_connected_joypads().size()])

## the leader's crown (Pete, 2 Dec; "crown" in the autotest file): nobody wears it with no stars; it sits over whoever
## has the most; yours is hidden in first person; a tie leaves it where it is; more stars takes it
func _crown_checks() -> void:
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	player.place(Vector3(-8, 0.05, -32), 0.0)
	await _wait(0.6)
	var none: bool = crown.holder == null and not crown.visible
	game.add_stars(player, 3)
	await _wait(1.0)
	var on_you: bool = crown.holder == player and crown.visible
	var over: float = crown.global_position.y - (player.model.head_ball()[0] as Vector3).y - float(player.model.head_ball()[1])
	await _snap("crown_01_yours_third.png")
	Settings.camera_mode = "first"
	player.apply_camera_mode()
	await _wait(0.3)
	var hidden_fp: bool = not crown.visible
	var other: Node = dummies[2]   # (North West, standing on the front lawn)
	game.add_stars(other, 3)
	await _wait(0.8)
	var tie_stays: bool = crown.holder == player
	game.add_stars(other, 2)
	await _wait(1.0)
	var taken: bool = crown.holder == other and crown.visible
	player.place(other.global_position + Vector3(-4.0, 0, 0), PI * 0.5)
	await _wait(0.6)
	await _snap("crown_02_leader_first.png")
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	player.place(other.global_position + Vector3(-2.6, 0, 0.6), PI * 0.5)
	await _wait(0.6)
	await _snap("crown_03_leader_third.png")
	game.add_stars(other, -5)
	game.add_stars(player, -3)
	await _wait(0.6)
	_log("AUTOTEST crown: nobody with no stars=%s, on you with 3=%s (%.2f m above your head), hidden in first person=%s, a tie leaves it=%s, 5 stars takes it=%s, gone when all are lost=%s, changes %d" % [none, on_you, over, hidden_fp, tie_stays, taken, crown.holder == null and not crown.visible, crown.changes])

## Hide & Seek's seeker kit (Pete, 12 Dec: "the seekers in the hide and seek mode have a red uniform and give all seekers
## binoculars"): you and the hider you just caught wear the red uniform and carry binoculars, a hider neither; held up
## (Q), they zoom the view 4x, the wheel's notch takes them to 5x, you can't swing with them up, and down again it's all back
func _binos_checks(hs: Node, d0: Node) -> void:
	var h: Node = hs.hiders()[0] if not hs.hiders().is_empty() else null
	var kit := func(f: Node) -> bool: return Uniform.worn(f.model) and is_instance_valid(f.binos)
	var shells := 0
	for s in player.model.get_meta("uniform", []):
		shells += (s as MeshInstance3D).mesh.get_surface_count()
	var fov0: float = player.cam.fov
	player.force_input = true
	var was_auto: bool = player.autopilot
	player.autopilot = false   # (your keys, not the bot brain you play the rest of the test with)
	# (Pete, 14 Dec) a weapon of their own: Q flicks to them (in both hands, nothing to swing), aim held looks through them
	var q_ev := InputEventAction.new()
	q_ev.action = "use_mine"
	q_ev.pressed = true
	player._unhandled_input(q_ev)
	await _wait(0.4)
	var in_hand := "%s/%s, swing=%s, hold %.1f, up=%s" % [player.slot, player.current_weapon(), player.can_attack(), player.binos.hold_k, player.binos.up()]
	Input.action_press("aim")
	await _wait(0.5)
	var up: bool = player.binos.up()
	var fov_up: float = player.cam.fov
	var swing_up: bool = player.can_attack()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	player._unhandled_input(wheel)
	await _wait(0.3)
	var z5: int = player.binos.zoom
	await _snap("hide_03_binoculars.png")
	# (Pete, 13 Dec) a tag: a hider stood in clear sight ahead, right click with them up; then one behind you
	var tag_txt := "no hider"
	if h != null:
		var h_was: Vector3 = h.global_position
		# turn to a way with 8 m clear and floor under its end
		var sp := player.get_world_3d().direct_space_state
		var clear := false
		var ahead := Vector3.ZERO
		var yaw0: float = player.yaw
		for off in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4, PI]:
			player.yaw = yaw0 + float(off)
			var fw0: Vector3 = player.forward()
			var end: Vector3 = player.global_position + fw0 * 8.0
			var floor_hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(end + Vector3.UP * 1.0, end + Vector3.DOWN * 1.0, 1))
			if sp.intersect_ray(PhysicsRayQueryParameters3D.create(player.eye_pos(), end + Vector3.UP * 0.5, 1)).is_empty() and not floor_hit.is_empty():
				clear = true
				ahead = floor_hit.position
				break
		var fw: Vector3 = player.forward()
		h.place(ahead + Vector3.UP * 0.05, 0.0)
		await _wait(0.3)
		var n0: int = hs.tags_made
		var aim_ev := InputEventAction.new()   # (the tag is a left click since the binoculars became a weapon, 14 Dec)
		aim_ev.action = "fire"
		aim_ev.pressed = true
		player._unhandled_input(aim_ev)
		var thrown_out: bool = hs.bats.bat_down(player) != Vector3.INF
		var tagged: bool = hs.tags_made == n0 + 1 and not hs.tags.is_empty() and hs.tags[-1].who == h
		var at_ok: bool = tagged and (hs.tags[-1].at as Vector3).distance_to(h.global_position) < 0.5
		var tag_news: String = hud.news_last
		await _snap("hide_03b_tag.png")
		var again: bool = hs.tag_look(player) != null and hs.tags_made > n0 + 1   # (not twice in a row)
		h.place(player.global_position - fw * 6.0, 0.0)
		await _wait(0.2)
		var n1: int = hs.tags_made
		player._unhandled_input(aim_ev)
		var behind: bool = hs.tags_made > n1
		await _wait(2.2)
		tag_txt = "ahead clear=%s: tagged=%s at their spot=%s, the bat stayed in hand=%s, again at once=%s; behind you tagged=%s; gone after 2 s=%s; news \"%s\"" % [clear, tagged, at_ok, not thrown_out, again, behind, hs.tags.is_empty(), tag_news]
		h.place(h_was, 0.0)
	Input.action_release("aim")
	await _wait(0.5)
	var lowered := "%s, hold %.1f" % [not player.binos.up(), player.binos.hold_k]
	player._unhandled_input(q_ev)   # (Q again: the bat back)
	await _wait(0.4)
	_log("AUTOTEST hide binoculars weapon: Q -> %s; aim let go -> down=%s; Q again -> %s/%s, swing=%s, hold %.1f (want binos/binos, swing=false, hold 1.0, up=false; true, 1.0; melee/bat, true, 0.0)" % [in_hand, lowered, player.slot, player.current_weapon(), player.can_attack(), player.binos.hold_k])
	player.force_input = false
	player.autopilot = was_auto
	_log("AUTOTEST hide seeker kit: you red uniform and binoculars=%s (%d surfaces), %s caught: in jail, out of uniform=%s, a hider %s binoculars but no uniform=%s; held up=%s, view %.0f -> %.0f deg, can swing with them up=%s, the wheel: %dx, down again=%s, view back %.0f, can swing=%s (want true, 1+, true, true, true, about a quarter, false, 5, true, the same, true)" % [kit.call(player), shells, d0.display_name, hs.is_jailed(d0) and not Uniform.worn(d0.model), h.display_name if h else "-", h != null and not Uniform.worn(h.model) and is_instance_valid(h.binos), up, fov0, fov_up, swing_up, z5, not player.binos.up(), player.cam.fov, player.can_attack()])
	_log("AUTOTEST hide tag: %s (want true: true, true, true, false; false; true; \"YOU SPOTTED <name> / On the seekers' map for 2 s\")" % tag_txt)

## Hide & Seek's thrown bat (Pete, 11 Dec: "right click should throw the bat ... it should glow for you to automatically
## picking it up again before people able to use it again (ensure it's not too easy to hit someone throwing it)"):
## a throw 8° wide of a hider 4.5 m off (0.63 m wide; the pen faces the boundary hedge 6.4 m away) misses, the bat lies
## glowing and you've nothing to swing or throw till you walk over it; a throw on target (lobbed over the drop) catches;
## one left lying comes back by itself
## (Pete, 14 Dec) the jail: the caught stand in it; a free hider's punches on its lock (fighter.gd _melee) break it at the
## tenth and everyone walks free, a moment out of reach, the breaker +2 each; a dented lock mends left alone
func _jail_checks(hs: Node) -> void:
	var jl: Node3D = hs.jail
	var n_in: int = hs.jailed.size()
	var inside: int = hs.jailed.filter(func(f): return jl.inside(f.global_position)).size()
	var held: bool = hs.jailed.all(func(f): return hs.penned(f) and not hs.holds(f))
	await _jail_play_checks(hs)
	var h: Node = hs.hiders()[0]
	for c in h.get_children():   # (it stands still for it)
		if c.has_method("hide_spot_now"):
			c.process_mode = Node.PROCESS_MODE_DISABLED
	h.in_move = Vector2.ZERO
	var far_swing: bool = h.can_attack() and not hs.glass_ahead(h)   # (a window right in front is the one other thing a hider can punch, 16 Dec)
	var st: Vector3 = jl.lock_stand()
	var lp: Vector3 = jl.lock_pos()
	var face: float = atan2(lp.x - st.x, lp.z - st.z)
	h.place(st + Vector3.UP * 0.05, face)
	await _wait(0.3)
	var at: bool = hs.at_lock(h)
	var near_swing: bool = h.can_attack()
	var rescuer: String = _rescue_checks(hs)
	# nine punches: dented, still shut
	var hits0: int = hs.lock_hits
	for i in 9:
		h.place(st + Vector3.UP * 0.05, face)
		h.fire_t = 0.0
		h._attack()
		await _wait(0.04)
	var dents: int = jl.hits
	var still: bool = hs.jailed.size() == n_in and jl.locked()
	await _eye_snap("hide_05_lock.png", st + jl.fwd() * 2.2 + jl.global_basis.x * 0.8 + Vector3.UP * 1.6, lp)
	for i in 50:   # left alone, it mends
		jl.tick(0.1)
	var mended: int = jl.hits
	# ten: it breaks, everyone out, out of reach a moment, the news on screen
	var news0: int = hud.news_shown
	var out: Array = hs.jailed.duplicate()
	for i in 10:
		h.place(st + Vector3.UP * 0.05, face)
		h.fire_t = 0.0
		h._attack()
		await _wait(0.04)
	await _wait(0.3)
	var free: bool = hs.jailed.is_empty() and out.all(func(f): return hs.hiders().has(f) and not jl.inside(f.global_position))
	var safe: bool = not out.is_empty() and not hs.catchable(player, out[0])
	var opened: bool = jl.open_k > 0.3 and not jl.locked()
	var break_news: String = hud.news_last if hud.news_shown > news0 else "-"
	await _eye_snap("hide_06_jailbreak.png", jl.global_position + jl.fwd() * 6.0 + jl.global_basis.x * 2.5 + Vector3.UP * 2.4, jl.global_position + Vector3.UP * 1.0)
	hs.tick(hs.SAFE_T + 0.1)
	var reach_again: bool = out.is_empty() or hs.catchable(player, out[0])
	for i in 40:
		jl.tick(0.1)
	var shut: bool = jl.locked() and jl.hits == 0
	var glass: String = await _hider_glass_check(hs, h)
	for c in h.get_children():
		if c.has_method("hide_spot_now"):
			c.process_mode = Node.PROCESS_MODE_INHERIT
	_log("AUTOTEST hide hider punches glass (Pete, 16 Dec: \"Yes, let them\"): %s" % glass)
	_log("AUTOTEST hide jail: %d caught in it, %d inside its bars, held=%s, rescue rules: %s; a hider far off can swing=%s, at its lock=%s and can=%s; 9 punches: dents %d (counted %d), still shut=%s; left 5 s it mended to %d; the 10th: all %d free outside=%s, out of reach=%s, door open=%s, news \"%s\"; %.0f s on catchable again=%s; shut with a new lock=%s (want 2+, all, true, ok, false, true, true, 9, 9, true, under 9, true, true, true, \"... BROKE THE JAIL OPEN / n hiders free again\", true, true)" % [n_in, inside, held, rescuer, far_swing, at, near_swing, dents, hs.lock_hits - hits0, still, mended, out.size(), free, safe, opened, break_news, hs.SAFE_T, reach_again, shut])

## (Pete, 16 Dec: "Everyone should be able to run punch or smash their way through glass which would shatter all over
## the floor then disappear after a few seconds") a bot runs at an upright pane that isn't one of the house's windows
## (those break at a walk as well, mansion_features.gd) and goes through it; its shards are thrown on ahead, across the
## floor, and are all gone a few seconds later
func _glass_run_check() -> String:
	var wins := {}
	for w in level.windows:
		if w.body != null:
			wins[w.body] = true
	var picks: Array = []   # [pane, its centre, the floor 3 m off it, the way in], the house's own windows last
	var pick: Array = []
	for pass_i in 2:
		for b in level.find_children("*", "StaticBody3D", true, false):
			if picks.size() >= 6:
				break
			if not (b as Node).has_meta("glass") or not game.glass_whole(b) or (b as Node).has_meta("rebuild") or (b as Node).has_meta("rail") or wins.has(b) != (pass_i == 1):
				continue
			var cs := (b as Node).get_child(0) as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D):
				continue
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			if sz.y < 0.9 or minf(sz.x, sz.z) > 0.3:
				continue   # (upright panes)
			var c: Vector3 = cs.global_position
			var foot: float = c.y - sz.y * 0.5
			var nrm := Vector3.RIGHT if sz.x < sz.z else Vector3.BACK
			for sgn in [1.0, -1.0]:
				# standing on a floor at its foot 3 m off it, with floor at the same height on the far side (not a drop, and
				# not a glass floor panel: that breaks under you), and nothing between
				var at: Vector3 = c + nrm * sgn * 3.0
				var fl := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, foot + 0.5, at.z), Vector3(at.x, foot - 0.6, at.z), 1))
				if not fl or absf(fl.position.y - foot) > 0.35 or (fl.collider as Node).has_meta("glass"):
					continue
				var beyond: Vector3 = c - nrm * sgn * 2.0
				var fl2 := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(beyond.x, foot + 0.5, beyond.z), Vector3(beyond.x, foot - 0.6, beyond.z), 1))
				if not fl2 or absf(fl2.position.y - foot) > 0.35 or (fl2.collider as Node).has_meta("glass"):
					continue
				var lo := Vector3(c.x, foot + 0.5, c.z)
				var clear := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(fl.position + Vector3.UP * 0.5, lo, 1))
				var back := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(fl2.position + Vector3.UP * 0.5, lo, 1))
				if clear and clear.collider == b and back and back.collider == b:
					picks.append([b, c, fl.position, -nrm * sgn])
					break
	var made: StaticBody3D = null
	if picks.is_empty():   # (no pane in the house a bot can run straight at, the railings left out: one put up on the lawn)
		var s0: Dictionary = level.spawns[0]
		var yaw := float(s0.yaw)
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var at := Vector3(float(s0.x), float(s0.y), float(s0.z))
		made = StaticBody3D.new()
		made.set_meta("glass", true)
		var cs0 := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.4, 2.6, 0.08)
		cs0.shape = bx
		made.add_child(cs0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bx.size
		mi.mesh = bm
		made.add_child(mi)
		level.add_child(made)
		made.global_position = at + fwd * 3.0 + Vector3.UP * 1.3
		made.rotation.y = yaw
		picks.append([made, made.global_position, at, fwd])
	var bot: Node = null
	for f in game.fighters:
		if f != player and f.alive:
			bot = f
			break
	if bot == null:
		return "no bot to run (want one)"
	var brains: Array = bot.get_children().filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("brain.gd"))
	for n in brains:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var runs0: int = bot.glass_runs
	var t0 := Time.get_ticks_msec()
	var dir := Vector3.ZERO
	var tries := 0
	for pk in picks:   # (the first whose run gets there: a chair or a step can be in the way of one)
		pick = pk
		tries += 1
		dir = pick[3]
		bot.place(pick[2] + Vector3.UP * 0.05, atan2(dir.x, dir.z))
		await _wait(0.3)
		runs0 = bot.glass_runs
		t0 = Time.get_ticks_msec()
		for i in 60:   # 1 s, running straight at it
			bot.in_move = Vector2(0, 1)
			await get_tree().physics_frame
		bot.in_move = Vector2.ZERO
		if not game.glass_whole(pick[0]):
			break
	var broke: bool = not game.glass_whole(pick[0])
	var drawn: bool = (pick[0] as Node).get_children().any(func(k): return k is MeshInstance3D and (k as MeshInstance3D).visible)
	var past: float = (bot.global_position - (pick[1] as Vector3)).dot(dir)
	var mine: Array = game._shard_born.keys().filter(func(sh): return int(game._shard_born[sh]) >= t0)   # (this pane's: bots break others meanwhile)
	var out: int = mine.size()
	await _wait(1.6)
	var ahead := 0
	var far := 0.0
	for sh in mine:
		var d: Vector3 = (sh as Node3D).global_position - (pick[1] as Vector3)
		far = maxf(far, Vector2(d.x, d.z).length())
		if d.dot(dir) > 0.0:
			ahead += 1
	await _snap("glass_run_floor.png")
	await _wait(game.SHARD_LIFE + game.SHARD_GO + 0.3 - 1.6)
	var left: int = mine.filter(func(sh): return game._shard_born.has(sh) and int(game._shard_born[sh]) < t0 + 1500).size()
	for n in brains:
		n.process_mode = Node.PROCESS_MODE_INHERIT
	var where := "(a test pane on the lawn)" if made != null else "(not a window)" if not wins.has(pick[0]) else "(a window)"
	if made != null:
		game.broken_glass.erase(made)
		made.queue_free()
	return "a bot ran at a pane %s (try %d of %d): broken=%s by its run=%s, its glass still drawn=%s, now %.1f m past it; shards %d out, %d of them on ahead, the furthest %.1f m off; %.1f s on, %d of them left (want true, true, false, past 0, 24 to 56, most, over 1.5, 0)" % [where, tries, picks.size(), broke, bot.glass_runs > runs0, drawn, past, out, ahead, far, game.SHARD_LIFE + game.SHARD_GO + 0.3, left]

## (Pete, 16 Dec: "Railings stay solid") the glass railings: a bot running into one, a shot and a punch leave it whole
## (Pete, 18 Dec: the parachute, fighter.gd chute_*) off the Mansion's front roof at a run: it opens on the way down,
## the fall eases to CHUTE_SINK, it flies on and folds once you land; a jump on the lawn never opens it; nor does a
## throw high into the air (a pad's); dropped from high up it opens, and Crouch cuts it away for the rest of the fall
func _chute_check() -> String:
	var out: Array = []
	var o0: int = player.chute_opens
	player.place(Vector3(24, 11.7, -24.5), PI)
	player.velocity = Vector3.ZERO
	await _wait(0.4)
	Input.action_press("move_forward")
	await _wait(0.25)
	Input.action_press("jump")
	await _wait(0.15)
	Input.action_release("jump")
	var sink := 0.0
	var t_open := -1.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000:
		await get_tree().physics_frame
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if player.chute_on and t_open < 0.0:
			t_open = t
		if player.chute_on and t > t_open + 0.8:
			sink = maxf(sink, -player.velocity.y)
		if player.chute_opens > o0 and player.is_on_floor():
			break
	Input.action_release("move_forward")
	var landed: bool = player.is_on_floor()
	await _wait(1.0)
	out.append("off the roof: opened %d, %.1f s in, falling at most %.1f m/s once open, landed=%s, folded=%s, put away=%s (want 1, about 1.5, under 5, true, true, true)" % [player.chute_opens - o0, t_open, sink, landed, not player.chute_on, not player.chute.visible])
	# a jump on the lawn
	o0 = player.chute_opens
	player.place(Vector3(10, 0.2, -30), PI)
	await _wait(0.4)
	Input.action_press("jump")
	await _wait(0.15)
	Input.action_release("jump")
	await _wait(1.2)
	var lawn: int = player.chute_opens - o0
	# thrown high from the lawn, as a pad would (about 12 m up)
	player.velocity = Vector3(0, 30, 0)
	await _wait(2.6)
	var thrown: int = player.chute_opens - o0 - lawn
	out.append("a jump on the lawn opened it %d times, a throw 12 m up %d (want 0, 0)" % [lawn, thrown])
	# dropped from 30 m, then cut away
	o0 = player.chute_opens
	var c0: int = player.chute_cuts
	player.place(Vector3(10, 30, -30), PI)
	player.velocity = Vector3.ZERO
	await _wait(1.2)
	var was_on: bool = player.chute_on
	var ce := InputEventAction.new()   # (a press, as the key's: crouch is read from its event)
	ce.action = "crouch"
	ce.pressed = true
	Input.parse_input_event(ce)
	Input.action_press("crouch")
	await _wait(0.1)
	var cu := InputEventAction.new()
	cu.action = "crouch"
	Input.parse_input_event(cu)
	Input.action_release("crouch")
	var fast := 0.0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and not player.is_on_floor():
		await get_tree().physics_frame
		fast = maxf(fast, -player.velocity.y)
	if player.crouching:
		player._set_crouch(false)
	out.append("dropped from 30 m: open=%s; cut away %d, opened again %d, fell at up to %.0f m/s, landed=%s (want true, 1, 0, over 10, true)" % [was_on, player.chute_cuts - c0, player.chute_opens - o0 - 1, fast, player.is_on_floor()])
	return "; ".join(out)
func _rail_check() -> String:
	var rails: Array = level.find_children("*", "StaticBody3D", true, false).filter(func(b): return (b as Node).has_meta("rail"))
	var pick: Array = []
	for b in rails:
		if not pick.is_empty():
			break
		var cs := (b as Node).get_child(0) as CollisionShape3D
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var c: Vector3 = cs.global_position
		var foot: float = c.y - sz.y * 0.5
		var nrm := Vector3.RIGHT if sz.x < sz.z else Vector3.BACK
		for sgn in [1.0, -1.0]:
			var at: Vector3 = c + nrm * sgn * 3.0
			var fl := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, foot + 0.5, at.z), Vector3(at.x, foot - 0.6, at.z), 1))
			if not fl or absf(fl.position.y - foot) > 0.35 or (fl.collider as Node).has_meta("glass"):
				continue
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(fl.position + Vector3.UP * 0.5, Vector3(c.x, foot + 0.5, c.z), 1))
			if hit and hit.collider == b:
				pick = [b, c, fl.position, -nrm * sgn]
				break
	if pick.is_empty():
		return "%d railings, none to run at (want one)" % rails.size()
	var bot: Node = null
	for f in game.fighters:
		if f != player and f.alive:
			bot = f
			break
	var brains: Array = bot.get_children().filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("brain.gd"))
	for n in brains:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var dir: Vector3 = pick[3]
	bot.place(pick[2] + Vector3.UP * 0.05, atan2(dir.x, dir.z))
	await _wait(0.3)
	for i in 60:
		bot.in_move = Vector2(0, 1)
		await get_tree().physics_frame
	bot.in_move = Vector2.ZERO
	var near: float = (bot.global_position - (pick[1] as Vector3)).dot(dir)
	var ran: bool = game.glass_whole(pick[0])
	game.hit_world(pick[0], pick[1], -dir, dir, 40.0)   # a shot
	var shot: bool = game.glass_whole(pick[0])
	bot.fire_t = 0.0
	bot._attack()   # a punch or swing, right up against it
	await _wait(0.2)
	var punched: bool = game.glass_whole(pick[0])
	for n in brains:
		n.process_mode = Node.PROCESS_MODE_INHERIT
	return "%d railings; a bot ran into one and stopped %.1f m short of it: whole=%s; shot: whole=%s; swung at: whole=%s (want 40 or so, under 1, true, true, true)" % [rails.size(), -near, ran, shot, punched]

## (Pete, 16 Dec: hiders' punches break windows again) a free hider faced at a whole pane can punch and breaks it; the
## same hider faced at a plain wall can't punch, and nobody near is touched by a hider's punch
func _hider_glass_check(hs: Node, h: Node) -> String:
	var pane: Node3D = null
	var spot := Vector3.ZERO
	var yaw := 0.0
	for b in level.find_children("*", "StaticBody3D", true, false):
		if pane != null:
			break
		if not (b as Node).has_meta("glass") or not game.glass_whole(b) or (b as Node).has_meta("rebuild") or (b as Node).has_meta("rail"):
			continue
		var c: Vector3 = (b as Node3D).global_position   # (a pane's body sits at the origin, its shape where the pane is)
		for sh in (b as Node).get_children():
			if sh is CollisionShape3D:
				c = (sh as Node3D).global_position
				break
		if c.y > 8.0:
			continue   # (the ground floor's)
		for k in 8:   # stand 1.6 m off it, round it, where the floor is and the eye's ray meets it
			var a: float = TAU * k / 8.0
			var at := c + Vector3(sin(a), 0, cos(a)) * 1.6
			var dn := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 3.0, 1)
			var fl := get_world_3d().direct_space_state.intersect_ray(dn)
			if not fl:
				continue
			h.place(fl.position + Vector3.UP * 0.05, a + PI)
			await get_tree().physics_frame
			await get_tree().physics_frame
			if hs.glass_ahead(h):
				pane = b
				spot = fl.position + Vector3.UP * 0.05
				yaw = a + PI
				break
	if pane == null:
		return "no pane to try (want one)"
	if h.lying:   # (a hider bot may be lying flat at its spot: up to punch)
		h.set_lying(false, true)
		await _wait(0.6)
	var can: bool = h.can_attack()
	var hp0: Array = game.fighters.map(func(f): return f.hp)
	h.fire_t = 0.0
	h._attack()
	await _wait(0.1)
	var broke: bool = not game.glass_whole(pane)
	var hurt: int = 0
	for i in game.fighters.size():
		if game.fighters[i].hp < hp0[i]:
			hurt += 1
	h.place(spot, yaw)
	await _wait(0.1)
	var wall_swing: bool = h.can_attack() and not hs.at_lock(h)
	return "a pane in front=true, can punch=%s, broken by one punch=%s, anyone hurt %d; the broken pane: can punch=%s (want true, true, true, 0, false)" % [can, broke, hurt, wall_swing]

## (Pete, 15 Dec: "something to do while standing in jail") two in jail: each has a bat; 3 hits on the other leave them
## up, the 4th downs them, up again 2 s later; a swing at the bars clangs and the jail calls (a bot goes for the lock
## sooner); a used stun comes back in jail and can be thrown from it; the binoculars can be taken there
func _jail_play_checks(hs: Node) -> void:
	if hs.jailed.size() < 2:
		_log("AUTOTEST hide jail play: only %d in jail (want 2+)" % hs.jailed.size())
		return
	var a: Node = hs.jailed[0]
	var b: Node = hs.jailed[1]
	var jl: Node3D = hs.jail
	var bats: bool = a.has_bat and b.has_bat and a.current_weapon() == "bat"
	var swing: bool = a.can_attack()
	# a faces b from 1.2 m, inside
	var c: Vector3 = jl.global_position + Vector3.UP * 0.12
	var side: Vector3 = jl.global_basis.x
	a.place(c - side * 0.6, atan2(side.x, side.z))
	b.place(c + side * 0.6, atan2(side.x, side.z))
	await _wait(0.2)
	var k0: int = hs.knockdowns
	var downs: Array = []
	for i in 4:
		a.place(c - side * 0.6, atan2(side.x, side.z))
		b.place(c + side * 0.6, atan2(side.x, side.z))
		b.velocity = Vector3.ZERO
		a.fire_t = 0.0
		a._attack()
		await _wait(0.05)
		downs.append(b.downed)
	await _eye_snap("hide_07_jail_bonk.png", jl.global_position + jl.fwd() * 4.2 + side * 1.6 + Vector3.UP * 2.2, jl.global_position + Vector3.UP * 0.6)
	await _wait(1.3)
	var still_down: bool = b.downed
	await _wait(1.0)
	var up_again: bool = not b.downed and b.alive
	# the bars: a faces the back wall from 0.7 m
	var back: Vector3 = -jl.fwd()
	a.place(c + back * (jl.W * 0.5 - 0.7), atan2(back.x, back.z))
	await _wait(0.1)
	var cl0: int = hs.clangs
	var un0: int = hs.clangs_unheard
	var wait0: float = hs.rescue_wait()
	a.fire_t = 0.0
	a._attack()
	var clanged: bool = hs.clangs == cl0 + 1 and hs.calling()
	# (Pete, 16 Dec) only the hiders hear it: with you seeking, a quiet one
	var hush_ok: bool = (hs.clangs_unheard == un0 + 1) == hs.seekers.has(player)
	var wait1: float = hs.rescue_wait()
	hs.call_t = 0.0
	# the stun: used, back after a minute in jail, thrown from it
	a.stuns = 0
	hs._stun_t.erase(a)
	hs._tick_stuns(20.0)
	var waiting: float = hs.stun_wait(a)
	hs._tick_stuns(41.0)
	var back_in: bool = a.has_stun
	var st0: int = game.gadgets.stuns.size()
	a.place(c, atan2(jl.fwd().x, jl.fwd().z))
	var thrown: bool = a.use_stun() and game.gadgets.stuns.size() == st0 + 1
	if thrown:   # (taken back before it goes off: the checks after want nobody stunned)
		var sg: Dictionary = game.gadgets.stuns.pop_back()
		(sg.mesh as Node).queue_free()
	# the binoculars
	a.select_slot("binos")
	await _wait(0.6)
	var binos: bool = a.slot == "binos" and not a.can_attack()
	a.select_slot("melee")
	await _wait(0.6)
	_log("AUTOTEST hide jail play: bats in jail=%s, can swing=%s; 4 hits on %s: down after each %s, knockdowns +%d, still down at 1.4 s=%s, up at 2.4 s=%s; the bars: clang + calling=%s, heard only by hiders=%s (you seeking=%s), a bot goes for the lock after %.0f s -> %.0f s; stun: back in %.0f s, back after 60 s in jail=%s, thrown from jail=%s; binoculars in jail=%s (want true, true; [false, false, false, true], 1, true, true; true, true, either, 20 -> 10; 40, true, true; true)" % [bats, swing, b.display_name, str(downs), hs.knockdowns - k0, still_down, up_again, clanged, hush_ok, hs.seekers.has(player), wait0, wait1, waiting, back_in, thrown, binos])

## (Pete, 15 Dec: bots break the jail less often, and not while a seeker's by it) with everyone in the same frame: a
## seeker by the jail, so none goes however long they've been in; the seekers away, one goes; a seeker back before it
## gets there, it turns back, and none goes for RESCUE_REST after. Returns "ok" or what went wrong.
func _rescue_checks(hs: Node) -> String:
	var keep: Array = []
	for s in hs.seekers:
		keep.append([s, s.global_position, s.yaw])
	var far := Vector3.INF
	var far_d := 0.0
	for sp in level.spawns:
		var p := Vector3(float(sp.x), float(sp.y) + 0.05, float(sp.z))
		if p.distance_to(hs.jail.global_position) > far_d:
			far_d = p.distance_to(hs.jail.global_position)
			far = p
	hs.rescuer = null
	hs._rescue_rest = 0.0
	hs._jail_t = 0.0
	player.place(hs.pen + Vector3.UP * 0.05, hs.pen_yaw)   # (you by the jail: guarding)
	hs._tick_jail(hs.RESCUE_WAIT + 5.0)
	var guarded_none: bool = hs.rescuer == null and hs.jail_guarded()
	for s in hs.seekers:
		s.place(far, 0.0)
	hs._tick_jail(0.1)
	var r: Node = hs.rescuer
	var sent: bool = r != null and hs.rescues_sent > 0
	if r:   # (it's far from the jail: a seeker turns up there first)
		r.place(far + Vector3(2, 0, 0), 0.0)
	player.place(hs.pen + Vector3.UP * 0.05, hs.pen_yaw)
	var turns0: int = hs.rescue_turns
	hs._tick_jail(0.1)
	var turned: bool = hs.rescuer == null and hs.rescue_turns == turns0 + 1
	for s in hs.seekers:
		s.place(far, 0.0)
	hs._tick_jail(5.0)
	var rested: bool = hs.rescuer == null
	hs._tick_jail(hs.RESCUE_REST)
	var again: bool = hs.rescuer != null
	for k in keep:
		(k[0] as Node).place(k[1], k[2])
	hs.rescuer = null
	_log("AUTOTEST hide rescue: guarded, none sent after %.0f s=%s; unguarded one sent=%s (%s); a seeker back, it turned back=%s; none for a while after=%s; then one again=%s (want true, true, a name, true, true, true)" % [hs.RESCUE_WAIT + 5.0, guarded_none, sent, r.display_name if r else "-", turned, rested, again])
	return "ok" if guarded_none and sent and turned and rested and again else "FAILED"

func _bat_throw_checks(hs: Node, d0: Node, d1: Node) -> void:
	var bt: Node = hs.bats
	# (14 Dec: the pen's by the jail in the middle of the map now, indoors on the Mansion) the way from it with 6 m clear
	# at chest and lob height either side of the line and level floor 4.5 m out, nearest the way the pen faces
	var yaw_t: float = hs.pen_yaw
	var space := get_world_3d().direct_space_state
	for i in 24:
		var yw: float = hs.pen_yaw + (float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)) * TAU / 24.0
		var dv := Vector3(sin(yw), 0, cos(yw))
		var ok := true
		for hy in [1.1, 1.6, 2.3]:
			for sw in [-0.6, 0.0, 0.6]:
				var o: Vector3 = hs.pen + Vector3.UP * float(hy) + dv.cross(Vector3.UP) * float(sw)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dv * 6.5, 1 | 2, [player.get_rid()])).is_empty():
					ok = false
		var fl := space.intersect_ray(PhysicsRayQueryParameters3D.create(hs.pen + dv * 4.5 + Vector3.UP, hs.pen + dv * 4.5 + Vector3.DOWN, 1))
		if ok and not fl.is_empty() and absf(float(fl.position.y) - hs.pen.y) < 0.2:
			yaw_t = yw
			break
	var ahead := Vector3(sin(yaw_t), 0, cos(yaw_t))
	var side := Vector3.UP.cross(ahead)
	var h: Node = hs.hiders()[0]
	var brain: Node = null   # (the hider stands still for it: a bot would see you 4.5 m off and run)
	for c in h.get_children():
		if c.has_method("hide_spot_now"):
			brain = c
	if brain:
		brain.process_mode = Node.PROCESS_MODE_DISABLED
	h.in_move = Vector2.ZERO
	player.place(hs.pen + Vector3(0, 0.05, 0), yaw_t)
	player.teleported()
	await _wait(0.8)
	h.place(player.global_position + ahead * 4.5 + Vector3.UP * 0.05, player.yaw + PI)
	await _wait(0.5)
	var aim_at := func() -> Vector3:
		var at: Vector3 = h.global_position + Vector3.UP * 1.1
		var e: Vector3 = player.eye_pos()
		var t: float = Vector2(at.x - e.x, at.z - e.z).length() / bt.SPEED
		return (at + Vector3.UP * (0.5 * bt.GRAV * t * t) - e).normalized()
	# wide: 8 degrees off to the side
	var t0: int = bt.thrown
	var threw: bool = hs.throw_bat(player, (aim_at.call() as Vector3).rotated(Vector3.UP, deg_to_rad(8.0)))
	await _wait(1.6)
	var missed: bool = not hs.is_jailed(h)
	var lies: Vector3 = bt.bat_down(player)
	var glow := false
	for b in bt.bats:
		glow = glow or (b.light != null and is_instance_valid(b.light))
	var empty: bool = not player.has_bat and not player.can_attack() and not hs.throw_bat(player)
	if lies != Vector3.INF:
		await _eye_snap("hide_04_bat_glow.png", lies + Vector3(1.6, 1.4, 1.2), lies)
	# walk over it: back in your hands
	if lies != Vector3.INF:
		player.place(lies + Vector3.UP * 0.1, player.yaw)
		player.teleported()
	await _wait(0.4)
	var back: bool = player.has_bat and bt.bat_of(player) == null
	_log("AUTOTEST hide bat throw: thrown=%s, 8 deg wide at 4.5 m caught=%s; it lies glowing=%s at %s; nothing to swing or throw meanwhile=%s; walked over it: back in hand=%s (picked up %d) (want true, false, true, a spot, true, true, 1)" % [threw, not missed, glow, str(lies), empty, back, bt.taken_back])
	# on target, lobbed over the drop: caught
	player.place(hs.pen + Vector3(0, 0.05, 0), yaw_t)
	player.teleported()
	h.place(player.global_position + ahead * 4.5 + Vector3.UP * 0.05, player.yaw + PI)
	await _wait(0.7)
	var c0: int = bt.throw_catches
	hs.throw_bat(player, aim_at.call())
	await _wait(1.2)
	var hit: bool = hs.is_jailed(h) and bt.throw_catches == c0 + 1
	if brain:
		brain.process_mode = Node.PROCESS_MODE_INHERIT
	# left lying, it comes back by itself
	for b in bt.bats:
		b.t = bt.BACK_T + 1.0
	await _wait(0.2)
	_log("AUTOTEST hide bat throw: on target at 4.5 m caught %s=%s; left lying, came back by itself=%s (came back %d); thrown %d (want true, true, 1+, 2)" % [h.display_name, hit, player.has_bat and bt.bats.is_empty(), bt.came_back, bt.thrown - t0])
	# (where the covers went, for the review)
	var cv: Node = hs.covers
	while cv != null and not cv.done:
		await get_tree().process_frame
	_log("AUTOTEST hide covers: %d drapes, %d lean-tos, %d roof cabanas, built in %.1f ms over frames, the most in one %.1f ms, hiding spots %d, in the bots' sight layer=%s (want some, some, 3 on the Mansion, -, under 12, the sum, true)" % [cv.drapes if cv else 0, cv.tents if cv else 0, cv.cabanas if cv else 0, cv.build_ms if cv else 0.0, cv.worst_ms if cv else 0.0, hs.cover_spots().size(), cv != null and not cv.sheets.is_empty() and (cv.sheets[0]._body.collision_layer & (1 << 6)) != 0])
	if cv == null:
		return
	# (for Pete's review) each kind from the room or the lawn: empty, then with a hider in it, then one pressed on the
	# cloth (it bulges); and whether a bot seeker sees either
	var k := 0
	for kind in ["drape", "tent", "cabana"]:
		for s in cv.sheets:
			if s.kind != kind:
				continue
			var out: Vector3 = s.face
			var across := Vector3.UP.cross(out)
			var eye: Vector3 = s.middle + out * 5.0 + across * 1.6 + Vector3.UP * 0.7
			var look: Vector3 = s.middle + Vector3.UP * 0.1
			await _eye_snap("hide_05_%s_a_empty.png" % kind, eye, look)
			var hider: Node = hs.hiders()[0] if not hs.hiders().is_empty() else null
			if hider == null:
				break
			var hbrain: Node = null   # (held still: a live bot walks off to its own spot)
			for ch in hider.get_children():
				if not ch is Node3D and ch.get_script() != null:   # (its brain: a bot's, or a test dummy's, which strafes)
					hbrain = ch
					ch.process_mode = Node.PROCESS_MODE_DISABLED
			hider.in_move = Vector2.ZERO   # (and not still walking where its brain last pushed it)
			hider.in_jump = false
			hider.place(s.spot, atan2(out.x, out.z))
			hider.teleported()
			await _wait(0.4)
			var seer: Node = d0
			seer.place(s.middle + out * 5.0 + Vector3.UP * -0.95, atan2(-out.x, -out.z))
			seer.teleported()
			await _wait(0.3)
			var q := PhysicsRayQueryParameters3D.create(seer.eye_pos(), hider.global_position + Vector3.UP * 1.4, 1 | (1 << 6))
			var hidden: bool = not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
			var off: float = (hider.global_position as Vector3).distance_to(s.spot)
			seer.place(hs.pen + Vector3(0, 0.05, 0) - ahead * 1.5, seer.yaw)
			await _eye_snap("hide_05_%s_b_hider_in.png" % kind, eye, look)
			hider.place(s.spot + out * 0.55, atan2(out.x, out.z))   # right up against the cloth
			hider.teleported()
			await _wait(0.5)
			await _eye_snap("hide_05_%s_c_pressed.png" % kind, eye, look)
			if hbrain:
				hbrain.process_mode = Node.PROCESS_MODE_INHERIT
			_log("AUTOTEST hide covers: a %s at %v, a hider in it (%.2f m from its spot) hidden from a seeker 5 m out=%s (want under 0.3, true)" % [kind, s.global_position, off, hidden])
			k += 1
			break

## (Pete, 11 Dec: "Show me all the different hiding spots before publish on all maps"; "covers_tour": true, with
## "mode": "hide", "bots": false and the map) every sheet and cover on this map, numbered: a picture of each from where
## a seeker would come at it, a map from above with their numbers, and all the pictures on one sheet
## (shots/covers_<map>_NN.png, covers_<map>_map.png, covers_<map>_all.png)
func _covers_tour(kinds: Array = []) -> void:   # (kinds: only those pictured, e.g. ["cabana"]; the map shows all)
	var cv: Node = game.hide_seek.covers
	if cv == null:
		_log("AUTOTEST covers tour: no covers on this map")
		return
	while not cv.done:
		await get_tree().process_frame
	var mp := String(level.map)
	var map_name := String(level.text("name")).to_upper()
	var sp := player.get_world_3d().direct_space_state
	var capl := CanvasLayer.new()
	capl.layer = 120
	add_child(capl)
	var cap := Label.new()
	cap.position = Vector2(36, 24)
	cap.add_theme_font_size_override("font_size", 50)
	cap.add_theme_color_override("font_color", Color.WHITE)
	cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	cap.add_theme_constant_override("outline_size", 14)
	capl.add_child(cap)
	var n: int = cv.sheets.size()
	var files: Array = []
	for i in n:
		var s: Node = cv.sheets[i]
		if not kinds.is_empty() and not kinds.has(s.kind):
			continue
		var out: Vector3 = s.face   # (a drape's into its room, a lean-to's out from its wall, a cabana's to the roof's middle)
		var side := Vector3.UP.cross(out)
		# the eye: a little off to one side, as far out as it can stand with a clear view of the whole sheet (nothing
		# solid between it and either end or the middle, and not inside a hedge or a wall)
		var from: Vector3 = s.middle + Vector3.UP * 0.6
		var eye := Vector3.INF
		var probe := PhysicsShapeQueryParameters3D.new()
		var ball := BoxShape3D.new()
		ball.size = Vector3(0.6, 1.4, 0.6)   # (where someone stands: from the eye down 1.4 m, not over a garden wall)
		probe.shape = ball
		var solid := 0xFFFF & ~(2 | 4 | 64)   # (anything but people and the sheets themselves)
		probe.collision_mask = solid
		for dist in ([4.8, 3.8, 3.0, 2.2] if s.kind == "drape" else [5.5, 4.5, 3.5, 2.6]):
			for deg in [15.0, -15.0, 30.0, -30.0, 0.0, 45.0, -45.0]:
				var e: Vector3 = from + out.rotated(Vector3.UP, deg_to_rad(deg)) * float(dist)
				probe.transform = Transform3D(Basis(), e + Vector3.DOWN * 0.45)
				if not sp.intersect_shape(probe, 1).is_empty():
					continue
				var under := sp.intersect_ray(PhysicsRayQueryParameters3D.create(e, e + Vector3.DOWN * 2.1, solid))
				if under.is_empty():   # (standing on something, not over a drop)
					continue
				var seen := true
				for k in [-1.6, 0.0, 1.6]:
					for lift in [0.0, -0.75]:   # (its middle and its hem: no low garden wall in front either)
						if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(e, s.middle + side * float(k) + Vector3.UP * float(lift), solid)).is_empty():
							seen = false
					if not seen:
						break
				if seen:
					eye = e
					break
			if eye != Vector3.INF:
				break
		if eye == Vector3.INF:
			eye = from + out * 2.2
		var up: bool = level.site == null and s.global_position.y > 3.0   # (the Mansion's first floor)
		var what := ("window drape, " + ("upstairs" if up else "downstairs")) if s.kind == "drape" else ("roof cabana" if s.kind == "cabana" else ("lean-to, upstairs terrace" if up else "lean-to"))
		cap.text = "%s  ·  %d / %d  ·  %s" % [map_name, i + 1, n, what.to_upper()]
		var f := "covers_%s_%02d.png" % [mp, i + 1]
		await _eye_snap(f, eye, s.middle + Vector3.UP * 0.2)
		files.append(f)
		_log("AUTOTEST covers tour: %d %s at %v, facing %v, seen from %.1f m" % [i + 1, s.kind, s.global_position, out, eye.distance_to(s.middle)])
	# the map from above: each one a dot and its number (gold the drapes, blue the lean-tos), over the roofs
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var pts: Array = [game.hide_seek.pen]
	for s in cv.sheets:
		pts.append(s.global_position)
	for sw in level.spawns:
		pts.append(Vector3(float(sw.x), 0.0, float(sw.z)))
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var mid := (lo + hi) * 0.5
	var size := (maxf(hi.y - lo.y, (hi.x - lo.x) * 9.0 / 16.0) + 24.0) * 1.15
	mid.y -= size * 0.07   # (room at the top for the title: north is up)
	var mpp := size / 900.0   # metres a pixel
	var marks := Node3D.new()
	add_child(marks)
	for i in n:
		var s: Node = cv.sheets[i]
		var col := Color(1.0, 0.78, 0.2) if s.kind == "drape" else (Color(1.0, 0.42, 0.38) if s.kind == "cabana" else Color(0.3, 0.75, 1.0))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		mat.albedo_color = col
		mat.render_priority = 10
		var dot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 11.0 * mpp
		sm.height = 22.0 * mpp
		dot.mesh = sm
		dot.material_override = mat
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marks.add_child(dot)
		dot.global_position = Vector3(s.global_position.x, 80.0, s.global_position.z)
		var lb := Label3D.new()
		lb.text = str(i + 1)
		lb.font_size = 96
		lb.outline_size = 26
		lb.pixel_size = (34.0 / 96.0) * mpp
		lb.no_depth_test = true
		lb.render_priority = 11
		lb.outline_render_priority = 10
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.modulate = Color.WHITE
		marks.add_child(lb)
		lb.global_position = dot.global_position + Vector3(0, 1, 0) + Vector3(22.0 * mpp, 0, 0)
	var pen_dot := MeshInstance3D.new()   # (the pen, where the seekers count: white)
	var pm := SphereMesh.new()
	pm.radius = 8.0 * mpp
	pm.height = 16.0 * mpp
	pen_dot.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.no_depth_test = true
	wm.render_priority = 10
	pen_dot.material_override = wm
	marks.add_child(pen_dot)
	pen_dot.global_position = Vector3(game.hide_seek.pen.x, 80.0, game.hide_seek.pen.z)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 1.0
	cam.far = 400.0
	add_child(cam)
	cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(mid.x, 160.0, mid.y))
	cam.current = true
	var hud_was: bool = hud.visible
	hud.visible = false
	cap.text = "%s  ·  %d HIDING SPOTS" % [map_name, n]
	var key := Label.new()
	key.position = Vector2(40, 92)
	key.add_theme_font_size_override("font_size", 32)
	key.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	key.add_theme_constant_override("outline_size", 10)
	key.text = "gold: window drapes   ·   blue: lean-tos   ·   " + ("coral: roof cabanas   ·   white: the pen" if cv.cabanas > 0 else "white: the pen, where the seekers count")
	capl.add_child(key)
	await _wait(0.4)
	await _snap("covers_%s_map.png" % mp)
	hud.visible = hud_was
	cam.queue_free()
	marks.queue_free()
	capl.queue_free()
	_log("AUTOTEST covers tour: %s, %d drapes, %d lean-tos and %d roof cabanas, %d pictures, built in %.0f ms over frames, the most in one %.1f ms (spots turned down: %s)" % [map_name, cv.drapes, cv.tents, cv.cabanas, files.size(), cv.build_ms, cv.worst_ms, str(cv.why)])
	# every picture on one sheet, four across
	if DisplayServer.get_name() == "headless" or files.is_empty():
		return
	var tw := 480
	var th := 270
	var cols := 4
	var rows := ceili(float(files.size()) / cols)
	var all := Image.create(cols * tw, rows * th, false, Image.FORMAT_RGB8)
	all.fill(Color(0.07, 0.07, 0.09))
	for k in files.size():
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://shots/" + String(files[k])))
		if im == null:
			continue
		im.convert(Image.FORMAT_RGB8)
		im.resize(tw - 4, th - 4, Image.INTERPOLATE_LANCZOS)
		all.blit_rect(im, Rect2i(0, 0, tw - 4, th - 4), Vector2i((k % cols) * tw + 2, (k / cols) * th + 2))
	all.save_png(ProjectSettings.globalize_path("res://shots/covers_%s_all.png" % mp))

## Hide & Seek ("hide_seek" in the autotest file, with "mode": "hide"; plan_modes.md §2), with your team seeking round 1:
## the set-up (two teams of 4, your team at the pen, the other hiding, only speed boosts out, no stars or shop), the
## counting seeker held still on a black screen, no damage, a bat hit catching (jail, points, the feed's line), hiders
## unable to swing, points for time hidden, the round won by catching everyone, round 2 with the teams swapped and you
## hiding, a stun back after a minute, HERE THEY COME!!, the round won by the clock, and the match's end after round 4
func _hide_checks() -> void:
	var hs: Node = game.hide_seek
	var lines: Array = []
	game.feed_msg.connect(func(t: String, _m: bool) -> void: lines.append(t))
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	await _wait(0.3)
	# the start screen's Start as row (Pete, 13 Dec): since the teams (14 Dec) whether your team seeks first
	var role_was: String = Settings.hide_role
	var teams_was: Array = hs.teams.duplicate(true)
	var picks := {}
	var sizes_ok := true
	for role in ["seeker", "hider", "random"]:
		Settings.hide_role = role
		var yours := 0
		for i in 40:
			hs.make_teams()
			if hs.team_of(player) == 0:
				yours += 1
			if (hs.teams[0] as Array).size() != hs.TEAM_N or (hs.teams[1] as Array).size() != hs.TEAM_N:
				sizes_ok = false
		picks[role] = yours
	hs.teams = teams_was
	var r2_you: bool = (hs.teams[1] as Array).has(player) != (hs.teams[0] as Array).has(player)   # (on one team only)
	Settings.hide_role = role_was
	var row_seen := {}
	if true:   # (15 Dec: the start screen's rows come out one by one; with the rows above chosen)
		menu.choose_all()
		for m in ["hide", "king"]:
			Settings.mode = m
			menu.refresh_start()
			row_seen[m] = menu.row_shown("hide_role")
		Settings.mode = "hide"
		menu.refresh_start()
	_log("AUTOTEST hide start as: your team seeks first, of 40: seeker %d, hider %d, random %d; teams %d v %d every time=%s, you on one team=%s; row shown %s (want 40, 0, some, true, true, hide true king false)" % [picks.seeker, picks.hider, picks.random, hs.TEAM_N, hs.TEAM_N, sizes_ok, r2_you, str(row_seen)])
	# your team seeks first (round 1 again with the teams the other way round if not)
	if not hs.is_seeker(player):
		hs.teams.reverse()
		hs.round_i = 0
		hs._next_round()
	await _wait(0.4)
	var guns_out: int = game.pickups.filter(func(p): return String(p.kind) != "boost").size()
	var boosts: int = game.pickups.filter(func(p): return String(p.kind) == "boost").size()
	var at_pen: bool = player.global_position.distance_to(hs.pen) < 3.0
	var far: Array = hs.hiders().filter(func(f): return f.global_position.distance_to(hs.pen) > 8.0)
	var kit_ok: bool = player.has_bat and player.stuns == 0 and hs.hiders().all(func(f): return not f.has_bat and f.stuns == 1 and f.gun_id == "")
	_log("AUTOTEST hide jail: at %v facing %.0f deg, the pen at its door %.1f m off" % [hs.jail.global_position, rad_to_deg(hs.jail.rotation.y), hs.pen.distance_to(hs.jail.global_position)])
	_log("AUTOTEST hide setup: %s, pen at %v, round %d phase %s, seekers %d (you=%s, at the pen=%s), hiders %d (%d 8 m+ from the pen), kit right=%s, boosts out %d, other pickups out %d, stars %d, shop open=%s, no red ring over anyone=%s (want 1 hide 4 true true 4 4 true, some, 0, 0, false, true)" % [level.map, hs.pen, hs.round_i, hs.phase, hs.seekers.size(), hs.is_seeker(player), at_pen, hs.hiders().size(), far.size(), kit_ok, boosts, guns_out, game.stars.size(), game._pad != null, game.fighters.all(func(g): return not g.get_children().any(func(n): return n is MeshInstance3D and n.mesh is TorusMesh))])
	# held while counting: pushing forward and turning don't move you; the black screen counts
	player.autopilot = true
	var p0: Vector3 = player.global_position
	var y0: float = player.yaw
	player.in_move = Vector2(0, 1)
	player.yaw += 1.0
	await _wait(0.8)
	var moved: float = player.global_position.distance_to(p0)
	var turned: float = absf(wrapf(player.yaw - y0, -PI, PI))
	player.in_move = Vector2.ZERO
	var veil: bool = hud._count_veil.visible
	var counted: int = int(hud.counted)
	var can_swing: bool = player.can_attack()
	await _snap("hide_01_counting.png")
	_log("AUTOTEST hide counting: moved %.2f m, turned %.2f rad, black screen=%s, seconds counted %d, can swing=%s, clock %s (want under 0.2, under 0.05, true, 1+, false, 0:09 or so: you seek, so 10 s)" % [moved, turned, veil, counted, can_swing, game.clock_text()])
	# the hunt
	hs.phase_t = 0.02
	await _wait(0.2)
	var hunt: bool = hs.phase == "seek" and absf(hs.phase_t - hs.SEEK_T) < 1.0 and not hud._count_veil.visible
	# no damage at all
	var d0: Node = hs.hiders()[0]   # (one of the other team)
	var hp0: float = d0.hp
	var fin: bool = d0.take_damage(500.0, player)
	await _wait(0.05)
	var no_dmg: bool = not fin and d0.hp == hp0 and d0.alive and not d0.downed
	_log("AUTOTEST hide hunt: started=%s (%s), a 500 hit on a hider hurt=%s (want true, 2:00, false)" % [hunt, game.clock_text(), not no_dmg])
	# a hider can't swing, a seeker can
	var hider_swing: bool = d0.can_attack()
	player.place(hs.pen + Vector3(0, 0.05, 0), hs.pen_yaw)
	await _wait(0.3)
	var seeker_swing: bool = player.can_attack()
	# caught by your bat: no damage, off to jail at once (Pete, 14 Dec), the news big on screen (Pete, 15 Dec), the feed's
	# line logged but not shown
	d0.place(player.global_position + player.forward() * 1.3 + Vector3.UP * 0.05, player.yaw + PI)
	await _wait(0.4)
	var news0: int = hud.news_shown
	player.in_fire = true
	await _wait(0.25)
	player.in_fire = false
	await _wait(0.3)
	var caught: bool = hs.is_jailed(d0) and hs.jail.inside(d0.global_position) and not hs.is_seeker(d0) and d0.has_bat and not hs.hiders().has(d0)
	var found_line: String = ""
	for l in lines:
		if String(l).contains(" found "):
			found_line = l
	var catch_news: String = hud.news_last if hud.news_shown > news0 else "-"
	var news_cards: int = hud._news_box.get_child_count() if not hud.news_last_side else -1   # (-1: it went on the right, not the middle)
	await _snap("hide_02a_found_news.png")
	_log("AUTOTEST hide catch: a hider can swing=%s, you can=%s; your bat caught %s=%s (in jail, inside its bars, the jail's bat in hand (Pete, 15 Dec), not counted hidden), hurt=%s, found %d, feed \"%s\" logged, feed lines shown %d; news \"%s\", cards up %d (want false, true, true, false, 1, \"You found ...\", 0, \"YOU FOUND <name> / Off to jail · 3 still hiding\", 1)" % [hider_swing, seeker_swing, d0.display_name, caught, d0.hp < hp0, int(hs.found.get(player, 0)), found_line, hud._feed.get_child_count(), catch_news, news_cards])
	await _binos_checks(hs, d0)
	var seeker_on_seeker: bool = hs.catchable(player, d0)
	# a hider lying flat is caught the same (Pete, 10 Dec: hold crouch to lie flat)
	d0.place(player.global_position - player.forward() * 3.0 + Vector3.UP * 0.05, d0.yaw)
	var d1: Node = hs.hiders()[0]
	d1.place(player.global_position + player.forward() * 1.5 + Vector3.UP * 0.05, player.yaw + PI)
	await _wait(0.4)
	var d1_flat: bool = d1.set_lying(true)
	await _wait(0.4)
	var d1_pose: String = d1.model._state if d1.model else "-"
	player.in_fire = true
	await _wait(0.25)
	player.in_fire = false
	await _wait(0.3)
	_log("AUTOTEST hide lying catch: %s lay flat=%s (pose %s), your bat caught them=%s, up again=%s (want true, prone, true, true)" % [d1.display_name, d1_flat, d1_pose, hs.is_jailed(d1), not d1.lying])
	await _bat_throw_checks(hs, d0, d1)
	# (Pete, 15 Dec) the players' list as two teams, yours blue on top, theirs red under a gap; no points or found
	await _wait(0.35)
	var rows_ok := true
	var shown := [0, 0]
	for k in 2:
		for r in hud._team_rows[k]:
			if not (r.plate as Control).visible:
				continue
			shown[k] += 1
			if (r.name as Label).get_theme_color("font_color") != (hs.TEAM_BLUE if k == 0 else hs.TEAM_RED):
				rows_ok = false
	var you_top: bool = not (hud._team_rows[0] as Array).is_empty() and (hud._team_rows[0][0].name as Label).text == String(player.display_name)
	var heads_txt: String = "%s %s %s / %s %s %s" % [hud._team_heads[0].name.text, hud._team_heads[0].role.text, hud._team_heads[0].wins.text, hud._team_heads[1].name.text, hud._team_heads[1].role.text, hud._team_heads[1].wins.text]
	_log("AUTOTEST hide scoreboard: teams shown=%s, rows %d + %d, names in team colours=%s, you first=%s, heads \"%s\", points and found columns hidden=%s, the old list hidden=%s (want true, 4 + 4, true, true, \"BLUE TEAM SEEKING  ·  YOU 0 / RED TEAM HIDING 0\", true, true)" % [hud._team_box.visible, shown[0], shown[1], rows_ok, you_top, heads_txt, not hud._head_score.visible and not hud._head_k.visible, hud._lb_rows.all(func(r): return not (r.plate as Control).visible)])
	_log("AUTOTEST hide in jail: you can catch one in jail=%s (want false)" % seeker_on_seeker)
	await _snap("hide_02b_scoreboard.png")
	await _jail_checks(hs)
	await _eye_snap("hide_02_jail.png", hs.jail.global_position + hs.jail.fwd() * 5.5 + hs.jail.global_basis.x * 2.0 + Vector3.UP * 2.6, hs.jail.global_position + Vector3.UP * 1.2)
	# everyone caught: your team (seeking) wins the round (Pete, 15 Dec: the team's round is the score)
	for f in hs.hiders():
		hs.catch(f, player)
	await _wait(0.1)
	var mt: int = hs.team_of(player)
	_log("AUTOTEST hide round 1: all in jail -> %s (%s), rounds your team %d theirs %d, card \"%s\" / \"%s\", catches %d, in jail %d, decided=%s (want card seekers, 1 0, YOUR TEAM WINS THE ROUND, ...Rounds: your team 1 · theirs 0, 7 (with the 3 again after the jailbreak), 4, false)" % [hs.phase, hs.round_win, hs.team_wins(mt), hs.team_wins(1 - mt), hud._msg_title, hud._msg_sub.replace("\n", " | "), hs.catches, hs.jailed.size(), hs.decided()])
	await _snap("hide_03_round_card.png")
	# round 2: the teams swap, you hide with your teammates, the other team seeks; fresh spots
	var r1_seekers: Array = hs.seekers.duplicate()
	hs.phase_t = 0.02
	await _wait(0.3)
	var r2_seek: Node = hs.first_seeker
	var swapped: bool = hs.seekers.size() == hs.TEAM_N and hs.seekers.all(func(f): return not r1_seekers.has(f)) and r1_seekers.all(func(f): return not hs.is_seeker(f))
	var at_pen_n: int = hs.seekers.filter(func(f): return f.global_position.distance_to(hs.pen) < 4.0).size()
	var r2: bool = hs.round_i == 2 and hs.phase == "hide" and swapped and at_pen_n == hs.TEAM_N and not hs.is_seeker(player) and not player.has_bat and player.stuns == 1
	player.autopilot = false
	await _wait(0.6)
	await _snap("hide_04_hider_hud.png")
	var p2: Vector3 = player.global_position
	_log("AUTOTEST hide round 2: round %d %s, the teams swapped=%s, seekers at the pen %d, you hide=%s, bat %s, stun %d, black screen=%s, you at %v (want 2 hide, true, 4, true, false, 1, false)" % [hs.round_i, hs.phase, swapped, at_pen_n, not hs.is_seeker(player), player.has_bat, player.stuns, hud._count_veil.visible, p2])
	_log("AUTOTEST hide round 2 ok=%s" % r2)
	var kits: int = game.fighters.filter(func(f): return Uniform.worn(f.model)).size()
	var binos_n: int = game.fighters.filter(func(f): return is_instance_valid(f.binos)).size()
	_log("AUTOTEST hide round 2 kit: you out of the uniform, binoculars kept=%s; a seeker in it with them=%s; in uniform %d, with binoculars %d (want true, true, 4, 8)" % [not Uniform.worn(player.model) and is_instance_valid(player.binos), Uniform.worn(r2_seek.model) and is_instance_valid(r2_seek.binos), kits, binos_n])
	# your stun back a minute after it's thrown (Pete, 14 Dec), not while you've got it; the HUD says how long
	var badge_full: bool = hud._stun_icon.visible and hud._stun_ready
	var gadget_line: bool = hud._gadget_lbl.visible
	player.stuns = 0
	hs._tick_stuns(30.0)
	var half: float = hs.stun_wait(player)
	await _wait(0.15)
	var badge_back := "%s, %.0f s" % [hud._stun_icon.visible and not hud._stun_ready, hud._stun_back]
	await _snap("hide_04b_stun_badge.png")
	hs._tick_stuns(30.5)
	var back: bool = player.stuns == 1
	var backs0: int = hs.stun_backs
	hs._tick_stuns(61.0)
	_log("AUTOTEST hide stun back: 30 s after throwing it %.0f s to go, back after 60 s=%s, none extra while held=%s; the badge lit while held=%s, filling while it comes back=%s; the yellow key line shown=%s (want 30, true, true, true, \"true, 30 s\", false)" % [half, back, player.stuns == 1 and hs.stun_backs == backs0, badge_full, badge_back, gadget_line])
	# HERE THEY COME!! fills the screen as the hunt starts, for a hider (Pete, 14 Dec)
	var shouts0: int = hud.shouts
	await _lie_checks()
	# the clock runs out with hiders left: they win it, +5 each
	hs.phase_t = 0.02
	await _wait(0.2)
	await _snap("hide_05_here_they_come.png")
	_log("AUTOTEST hide shout: HERE THEY COME!! as the hunt started=%s, up=%s, %d words (want true, true, 3)" % [hud.shouts == shouts0 + 1, hud._shout.visible, hud._shout_words.size()])
	# (Pete, 15 Dec) the hunt's last 20 s: everyone still hiding flashes on the minimap, the news says so, seeker bots go
	await _wait(2.4)   # (the shout gone)
	var news_r0: int = hud.news_shown
	hs.phase_t = hs.REVEAL_T - 1.0
	await _wait(1.2)
	_log("AUTOTEST hide reveal: on at %.0f s=%s, news \"%s\", on the right (not about you)=%s (want true, \"20 SECONDS LEFT / Everyone still hiding shows on the map\", true; the seeker bots' chase is in the bots match's line)" % [hs.REVEAL_T, hs.revealing(), hud.news_last if hud.news_shown > news_r0 else "-", hud.news_last_side])
	await _snap("hide_06_reveal.png")
	# best of 3: settled at 2 rounds won, else after round 3
	var w_was: Array = hs.wins.duplicate()
	var ri_was: int = hs.round_i
	hs.wins = [1, 1]
	var d_2: bool = hs.decided()
	hs.round_i = 3
	var d_3: bool = hs.decided()
	hs.wins = [2, 0]
	hs.round_i = 2
	var d_20: bool = hs.decided()
	hs.wins = w_was
	hs.round_i = ri_was
	_log("AUTOTEST hide best of 3: 1-1 after round 2 settled=%s, after round 3=%s, 2-0 after round 2=%s (want false, true, true)" % [d_2, d_3, d_20])
	# the clock runs out with hiders left (you among them): your team wins this round too, 2-0, and the match
	var left: Array = hs.hiders()
	hs.phase_t = 0.02
	await _wait(0.2)
	_log("AUTOTEST hide round 2 end: time up -> %s (%s), %d still hidden, rounds your team %d theirs %d, card \"%s\" / \"%s\" (want card hiders, 4, 2 0, YOUR TEAM WINS THE ROUND, ...that's the match)" % [hs.phase, hs.round_win, left.size(), hs.team_wins(mt), hs.team_wins(1 - mt), hud._msg_title, hud._msg_sub.replace("\n", " | ")])
	hs.phase_t = 0.02
	await _wait(0.4)
	var fell_ok := true
	for f in game.fighters:
		if not f.alive:
			fell_ok = false
	# the winning team wins: the one with more rounds; the podium's top is its best; the other way round when they're ahead
	var wt: int = hs.winning_team()
	var t_ok: bool = wt == mt and hs.team_of(game.winner) == wt
	hs.wins = [0, 0]
	hs.wins[1 - mt] = 2
	var flip: bool = hs.winning_team() == 1 - mt and not hs.won_by(player) and hs.team_of(hs.best()) == 1 - mt
	hs.wins = w_was
	hs.wins[mt] = 2
	_log("AUTOTEST hide team win: the winning team is yours and the winner's=%s, you won=%s, title \"%s\"; the other team ahead: they win=%s (want true, true, YOUR TEAM WINS, true)" % [t_ok, hs.won_by(player), hud._win_title.text, flip])
	_log("AUTOTEST hide match: state %s, winner %s (best %s), how \"%s\", rounds done %d, anyone eliminated=%s, standings %s (want won, the same, \"won as a team, 2 rounds to 0\", 2, false)" % [game.state, game.winner.display_name if game.winner else "-", hs.best().display_name, game.how_won(), hs.rounds_done, not fell_ok, ", ".join(game.standings().map(func(f): return "%s %s found %d" % [f.display_name, "blue" if hs.team_col(f) == hs.TEAM_BLUE else "red", int(hs.found.get(f, 0))]))])
	_log("AUTOTEST hide feed: %s" % [str(lines)])
	# (Pete, 16 Dec: "all winners on an even platform ... no 1st/2nd") the win screen: the winning team on one stage, all
	# at one height, no numbers on it, and no place column in the standings
	await _wait(PODIUM_AFTER + 1.6)
	var team_w: Array = game.fighters.filter(func(g): return hs.team_of(g) == hs.winning_team())
	var on_stage: Array = podium._stands.map(func(s): return (s.get_child(0) as Node).get("id")) if podium else []
	var level_ok: bool = podium != null and podium._stands.all(func(s): return absf((s as Node3D).position.y - podium._stands[0].position.y) < 0.01)
	var numbers: int = podium.find_children("*", "Label3D", true, false).size() if podium else -1
	var places: int = 0
	if win_screen and win_screen._root:
		for l in win_screen._root.find_children("*", "Label", true, false):
			if (l as Label).text.is_valid_int() and int((l as Label).text) >= 1 and int((l as Label).text) <= 8 and l.get_parent() is GridContainer and (l as Label).get_index() % 3 == 0:
				places += 1
	if podium:
		await _snap("hide_09_team_win.png")
	_log("AUTOTEST hide win screen: team stage=%s, on it %d of the winning team's %d (%s), all level=%s, numbers on it %d, place numbers in the standings %d (want true, 4 of 4, true, 0, 0)" % [podium != null and podium._team, on_stage.size(), team_w.size(), ", ".join(on_stage), level_ok, numbers, places])
	_end_podium()

## lying flat yourself, by the real crouch key (Pete, 10 Dec: "for this mode, if you hold crouch, you should be able to
## lay down flat too"): down to a crouch at once, flat after the hold, crawling, no swing; a tap up to a crouch, jump
## right up; and with Crouch set to Hold, a double tap held lies you flat and letting go gets you up
func _lie_checks() -> void:
	var hold_was: bool = Settings.crouch_hold
	Settings.crouch_hold = false
	_crouch_key(true)
	await _wait(0.15)
	var at_once: bool = player.crouching and not player.lying
	await _wait(0.45)
	var flat: bool = player.lying
	_crouch_key(false)
	await _wait(0.3)
	var still_flat: bool = player.lying
	var swing_flat: bool = player.can_attack()
	var lp0: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _wait(1.5)
	Input.action_release("move_forward")
	var crawl_v: float = Vector2(player.global_position.x - lp0.x, player.global_position.z - lp0.z).length() / 1.5
	var body_top: float = float(player._cs.position.y) + float(player._shape.radius)
	var eye: float = float(player._eye)
	var pose: String = (player.model._state + " lifted %.2f m" % float(player.model._lift)) if player.model else "-"
	await _eye_snap("hide_05_lying.png", player.global_position - player.forward() * 2.4 + player.right() * 1.8 + Vector3.UP * 1.7, player.global_position + Vector3.UP * 0.3)
	await _eye_snap("hide_06_lying_side.png", player.global_position + player.right() * 2.6 + Vector3.UP * 0.45, player.global_position + Vector3.UP * 0.25)
	await _eye_snap("hide_07_lying_side2.png", player.global_position - player.right() * 2.6 + Vector3.UP * 0.45, player.global_position + Vector3.UP * 0.25)
	_crouch_key(true)
	await _wait(0.1)
	_crouch_key(false)
	await _wait(0.2)
	var tap_up: bool = not player.lying and player.crouching
	_crouch_key(true)
	await _wait(0.6)
	_crouch_key(false)
	await _wait(0.1)
	var flat2: bool = player.lying
	Input.action_press("jump")
	await _wait(0.1)
	Input.action_release("jump")
	await _wait(0.4)
	var jump_up: bool = not player.lying and not player.crouching
	Settings.crouch_hold = true
	_crouch_key(true)
	await _wait(0.1)
	_crouch_key(false)
	await _wait(0.1)
	_crouch_key(true)
	await _wait(0.25)
	var hold_flat: bool = player.lying
	_crouch_key(false)
	await _wait(0.25)
	var hold_up: bool = not player.lying and not player.crouching
	Settings.crouch_hold = hold_was
	_log("AUTOTEST hide lie: crouched at once=%s, flat after the hold=%s, still flat let go=%s, can swing=%s, crawl %.2f m/s, eye %.2f m, body %.2f m high, pose %s; a tap: up to a crouch=%s; held again=%s, then jump: right up=%s; Crouch on Hold: a double tap held=%s, let go: up=%s (want true, true, true, false, about 0.8, about 0.5, 0.64, prone, true, true, true, true, true)" % [at_once, flat, still_flat, swing_flat, crawl_v, eye, body_top, pose, tap_up, flat2, jump_up, hold_flat, hold_up])

func _crouch_key(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = "crouch"
	ev.pressed = down
	Input.parse_input_event(ev)

## King of the Hill ("king" in the autotest file, with "mode": "king"; plan_modes.md §1): the crown on its stand, taken
## by walking into it, scoring 1 a second and 2 in the Hill, knocked off by a down (the knock counted, the one who lost
## it blocked a moment) and turning up somewhere else, off the minimap (14 Dec), taken there by someone else, knocked
## off by a death, on the minimap 10 s after that drop and still out (no going home), slipping off a king who stays put
## 20 s, the heartbeat from 80, the alarm at 90, and the win at 100
func _king_checks() -> void:
	var kg: Node = game.king
	var alarms := [0]
	game.star_alarm.connect(func(k: String) -> void:
		if k == "nine":
			alarms[0] += 1)
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	await _wait(0.4)
	var stand_ok: bool = kg.on and kg.holder == null and not kg.loose and kg.crown_at.distance_to(kg.home + Vector3.UP * (kg.STAND_H + kg.FLOAT)) < 0.01 and crown.visible
	var shop_open: bool = game._pad != null and (level.shop_spots[game.shop_i].look as Node3D).visible   # (refills only, 8 Dec)
	var hill_off_shops := true
	for h in kg.hill_spots:
		for sp in level.shop_spots:
			if Vector2(h.x - sp.pos.x, h.z - sp.pos.z).length() < kg.HILL_R + 2.0 and absf(h.y - sp.pos.y) < 3.0:
				hill_off_shops = false
	_log("AUTOTEST king setup: stand at %v (%s), crown on it=%s, %d Hill spots %s, Hill at %d, a shop open for refills=%s, no Hill spot on a shop=%s, stars out %d" % [kg.home, level.map, stand_ok, kg.hill_spots.size(), str(kg.hill_spots.map(func(p): return "(%.0f,%.0f,%.0f)" % [p.x, p.y, p.z])), kg.hill_i, shop_open, hill_off_shops, game.stars.size()])
	# (8 Dec, Pete: "We are still not keeping the guns after they go empty") your gun run dry stays in your hands and the
	# open shop fills it, as in Collection
	var was_inv: bool = player.invulnerable
	player.invulnerable = true
	player.place(game.cash_point + Vector3(0, 0.1, 6.0), 0.0)
	player.give_gun("pistol", 1)
	await _wait(0.5)
	player.autopilot = true
	player.in_fire = true
	await _wait(0.15)
	player.in_fire = false
	await _wait(0.3)
	var kept: bool = player.gun_id == "pistol" and player.ammo <= 0
	game._refilled_at.clear()   # (a refill due, whatever earlier checks did)
	var r0: int = game.refills
	player.place(game.cash_point + Vector3(0, 0.1, 0), 0.0)
	await _wait(0.5)
	_log("AUTOTEST king empty gun: kept in hand=%s, refilled at the shop=%s, now %s with %d (want true, true, pistol, %d)" % [kept, game.refills > r0, player.gun_id, player.ammo, Weapons.full("pistol")])
	player.autopilot = false
	player.invulnerable = was_inv
	player.place(kg.home + Vector3(6, 0.1, 0), 0.0)   # (away from the stand again)
	await _wait(0.3)
	var fwd := Vector3(0, 0, 1)
	player.place(kg.home - fwd * 3.2 + Vector3(0.9, 0, 0), 0.0)
	await _wait(0.5)
	await _eye_snap("king_01_stand.png", kg.home + Vector3(2.2, 1.7, -2.6), kg.home + Vector3.UP * 1.0)
	# take it
	player.place(kg.home + Vector3(0.3, 0.05, 0), 0.0)
	await _wait(0.3)
	var took: bool = kg.holder == player and player.marked and crown.holder == player
	player.place(kg.home + Vector3(6, 0.05, 0), 0.0)
	var p0: float = float(kg.pts[player])
	await _wait(2.0)
	var out_rate: float = (float(kg.pts[player]) - p0) / 2.0
	# into the Hill
	var hp: Vector3 = kg.hill_pos()
	player.place(hp + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.4)
	var in_hill: bool = kg.in_hill(player)
	p0 = float(kg.pts[player])
	await _wait(2.0)
	var hill_rate: float = (float(kg.pts[player]) - p0) / 2.0
	await _snap("king_02_in_hill_hud.png")
	await _eye_snap("king_03_hill.png", hp + Vector3(7.0, 4.5, -7.0), hp + Vector3.UP * 1.0)
	_log("AUTOTEST king scoring: took it walking in=%s, %.2f a second outside the Hill, in the Hill=%s %.2f a second (want true, 1, true, 2)" % [took, out_rate, in_hill, hill_rate])
	# knocked off by a down
	var other: Node = dummies[2]
	var k0: int = int(kg.knocks.get(other, 0))
	var m0: int = kg.moves
	player.take_damage(500.0, other)
	await _wait(0.05)
	var dropped: bool = kg.holder == null and kg.loose and not player.marked
	var t := 0.0
	while kg._flying and t < 3.0:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	# (Pete, 14 Dec) where it lands it bursts and turns up somewhere else, at random, off the minimap for 10 s
	var landed_d: float = Vector2(kg.crown_at.x - hp.x, kg.crown_at.z - hp.z).length()
	var near := INF
	for f in game.fighters:
		if f.alive:
			near = minf(near, (f.global_position as Vector3).distance_to(kg.crown_at))
	_log("AUTOTEST king knock: dropped on a down=%s, in the air %.2f s, then turned up %.1f m off (want over %.0f) and %.1f m from anyone (want over %.0f), moved once=%s, off the minimap=%s with %.1f s to go, knock counted to %s=%s" % [dropped, t, landed_d, kg.MOVE_GAP, near, kg.MOVE_CLEAR, kg.moves == m0 + 1, not kg.crown_shown(), kg.hide_left(), other.display_name, int(kg.knocks.get(other, 0)) == k0 + 1])
	await _eye_snap("king_04_loose.png", kg.crown_at + Vector3(2.4, 1.8, 2.4), kg.crown_at + Vector3.UP * 0.4)
	player.place(kg.home + Vector3(-4.0, 0.05, 0), 0.0)   # (out of the way, so it doesn't take the crown back when it gets up)
	# someone else takes it, then dies with it
	other.place(kg.crown_at + Vector3(0.2, 0.05, 0), 0.0)
	await _wait(0.3)
	var other_took: bool = kg.holder == other and other.marked
	var homes0: int = kg.homes
	var reveals0: int = kg.reveals
	var from2: Vector3 = other.global_position
	other._die(player)
	await _wait(1.6)
	var dropped2: bool = kg.holder == null and kg.loose and not kg._flying
	var moved2: float = Vector2(kg.crown_at.x - from2.x, kg.crown_at.z - from2.z).length()
	await _wait(kg.REVEAL - 1.6 - 1.0)
	var hidden_9: bool = not kg.crown_shown()
	await _wait(1.3)
	var shown_10: bool = kg.crown_shown() and kg.reveals == reveals0 + 1 and kg.shown_for() < kg.FLASH
	var stayed: bool = kg.homes == homes0 and kg.loose
	_log("AUTOTEST king hand-over: %s took it where it turned up=%s, dropped on a death=%s and moved %.1f m, off the minimap at 9 s=%s, on it (flashing) at 10.3 s=%s, still out, not gone home=%s" % [other.display_name, other_took, dropped2, moved2, hidden_9, shown_10, stayed])
	# no hiding with it: 20 s in one place outside the Hill
	if player.downed:
		player._get_up()
	await _wait(0.3)
	player.place(kg.crown_at - Vector3.UP * (kg.STAND_H + kg.FLOAT if not kg.loose else 0.0) + Vector3(0.2, 0.05, 0), 0.0)   # (where it lies now)
	await _wait(0.3)
	var spot: Vector3 = kg.home + Vector3(5, 0.05, 2)
	player.place(spot, 0.0)
	var s0: int = kg.slips
	_check_speed(4.0)
	await _wait(19.0)
	var held_19: bool = kg.holder == player
	await _wait(1.6)
	_check_speed(1.0)
	var slipped: bool = kg.slips == s0 + 1 and kg.holder == null
	_log("AUTOTEST king slip: still held at 19 s=%s, slipped off by 20.5 s=%s" % [held_19, slipped])
	# the 6-minute clock (Pete, 6 Dec): counts down, the gong at a minute left, a tie at 0:00 goes to overtime (nobody
	# wears the crown now, so nobody scores); then the clock is put back for the rest
	var clock_was: float = game.clock
	var pts_was: Dictionary = kg.pts.duplicate()
	var shown_start: String = game.clock_text()
	game.clock = kg.TIME - 59.5
	await _wait(0.2)
	var shown_59: String = game.clock_text()
	var warned: bool = kg._warned
	for f in game.fighters:
		kg.pts[f] = 10.0
	kg.pts[player] = 50.0
	kg.pts[other] = 50.0
	game.clock = kg.TIME + 0.01
	await _wait(0.2)
	var ot: bool = kg.overtime and game.state == "fight" and game.clock_text() == "OT"
	_log("AUTOTEST king clock: shown %s at %.0f s, %s with a minute left (want 1:00), the gong's warning=%s, a tie at 0:00 -> overtime and still playing=%s (want true, true)" % [shown_start, clock_was, shown_59, warned, ot])
	game.clock = clock_was
	kg.overtime = false
	kg._warned = false
	kg.pts = pts_was
	# the heartbeat from 80, the alarm at 90, the win at 100
	while kg._flying:
		await get_tree().physics_frame
	await _wait(kg.BLOCK + 0.1)
	player.place(kg.crown_at - Vector3.UP * (kg.STAND_H + kg.FLOAT if not kg.loose else 0.0) + Vector3(0.2, 0.05, 0), 0.0)
	await _wait(0.3)
	var retook: bool = kg.holder == player
	kg.pts[player] = 84.0
	await _wait(1.5)
	var beat_80: float = heartbeat.bpm
	var a0: int = alarms[0]
	kg.pts[player] = 89.6
	await _wait(1.0)
	var alarm_90: bool = alarms[0] == a0 + 1
	kg.pts[player] = 99.5
	await _wait(1.0)
	_log("AUTOTEST king end: took it back=%s, heartbeat at 84 %.0f bpm, the alarm at 90=%s, state %s, winner %s (want true, >0, true, won, You); takes %d, drops %d, moves %d, homes %d" % [retook, beat_80, alarm_90, game.state, game.winner.display_name if game.winner else "none", kg.takes, kg.drops, kg.moves, kg.homes])
	# and a win on time: the match put back into play, the most points (one ahead) when the clock runs out
	var won_100: String = game.how_won()
	game.state = "fight"
	game.winner = null
	for f in game.fighters:
		kg.pts[f] = 20.0
	kg.pts[other] = 41.0
	game.clock = kg.TIME + 0.01
	kg._tick_clock()
	_log("AUTOTEST king time: at 100 \"%s\"; at 0:00 one ahead -> state %s, winner %s, on time=%s, \"%s\" (want won, %s, true, had the most points, 41)" % [won_100, game.state, game.winner.display_name if game.winner else "none", kg.on_time, game.how_won(), other.display_name])

## the start screen's Mode and Map rows are instant (Pete, 6 Dec): Mode swaps the rules in this world (no reload), Map
## is only chosen (built when Play is pressed); then both are put back as they were
func _mode_switch_checks() -> void:
	var mode_was: String = String(Settings.mode)
	var map_was: String = String(Settings.map)
	var level_was: Node = level
	var m0: String = game.mode
	var other: String = "king" if m0 == "collection" else "collection"
	# the rows show what's built (a check's run picks its own map and mode, whatever was saved), then pressed as you would
	Settings.mode = m0
	Settings.map = level.map
	menu.show_start()
	await _wait(0.3)
	# (Hide & Seek sits between Collection and King of the Hill on the row since 10 Dec: press on till it's the other)
	var t0 := Time.get_ticks_usec()
	var ms1 := 0.0
	for k in MODES.size() + 1:   # (every mode, then Random, since 11 Dec)
		t0 = Time.get_ticks_usec()
		menu.pick_next("mode")
		ms1 =(Time.get_ticks_usec() - t0) / 1000.0
		await _wait(0.5)
		if game.mode == other:
			break
	var to_king: bool = game.mode == "king" and game.king != null and game.stars.is_empty() and game._pad != null   # (its shop is open for refills, 8 Dec)
	var to_coll: bool = game.mode == "collection" and game.king == null and game.stars.size() == game.ON_MAP and game._pad != null
	var shown: String = "%s / %s / %s" % [menu.tile_on("mode"), hud._head_score.text, hud._goal_lbl.text]
	var parts1: float = game.mode_ms
	await _snap("p5_01_start_mode_%s.png" % other)
	var ms2 := 0.0
	for k in MODES.size() + 1:   # (round the row and back to where it started; Random last since 11 Dec)
		t0 = Time.get_ticks_usec()
		menu.pick_next("mode")
		ms2 = (Time.get_ticks_usec() - t0) / 1000.0
		await _wait(0.2)
		if game.mode == m0:
			break
	await _wait(0.5)
	var back: bool = game.mode == m0 and (game.king != null) == (m0 == "king") and game.stars.size() == (game.ON_MAP if m0 == "collection" else 0)
	_log("AUTOTEST mode switch: %s -> %s in %.1f ms (the game's part %.1f ms, no reload=%s), set up=%s, shows \"%s\"; back to %s in %.1f ms (the game's part %.1f ms), set up=%s (want under 100 ms, true, true, true)" % [m0, other, ms1, parts1, level == level_was and is_instance_valid(level_was), to_king if other == "king" else to_coll, shown, m0, ms2, game.mode_ms, back])
	# (Pete, 11 Dec) Random, last on the row: it keeps the rules here till Play, then one of the modes is drawn and set up
	var row_seen: Array = [String(Settings.mode)]
	var before_r: String = game.mode
	for k in MODES.size() + 1:
		before_r = game.mode
		menu.pick_next("mode")
		await _wait(0.1)
		row_seen.append(String(Settings.mode))
		if String(Settings.mode) == "random":
			break
	var r_blurb: bool = menu.tile_on("mode") == "random"
	var r_kept: bool = game.mode == before_r
	await _snap("p5_01_start_mode_random.png")
	menu.map_picked = ""
	var r_built: bool = _build_first()
	var r_mode: String = game.mode
	var r_setup: bool = (game.king != null) == (r_mode == "king") and (game.stars.size() == game.ON_MAP) == (r_mode == "collection")
	var m_draws := {}
	for k in 300:
		var d := random_mode()
		m_draws[d] = m_draws.get(d, 0) + 1
	_log("AUTOTEST random mode: row %s; its card chosen=%s, rules kept till Play=%s; Play drew %s, set up=%s, no rebuild=%s, mode_next \"%s\"; draws in 300 %s (want ...random last, true, true; a mode, true, true, \"\"; every mode drawn)" % [str(row_seen), r_blurb, r_kept, r_mode, r_setup, not r_built, Settings.mode_next, str(m_draws)])
	# (Pete, 16 Dec) each mode card's rules card: as many lines as the countdown's rules, under the card, on the screen
	var rc_seen: Array = []
	var rc_ok := true
	var view_r := get_viewport().get_visible_rect()
	for t in menu._rows["mode"][1]:
		menu._rules_show(t, t.value)
		await _wait(0.3)
		var card: Control = menu._rules_card
		var lines: int = card.find_children("*", "Label", true, false).filter(func(l): return l.has_meta("rule")).size() if is_instance_valid(card) else -1
		var want: int = game.rules_for(t.value).size()
		var cr: Rect2 = card.get_global_rect() if is_instance_valid(card) else Rect2()
		var placed: bool = cr.position.y > (t as Control).get_global_rect().end.y and (view_r.size.x < 640.0 or view_r.encloses(cr))   # (headless runs have a window a few pixels wide)
		rc_seen.append("%s %d/%d" % [t.value, lines, want])
		rc_ok = rc_ok and lines == want and placed
		if t.value == "hide":
			await _snap("p5_01_start_rules_hide.png")
		menu._keys_last = false
		menu._rules_hide(t)
	await _wait(0.3)
	_log("AUTOTEST mode rules cards: %s, under each card and on the screen=%s, gone after=%s (want every mode's lines, true, true)" % [", ".join(rc_seen), rc_ok, not is_instance_valid(menu._rules_card)])
	Settings.mode = m0
	_switch_mode(m0)
	# Random bots (Pete, 11 Dec): a level each, at least one Easy and one Hard; back to one level for all
	var b0 := String(Settings.bots)
	set_bot_difficulty("random")
	var lv: Array = bots.map(func(f): return String(_brain(f).difficulty))
	var mixes_ok := true
	for k in 300:
		var mx := bot_mix(7)
		mixes_ok = mixes_ok and mx.size() == 7 and mx.has("easy") and mx.has("hard")
	set_bot_difficulty(b0)
	var lv_back: bool = bots.all(func(f): return String(_brain(f).difficulty) == b0)
	_log("AUTOTEST random bots: levels %s, 300 deals each with Easy and Hard=%s; back to %s for all=%s (want a mix with easy and hard, true, true)" % [str(lv), mixes_ok, b0, lv_back])
	# the snipers' zoom (Pete, 12 Dec): starts at the gun's own, notches of 1 from 2x to 6x on the wheel while aimed
	var gun0: String = player.current_weapon()
	player.give_gun("scout")
	player.select_slot("gun")
	var z_start: float = player.zoom_x()
	player.ads_k = 1.0
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var z_seen: Array = [player.scope_x]
	for k in 6:
		player._unhandled_input(wheel)
		z_seen.append(player.scope_x)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for k in 6:
		player._unhandled_input(wheel)
		z_seen.append(player.scope_x)
	var slot_kept: bool = player.slot == "gun"
	player.give_gun("reaper")
	var z_reaper: float = player.zoom_x()
	player.ads_k = 0.0
	_log("AUTOTEST sniper zoom: Kar98 starts %.0fx, the wheel went %s, still on the gun=%s; Reaper starts %.0fx (want 3 (2.5 rounded), 3 4 5 6 6 6 6 5 4 3 2 2 2, true, 5 (4.5 rounded))" % [z_start, " ".join(z_seen.map(func(z): return str(z))), slot_kept, z_reaper])
	if gun0 == "" or Weapons.is_melee(gun0):
		player.select_slot("melee")
	menu.show_start()
	await _wait(0.3)
	var omap: String = next_map()
	t0 = Time.get_ticks_usec()
	menu.pick_next("map")
	var ms3 := (Time.get_ticks_usec() - t0) / 1000.0
	await _wait(0.3)
	var picked_ok: bool = menu.map_picked == omap and menu.tile_on("map") == omap and level == level_was
	await _snap("p5_01_start_map_%s.png" % omap)
	# round the row: the maps, then Random last (Pete, 10 Dec), then back to the one built
	var seen: Array = [menu.map_picked]
	for k in LevelBuilder.Maps.ORDER.size() + 1:
		menu.pick_next("map")
		await _wait(0.1)
		seen.append(menu.map_picked)
		if menu.map_picked == "random":
			seen.append(menu.tile_on("map") == "random")
			await _snap("p5_01_start_map_random.png")
		if menu.map_picked == level.map:
			break
	var draws := {}
	for k in 200:
		var d := random_map()
		draws[d] = draws.get(d, 0) + 1
	_log("AUTOTEST map row: %s; Random draws in 200 %s (want the maps then random, true, then %s; every map drawn)" % [str(seen), str(draws), level.map])
	_log("AUTOTEST map pick: %s chosen in %.0f ms, the start screen shows it and nothing was rebuilt=%s; back to %s, nothing to build at Play=%s (want under 100 ms, true, true)" % [omap, ms3, picked_ok, level.map, not (menu.map_picked != "" and menu.map_picked != level.map)])
	Settings.mode = mode_was
	Settings.map = map_was
	Settings.save()
	menu.map_picked = ""
	menu.show_start()
	if bool(_autotest().get("map_play", false)):   # then Play with the other map chosen: built, character select opens
		Settings.mode = m0
		Settings.map = level.map
		menu.show_start()
		var r0 := Time.get_ticks_msec()
		await _read_other_map()   # (as the start screen does while you look at it)
		_log("AUTOTEST map play: the other map's files read in %d ms" % (Time.get_ticks_msec() - r0))
		Settings.set_meta("map_play_was", [mode_was, map_was])
		menu.pick_next("map")
		Settings.set_meta("map_play_t0", Time.get_ticks_msec())
		var went: bool = menu.build_first.call()
		_log("AUTOTEST map play: Play with %s chosen -> rebuilding=%s (want true; the result is in the _play log)" % [menu.map_picked, went])
		await _wait(600.0)   # (the reload ends this run's checks)

## (the checks, after a reload from Play with another map chosen) how long the build took and that character select is up
func _map_play_result() -> void:
	_log_name = _log_name.get_basename() + "_play.txt"
	var ms: int = Time.get_ticks_msec() - int(Settings.get_meta("map_play_t0"))
	Settings.remove_meta("map_play_t0")
	await _wait(1.0)
	_log("AUTOTEST map play: built %s in %d ms from Play, mode %s, screen %s, line-up running=%s (want the other map, about 3000-6500 (the first to the Valley in a session draws it the first time), as chosen, select, true)" % [level.map, ms, game.mode, menu.screen, line_up != null and line_up.running])
	_log("AUTOTEST map play: the build %d ms (steps from %d ms: %s), so %d ms before it (the old world freed)" % [load_ms, _t_start, ", ".join(load_steps), ms - load_ms - 1000])
	await _snap("p5_01_map_play_select.png")
	var was: Array = Settings.get_meta("map_play_was", [])
	if was.size() == 2:
		Settings.mode = was[0]
		Settings.map = was[1]
		Settings.save()
	_log("AUTOTEST done")
	get_tree().quit()

## (the checks, after a reload from the win screen's Next map) the other map built, straight into its match, the saved
## map left alone (the checks share Pete's settings file)
func _next_map_result() -> void:
	var was: Array = Settings.get_meta("next_map_from")
	Settings.remove_meta("next_map_from")
	await _wait(1.0)
	_log("AUTOTEST next map: from %s -> built %s in %.1f s, state %s, start screen up=%s, saved map %s (was %s); want the other map, countdown or fight, false, unchanged" % [was[0], level.map, (Time.get_ticks_msec() - int(was[2])) / 1000.0, game.state, menu.visible, Settings.map, was[1]])
	await _snap("p6_24_next_map_match.png")
	_log("AUTOTEST done")
	get_tree().quit()

## (9 Dec) every frame over 250 ms while Quit to menu reloads the scene; kept on the tree's root, so it outlives the
## old scene and the new one reads it ("quit_menu")
class QuitProbe extends Node:
	var last := 0
	var gaps: Array = []   # [ms, when it ended]
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		last = Time.get_ticks_msec()
	func _process(_dt: float) -> void:
		var now := Time.get_ticks_msec()
		if now - last > 250:
			gaps.append([now - last, now])
		last = now

## ("quit_menu", 9 Dec: Pete, "Yes, look into it", after Quit to menu took about 50 s in the Windows build) Quit to
## menu from a match with the bots in, timed by the new scene (_quit_menu_result), which loads as a player's does: the
## rules panels held and character select's line-up built
## ("rematch", 12 Dec) Play again and Quit to menu keep the world (_reset_match): a match the bots play a while, with
## glass, a prop and a felled tree broken, a gun dropped, a bullet hole, you holding 9 stars and a gun; then Play again,
## twice, and a Quit to menu. After each, the match should look as a fresh build has it, and the nodes shouldn't pile up
func _rematch_check(cfg: Dictionary) -> void:
	var fresh := _match_now()
	_log("AUTOTEST rematch: fresh build %s" % str(fresh))
	var huds: Array = [hud.get_instance_id()]
	_check_speed(float(cfg.get("speed", 3.0)))
	var rounds: int = int(cfg.get("rounds", 3))
	var kinds0 := {}   # what the nodes are after the second reset, to compare with the last (nothing should pile up)
	for n in rounds:
		await _wait(float(cfg.get("rematch_secs", 30.0)))
		var k := 0   # every fourth pane broken
		for b in level.find_children("*", "StaticBody3D", true, false):
			if (b as Node).has_meta("glass") and game.glass_whole(b):
				k += 1
				if k % 4 == 0:
					game.break_glass(b, (b as Node3D).global_position)
		if not level.props.is_empty():
			var pr: Dictionary = level.props[0]
			game.damage_prop(0, 1.0e6, (pr.box as AABB).get_center(), Vector3.FORWARD)
		if level.site and level.site.get("features") and not level.site.features.trees.is_empty():
			var tr: Dictionary = level.site.features.trees[0]
			level.site.features.hit_tree(tr.body, 1.0e6, Vector3.FORWARD, game)
		game.drop_gun(player.global_position + Vector3(1.5, 0, 0), "mp5", 10)
		game.bullet_hole(level, player.global_position + Vector3(0, 0.02, 0), Vector3.UP, "stone")
		if game.mode == "collection":
			game.add_stars(player, 9)
		player.give_gun(Weapons.random_gun(), 20)
		await get_tree().physics_frame
		var played := _match_now()
		_log("AUTOTEST rematch %d: after %.0f s of play %s" % [n + 1, game.clock, str(played)])
		var t0 := Time.get_ticks_msec()
		var last := n == rounds - 1
		if not last:
			await _play_again()
		else:
			await _on_quit_to_menu()
		var back := Time.get_ticks_msec() - t0
		await _wait(0.5)
		var now := _match_now()
		var diff := PackedStringArray()
		for key in fresh:
			if key not in ["nodes", "objects", "state", "bonus stars"] and str(now[key]) != str(fresh[key]):
				diff.append("%s %s (fresh %s)" % [key, str(now[key]), str(fresh[key])])
		huds.append(hud.get_instance_id())
		_log("AUTOTEST rematch %d: the bots' levels %s (Bots: %s)" % [n + 1, str(bots.map(func(f): return String(_brain(f).difficulty) if _brain(f) else "-")), Settings.bots])
		_log("AUTOTEST rematch %d: %s in %.2f s (the reset %d ms under the black), state %s, nodes %d (fresh %d), objects %d (fresh %d); not as fresh: %s (want none)" % [n + 1, "Quit to menu" if last else "Play again", back / 1000.0, reset_ms, game.state, now.nodes, fresh.nodes, now.objects, fresh.objects, ", ".join(diff) if diff.size() else "none"])
		if n == 1:
			kinds0 = _node_kinds()
		elif n == rounds - 2 and n > 1:
			var kinds := _node_kinds()
			var grew := PackedStringArray()
			for kd in kinds:
				if int(kinds[kd]) > int(kinds0.get(kd, 0)):
					grew.append("%s +%d" % [kd, int(kinds[kd]) - int(kinds0.get(kd, 0))])
			_log("AUTOTEST rematch: nodes that grew from reset 2 to reset %d: %s (want none)" % [n + 1, ", ".join(grew) if grew.size() else "none"])
		if not last:
			while game.state != "fight":
				await get_tree().physics_frame
	_check_speed(1.0)
	_log("AUTOTEST rematch: a new HUD each time %s, start screen %s, line-up %s, mouse free %s (want true, start, true, true)" % [huds.size() == rounds + 1 and not huds.slice(1).has(huds[0]), menu.screen, line_up != null, Input.mouse_mode == Input.MOUSE_MODE_VISIBLE])
	_log("AUTOTEST done")
	get_tree().quit()

## every node in the scene by its script's file (else its class): how many of each
func _node_kinds() -> Dictionary:
	var out := {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		var s: Script = nd.get_script()
		var k: String = s.resource_path.get_file() if s else nd.get_class()
		var par := nd.get_parent()
		var ps: Script = par.get_script() if par else null
		k += " under " + ((ps.resource_path.get_file() if ps else (String(par.name) if not String(par.name).begins_with("@") else par.get_class())) if par else "-")
		out[k] = int(out.get(k, 0)) + 1
		stack.append_array(nd.get_children())
	return out

## what a new match is: the numbers _rematch_check compares with a fresh build's
func _match_now() -> Dictionary:
	var glass := 0
	for b in level.find_children("*", "StaticBody3D", true, false):
		if (b as Node).has_meta("broken"):
			glass += 1
	var holes := 0
	for d in game._holes:
		holes += 1 if d.visible else 0
	var temp := 0
	var crates := 0
	for p in game.pickups:
		if p.temporary:
			temp += 1
		elif p.active:
			crates += 1
	var stars_out := 0
	for s in game.stars:
		stars_out += 1 if s.visible else 0
	var held := [0, 0, 0, 0, 0, 0]   # stars, kills, deaths, guns, down or out, marked
	var brains := []
	for f in game.fighters:
		held[0] += f.stars
		held[1] += f.kills
		held[2] += f.deaths
		held[3] += 1 if f.gun_id != "" else 0
		held[4] += 1 if (f.downed or not f.alive) else 0
		held[5] += 1 if f.marked else 0
		if not f.is_player or f.autopilot:
			brains.append(f.get_children().filter(func(c): return c.get_script() == BotBrain and not c.is_queued_for_deletion()).size())
	var props := 0
	for pr in level.props:
		props += 1 if float(pr.back) > 0.0 else 0
	var trees := 0
	if level.site and level.site.get("features"):
		for tr in level.site.features.trees:
			trees += 1 if int(tr.st) != 0 else 0
	return {"state": game.state, "broken glass": glass, "holes": holes, "dropped": temp, "crates": crates, "stars out": stars_out,
		"bonus stars": game.bonus.size(), "dropped stars": game.drops.size(), "held (stars kills deaths guns down marked)": held,
		"brains": brains, "props broken": props, "trees down": trees, "shut links": game.shut_links.size(),
		"clock": snappedf(game.clock, 1.0), "zip riders": ziplines.lines.filter(func(l): return l.get("rider") != null).size() if ziplines else 0,
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT))}

func _quit_menu_check(cfg: Dictionary) -> void:
	await _wait(float(cfg.get("quit_after", 20.0)))
	_log("AUTOTEST quit to menu: from a match at %.0f s; %d nodes, %d objects, %d MB, video %d MB" % [float(game.clock), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	var probe := QuitProbe.new()
	probe.name = "QuitProbe"
	get_tree().root.add_child(probe)
	_log_name = _log_name.get_basename() + "_quit.txt"
	var t0 := Time.get_ticks_msec()
	await _on_quit_to_menu()   # (12 Dec: the world kept, _reset_match)
	var back := Time.get_ticks_msec()
	await _wait(VEIL_OUT + 0.2)
	_log("AUTOTEST quit to menu: the start screen back at %.2f s (the reset %d ms under the black); state %s, menu %s, HUD shown %s, line-up %s, camera the start screen's %s, mouse free %s (want menu, start, false, true, true, true)" % [(back - t0) / 1000.0, reset_ms, game.state, menu.screen, hud.visible, line_up != null, get_viewport().get_camera_3d() != player.cam, Input.mouse_mode == Input.MOUSE_MODE_VISIBLE])
	var long := PackedStringArray()
	for g in probe.gaps:
		long.append("%.1f s ending at %.1f s" % [g[0] / 1000.0, (int(g[1]) - t0) / 1000.0])
	_log("AUTOTEST quit to menu, frames over 250 ms: %s" % (", ".join(long) if long.size() else "none"))
	probe.queue_free()
	_log("AUTOTEST quit to menu: now %d nodes, %d objects, %d MB, video %d MB" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	_log("AUTOTEST done")
	get_tree().quit()

## double stars (Pete, 4 Dec): how many spots count as hard, a pair made at one, and both taken
func _pair_checks() -> void:
	player.force_input = true
	await _wait(1.0)
	var natural: int = game.pairs   # (made at the start)
	game.pair_chance = 0.0   # (none made by the checks' own star moves)
	for nb in game.bonus:
		nb.queue_free()
	game.bonus.clear()
	var n := 0
	var hard := 0
	for i in 300:
		var p: Vector3 = game.cand_in[randi() % game.cand_in.size()]
		n += 1
		if game.hard_spot(p):
			hard += 1
	var roof_hard := 0
	for p in game.cand_roof.slice(0, 40):
		if game.hard_spot(p):
			roof_hard += 1
	# a hard spot in the house (or the Valley's ground), well away from the players
	var spot := Vector3.INF
	for t in 400:
		var p: Vector3 = game.cand_in[randi() % game.cand_in.size()]
		if game.hard_spot(p) and p.distance_to(player.global_position) > 12.0:
			spot = p
			break
	if spot == Vector3.INF:
		_log("AUTOTEST double stars: no hard spot found in %d tries (hard spots %d of %d)" % [400, hard, n])
		return
	game.add_stars(player, -player.stars)
	var s: Node = _active_stars()[0]
	s.move_to(spot)
	var made: bool = game._maybe_pair(spot, true)
	var b: Node = game.bonus[game.bonus.size() - 1] if made else null
	var apart: float = b.global_position.distance_to(spot) if b else -1.0
	if b:
		var mid: Vector3 = (spot + b.global_position) * 0.5
		var side := Vector3(b.global_position.x - spot.x, 0, b.global_position.z - spot.z).normalized().cross(Vector3.UP)
		Settings.camera_mode = "first"
		player.apply_camera_mode()
		player.place(mid + side * 2.6 + Vector3(0, 0.05, 0), 0.0)
		await _wait(0.3)
		_face(player, mid + Vector3.UP * 1.0)
		await _wait(0.3)
		await _snap("p3_04_double_star.png")
		s.active = false   # (one at a time: standing on the bonus, the other is in reach too)
		player.place(b.global_position + Vector3(0, 0.05, 0), 0.0)
		await _wait(0.3)
		var after_bonus: int = player.stars
		s.active = true
		player.place(spot + Vector3(0, 0.05, 0), 0.0)
		await _wait(0.3)
		_log("AUTOTEST double stars: hard spots %d of %d sampled (roof %d of %d), pairs at the start %d; a pair at (%.0f, %.1f, %.0f) %.1f m apart; took the bonus -> %d stars, then the other -> %d, bonus left %d, map star back later=%s (want 1, 2, 0, true)" % [hard, n, roof_hard, mini(40, game.cand_roof.size()), natural, spot.x, spot.y, spot.z, apart, after_bonus, player.stars, game.bonus.size(), game._star_wait.has(s)])
	else:
		_log("AUTOTEST double stars: no room beside the hard spot at (%.0f, %.1f, %.0f) (hard spots %d of %d)" % [spot.x, spot.y, spot.z, hard, n])
	# as it was for the star checks: the star back out, nothing held
	game._star_wait[s] = 0.01
	await _wait(0.3)
	game.add_stars(player, -player.stars)
	Settings.camera_mode = "third"
	player.apply_camera_mode()

func _star_checks() -> void:
	player.force_input = true
	game.pair_chance = 0.0   # (double stars: none beside the stars these checks take; _pair_checks tries them after)
	for b in game.bonus:
		b.queue_free()
	game.bonus.clear()
	await _wait(1.0)
	await _limit_checks()
	# 6 stars, all inside the house (ground or first floor, never the roof), spread out
	var act := _active_stars()
	var inside := true
	var gap := 1e9
	for a in act:
		var p: Vector3 = a.global_position
		if absf(p.x) > 40.0 or absf(p.z) > 27.0 or p.y > 7.0:
			inside = false
		for b in act:
			if a != b and absf(p.y - b.global_position.y) < 3.0:
				gap = minf(gap, Vector2(p.x - b.global_position.x, p.z - b.global_position.z).length())
	_log("AUTOTEST stars: %d out, all inside=%s, closest pair on a floor %.1f m" % [act.size(), inside, gap])
	# take one: it's gone for 8-14 s, then comes back at least 25 m from where it was
	var s0: Node = act[0]
	var at: Vector3 = s0.global_position
	Settings.camera_mode = "first"
	player.apply_camera_mode()
	player.place(at + Vector3(0, 0.05, -2.6), 0.0)
	await _wait(0.4)
	_face(player, at + Vector3.UP * 1.0)
	await _wait(0.3)
	await _snap("p3_01_star_first.png")
	player.place(at + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.2)
	var wait_s: float = game._star_wait.get(s0, -1.0)
	var out_now := _active_stars().size()
	game._star_wait[s0] = 0.01   # skip the wait
	await _wait(0.2)
	_log("AUTOTEST take star: you have %d, stars out %d, back in %.1f s, then %d out and that star moved %.1f m" % [player.stars, out_now, wait_s, _active_stars().size(), s0.global_position.distance_to(at)])
	# hold 10 and you can't take an 11th
	game.add_stars(player, game.STARS - player.stars)
	var s1: Node = _active_stars()[1]
	var at1: Vector3 = s1.global_position
	Settings.camera_mode = "third"
	player.apply_camera_mode()
	player.place(at1 + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.5)
	await _snap("p3_02_ten_stars_third.png")
	_log("AUTOTEST at 10: still %d, star still there=%s, marked=%s" % [player.stars, s1.active and s1.global_position == at1, player.marked])
	# a marked leader shows through walls and on the minimap
	var lead: Node = dummies[4]
	game.add_stars(lead, 8)
	_log("AUTOTEST %s at 8: marked=%s stencil=%d" % [lead.display_name, lead.marked, lead._body_mat.stencil_mode])
	player.place(Vector3(-27, 0.05, -31), 0.0)
	_face(player, lead.global_position + Vector3.UP * 1.2)
	await _wait(1.0)
	await _snap("p3_03_marked_xray_third.png")
	# down costs 2 (dropped where you fell), death costs the rest
	player.place(Vector3(-8, 0.05, -32), 0.0)
	await _wait(0.3)
	player.take_damage(150, dummies[1])
	await _wait(0.4)
	_log("AUTOTEST down: you have %d, dropped stars %d" % [player.stars, game.drops.size()])
	await _wait(0.6)
	await _snap("p3_04_dropped_stars_third.png")
	player.take_damage(40, dummies[1])
	await _wait(0.3)
	_log("AUTOTEST dead: you have %d, dropped stars %d, %s kills %d" % [player.stars, game.drops.size(), dummies[1].display_name, dummies[1].kills])
	# they lie for 5 s (Pete, 1 Dec); held here so the pick-up check after the kill-cam checks still has one
	_log("AUTOTEST dropped star life: %.1f s" % (game.drops[0].life if game.drops.size() > 0 else -1.0))
	for d in game.drops:
		d.life = 60.0
	# who got you and the kill-cam (AAA phase 6)
	await _wait(1.6)
	var dcard: Node = get_node_or_null("DeathCard")
	_log("AUTOTEST who got you: card=%s killer=%s kill-cam=%s" % [dcard != null and dcard.visible, dcard.killer.display_name if dcard and dcard.killer else "none", dcard != null and dcard._cam.current])
	# (Pete, 10 Dec) what they carry, their kills, and the head-to-head
	if dcard and dcard.killer:
		dcard.killer.mines = 2
		dcard.killer.stuns = 1
		await _wait(0.1)
		_log("AUTOTEST who got you, more: carrying '%s', kills %s, you v them %s-%s (want BAT ... 2 MINES  ·  1 STUN, %d, %d-%d)" % [dcard._kit.text, dcard._kills.text, dcard._h2h_you.text, dcard._h2h_them.text, dcard.killer.kills, int(dcard.killer.killed_by.get(player.get_instance_id(), 0)), int(player.killed_by.get(dcard.killer.get_instance_id(), 0))])
	await _snap("p6_30_who_got_you.png")
	while not player.alive:
		await get_tree().physics_frame
	await _wait(0.3)
	_log("AUTOTEST respawned: your camera back=%s, card on=%s" % [player.cam.current, dcard != null and dcard.on])
	# and by someone with a wall in the way: they show through it in white
	var behind: Node = dummies[4]
	player.shield_t = 0.0
	player.place(Vector3(-30, 0.05, -33), 0.0)
	await _wait(0.3)
	player.take_damage(150, behind)
	await _wait(0.2)
	player.take_damage(40, behind)
	await _wait(1.6)
	_log("AUTOTEST who got you through a wall: killer=%s kill-cam=%s" % [dcard.killer.display_name if dcard and dcard.killer else "none", dcard != null and dcard._cam.current])
	await _snap("p6_31_who_got_you_wall.png")
	while not player.alive:
		await get_tree().physics_frame
	await _wait(0.3)
	# pick up a dropped star
	var d0: Node = game.drops[0]
	player.place(d0.global_position + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.2)
	_log("AUTOTEST picked up a dropped star: you have %d, dropped stars left %d" % [player.stars, game.drops.size()])
	# the shops (Pete, 26 Nov): one open of four; the clock, a shot cash-in and stars taken nearby each move it
	var spots: Array = game.level.shop_spots
	_log("AUTOTEST shops: %d, open the %s one at %v" % [spots.size(), spots[game.shop_i].name, spots[game.shop_i].pos])
	# the roof shop (Pete, 3 Dec): you stand at it on the roof, and a bot's path from the front lawn reaches it
	for ri in spots.size():
		if spots[ri].name == "roof":
			game._open_shop(ri)
			player.place(game.cash_point + Vector3(0, 0.05, 0), 0.0)
			await _wait(0.5)
			var nav_map := get_world_3d().navigation_map
			var path := NavigationServer3D.map_get_path(nav_map, Vector3(0, 0.1, -32), game.cash_point, true)
			var reach: float = path[path.size() - 1].distance_to(game.cash_point) if path.size() > 0 else INF
			_log("AUTOTEST roof shop: you stand at y %.2f (roof 11.35), %.1f m from its cash point; a path from the front lawn ends %.1f m from it" % [player.global_position.y, Vector2(player.global_position.x - game.cash_point.x, player.global_position.z - game.cash_point.z).length(), reach])
			await _snap("roof_shop.png")
	var was: int = game.shop_i
	game.shop_t = 0.0
	await _wait(0.1)
	_log("AUTOTEST shop after a minute: moved=%s (now %s), clock back to %.0f s" % [game.shop_i != was, spots[game.shop_i].name, game.shop_t])
	game.add_stars(player, game.STARS - player.stars)
	var face: Vector3 = spots[game.shop_i].face
	player.place(game.cash_point + face * 12.0 + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(1.2)
	var far_cue: bool = game._pad.visible or game._glow.visible
	await _snap("p3_05a_open_shop_third.png")
	# the cue only shows close up (Pete, 30 Nov): from 12 m off nothing, at 5 m the pad and sign glow
	player.place(game.cash_point + face * 5.0 + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(1.0)
	var near_cue: bool = game._pad.visible and game._glow.visible
	_log("AUTOTEST shop cue: seen from 12 m=%s, from 5 m=%s (glow %.2f)" % [far_cue, near_cue, game._glow.light_energy])
	await _snap("p3_05b_open_shop_close.png")
	var shut: Dictionary = spots[(game.shop_i + 1) % spots.size()]
	player.place(shut.pos + shut.face * 6.7 + Vector3(0, 0.05, 0), atan2(-shut.face.x, -shut.face.z))
	await _wait(1.0)
	await _snap("p3_05c_closed_shop_close.png")
	# (5 Dec) the closed spots are outlines you walk through: walk the player into the closed kiosk's middle and see it
	# get there; the open one stays solid
	var shut_i: int = spots.find(shut)
	player.place(shut.pos + shut.face * 2.0 + Vector3(0, 0.05, 0), atan2(-shut.face.x, -shut.face.z))
	await _wait(0.2)
	var into_closed: Vector3 = player.global_position
	var walk_ray := func(sp: Dictionary) -> bool:
		var a: Vector3 = sp.pos + sp.face * 2.5 + Vector3.UP * 1.2
		return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - sp.face * 2.5, player.SHOT_MASK, [player.get_rid()])).is_empty()
	var looks: String = ", ".join(range(spots.size()).map(func(j: int) -> String: return "%s %s" % [spots[j].name, "kiosk" if (spots[j].look as Node3D).visible and not game.outlines[j].visible else ("outline" if game.outlines[j].visible and not (spots[j].look as Node3D).visible else "both/neither")]))
	_log("AUTOTEST shop outlines: %s (want the open %s a kiosk, the rest outlines); a shot or body into the closed one stopped=%s, into the open one=%s (want false, true) [%v]" % [looks, spots[game.shop_i].name, walk_ray.call(spots[shut_i]), walk_ray.call(spots[game.shop_i]), into_closed])
	player.place(game.cash_point + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(0.8)
	was = game.shop_i
	var part: float = game.cash_progress(player)
	player.shield_t = 0.0   # (just respawned: the spawn shield would stop the hit)
	player.take_damage(5, dummies[1])
	await _wait(0.1)
	_log("AUTOTEST shop cash-in shot at %.0f%%: moved=%s (now %s), hp %d" % [part * 100.0, game.shop_i != was, spots[game.shop_i].name, player.hp])
	var dm: Node = dummies[2]
	var near: Vector3 = game.cash_point + spots[game.shop_i].face * 5.0
	dm.place(near + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.2)
	game.add_stars(dm, 2)
	game.lose_stars(dm, 2)
	was = game.shop_i
	player.stars = 0
	player.place(game.drops[game.drops.size() - 1].global_position + Vector3(0, 0.05, 0), 0.0)
	await _wait(0.2)
	_log("AUTOTEST shop stars taken near it: moved=%s (now %s)" % [game.shop_i != was, spots[game.shop_i].name])
	# dying with 8 stars (Pete, 3 Dec): all lost, only 5 dropped
	dm.place(Vector3(0, 0.05, -30), 0.0)
	await _wait(0.2)
	game.add_stars(dm, 8 - dm.stars)
	var drops_before: int = game.drops.size()
	game.lose_stars(dm, dm.stars, game.DIE_DROP)
	_log("AUTOTEST dying with 8 stars: left %d, dropped %d (want 0 and 5)" % [dm.stars, game.drops.size() - drops_before])
	# (Pete, 10 Dec: "just announce kills") the feed: a star found, stars lost and a shop move say nothing now; an
	# elimination still does
	var shown: Array = []
	var on_feed := func(text: String, _mine: bool) -> void: shown.append(text)
	game.feed_msg.connect(on_feed)
	var dropped0: int = game.feed_dropped
	game.add_stars(dm, 3)
	game.lose_stars(dm, 3)
	game.move_shop("")
	game._on_died(player, dm)
	game.feed_msg.disconnect(on_feed)
	_log("AUTOTEST feed kills only: shown %s, held back %d (want just 'You eliminated %s', held back 2 or more)" % [shown, game.feed_dropped - dropped0, dm.display_name])
	# the star alarm (Pete, 3 Dec): the rooms flash at 9 and stay on at 10 until nobody has 10; the sound only at 10
	# (Pete, 4 Dec). The heartbeat (Pete, 4 Dec): silent under 8, quicker at each stage, silent again at 0
	for o in game.fighters:   # (from 0: some may still hold stars from the checks above)
		game.lose_stars(o, o.stars, 0)
	dm.place(Vector3(14, 0.05, -30), 0.0)   # (away from the stars just dropped, or it picks them up)
	await _wait(0.2)
	var al0: int = game.alarms
	var hb0: int = heartbeat.beats
	await _wait(0.3)
	var hb_quiet: bool = heartbeat.beats == hb0
	game.add_stars(dm, 8)
	await _wait(1.5)
	var bpm8: float = heartbeat.bpm
	var hb8: int = heartbeat.beats - hb0
	game.add_stars(dm, 1)
	var al9: int = game.alarms - al0
	var lit9: bool = lights.alert_on() if lights else false
	await _wait(0.5)
	var bpm9: float = heartbeat.bpm
	game.add_stars(dm, 1)
	await _wait(6.0)
	var bpm10: float = heartbeat.bpm
	var lit10: bool = lights.alert_on() if lights else false
	game.lose_stars(dm, 10, 0)
	await get_tree().physics_frame
	await _wait(0.2)
	var lit_after: bool = lights.alert_on() if lights else false
	_log("AUTOTEST star alarm: sound at 9 %d, at 10 %d, rooms flashing at 9=%s, still at 10 after 6 s=%s, after dropping to 0=%s (want 0, 1, true, true, false)" % [al9, game.alarms - al0 - al9, lit9, lit10, lit_after])
	_log("AUTOTEST heartbeat: none under 8=%s, beats in 1.5 s at 8: %d, bpm at 8 %.0f, 9 %.0f, 10 %.0f, after dropping to 0 %.0f (want true, 2, rising, 0); stars %s" % [hb_quiet, hb8, bpm8, bpm9, bpm10, heartbeat.bpm, str(game.fighters.map(func(x): return x.stars))])
	# the aim warning (Pete, 3 Dec): a dummy with a gun aiming at you from ahead, then behind, beside, then aiming away;
	# along the lawn (you face +x), so nothing stands past the grounds' edge
	var lawn := Vector3(0, 0.05, -31)
	var aim_log := []
	for c in [[Vector3(7, 0, 0), -PI / 2, "ahead"], [Vector3(-7, 0, 0), PI / 2, "behind"], [Vector3(0, 0, 4), PI, "side"], [Vector3(7, 0, 0), PI / 2, "away"]]:
		player.place(lawn, PI / 2)
		dm.place(lawn + c[0], c[1])
		dm.gun_id = "mp5"
		dm.slot = "gun"
		await _wait(0.3)
		var s: Vector4 = hud.aim_seen
		aim_log.append("%s top %d right %d bottom %d left %d" % [c[2], s.x, s.y, s.z, s.w])
	dm.gun_id = ""
	dm.slot = "melee"
	_log("AUTOTEST aim warning: %s (want ahead top, behind bottom, side right or left, away none)" % ", ".join(aim_log))
	# cash in: 10 stars, start at the shop, then 5 s anywhere in its cone (Pete, 4 Dec); the cone is up only over the
	# open shop and only meanwhile, sparkling as it fills
	game.add_stars(player, game.STARS - player.stars)
	face = spots[game.shop_i].face
	var side: Vector3 = face.cross(Vector3.UP).normalized()
	var cone_up := func(i: int) -> bool: return game.covers[i].visible and game.covers[i].get_node("Cone").process_mode != Node.PROCESS_MODE_DISABLED
	var cone_before: bool = cone_up.call(game.shop_i)
	# stepping out of the cone stops it, and the cone goes
	player.place(game.cash_point + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(0.6)
	var cone_started: bool = cone_up.call(game.shop_i)
	player.place(game.cash_point + face * 5.0 + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(0.3)
	_log("AUTOTEST shop cone: up before a cash-in=%s, once started=%s; stepped out: counting %.1f, cone up=%s (want false, true, 0.0, false)" % [cone_before, cone_started, float(game.cash_t.get(player, 0.0)), cone_up.call(game.shop_i)])
	player.place(game.cash_point + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	var t0 := Time.get_ticks_msec()
	await _wait(1.0)
	var cone_mid: float = game.covers[game.shop_i].get_meta("look").get_shader_parameter("sparkle")
	var others_up := 0
	for i in spots.size():
		if i != game.shop_i and cone_up.call(i):
			others_up += 1
	# moving about in the cone, the count carries on (the cone's inside is about the pad's size: at head height its sides
	# are 2.3 m from the middle)
	player.place(game.cash_point + side * 1.8 + Vector3(0, 0.05, 0), atan2(-face.x, -face.z))
	await _wait(0.8)
	_log("AUTOTEST shop cone sparkle: 1 s into the cash-in %.2f, other shops' cones up %d; moved 1.8 m to the side: in the cone=%s, still counting %.1f s (want about 0.2, 0, true, about 1.8)" % [cone_mid, others_up, game.in_cone(player), float(game.cash_t.get(player, 0.0))])
	await _snap("p3_05_cashing_in_third.png")
	while game.state != "won" and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().physics_frame
	_log("AUTOTEST cash in: state=%s winner=%s after %.1f s" % [game.state, game.winner.display_name if game.winner else "none", (Time.get_ticks_msec() - t0) / 1000.0])
	await _wait(1.6)
	await _snap("p3_06_victory_results.png")   # the winner's moment in the house
	# the win podium (AAA phase 6), then the same with a bot as the winner
	await _wait(PODIUM_AFTER)
	await _wait(2.2)
	_log("AUTOTEST podium: shown=%s camera=%s hud=%s, places %s" % [podium != null, podium != null and podium.cam.current, hud.visible, str(podium._stands.map(func(s): return (s.get_child(0) as Node).get("id")) if podium else [])])
	await _snap("p6_20_podium_you_win.png")
	# the results screen from the podium's RESULTS (AAA phase 6), and back
	_log("AUTOTEST win screen length: '%s' after %.0f s (want how they won · %s)" % [win_screen.how_line, float(game.clock), WinScreen.match_length(game.clock)])
	win_screen.open_results()
	await _wait(0.6)
	_log("AUTOTEST results: open=%s, you found %d, lost %d, damage %d, downs %d; top collector %s; shop moved %d" % [win_screen.page_open, stats.of(player).found, stats.of(player).lost, stats.of(player).damage, stats.of(player).downs, str(stats.best("found").map(func(x): return x.display_name if x is Node else x)), stats.shop_moves])
	await _snap("p6_22_results.png")
	win_screen.close_results()
	await _wait(0.2)
	_log("AUTOTEST results closed: back on the podium=%s" % [not win_screen.page_open and win_screen._root.visible])
	# Next map under Play again (Pete, 10 Dec); "next_map": true presses it, and the reload says how it went
	var nb: Button = null
	for b in win_screen._root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("NEXT MAP"):
			nb = b
			break
	var under: bool = nb != null and nb.get_parent() == win_screen._first.get_parent() and nb.get_index() > win_screen._first.get_index()
	_log("AUTOTEST next map: the win screen's item %s, under Play again=%s (want NEXT MAP: THE VALLEY on the Mansion, THE MANSION on the Valley; true)" % [nb.text if nb else "none", under])
	if nb:
		nb.grab_focus()
		await _wait(0.4)
		await _snap("p6_23_win_next_map.png")
		if bool(_autotest().get("next_map", false)):
			Settings.set_meta("next_map_from", [String(level.map), String(Settings.map), Time.get_ticks_msec()])
			nb.pressed.emit()
			await _wait(600.0)   # (the reload ends this run's checks)
	_end_podium()
	if not dummies.is_empty():
		var bw: Node = dummies[1]
		bw.stars = game.STARS
		_show_podium(bw)
		await _wait(3.4)
		await _snap("p6_21_podium_bot_wins.png")
		_end_podium()
		bw.stars = 0
	_log("AUTOTEST podium ended: camera back=%s hud=%s" % [player.cam.current, hud.visible])
	# and a win on the clock (15 Dec): the match put back into play, one ahead when the time runs out
	var how_cash: String = game.how_won()
	var ahead: Node = dummies[0] if not dummies.is_empty() else player
	game.state = "fight"
	game.winner = null
	game.no_limit = false
	for f in game.fighters:
		f.stars = 2
	ahead.stars = 5
	game.clock = game.TIME + 0.01
	game._tick_limit()
	_log("AUTOTEST star hunt time: a cash-in reads \"%s\"; at 0:00 one ahead -> state %s, winner %s, on time=%s, \"%s\" (want cashed in 10 stars; won, %s, true, had the most stars, 5)" % [how_cash, game.state, game.winner.display_name if game.winner else "none", game.on_time, game.how_won(), ahead.display_name])
	player.force_input = false

## (15 Dec: the guns' roles) every pickup gun's run speed and its time to down someone at full health with body shots
## at 5, 20 and 40 m, worked out from its numbers. None that needs more than one shot may down in under 0.5 s (Pete,
## 10 Dec: the slower time to kill), and none runs slower than 1.03 or faster than the bat
## bodies out of the picture aren't animated (frame rate, 15 Dec; fighter.gd _in_view): a dummy stood behind you
## stops, in front of you or at your shoulder it doesn't, and with the switch off nobody does
func _view_checks() -> void:
	var d: Node = null
	for x in dummies:
		if x.alive and not x.downed and x.model != null and x.model.tree != null:
			d = x
			break
	if d == null:
		_log("AUTOTEST view: no dummy standing with a character model")
		return
	var was_p: Vector3 = player.global_position
	var was_d: Vector3 = d.global_position
	var at: Vector3 = Vector3(-8, 0.05, -30)
	player.place(at, 0.0)
	player.pitch = 0.0
	Fighter.view_cull = true
	var got: Array = []
	for dz: float in [-14.0, 7.0, -2.0, -14.0]:   # behind you (and the camera behind you), in front, at your shoulder, behind again
		d.place(at + Vector3(0, 0, dz), 0.0)
		for i in 4:
			await get_tree().physics_frame
		got.append([d.model.seen, d.model.tree.active])
	Fighter.view_cull = false
	for i in 3:
		await get_tree().physics_frame
	var all_on := true
	for f in game.fighters:
		if f.model and f.model.tree and not (f.model.seen and f.model.tree.active):
			all_on = false
	_log("AUTOTEST view (15 Dec): a dummy 14 m behind you, 7 m in front, 2 m behind, 14 m behind again: seen and animated %s (want [false, false], [true, true], [true, true], [false, false]); with the switch off everyone animated=%s (want true)" % [str(got), all_on])
	player.place(was_p, 0.0)
	d.place(was_d, 0.0)

## faces, flinches and emotes (15 Dec, tier 2's Characters): a hit puts the hurt look on and is remembered by where it
## came from; the look goes again; your dance starts standing still, brings the camera round and ends on a hit
func _face_checks() -> void:
	var d: Node = null
	for x in dummies:
		if x.alive and not x.downed and x.model != null and x.model.tree != null:
			d = x
			break
	if d == null or player.model == null:
		_log("AUTOTEST faces: no dummy standing with a character model")
		return
	var front := Vector3(sin(d.model.body_yaw), 0.0, cos(d.model.body_yaw))
	d.model.hurt(true, front * 5.0)
	var a: Array = [d.model.face_worn(), d.model._hit_dir.snapped(Vector2(0.1, 0.1))]
	d.model.hurt(false, front.rotated(Vector3.UP, PI * 0.5) * 3.0)   # (from her left)
	var b: Vector2 = d.model._hit_dir.snapped(Vector2(0.1, 0.1))
	await get_tree().create_timer(0.9).timeout
	var gone: String = d.model.face_worn()
	var was_cam: String = Settings.camera_mode
	Settings.camera_mode = "first"   # (for this check only, not saved)
	player.apply_camera_mode()
	player.velocity = Vector3.ZERO
	for i in 3:
		await get_tree().physics_frame
	var ok: bool = player.emote_now()
	for i in 4:
		await get_tree().physics_frame
	var during: Array = [ok, player.emoting(), player.first_person(), player.model.face_worn()]
	var inv: bool = player.invulnerable
	player.invulnerable = false
	var hp0: float = player.hp
	player.take_damage(1.0, d)
	for i in 3:
		await get_tree().physics_frame
	var after: Array = [player.emoting(), player.first_person(), player.model.face_worn()]
	player.hp = hp0
	player.invulnerable = inv
	Settings.camera_mode = was_cam
	player.apply_camera_mode()
	# a wall put right in front of you: the dance's camera goes round to a side with room (16 Dec)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wc := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(6.0, 4.0, 0.2)
	wc.shape = wb
	wall.add_child(wc)
	add_child(wall)
	wall.global_transform = Transform3D(Basis(Vector3.UP, player.yaw), player.global_position + Vector3.UP * 1.5 + player.forward() * 0.7)
	for i in 3:
		await get_tree().physics_frame
	var front_room: float = player._emote_room(PI)
	var danced: bool = player.emote_now()
	for i in 60:
		await get_tree().physics_frame
	var cam_off: Vector3 = player.cam.global_position - player.global_position
	var seen := Vector2(cam_off.x, cam_off.z).length()
	_log("AUTOTEST dance at a wall (16 Dec): danced %s, room in front %.1f m, the camera went to %.0f degrees round and stands %.1f m off (want true, under 1, not 180, over 1.5)" % [danced, front_room, rad_to_deg(player._emote_turn), seen])
	player.stop_emote()
	wall.queue_free()
	var red: PackedStringArray = []   # (solid weapon materials the red through walls would paint over in the hand)
	for wid: String in WeaponModel.GUN_IDS + ["bat"]:
		for skin: String in WeaponModel.SKINS:
			var wm := WeaponModel.make(wid, skin)
			for x: MeshInstance3D in wm.find_children("*", "MeshInstance3D", true, false):
				for s in x.mesh.get_surface_count():
					var bm := x.get_active_material(s) as BaseMaterial3D
					if bm and bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and bm.stencil_mode != BaseMaterial3D.STENCIL_MODE_CUSTOM and not (wid in red):
						red.append(wid)
			wm.free()
	_log("AUTOTEST marked hands (16 Dec): weapons the red would paint over in plain sight: %s (want none)" % str(red))
	var ink: Array = []   # (the ink line: on every body, left there by the red through walls going on and off)
	for on: bool in [false, true, false]:
		d.model.set_marked(on)
		ink.append(d.model.has_ink())
	d.model.set_marked(d.marked)
	ink.append(player.model.has_ink())
	_log("AUTOTEST ink outline (15 Dec): on a dummy, marked, unmarked again, on you: %s (want all true)" % str(ink))
	_log("AUTOTEST faces and emotes (15 Dec): a heavy hit from the front: look and direction %s (want [\"hurt\", (0.0, 1.0)]); a light one from her left: %s (want (1.0, 0.0)); 0.9 s on the look is '%s' (want ''); your dance in first person: started, dancing, first person, look %s (want [true, true, false, \"happy\"]); after a hit: %s (want [false, true, \"hurt\"])" % [str(a), str(b), gone, str(during), str(after)])

## the bots' aim ahead of a moving target with a bolt or rocket, and which guns they'd swap theirs for (tier 2, 15 Dec):
## a brain of each level on a standing dummy, asked directly
func _bot_gun_checks() -> void:
	var dum: Node = dummies[0]
	var foe: Node = dummies[1]
	var was := [dum.gun_id, dum.ammo, dum.slot, dum.dmg_mul, dum.can_headshot, foe.velocity]
	var src := GDScript.new()
	src.source_code = "extends Node\nvar kind := \"gun\"\nvar id := \"\"\nvar ammo := 0\n"
	src.reload()
	var it: Node = src.new()
	var rows: PackedStringArray = []
	var swaps: PackedStringArray = []
	foe.velocity = Vector3(6, 0, 0)
	var at: Vector3 = dum.global_position + Vector3(0, 1.3, 20)
	for lvl: String in ["easy", "normal", "hard"]:
		var b := BotBrain.new()
		b.f = dum
		b.game = game
		b.set_difficulty(lvl)
		b.style = "duelist"
		var bits: PackedStringArray = []
		for gid: String in ["rocket", "crossbow", "akm"]:
			dum.give_gun(gid, 8)
			var off: Vector3 = b._lead(at, foe)
			bits.append("%s %.2f m ahead, %.2f up" % [gid, off.x, off.y])
		rows.append("%s: %s" % [lvl, ", ".join(bits)])
		var got: Array = []
		for c: Array in [["uzi", 80, "aug", 80], ["aug", 80, "uzi", 80], ["aug", 10, "uzi", 60], ["aug", 10, "uzi", 12], ["aug", 80, "aug", 80]]:
			dum.give_gun(c[0], c[1])
			it.id = c[2]
			it.ammo = c[3]
			got.append(b._wants_swap(it))
		swaps.append("%s %s" % [lvl, str(got)])
		b.free()
	it.free()
	dum.gun_id = was[0]
	dum.ammo = was[1]
	dum.slot = was[2]
	dum.dmg_mul = was[3]
	dum.can_headshot = was[4]
	dum._refresh_weapon_models()
	foe.velocity = was[5]
	_log("AUTOTEST bot aim (15 Dec): a rocket flies 20 m in %.2f s, a bolt 30 m in %.2f s (want 0.42, 0.15); at someone 20 m off running 6 m/s across: %s (want none on Easy, most of 2.5 m on Normal, all of it on Hard with a rocket; a bolt 0.6 m and its drop; bullets none)" % [
		BotBrain.flight_time(Weapons.stat("rocket"), 20.0), BotBrain.flight_time(Weapons.stat("crossbow"), 30.0), "; ".join(rows)])
	_log("AUTOTEST bot gun swaps (15 Dec), a duelist: an Uzi for an AUG, an AUG for an Uzi, a nearly spent AUG for a fuller Uzi, for a nearly spent Uzi, an AUG for an AUG: %s (want all false on Easy; true, false, true, false, false on Normal and Hard)" % "; ".join(swaps))

## the pooled effects (15 Dec, weapons/fx.gd): a streak flies and is gone, a bolt's trail stands and fades, flashes,
## rings and a blast's fire come from the ones kept (no nodes added however many go off)
func _fx_checks() -> void:
	var Fxs := preload("res://weapons/effects.gd")
	var fx: Node3D = Fxs.fx(game)
	for k: String in fx.made:
		fx.made[k] = 0
	var kept := fx.get_child_count()
	var at: Vector3 = player.global_position + Vector3(0, 1.4, 0)
	Fxs.tracer(game, at, at + Vector3(30, 0, 0))
	Fxs.tracer(game, at, at + Vector3(1, 0, 0))   # too short to see: none
	Fxs.streak(game, at, at + Vector3(3, 0, 0), Color(0.49, 1.0, 0.6, 0.6), 0.008, 0.14)
	Fxs.streak(game, at, at + Vector3(0.6, 0, 0), Color(0.49, 1.0, 0.6, 0.6), 0.008, 0.14)   # a rocket's step: none
	var flying: int = fx.live()
	await _wait(0.5)
	var left: int = fx.live()
	for i in 40:   # two guns' worth of flashes in one frame: the oldest are used again
		Fxs.muzzle_flash(game, at, Vector3.RIGHT)
	for s: String in Fxs.SURF:
		Fxs.impact_on(game, at + Vector3(2, 0, 0), Vector3.LEFT, s)
	var rings: int = fx.made.rings
	game.gadgets.explode(null, at + Vector3(25, 0, 0), 0.0, 3.4)
	await _wait(0.2)
	var burning := 0
	for c in fx.get_children():
		if c is MeshInstance3D and c.visible and (c as MeshInstance3D).mesh is SphereMesh:
			burning += 1
	await _wait(1.2)
	var showing := 0
	for c in fx.get_children():
		if (c is MeshInstance3D or c is OmniLight3D) and c.visible:
			showing += 1
	_log("AUTOTEST fx: streaks flying %d (want 2: a shot's and a bolt's trail), 0.5 s on %d (want 0); made %s (want 1 tracer, 1 still, 40 flashes, %d rings from %d surfaces (leaves has none) and a blast, 3 fires, 1 blast); a blast's balls of fire burning at 0.2 s %d (want 3), anything still showing 1.4 s on %d (want 0); nodes kept %d, now %d (want the same)" % [
		flying, left, str(fx.made), rings + 1, Fxs.SURF.size() - 1, burning, showing, kept, fx.get_child_count()])

func _gun_role_checks() -> void:
	var rows: PackedStringArray = []
	var quick: PackedStringArray = []
	var off: PackedStringArray = []
	for id in Weapons.CO_GUNS:
		var g: Dictionary = Weapons.stat(id)
		var w: float = float(g.weight)
		if w < 1.03 - 0.001 or w > 1.2:
			off.append(id)
		if g.get("proj", false):
			rows.append("%s %.2f" % [g.name, w])
			continue
		var bits: PackedStringArray = []
		for dist in [5.0, 20.0, 40.0]:
			var dmg: float = float(g.dmg) * float(g.get("pellets", 1)) * Weapons.falloff(id, dist)
			var shots := ceili(100.0 / dmg - 0.0001)
			var t: float = (shots - 1) * float(g.rate)
			bits.append("%.2f" % t)
			if shots > 1 and t < 0.49:
				quick.append("%s at %d m" % [id, int(dist)])
		rows.append("%s %.2f, %s s" % [g.name, w, " / ".join(bits)])
	_log("AUTOTEST gun roles (run speed against no gun; body shots to down at 5 / 20 / 40 m): %s; under 0.5 s with more than one shot %s, run speed out of 1.03-1.2 %s (want [], [])" % ["; ".join(rows), str(quick), str(off)])

## (15 Dec: spawns out of sight) the seven dummies stood at random spots about the house and lawns, 60 times over: where
## you'd come back by the old rule (the furthest spot) and by the new one, and how often someone could see you there;
## then the dummies are put back
func _spawn_checks() -> void:
	if dummies.is_empty():
		return
	var was: Array = dummies.map(func(d): return [d.global_position, d.yaw])
	var spots: Array = []
	spots.append_array(game.cand_in)
	spots.append_array(game.cand_in)   # (twice: the game happens indoors)
	spots.append_array(game.cand_out)
	var rng := RandomNumberGenerator.new()
	rng.seed = 15122026
	var n := 60
	var seen := [0, 0]      # old rule, new rule
	var dist := [0.0, 0.0]
	var could := 0          # arrangements with a spot out of everyone's sight
	var near := 1e9         # the new rule's closest call
	for i in n:
		for d in dummies:
			d.place(spots[rng.randi() % spots.size()] + Vector3.UP * 0.05, rng.randf() * TAU)
		var old: Dictionary = game.spawn_pick(player, false)
		var now: Dictionary = game.spawn_pick(player)
		seen[0] += 1 if old.seen else 0
		seen[1] += 1 if now.seen else 0
		dist[0] += float(old.d)
		dist[1] += float(now.d)
		near = minf(near, float(now.d))
		var any := false
		for s in level.spawns:
			if float(s.y) > 10.0:
				continue
			var p := Vector3(float(s.x), float(s.y) + 1.55, float(s.z))
			if not dummies.any(func(d): return game._ray_clear(d.eye_pos(), p)):
				any = true
				break
		could += 1 if any else 0
	for i in dummies.size():
		dummies[i].place(was[i][0], was[i][1])
	_log("AUTOTEST spawn sight: %d arrangements of the 7 others (a spot out of everyone's sight in %d); the furthest spot was in someone's sight %d times, %.0f m from the nearest on average; now %d times, %.0f m on average, never nearer than %.0f m (want fewer in sight, and no nearer than about 15 m)" % [n, could, seen[0], dist[0] / n, seen[1], dist[1] / n, near])

## Star Hunt's 6-minute clock (15 Dec): it counts down, the gong goes with a minute left, a tie at 0:00 is overtime and
## still played; then the match is put back as it was (the win on the clock is tried at the end of _star_checks)
func _limit_checks() -> void:
	var clock_was: float = game.clock
	var had := {}
	for f in game.fighters:
		had[f] = int(f.stars)
	var other: Node = null
	for f in game.fighters:
		if f != player:
			other = f
			break
	var up_text: String = game.clock_text()   # (no clock in the checks: it counts up)
	game.no_limit = false
	game.clock = 0.0
	var shown_start: String = game.clock_text()
	game.clock = game.TIME - 59.5
	await _wait(0.2)
	var shown_59: String = game.clock_text()
	var warned: bool = game._warned
	# (Pete, 18 Dec, the review's P5) the last minute's leader flashes: 0.5 s into the first 10 s, only the one ahead;
	# (P4) a shot 20 m off is a red dot on your minimap, one 60 m off isn't
	for f in game.fighters:
		f.stars = 1
	if other:
		other.stars = 4
	var lead_ph: float = game.lead_phase()
	var lead_who: Array = (game.leaders() as Array).map(func(o: Node) -> String: return String(o.name))
	var mmap: Node = hud.minimap if hud else null
	var dots0: int = int(mmap.shot_dots) if mmap else -1
	game.noise.emit(player.global_position + Vector3(20, 0, 0), 40.0, other)
	game.noise.emit(player.global_position + Vector3(60, 0, 0), 40.0, other)
	var dots: int = int(mmap.shot_dots) - dots0 if mmap else -1
	_log("AUTOTEST last minute: the leader's flash %.2f s in, 0.2 s after setting 59.5 s left (want 0.70), leaders %s (want only %s); the minimap's shot dots %d of 2 (want 1, the one within 40 m)" % [lead_ph, str(lead_who), String(other.name) if other else "?", dots])
	for f in game.fighters:
		f.stars = 1
	player.stars = 3
	if other:
		other.stars = 3
	game.clock = game.TIME + 0.01
	await _wait(0.2)
	var ot: bool = game.overtime and game.state == "fight" and game.clock_text() == "OT"
	_log("AUTOTEST star hunt clock: with no clock (the checks) it shows %s at %.0f s; with it %s at the start, %s with a minute left (want 6:00, 1:00), the gong's warning=%s, a tie at 0:00 -> overtime and still playing=%s (want true, true); rules: %s" % [up_text, clock_was, shown_start, shown_59, warned, ot, " / ".join(game.rules())])
	game.no_limit = true
	game.overtime = false
	game._warned = false
	game.clock = clock_was
	for f in game.fighters:
		f.stars = int(had[f])

## (6 Dec) a bot with a dry gun sent on a refill trip from about 16 m off the open shop (knowing which one is open, the
## gun crates away for the moment) gets there and comes back armed
func _bot_refill_check() -> void:
	var b: Node = null
	for f in game.fighters:
		if _brain(f) and f.alive and not f.downed and not f.is_player:   # (you keep your empty gun in hand, 7 Dec: a bot's goes)
			b = f
			break
	if b == null:
		_log("AUTOTEST bot refill: no bot")
		return
	var bb := _brain(b)
	var cp: Vector3 = game.cash_point
	var from := Vector3.INF
	var best := INF
	for p in game.cand_out + game.cand_in:   # the spot nearest 16 m off it, on its level
		var d: float = Vector2(p.x - cp.x, p.z - cp.z).length()
		if absf(p.y - cp.y) < 2.0 and absf(d - 16.0) < best:
			best = absf(d - 16.0)
			from = p
	if from == Vector3.INF:
		_log("AUTOTEST bot refill: no start spot near the shop")
		return
	b.place(from + Vector3(0, 0.1, 0), 0.0)
	b.give_gun("mp5", 0, "lava")
	b._after_shot(game)   # (its last bullet just fired)
	var chance: float = bb.refill_chance
	bb.refill_chance = 1.0
	bb._refill_t = 0.0
	bb._shop_known = game.shop_i
	for p in game.pickups:   # (the gun crates away for a bit: it would take one on the way, as it should)
		if p.kind == "gun" and p.active and not p.temporary:
			p.wait(50.0)
	game._refilled_at.clear()   # (a refill due, whatever earlier checks did)
	var r0: int = game.refills
	var t := 0.0
	var went := false
	var states := []
	while t < 45.0 and b.gun_id == "" and b.alive:   # (a fight on the way holds it up, as it should)
		await get_tree().physics_frame
		t += get_physics_process_delta_time() * Engine.time_scale
		went = went or bb.state == "refill"
		if states.is_empty() or states[-1] != bb.state:
			states.append(bb.state)
	_log("AUTOTEST bot refill trail: states %s, ends %.1f m from the cash spot (goal %.1f m off it), alive %s downed %s" % [str(states), b.global_position.distance_to(cp), bb.goal.distance_to(cp) if bb.goal != Vector3.INF else -1.0, b.alive, b.downed])
	bb.refill_chance = chance
	_log("AUTOTEST bot refill: %s from %.0f m off the shop: went=%s, back with %s %d after %.1f s, refills %d (want true, mp5 40, 1)" % [b.display_name, Vector2(from.x - cp.x, from.z - cp.z).length(), went, b.gun_id if b.gun_id != "" else "nothing", b.ammo, t, game.refills - r0])

# ---------------- phase 4: a full 8-bot match ----------------
var _probe_added: Array[String] = []   # ("hitch_probe") nodes added since the last physics frame

## ("hour_secs", 8 Dec) the long test: bot matches back to back, each new one through Play again (since 12 Dec the
## world kept and set back, as from the results), into one log, till the time is up; every 15 s report adds memory and objects
func _hour_on(cfg: Dictionary) -> bool:
	return float(cfg.get("hour_secs", 0.0)) > 0.0

func _hour_min() -> float:
	return (Time.get_ticks_msec() - int(Settings.get_meta("hour_t0", Time.get_ticks_msec()))) / 60000.0

func _hour_up(cfg: Dictionary) -> bool:
	return _hour_on(cfg) and _hour_min() * 60.0 >= float(cfg.hour_secs)

## (18 Dec, the review's B14) the checks' "speed": the clock that much faster, with the physics steps still the game's
## own 1/120 s. Engine.time_scale alone stretched each step (1/40 s at 3x), so the 3x match-length and kill-pace studies
## played a coarser game than anyone does; and as many more steps a frame are let through
func _check_speed(s: float) -> void:
	var k := maxf(s, 1.0)
	Engine.time_scale = s
	Engine.physics_ticks_per_second = roundi(float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120)) * k)
	Engine.max_physics_steps_per_frame = ceili(float(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame", 8)) * k)

func _bots_match(cfg: Dictionary) -> void:
	if _hour_on(cfg) and not Settings.has_meta("hour_t0"):
		Settings.set_meta("hour_t0", Time.get_ticks_msec())
		Settings.set_meta("hour_n", 1)
	if _hour_on(cfg):
		_log("AUTOTEST hour: match %d starts at %.1f min (load %d ms)" % [int(Settings.get_meta("hour_n", 1)), _hour_min(), load_ms])
	var limit: float = cfg.get("match_secs", 300.0)
	_check_speed(float(cfg.get("speed", 1.0)))
	_log("AUTOTEST nav: %d roof zip and lift links of %d, %d short cuts of %d, %d window links" % [game.ladder_links, level.roof_zips.size() + level.ladders.size() + level.lifts.size(), game.warp_links, level.layout.get("warps", []).size(), game.window_links])
	# (11 Dec: bots jump where a person does) the links that take a jump, by the move each asks for
	_log("AUTOTEST jump links: up %d, up by two jumps %d, down %d, a step across %d, a hop %d, a leap %d, by a perch %d; made in %d ms" % [game.ledge_up, game.ledge_up2, game.ledge_down, game.ledge_step, game.ledge_hop, game.ledge_leap, game.via_links, game.ledge_ms])
	_log("AUTOTEST bots: difficulty %s, styles %s" % [Settings.bots, ", ".join(game.fighters.map(func(f): return "%s=%s" % [f.display_name, _brain(f).style]))])
	if cfg.has("sight"):   # try another star-spotting distance for this difficulty (tuning the match length)
		for f in game.fighters:
			var bb := _brain(f)
			if bb:
				bb._d = bb._d.duplicate()
				bb._d.sight = float(cfg.sight)
		_log("AUTOTEST bots spot stars and weapons from %.0f m (tuning)" % float(cfg.sight))
	if cfg.has("star_wait"):
		game.star_wait = Vector2(float(cfg.star_wait[0]), float(cfg.star_wait[1]))
		_log("AUTOTEST stars come back after %.0f-%.0f s (tuning)" % [game.star_wait.x, game.star_wait.y])
	if int(Settings.get_meta("hour_n", 1)) == 1:
		await _bot_refill_check()
	game.spawn_compare = true   # (15 Dec: spawns out of sight) count what the old rule would have done at each respawn
	var t0: float = game.clock
	# (10 Dec: "measure it", the time to kill) each down's time from the first hit on someone at full health to their
	# going down (a gap of 3 s with no hit starts it again), by the weapon in the downer's hands then; logged at the end
	var ttk_on: Dictionary = {}    # victim → {t0, last, hits}
	var ttk: Dictionary = {}       # weapon → [[secs, hits], ...]
	var hooks: Array = []   # [signal, callable]: let go at the end (12 Dec: the hour test's matches share the fighters now)
	for f in game.fighters:
		var on_hurt := func(_amount: int, _src: Node, _head: bool) -> void:
			if f.downed:
				return
			var e: Dictionary = ttk_on.get(f, {})
			if e.is_empty() or game.clock - float(e.last) > 3.0:
				# only fights that start on someone at full health count (the hurt signal comes before the damage)
				e = {"t0": game.clock, "last": game.clock, "hits": 0, "ok": float(f.hp) >= 100.0}
				ttk_on[f] = e
			e.last = game.clock
			e.hits = int(e.hits) + 1
		f.hurt.connect(on_hurt)
		hooks.append([f.hurt, on_hurt])
		var on_down := func(src: Node) -> void:
			var e: Dictionary = ttk_on.get(f, {})
			ttk_on.erase(f)
			if e.is_empty() or not bool(e.ok) or src == null or not is_instance_valid(src) or not src.has_method("current_weapon"):
				return
			var w: String = src.current_weapon()
			if not ttk.has(w):
				ttk[w] = []
			(ttk[w] as Array).append([game.clock - float(e.t0), int(e.hits)])
		f.went_down.connect(on_down)
		hooks.append([f.went_down, on_down])
	var next_report := 15.0
	var stuck := {}
	var last_pos := {}
	var shot_i := 0
	var shots: Array = cfg.get("match_shots", [])
	var outdoor := [0, 0, 0, 0]   # outside, all, on the roof, after the first 10 s outside
	var in_valley := [0, 0]       # (the Valley) samples inside a building, up on a zip rock
	if level.valley_map:
		var vm: Node3D = level.valley_map
		_log("AUTOTEST valley: %d ground chunks, %d triangles, %d blocks, %d zips, %d spawns, nav %d ms; star spots %d, rock tops %d, shops %s" % [vm.chunks, vm.tris, vm.blocks.size(), vm.zips.size(), level.spawns.size(), game.nav_ms, game.cand_in.size(), game.cand_roof.size(), str(level.shop_spots.map(func(s): return s.name))])
		for line in vm.routes(get_world_3d().navigation_map):
			_log("AUTOTEST   route %s" % line)
	var areas := {}   # (a map that names its parts, Lighthouse Cove: samples in each)
	if level.site and level.site.has_method("area_of"):
		_log("AUTOTEST %s: nav %d ms, ledge links %d up / %d down, star spots in %d, tops %d, out %d, spawns %d, shops %s" % [level.map, game.nav_ms, game.ledge_up, game.ledge_down, game.cand_in.size(), game.cand_roof.size(), game.cand_out.size(), level.spawns.size(), str(level.shop_spots.map(func(s): return s.name))])
		for line in level.site.routes(get_world_3d().navigation_map):
			_log("AUTOTEST   route %s" % line)
		for line in level.site.sight(get_world_3d().direct_space_state):
			_log("AUTOTEST   sight %s" % line)
	# "shop_hunt": one bot starts with 10 stars, to watch it look for the open shop corner by corner (Pete, 30 Nov)
	var hunter: Node = null
	var hunt_seen := ""
	if cfg.get("shop_hunt", false):
		for f in game.fighters:
			if _brain(f) and not f.is_player:
				hunter = f
				break
		if hunter:
			hunter.invulnerable = true   # so nobody cuts the hunt short
			game.add_stars(hunter, game.STARS - hunter.stars)
			for o in game.fighters:   # the others stand still, so the check measures the search, not the fights
				if o != hunter and _brain(o) and not cfg.get("hunt_others", false):
					_brain(o).set_physics_process(false)
					o.in_move = Vector2.ZERO
					o.in_fire = false
			if cfg.has("hunt_from"):   # start it somewhere (a spot bots got stuck at), and log its path every 2 s
				var hf: Array = cfg.hunt_from
				hunter.place(Vector3(float(hf[0]), float(hf[1]), float(hf[2])), PI)
				# what's solid within 3 m of it (the things the nav map may not know about)
				var hp := Vector3(float(hf[0]), float(hf[1]), float(hf[2]))
				for n in get_tree().root.find_children("*", "CollisionObject3D", true, false):
					var co := n as CollisionObject3D
					if co == hunter or not co.is_inside_tree() or co.global_position.distance_to(hp) > 6.0:
						continue
					for sh in co.find_children("*", "CollisionShape3D", true, false):
						var cs := sh as CollisionShape3D
						if cs.disabled or cs.shape == null:
							continue
						var ab: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
						if ab.grow(0.5).has_point(Vector3(hp.x, maxf(ab.position.y, minf(hp.y + 0.5, ab.end.y)), hp.z)) or ab.get_center().distance_to(hp) < 3.0:
							_log("AUTOTEST   near the start: %s (%s, layer %d) %s at %v size %v" % [co.name, co.get_class(), co.collision_layer, cs.shape.get_class(), ab.position, ab.size])
			_log("AUTOTEST shop hunt: %s has 10 stars at %v, the open shop is %s" % [hunter.display_name, hunter.global_position, game.level.shop_spots[game.shop_i].name])
	# (AAA phase 8) the worst gap between frames and how many went over 50 ms, each 15 s report
	var gap_last := Time.get_ticks_usec()
	var gap_worst := 0.0
	var gap_hitches := 0
	var carrying := {}                  # (the cash-in runs) fighters holding 10 stars now
	var carrier_ends: Array[String] = []
	# ("hitch_probe": true, 8 Dec) what each hitch was: shaders made, nodes added (and what), render and script time
	var probe: bool = cfg.get("hitch_probe", false)
	var pk: Array = []
	var pv: Array = []
	if probe:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		pk = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION, Performance.OBJECT_COUNT, Performance.OBJECT_NODE_COUNT, Performance.RENDER_VIDEO_MEM_USED]
		pv = pk.map(func(k): return Performance.get_monitor(k))
		get_tree().node_added.connect(func(n: Node) -> void: _probe_added.append(n.get_class() + ":" + (n.get_script().resource_path.get_file() if n.get_script() else String(n.name).left(16))))
		# the see-through (X-ray) look switched on and off twice on two fighters: does it build shaders each time?
		var xs: Array = []
		for f in ([] if _hour_on(cfg) else [game.fighters[1], game.fighters[1], game.fighters[2]]):
			for on in [true, false]:
				var c0: float = Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
				var u0 := Time.get_ticks_usec()
				f.marked = not on
				f.set_marked(on)
				for i in 4:
					await get_tree().process_frame
				xs.append("%s %s: %d made, %.0f ms" % [f.display_name, "on" if on else "off", Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) - c0, (Time.get_ticks_usec() - u0) / 1000.0])
		_log("AUTOTEST x-ray toggles: " + ", ".join(xs))
		xs.clear()   # and a blast's fire and smoke, twice, in view
		for i in (0 if _hour_on(cfg) else 3):
			var u0 := Time.get_ticks_usec()
			var worst := 0.0
			var cam3 := get_viewport().get_camera_3d()
			var c0: Array = pk.map(func(k): return Performance.get_monitor(k))
			if i == 0:
				game.gadgets.call("_flash", cam3.global_position - cam3.global_basis.z * 6.0, Color(1.0, 0.5, 0.12), 8.0, 0.5, 1.0)
			else:
				game.gadgets.call("_fireball", cam3.global_position - cam3.global_basis.z * 6.0, 1.5)
			var ul := u0
			for k in 6:
				await get_tree().process_frame
				worst = maxf(worst, (Time.get_ticks_usec() - ul) / 1000.0)
				ul = Time.get_ticks_usec()
			var c1: Array = pk.map(func(k): return Performance.get_monitor(k))
			xs.append("%s: worst frame %.0f ms (pipelines surface %d draw %d specialised %d)" % ["flash only" if i == 0 else "blast %d" % i, worst, c1[2] - c0[2], c1[3] - c0[3], c1[4] - c0[4]])
			await get_tree().create_timer(3.0).timeout   # (all of it gone before the next)
		_log("AUTOTEST blasts: " + ", ".join(xs))
		pv = pk.map(func(k): return Performance.get_monitor(k))
		gap_last = Time.get_ticks_usec()
	while game.state == "fight" and game.clock - t0 < limit and not _hour_up(cfg):
		await get_tree().physics_frame
		var gap_now := Time.get_ticks_usec()
		var gap := (gap_now - gap_last) / 1000.0
		gap_last = gap_now
		gap_worst = maxf(gap_worst, gap)
		if gap > 50.0:
			gap_hitches += 1
		if probe:
			var now_v: Array = pk.map(func(k): return Performance.get_monitor(k))
			if gap > 40.0:
				var d: Array = []
				for i in pk.size():
					d.append(now_v[i] - pv[i])
				var kinds := {}
				for a in _probe_added:
					kinds[a] = int(kinds.get(a, 0)) + 1
				var vp := get_viewport().get_viewport_rid()
				_log("AUTOTEST hitch %.0f ms at t=%.1f: pipelines made canvas %d mesh %d surface %d draw %d specialised %d; objects %+d, nodes %+d, video memory %+.1f MB; process %.1f ms, physics %.1f ms, nav %.1f ms, render cpu %.1f gpu %.1f ms; %d draw calls; added %s" % [gap, game.clock - t0, d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7] / 1048576.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), str(kinds).left(500)])
			pv = now_v
			_probe_added.clear()
		if hunter:
			var hb := _brain(hunter)
			var now := "%s/%s/%d/%d" % [hb._shop_known, str(hb._shops_checked.keys()), hunter.stars, game.shop_i]
			if cfg.get("hunt_others", false) and Engine.get_physics_frames() % 120 == 0:   # (shop fights) what the rest do about it
				_log("AUTOTEST   others t=%.0fs: carrier %s %.0f m from the open shop | %s" % [game.clock - t0, hunter.display_name, hunter.global_position.distance_to(game.cash_point), " | ".join(game.fighters.filter(func(o): return o != hunter and _brain(o)).map(func(o): return "%s %s %s %.0fm tgt %s" % [o.display_name, _brain(o).state, _brain(o)._contest, o.global_position.distance_to(hunter.global_position), _brain(o).target.display_name if _brain(o).target else "-"]))])
			if cfg.has("hunt_from") and Engine.get_physics_frames() % 120 == 0:
				var pts: PackedVector3Array = hb.agent.get_current_navigation_path()
				_log("AUTOTEST   hunt path t=%.0fs: at %v state %s goal %v next %v reachable %s finished %s, %d points: %s" % [game.clock - t0, hunter.global_position, hb.state, hb.goal, hb.agent.get_next_path_position(), hb.agent.is_target_reachable(), hb.agent.is_navigation_finished(), pts.size(), str(Array(pts).slice(0, 6).map(func(q): return "(%.1f,%.1f,%.1f)" % [q.x, q.y, q.z]))])
			if now != hunt_seen:
				hunt_seen = now
				_log("AUTOTEST   shop hunt t=%.0fs: %s knows %s, ruled out %s, stars %d, open %s" % [game.clock - t0, hunter.display_name, game.level.shop_spots[hb._shop_known].name if hb._shop_known >= 0 else "?", str(hb._shops_checked.keys().map(func(i): return game.level.shop_spots[i].name)), hunter.stars, game.level.shop_spots[game.shop_i].name])
		# the cash-in runs: every 2 s, what each 10-star bot is doing and how far it is from the open shop; and how each run ended
		for f in game.fighters:
			var cb := _brain(f)
			if cb == null:
				continue
			if f.stars >= game.STARS and f.alive and not f.downed:
				carrying[f] = true
				if Engine.get_physics_frames() % 120 == 0:
					_log("AUTOTEST   carrier t=%.0fs: %s %s hp %d at %v, %.0f m from the open shop (%s), knows %s, ruled out %s, target %s %.0f m, cash %.1f s" % [game.clock - t0, f.display_name, cb.state, f.hp, f.global_position, f.global_position.distance_to(game.cash_point), game.level.shop_spots[game.shop_i].name, game.level.shop_spots[cb._shop_known].name if cb._shop_known >= 0 else "?", str(cb._shops_checked.keys()), cb.target.display_name if cb.target else "-", cb.target.global_position.distance_to(f.global_position) if cb.target else 0.0, float(game.cash_t.get(f, 0.0))])
			elif carrying.has(f):
				carrying.erase(f)
				var by: Node = f.last_by if is_instance_valid(f.last_by) else null
				carrier_ends.append("%s %s at %.0f m from the shop (by %s)" % [f.display_name, "cashed in" if game.state != "fight" else "went down", f.global_position.distance_to(game.cash_point), by.display_name if by else "-"])
				_log("AUTOTEST   carrier end t=%.0fs: %s" % [game.clock - t0, carrier_ends[-1]])
		for f in game.fighters:
			if f.alive:
				outdoor[1] += 1
				var p: Vector3 = f.global_position
				if absf(p.x) > 40.0 or absf(p.z) > 27.0 or p.y > 10.5:
					outdoor[0] += 1
					if p.y > 10.5:
						outdoor[2] += 1
					if game.clock - t0 > 10.0:
						outdoor[3] += 1
				if level.valley_map:
					for b in level.valley_map.blocks:
						if (b.aabb as AABB).has_point(p + Vector3.UP * 0.5):
							in_valley[0 if b.kind == "hollow" else 1] += 1
							break
				if level.site and level.site.has_method("area_of") and not f.is_player:
					var ar: String = level.site.area_of(p)
					areas[ar] = int(areas.get(ar, 0)) + 1
		var t: float = game.clock - t0
		if t >= next_report:
			next_report += 15.0
			var parts: Array[String] = []
			for f in game.fighters:
				var b := _brain(f)
				var moved: float = f.global_position.distance_to(last_pos.get(f, f.global_position)) if last_pos.has(f) else 99.0
				if f.alive and not f.downed and moved < 1.0:
					stuck[f] = int(stuck.get(f, 0)) + 1
					_log("AUTOTEST   still: %s %s at %v goal %v ladder=%s floor=%s target=%s" % [f.display_name, b.state if b else "-", f.global_position, b.goal if b else Vector3.ZERO, f.on_ladder, f.is_on_floor(), b.target.display_name if b and b.target else "-"])
					# why (the gym stuck spot): what it's pressing, how it's moving, what it's touching, where its path goes
					var hits: Array = []
					for i in f.get_slide_collision_count():
						var col: Object = f.get_slide_collision(i).get_collider()
						if col is Node and not hits.has((col as Node).name):
							hits.append((col as Node).name)
					if b:
						var pts: PackedVector3Array = b.agent.get_current_navigation_path()
						_log("AUTOTEST     why: move %v vel %v crouch=%s touching %s next %v path %s" % [f.in_move, f.velocity, f.crouching, str(hits), b.agent.get_next_path_position(), str(Array(pts).slice(0, 4).map(func(q): return "(%.1f,%.1f,%.1f)" % [q.x, q.y, q.z]))])
				last_pos[f] = f.global_position
				parts.append("%s %d%s %dk/%dd %s y%.0f" % [f.display_name, game.score_of(f), "pt" if game.king else "★", f.kills, f.deaths, b.state if b else "-", f.global_position.y])
			_log("AUTOTEST t=%ds %d fps (worst frame %.0f ms, %d over 50 ms, %d bodies moving) stars out %d | %s" % [int(t), Engine.get_frames_per_second(), gap_worst, gap_hitches, PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS), _active_stars().size(), " | ".join(parts)])
			if _hour_on(cfg):
				_log("AUTOTEST   hour %.1f min, match %d: memory %.0f MB, video %.0f MB, objects %d, nodes %d, orphan nodes %d, resources %d" % [_hour_min(), int(Settings.get_meta("hour_n", 1)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
			gap_worst = 0.0
			gap_hitches = 0
		if shot_i < shots.size() and t >= float(shots[shot_i].get("at", 0.0)):
			var sh: Dictionary = shots[shot_i]
			shot_i += 1
			Settings.camera_mode = sh.get("cam", "third")
			player.apply_camera_mode()
			game.debug = sh.get("debug", false)
			await _snap(sh.file)
	_check_speed(1.0)
	for hk in hooks:
		(hk[0] as Signal).disconnect(hk[1])
	var total_stars := 0
	var total_kills := 0
	for f in game.fighters:
		total_stars += f.stars
		total_kills += f.kills
	_log("AUTOTEST bots match: state=%s winner=%s after %.0f s, kills %d, stars held %d, times stuck (15 s checks) %s, time outside or on the roof %d%% (roof %d%%, outside after the first 10 s %d%%)" % [game.state, game.winner.display_name if game.winner else "none", game.clock - t0, total_kills, total_stars, str(stuck.values()), roundi(100.0 * outdoor[0] / maxf(1.0, outdoor[1])), roundi(100.0 * outdoor[2] / maxf(1.0, outdoor[1])), roundi(100.0 * outdoor[3] / maxf(1.0, outdoor[1]))])
	_log("AUTOTEST bots match: respawns %d, in someone's sight %d (the furthest spot, the rule till 15 Dec, would have been in sight %d times); the match ended at %s on the clock: %s" % [game.spawn_stats.n, game.spawn_stats.seen, game.spawn_stats.seen_old, game.clock_text(), ("%s %s" % [game.winner.display_name, game.how_won()]) if game.winner else "no winner"])
	if game.splat:   # (Splat Snipers, 11 Dec) the eliminations, the paint and the golden crate
		var sp: Node = game.splat
		var pt: Node = sp.paint
		var el: Array[String] = []
		var runs := 0
		for f in game.standings():
			el.append("%s %d" % [f.display_name, sp.points(f)])
			for c in f.get_children():
				if c.get("rainbow_runs") != null:
					runs += int(c.rainbow_runs)
		var guns := {}
		for p in game.pickups:
			if String(p.kind) == "gun" and p.active:
				guns[String(p.id)] = int(guns.get(String(p.id), 0)) + 1
		_log("AUTOTEST splat: clock %.0f s, overtime %s; eliminations %s; paint balls %d (trail drops %d, in the air now %d; heard as paint_shot %d, as a rifle %d, want 0), splats on the map %d, on people %d (landings heard %d, as paint_splat %d), footprints %d, goggle splats %d, glint frames %d; rainbow crate out %s, its holder's hits %s, bot runs at it %d; gun crates out now %s (want only snipers)" % [game.clock, sp.overtime, ", ".join(el), pt.balls, pt.specks, pt._sp_live.size(), int(Sfx.played.get("paint_shot", 0)), int(Sfx.played.get("hdr", 0)) + int(Sfx.played.get("kar", 0)), pt.world_splats, pt.body_splats, pt.splat_sounds, int(Sfx.played.get("paint_splat", 0)), pt.prints_made, pt.goggles, pt.glints_seen, sp.rainbow_out, sp.rainbow_taken_by.display_name if sp.rainbow_taken_by else "none", runs, str(guns)])
		# (18 Dec) what the bots did with their snipers: peeks from cover, steady stops at a crouch, trips up to a post
		var sn := [0, 0, 0, 0, 0]
		for f in game.fighters:
			var bb: Node = _brain(f)
			if bb != null and bb.get("peeks") != null:
				sn[0] += int(bb.peeks)
				sn[1] += int(bb.steadies)
				sn[2] += int(bb.posts)
				sn[3] += int(bb.posts_reached)
				sn[4] += int(bb.snipe_shots)
		_log("AUTOTEST splat snipers: bots peeked from cover %d times, stopped to shoot steady %d, set off for a high post %d and got there %d; shots from a peek, a stop or a post %d (want some of each in a whole match)" % sn)
	if game.race:   # (Kill Race, 18 Dec) the race: eliminations, streaks, the spawn pistols, the crates, no downs
		var rc: Node = game.race
		var el: Array[String] = []
		var downs := 0
		for f in game.standings():
			el.append("%s %d pts, %d elims (best streak %d)" % [f.display_name, rc.points(f), int(rc.elims.get(f, 0)), int(rc.best_streak.get(f, 0))])
			downs += int(stats.of(f).downs) if stats else 0
		var guns := {}
		var out := [0, 0]   # gun crates out now, gadget crates out now
		for p in game.pickups:
			if p.active and not p.temporary:
				if String(p.kind) == "gun":
					out[0] += 1
					guns[String(p.id)] = int(guns.get(String(p.id), 0)) + 1
				else:
					out[1] += 1
		_log("AUTOTEST race: clock %.0f s, overtime %s, on time %s; eliminations %s; spawn pistols %d; downs %d (want 0); crates out now %d guns, %d gadgets (of %d and %d placed); guns out %s" % [game.clock, rc.overtime, rc.on_time, ", ".join(el), rc.kits, downs, out[0], out[1], game.GUN_PICKS + rc.EXTRA_GUNS, 12, str(guns)])
		_log("AUTOTEST race chaos: %s; frenzy %s; burning now %d (flames made for %d); the crown worn by %s (want streak rewards, shutdowns, multi-kills and bounties in a whole match; frenzy true when it reached 0:30)" % [str(rc.counts), rc.frenzy, rc._fire.burning(), rc._fire.made, rc.crowned.display_name if rc.crowned else "nobody"])
	var low_roofs := 0
	for f in game.fighters:
		low_roofs += int(f.low_roof_crouches)
	_log("AUTOTEST bots match: crouched under a low roof %d times (fighter.gd _low_roof_step / _get_up)" % low_roofs)
	if game.mode == "collection" and game.king == null and game.hide_seek == null and game.splat == null:
		var lead_ch := 0   # (Pete, 18 Dec, the review's P5) the last minute's leader flashes, and the bots go after them
		for f in game.fighters:
			for c in f.get_children():
				if c.get("lead_chases") != null:
					lead_ch += int(c.get("lead_chases"))
		var mm2: Node = hud.minimap if hud else null
		_log("AUTOTEST bots match (Star Hunt): in the last minute bots set off after the leader %d times; shots on your minimap %d (want some of each if the match got to its last minute)" % [lead_ch, int(mm2.shot_dots) if mm2 else -1])
	var b_chutes := [0, 0]
	for f in game.fighters:
		b_chutes[0] += int(f.chute_opens)
		b_chutes[1] += int(f.chute_cuts)
	_log("AUTOTEST bots match: parachutes opened %d times (fighter.gd chute_*; cut away %d)" % b_chutes)
	if game.hide_seek != null:
		var lain := 0
		var flees := 0
		var reveal_runs := 0
		for f in game.fighters:
			lain += int(f.lies)
			for c in f.get_children():
				if c.get("hide_flees") != null:
					flees += int(c.get("hide_flees"))
					reveal_runs += int(c.get("reveal_chases"))
		_log("AUTOTEST bots match (Hide & Seek): seekers' thinks heading for a hider shown in the last 20 s %d (want 1+ if a hunt ran out)" % reveal_runs)
		_log("AUTOTEST bots match (Hide & Seek): catches %d, rounds counted 10 s with the bots put in their spots %d (%d bots put there; 2 rounds, 4 each), stun grenades come back %d, lain flat %d times, ran from a seeker %d times, rounds %d-%d after %d, jail rescues sent %d (turned back by a guard %d), news shown %d" % [game.hide_seek.catches, game.hide_seek.quick_hides, game.hide_seek.quick_placed, game.hide_seek.stun_backs, lain, flees, game.hide_seek.team_wins(0), game.hide_seek.team_wins(1), game.hide_seek.rounds_done, game.hide_seek.rescues_sent, game.hide_seek.rescue_turns, hud.news_shown])
		# (Pete, 11 Dec) the thrown bats and the sheets and covers
		var throws := 0
		var in_cov := 0
		var looks := 0
		for f in game.fighters:
			for c in f.get_children():
				if c.get("bat_throws") != null:
					throws += int(c.get("bat_throws"))
					in_cov += int(c.get("cover_hides"))
					looks += int(c.get("cover_looks"))
		var glass := 0
		for f in game.fighters:
			for c in f.get_children():
				if c.get("glass_looks") != null:
					glass += int(c.get("glass_looks"))
		var follows := 0
		var g_sees := 0
		for f in game.fighters:
			for c in f.get_children():
				if c.get("tag_follows") != null:
					follows += int(c.get("tag_follows"))
					g_sees += int(c.get("glass_sees"))
		_log("AUTOTEST bots match (Hide & Seek): seekers stopped to look through their binoculars %d times, saw a hider through them %d times, tagged a hider %d times, set off for another's tag %d times" % [glass, g_sees, game.hide_seek.tags_made, follows])
		var bt: Node = game.hide_seek.bats
		_log("AUTOTEST bots match (Hide & Seek): bats thrown by bots %d (all %d), catches by a throw %d of %d catches, picked up again %d, came back by themselves %d, still out at the end %d" % [throws, bt.thrown, bt.throw_catches, game.hide_seek.catches, bt.taken_back, bt.came_back, bt.bats.size()])
		var resc := 0
		for f in game.fighters:
			for c in f.get_children():
				if c.get("rescues") != null:
					resc += int(c.get("rescues"))
		var hs_m: Node = game.hide_seek
		_log("AUTOTEST bots match (Hide & Seek): the jail at %v, hiders set off to break it %d times, punches on its lock %d, jailbreaks %d, hiders freed %d, in it at the end %d" % [hs_m.jail.global_position, resc, hs_m.lock_hits, hs_m.jailbreaks, hs_m.freed, hs_m.jailed.size()])
		var j_calls := 0
		var j_back := 0
		for f in game.fighters:
			for c in f.get_children():
				if c.get("jail_calls") != null:
					j_calls += int(c.get("jail_calls"))
					j_back += int(c.get("jail_hits_back"))
		_log("AUTOTEST bots match (Hide & Seek): in jail (Pete, 15 Dec) bots set about the bars %d times, clangs %d (quiet for you seeking %d), bat hits on team-mates %d, knocked down %d, hit back %d, stuns back %d" % [j_calls, hs_m.clangs, hs_m.clangs_unheard, hs_m.bonks, hs_m.knockdowns, j_back, hs_m.stun_backs])
		# (Pete, 16 Dec) hider bots moving spots only when it's safe
		var mv := [0, 0, 0]
		var mv_near := INF
		for f in game.fighters:
			for c in f.get_children():
				if c.get("hide_moves") != null:
					mv[0] += int(c.get("hide_moves"))
					mv[1] += int(c.get("hide_move_waits"))
					mv[2] += int(c.get("close_calls"))
					mv_near = minf(mv_near, float(c.get("move_near_min")))
		_log("AUTOTEST bots match (Hide & Seek): hider bots moved spots %d times, waited for it to be safe %d times, seekers past close without finding them %d times; the nearest a seeker was as one set off %s m (want some moves, and never under %.0f m)" % [mv[0], mv[1], mv[2], ("%.1f" % mv_near) if mv_near < INF else "-", 22.0])
		var cv: Node = game.hide_seek.covers
		_log("AUTOTEST bots match (Hide & Seek): covers %d drapes and %d lean-tos (built in %.1f ms over frames, the most in one %.1f ms), hiders who hid in one %d times, seekers who looked in one %d times" % [cv.drapes if cv else 0, cv.tents if cv else 0, cv.build_ms if cv else 0.0, cv.worst_ms if cv else 0.0, in_cov, looks])
	if not areas.is_empty():
		var tot := 0
		for k in areas:
			tot += int(areas[k])
		var keys: Array = areas.keys()
		keys.sort_custom(func(a, b): return int(areas[a]) > int(areas[b]))
		var parts: String = ", ".join(keys.map(func(k): return "%s %d%%" % [k, roundi(100.0 * int(areas[k]) / maxf(1.0, tot))]))
		var lift_rides: int = game.fighters.reduce(func(a, f): return a + int(f.rides), 0)
		var pad_fires: int = level.site.pads.reduce(func(a, p): return a + int(p.fires), 0)
		if "tide_state" in level.site:
			_log("AUTOTEST %s: the bots' time in each part: %s; zip rides %d, lift rides %d, jump pads fired %d, frames held up in deep water %d, pushed out of a flooding cave %d, stars the tide floated out %d; the tide %s at %.2f m" % [level.map, parts, ziplines.rides,
					lift_rides, pad_fires, level.site.floats, level.site.pushes, level.site.floated_stars, level.site.tide_state, level.site.level_y])
		else:   # (a map with no tide: Toybox)
			_log("AUTOTEST %s: the bots' time in each part: %s; zip rides %d, lift rides %d, jump pads fired %d" % [level.map, parts, ziplines.rides, lift_rides, pad_fires])
		if level.site.has_method("ride_report"):   # (Toybox's rides: the trains' timetable, how often the bots took one)
			_log("AUTOTEST %s rides: %s" % [level.map, level.site.ride_report()])
		if level.site.has_method("danger_report"):   # (Toybox's toys that harm: how often each hit someone, and the bots' dodges)
			_log("AUTOTEST %s dangers: %s" % [level.map, level.site.danger_report()])
	if level.valley_map:
		_log("AUTOTEST valley: time in a building %d%%, on or at a rock %d%%, zip rides %d, launch pads %d, tyre bounces %d, bot-seconds on the rope bridges %.0f" % [roundi(100.0 * in_valley[0] / maxf(1.0, outdoor[1])), roundi(100.0 * in_valley[1] / maxf(1.0, outdoor[1])), ziplines.rides, level.valley_map.dressing.launches, level.valley_map.dressing.bounces, level.valley_map.bridges.on_frames / float(Engine.physics_ticks_per_second)])
		# (4 Dec: bots follow you anywhere) the ways up they took
		_log("AUTOTEST valley movement: ledge links %d up / %d down, ledge jumps %d, pull-ups %d, chases %d, pads thrown the way run %d, tyre throws onto roofs %d, zip jump-offs %d" % [game.ledge_up, game.ledge_down, game.fighters.reduce(func(a, f): return a + (_brain(f).ledge_jumps if _brain(f) else 0), 0), game.fighters.reduce(func(a, f): return a + int(f.mantles), 0), game.fighters.reduce(func(a, f): return a + (_brain(f).chases if _brain(f) else 0), 0), level.valley_map.dressing.free_launches, level.valley_map.dressing.roof_throws, ziplines.jump_offs])
	_log("AUTOTEST jump links, the match: jumps they asked for %d, second jumps %d, links given up on %d %s" % [game.fighters.reduce(func(a, f): return a + (_brain(f).link_jumps if _brain(f) else 0), 0),
			game.fighters.reduce(func(a, f): return a + (_brain(f).double_jumps if _brain(f) else 0), 0), game.dead_links.size(), str(game.dead_links.slice(0, 6))])
	_log("AUTOTEST bots 2.0: shop cleared first %d, cover taken %d, doorway ambushes %d, window trips %d" % [game.fighters.reduce(func(a, f): return a + (_brain(f).shop_clears if _brain(f) else 0), 0), game.fighters.reduce(func(a, f): return a + (_brain(f).cover_uses if _brain(f) else 0), 0), game.fighters.reduce(func(a, f): return a + (_brain(f).ambushes if _brain(f) else 0), 0), game.fighters.reduce(func(a, f): return a + (_brain(f).window_trips if _brain(f) else 0), 0)])
	_log("AUTOTEST cash-in runs (11 Dec): %d, heals before the run %d, shop pings heard %d; %s" % [carrier_ends.size() + carrying.size(), game.fighters.reduce(func(a, f): return a + (_brain(f).heals if _brain(f) else 0), 0), game.fighters.reduce(func(a, f): return a + (_brain(f).pings if _brain(f) else 0), 0), "; ".join(carrier_ends)])
	_log("AUTOTEST refills (6 Dec): bot trips to the shop for one %d, guns refilled at the shop %d (want some of each in a long match)" % [game.fighters.reduce(func(a, f): return a + (_brain(f).refill_trips if _brain(f) else 0), 0), game.refills])
	_log("AUTOTEST gun swaps (15 Dec): bots that changed their gun for one lying about %d (Normal and Hard; want some in a long match)" % game.fighters.reduce(func(a, f): return a + (_brain(f).gun_swaps if _brain(f) else 0), 0))
	var cheers := 0
	for f in game.fighters:
		for c in f.get_children():
			if c.get("cheers") != null:
				cheers += int(c.cheers)
	_log("AUTOTEST cheers (15 Dec): bots that stopped to celebrate an elimination %d (want a few in a long match, fewer on Hard)" % cheers)
	_log("AUTOTEST view (15 Dec): bodies out of the picture went without their animation for %d%% of the others' steps (want some: about a third to a half)" % roundi(100.0 * Fighter.view_skips / maxf(1.0, Engine.get_physics_frames() * 7.0)))
	_log("AUTOTEST paths planned again (started on another floor): %d" % game.fighters.reduce(func(a, f): return a + (_brain(f).replans if _brain(f) else 0), 0))
	var ct := {"guard": 0, "no": 0}
	for f in game.fighters:
		if _brain(f):
			for k in ct:
				ct[k] += int(_brain(f).contests[k])
	_log("AUTOTEST shop fights: on a 10-star carrier bots went to guard the shop %d, left it %d; fought a carrier by the shop %d, cash-ins stopped by going down %d" % [ct.guard, ct.no, game.fighters.reduce(func(a, f): return a + (_brain(f).shop_fights if _brain(f) else 0), 0), game.cash_stops])
	var wk := {}
	for f in game.fighters:
		if _brain(f):
			for k in _brain(f).window_kinds:
				wk[k] = int(wk.get(k, 0)) + int(_brain(f).window_kinds[k])
	_log("AUTOTEST window trips by kind and what for: %s" % str(wk))
	if game.king:
		var kg: Node = game.king
		_log("AUTOTEST king match: crown taken %d, knocked or lost %d, went home %d, slipped off %d, the Hill moved %d (%d spots), bots set off after a king %d, king now %s; Hard guards: went to the next Hill %d times, the Hill came to them %d of %d moves" % [kg.takes, kg.drops, kg.homes, kg.slips, kg.hill_moves, kg.hill_spots.size(), game.fighters.reduce(func(a, f): return a + (_brain(f).king_hunts if _brain(f) else 0), 0), kg.holder.display_name if kg.holder else "nobody", game.fighters.reduce(func(a, f): return a + (_brain(f).hill_guards if _brain(f) else 0), 0), kg.guarded_moves, kg.hill_moves])
	for f in game.standings():
		if game.king:
			_log("AUTOTEST   %s: %d points (longest reign %.0f s, knocked off %d), %d kills, %d deaths" % [f.display_name, game.score_of(f), float(game.king.reign_best.get(f, 0.0)), int(game.king.knocks.get(f, 0)), f.kills, f.deaths])
		else:
			_log("AUTOTEST   %s: %d stars, %d kills, %d deaths" % [f.display_name, f.stars, f.kills, f.deaths])
	# the time to kill by weapon: downs, then the median and middle half of first hit → down, and the median hits it took
	var all_t: Array = []
	for w in ttk:
		var rows: Array = ttk[w]
		var ts: Array = rows.map(func(r): return float(r[0]))
		var hs: Array = rows.map(func(r): return int(r[1]))
		ts.sort()
		hs.sort()
		all_t.append_array(ts)
		_log("AUTOTEST ttk %s: %d downs, median %.2f s (middle half %.2f-%.2f s), median %d hits" % [w, ts.size(), ts[ts.size() / 2], ts[ts.size() / 4], ts[(ts.size() * 3) / 4], hs[hs.size() / 2]])
	all_t.sort()
	if not all_t.is_empty():
		_log("AUTOTEST ttk all: %d downs, median %.2f s (middle half %.2f-%.2f s)" % [all_t.size(), all_t[all_t.size() / 2], all_t[all_t.size() / 4], all_t[(all_t.size() * 3) / 4]])
	_log("AUTOTEST props broken in the match: %d" % game.props_broken)
	_log("AUTOTEST Mansion features used: %s" % str(features.uses) + ", lift and pole rides " + str(game.fighters.reduce(func(a, f): return a + f.rides, 0)) + ", zip rides " + str(ziplines.rides))
	if game.state == "won" and cfg.has("end_shot"):
		await _wait(3.2)
		await _snap(cfg.end_shot)

func _brain(f: Node) -> Node:
	for c in f.get_children():
		if c.has_method("set_difficulty"):
			return c
	return null

# ---------------- phase 5: menus, settings, rebinding ----------------
func _press(key: int) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = key
	k.keycode = key
	k.pressed = true
	Input.parse_input_event(k)
	await get_tree().process_frame
	var up := k.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame

## a left mouse press or release at a screen point (a touch arrives the same way)
func _mouse(at: Vector2, down: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = down
	m.position = at
	m.global_position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(m)
	await get_tree().process_frame
	await get_tree().process_frame

## the mouse moving to a screen point with the left button held, at this speed (pixels a second)
func _mouse_move(at: Vector2, v: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	m.velocity = v
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(m)
	await get_tree().process_frame

func _menu_checks() -> void:
	var cfg_before := FileAccess.get_file_as_string(Settings.path) if FileAccess.file_exists(Settings.path) else ""   # (character select saves)
	var char_before: String = Settings.character
	_log("AUTOTEST menu: start screen shown=%s state=%s backdrop=%s" % [menu.visible and menu.screen == "start", game.state, backdrop.running and backdrop.cam.current])
	await _snap("p5_01_start_menu.png")
	await _mode_switch_checks()
	# the loading screen, put up again for a picture (it's gone by the time the checks start)
	var ls := LoadingScreen.new()
	ls.map = level.map
	ls.mode = game.mode
	add_child(ls)
	await ls.shown()
	await ls.step(0.55, "Lighting the rooms")
	await _wait(2.8)   # (all four panels dealt, five stars rolled in)
	await _snap("p6_00_loading.png")
	# loaded: all ten stars, and it holds for the rest of its seven seconds (or a key)
	ls.finish()
	await _wait(1.2)
	_log("AUTOTEST loading screen: held after loading=%s" % is_instance_valid(ls))
	await _snap("p6_00_loading_ready.png")
	if is_instance_valid(ls):
		ls.queue_free()
	# each of the backdrop's shots, half way through
	for i in MenuBackdrop.SHOTS.size():
		backdrop.jump(i, 0.5)
		await _wait(0.4)
		await _snap("p6_01_start_shot_%d.png" % i)
	# character select (AAA phase 6): PLAY opens it over the line-up; a few picks, back out and in again, then play as Glitch
	# (one of the test dummies, who should take over who you were)
	var was: String = player.character
	menu.show_select()
	await _wait(1.6)
	_log("AUTOTEST select: screen=%s line-up=%s camera=%s on %s, backdrop running=%s" % [menu.screen, line_up != null and line_up.running, line_up != null and line_up.cam.current, menu._cid(menu._sel), backdrop.running])
	await _snap("p6_13_select_%s.png" % menu._cid(menu._sel))
	for i in [1, 3, 9, 10, 11, 12, 13]:   # (10 to 13: the four made from the template)
		menu._select_to(i)
		await _wait(1.8)
		await _snap("p6_13_select_%s.png" % menu._cid(i))
	# Random (Pete, 4 Dec): the row spins fast, slows and stops on someone for you (the check says who: Kitty). The
	# arrows do nothing while it spins, and Play mid-spin lands it at once without starting the match
	var spin_from: int = menu._sel
	menu._select_random(6)
	var spin_plan: float = menu._spin_secs
	var spin_t0 := Time.get_ticks_msec()
	var spin_passed := {}
	var spin_ignored := true
	var spin_shot := false
	while menu._spin_on and Time.get_ticks_msec() - spin_t0 < 9000:
		await get_tree().process_frame
		spin_passed[menu._sel] = true
		if menu._spin_on:
			var before: int = menu._sel
			menu._select_to(before + 3)
			spin_ignored = spin_ignored and menu._sel == before
		if not spin_shot and Time.get_ticks_msec() - spin_t0 > 500:
			spin_shot = true
			await _snap("p6_13_select_random_spinning.png")
	var spin_took := (Time.get_ticks_msec() - spin_t0) / 1000.0
	await _wait(0.8)
	_log("AUTOTEST select random: from %s, spun %.1f s (planned %.1f) past %d of %d, stopped on %s (want %s), line-up on %s, arrows ignored mid-spin=%s, row let go=%s, holding on them before the match=%s (want true)" % [menu._cid(spin_from), spin_took, spin_plan, spin_passed.size(), CAST.size(), menu._cid(menu._sel), menu._cid(6), line_up.ids[line_up.sel], spin_ignored, line_up._hold == INF, menu._land_on])
	await _snap("p6_13_select_random_stopped.png")
	menu._land_on = false   # (the check stays on character select; the hold's own start is checked at the end)
	# its button hangs above the row, over the one you're on (Pete, 4 Dec); Up from Play reaches it; a click spins
	var rb: Button = menu._sel_random
	var rb_rect: Rect2 = rb.get_global_rect()
	var chosen: Node3D = line_up._stands[line_up.sel]
	var head: Vector2 = line_up.cam.unproject_position(chosen.global_position + Vector3.UP * 2.0)
	var play_btn: Control = menu._first
	_log("AUTOTEST select random button: at %v size %v, %d px off the chosen one's middle, its bottom %d px above their head, on screen=%s, Up from Play=%s (want about 0, above 0, true, RandomButton)" % [rb_rect.position, rb_rect.size, roundi(rb_rect.get_center().x - head.x), roundi(head.y - rb_rect.end.y), get_viewport().get_visible_rect().encloses(rb_rect), play_btn.get_node(play_btn.focus_neighbor_top).name])
	await _mouse(rb_rect.get_center(), true)
	await _mouse(rb_rect.get_center(), false)
	await _wait(0.4)
	var spin_to: int = menu._spin_to
	var spin_mid: bool = menu._spin_on
	menu._select_play()
	_log("AUTOTEST select random then Play mid-spin: was spinning=%s, landed on %s (heading for %s, not %s), screen=%s, spinning=%s (want true, where it was heading, select, false)" % [spin_mid, menu._cid(menu._sel), menu._cid(spin_to), menu._cid(6), menu.screen, menu._spin_on])
	await _wait(0.6)
	menu._select_back()   # (Back in the hold: no match)
	await _wait(0.3)
	_log("AUTOTEST select back: screen=%s line-up running=%s backdrop running=%s" % [menu.screen, line_up.running, backdrop.running])
	# (15 Dec) Quit asks first
	menu.show_quit()
	await _wait(0.3)
	var quit_screen: String = menu.screen
	var quit_focus := get_viewport().gui_get_focus_owner()
	var quit_on: String = (quit_focus as Button).text if quit_focus is Button else "nothing"
	await _press(KEY_ESCAPE)
	await _wait(0.3)
	_log("AUTOTEST quit asks first: screen=%s, the focus on %s, Esc goes back to %s (want quit, STAY, start)" % [quit_screen, quit_on, menu.screen])
	# dragging the row, a flick, a tap on a neighbour and the big arrows (Pete, 1 Dec: drag to choose, big arrows on mobile)
	menu.big_arrows = true
	menu.show_select()
	if get_viewport().get_visible_rect().size.x < 400.0:
		menu._sel_random.hide()   # (the headless window is tiny: Random would be under every press, and now it starts a match)
	menu._select_to(2)
	await _wait(1.6)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var kpx: float = vs.y / 1080.0
	var from := Vector2(vs.x * 0.72, vs.y * 0.5)
	await _mouse(from, true)
	for s in 12:
		await _mouse_move(from - Vector2(2.2 * menu.DRAG_PX * kpx * (s + 1) / 12.0, 0), Vector2(-300, 0))
	var mid_sel: int = menu._sel
	await _mouse(from - Vector2(2.2 * menu.DRAG_PX * kpx, 0), false)
	_log("AUTOTEST select drag: from %s, dragged two to the left: chose %s on the way, settled on %s (want %s)" % [menu._cid(2), menu._cid(mid_sel), menu._cid(menu._sel), menu._cid(4)])
	await _wait(1.2)
	await _mouse(from, true)
	var flick_on: bool = menu._drag_on
	await _mouse_move(from + Vector2(40 * kpx, 0), Vector2(2400, 0))
	var flick_at: float = menu._drag_at
	await _mouse(from + Vector2(40 * kpx, 0), false)
	_log("AUTOTEST select flick: a short quick flick right moved to %s (want %s); window %v, press seen=%s, row at %.2f" % [menu._cid(menu._sel), menu._cid(3), vs, flick_on, flick_at])
	await _wait(1.8)
	var nb: Vector2 = line_up.cam.unproject_position((line_up._stands[wrapi(menu._sel + 1, 0, line_up._stands.size())] as Node3D).global_position + Vector3.UP * 1.0)
	await _mouse(nb, true)
	await _mouse(nb, false)
	_log("AUTOTEST select tap: tapped the next one in the row at %v: now on %s (want %s)" % [nb, menu._cid(menu._sel), menu._cid(4)])
	await _wait(1.8)
	var bl: Node = menu.find_child("BigArrowLeft", true, false)
	var br: Node = menu.find_child("BigArrowRight", true, false)
	_log("AUTOTEST select big arrows: shown=%s size %s, touch screen here=%s" % [bl != null and br != null and (br as Control).is_visible_in_tree(), str((br as Control).size) if br else "-", DisplayServer.is_touchscreen_available()])
	if br and vs.x < 400.0:   # (headless: the window is too small to lay the screen out, so press it directly)
		(br as Button).pressed.emit()
		await get_tree().process_frame
		_log("AUTOTEST select big arrow right: now on %s (want %s)" % [menu._cid(menu._sel), menu._cid(5)])
	elif br:
		await _mouse((br as Control).get_global_rect().get_center(), true)
		await _mouse((br as Control).get_global_rect().get_center(), false)
		_log("AUTOTEST select big arrow right: now on %s (want %s)" % [menu._cid(menu._sel), menu._cid(5)])
	await _wait(1.8)
	await _snap("p6_39_select_big_arrows.png")
	menu.big_arrows = false
	menu.show_select()
	menu._select_to(5)
	await _wait(1.8)
	_log("AUTOTEST select big arrows on desktop: shown=%s (want false: phones and tablets only, Pete)" % [menu.find_child("BigArrowLeft", true, false) != null])
	await _snap("p6_13_select_%s.png" % menu._cid(5))
	# Random lands, holds on who it got for a moment, then starts the match by itself (Pete, 6 Dec)
	menu._select_random(5)
	var land_t0 := Time.get_ticks_msec()
	var land_stop := -1.0
	while menu.visible and Time.get_ticks_msec() - land_t0 < 12000:
		await get_tree().process_frame
		if land_stop < 0.0 and not menu._spin_on:
			land_stop = (Time.get_ticks_msec() - land_t0) / 1000.0
	_log("AUTOTEST select random starts the match: stopped at %.1f s, match started at %.1f s (want about %.1f later), menu shown=%s (want false), playing as %s (want %s)" % [land_stop, (Time.get_ticks_msec() - land_t0) / 1000.0, menu.LAND_HOLD, menu.visible, Settings.character, menu._cid(5)])
	await get_tree().process_frame
	var who := {}
	var twice := []
	for f in game.fighters:
		if who.has(f.character):
			twice.append(f.character)
		who[f.character] = true
	_log("AUTOTEST select play: you %s (were %s), saved %s, line-up freed=%s, the others %s, twice %s" % [player.character, was, Settings.character, line_up == null, str(game.fighters.filter(func(f): return f != player).map(func(f): return "%s=%s" % [f.display_name, f.character])), str(twice)])
	_log("AUTOTEST menu: after Play state=%s hud=%s" % [game.state, hud.visible])
	while game.state != "fight":
		await get_tree().physics_frame
	await _wait(1.5)
	# (15 Dec) the held scoreboard, the pause when the window loses focus, the UI fitted to the window
	Input.action_press("scoreboard")
	await _wait(0.4)
	var board_up: bool = hud._board_card.visible
	var board_rows: int = hud._board.get_child_count() - 1
	Input.action_release("scoreboard")
	await _wait(0.2)
	var board_gone: bool = not hud._board_card.visible
	var focus_paused := _pause_for_focus()
	var focus_screen: String = menu.screen
	menu.hide_menu()
	await _on_resume()
	await _wait(0.2)
	_log("AUTOTEST scoreboard: held shows it=%s with %d of the match's %d, let go hides it=%s; focus lost pauses=%s (screen %s), resumed=%s; the UI's fit at 1600x900 %.2f, 1920x1080 %.2f, 3840x2160 %.2f, 1280x1024 %.2f, now %.2f (want true, everyone, true, true, pause, true, 0.83, 1.00, 2.00, 0.80)" % [board_up, board_rows, game.fighters.size(), board_gone, focus_paused, focus_screen, not get_tree().paused, ui_fit(Vector2(1600, 900)), ui_fit(Vector2(1920, 1080)), ui_fit(Vector2(3840, 2160)), ui_fit(Vector2(1280, 1024)), get_window().content_scale_factor])
	await _press(KEY_ESCAPE)
	await _wait(0.2)
	_log("AUTOTEST pause: paused=%s screen=%s" % [get_tree().paused, menu.screen])
	await _snap("p5_04_pause.png")
	# (18 Dec, the review's T7) the build shown small on pause, the log's first line, and Settings → Game → Log folder
	var log_btn: Button = null
	menu.show_settings("pause", "game")
	await get_tree().process_frame
	for b in menu._root.find_children("*", "Button", true, false):
		if (b as Button).text == "Open":
			log_btn = b
	var opens_was: int = menu.log_opens
	var found := log_btn != null   # (read now: the pause screen below frees it)
	# (Pete, 18 Dec) in a match the bots' level is only shown: no Easy / Normal / Hard / Random buttons on this tab
	var lvl_btns: int = menu._root.find_children("*", "Button", true, false).filter(func(b): return (b as Button).toggle_mode and (b as Button).text in ["Easy", "Normal", "Hard", "Random"]).size()
	_log("AUTOTEST bots level in a match: shown as words=%s, level buttons on the tab %d (want true, 0)" % [menu.bots_locked, lvl_btns])
	if log_btn:
		log_btn.pressed.emit()
	var first_line := ""
	var lf := FileAccess.open("user://logs/godot.log", FileAccess.READ)
	while lf and not lf.eof_reached() and first_line == "":
		var ln := lf.get_line()
		if ln.begins_with("FunTazeeYah "):
			first_line = ln
	menu.show_pause()
	await get_tree().process_frame
	_log("AUTOTEST version: on pause '%s' (want dev build here, v<date>.<count> · <commit> in a build); Log folder button %s, pressed %d (want found, 1; the checks don't open it); the log's line: %s" % [menu.version_label.text if is_instance_valid(menu.version_label) else "none", "found" if found else "missing", menu.log_opens - opens_was, first_line if first_line != "" else "(not in user://logs/godot.log: headless runs may not write it)"])
	# every settings tab (Pete, 27 Nov: professional menus, 1v1's as the base)
	var rows := {}
	for t in menu.TABS:
		menu.show_settings("pause", t[0])
		await get_tree().process_frame
		await get_tree().process_frame
		rows[t[0]] = menu._root.find_children("*", "HSlider", true, false).size() + menu._root.find_children("*", "Button", true, false).filter(func(b): return (b as Button).toggle_mode).size()
		await _snap("p5_02_settings_%s.png" % t[0])
	_log("AUTOTEST settings tabs: %s (sliders + choice buttons each)" % str(rows))
	var preset_was: String = Settings.preset
	for q in ["low", "medium", "high", "ultra"]:
		Settings.apply_preset(q)
		_on_settings_changed("quality")
		await get_tree().process_frame
		_log("AUTOTEST preset %s: sdfgi=%s ssao=%s ssr=%s fog=%s ssil=%s glow=%s probes=%s msaa=%d sun shadows %.0f m, room shadows %s" % [q, _env.sdfgi_enabled, _env.ssao_enabled, _env.ssr_enabled, _env.volumetric_fog_enabled, _env.ssil_enabled, _env.glow_enabled, _probes.visible if _probes else false, get_viewport().msaa_3d, _sun.directional_shadow_max_distance, lights._shadows if lights else false])
	Settings.ssr = false   # one effect changed: the preset reads Custom
	_log("AUTOTEST preset custom: after turning reflections off it reads %s" % Settings.matching_preset())
	Settings.apply_preset(preset_was if preset_was != "custom" else "high")
	_on_settings_changed("quality")
	# display options take effect
	var keep := {"aa": Settings.aa, "max_fps": Settings.max_fps, "render_scale": Settings.render_scale, "brightness": Settings.brightness, "ui_scale": Settings.ui_scale}
	Settings.aa = "fxaa"
	Settings.max_fps = 60
	Settings.render_scale = 77
	Settings.brightness = 120
	Settings.ui_scale = 110
	_on_settings_changed("display")
	await get_tree().process_frame
	_log("AUTOTEST display: fxaa=%s msaa=%d max_fps=%d 3d scale %.2f (%s) brightness %.2f ui %.2f debanding %s" % [get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA, get_viewport().msaa_3d, Engine.max_fps, get_viewport().scaling_3d_scale, "FSR" if get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR else "bilinear", _env.adjustment_brightness, get_window().content_scale_factor, get_viewport().use_debanding])
	Settings.aa = "smaa"
	_on_settings_changed("display")
	await get_tree().process_frame
	var smaa_ok := get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA and get_viewport().msaa_3d == Viewport.MSAA_DISABLED
	Settings.aa = "fsr2"
	_on_settings_changed("display")
	await get_tree().process_frame
	_log("AUTOTEST display aa: smaa=%s, fsr2 at 77%% = %s (taa %s, msaa %d)" % [smaa_ok, "FSR 2" if get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 else "not FSR 2", get_viewport().use_taa, get_viewport().msaa_3d])
	for k in keep:
		Settings.set(k, keep[k])
	_on_settings_changed("display")
	Settings.vol_weapons = 3
	_on_settings_changed("audio")
	_log("AUTOTEST volume: Weapons bus %.1f dB (setting 3 = 30%%)" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Weapons")))
	Settings.vol_weapons = 8
	_on_settings_changed("audio")
	menu.show_keys("pause")
	await get_tree().process_frame
	await get_tree().process_frame
	await _snap("p5_03_keys.png")
	var before: String = menu.key_name("jump")
	menu._bind("jump", (func():
		var k := InputEventKey.new()
		k.physical_keycode = KEY_K
		return k).call(), false)
	_log("AUTOTEST rebind: jump %s -> %s" % [before, menu.key_name("jump")])
	menu._bind("jump", _key_defaults["jump"], false)
	_log("AUTOTEST rebind reset: jump %s" % menu.key_name("jump"))
	# a key already in use swaps over: jump onto crouch's key
	var crouch_key: String = menu.key_name("crouch")
	menu._bind("jump", (menu._kb_event("crouch") as InputEvent).duplicate(), true)
	_log("AUTOTEST rebind swap: jump -> %s, crouch now %s (was %s)" % [menu.key_name("jump"), menu.key_name("crouch"), crouch_key])
	menu._set_event("jump", _key_defaults["jump"], false)
	menu._set_event("crouch", _key_defaults["crouch"], false)
	# Reset all settings puts every option back
	Settings.fov = 95.0
	Settings.xh_style = "circle"
	# (Pete, 18 Dec) pressed in a match, it leaves the bots' level as the match began; on the start screen it resets it too
	var lvl_keep := "hard" if Settings.default_of("bots") != "hard" else "easy"
	var in_game_was: bool = menu.in_game
	Settings.bots = lvl_keep
	menu.in_game = true
	menu.reset_settings()
	var lvl_kept: String = Settings.bots
	Settings.fov = 95.0
	Settings.bots = lvl_keep
	menu.in_game = false
	menu.reset_settings()
	menu.in_game = in_game_was
	_log("AUTOTEST reset all: fov %.0f, crosshair %s, keys saved %d; the bots' level after it in a match %s (want %s, kept), on the start screen %s (want %s)" % [Settings.fov, Settings.xh_style, Settings.keys.size(), lvl_kept, lvl_keep, Settings.bots, Settings.default_of("bots")])
	# leave the saved settings as they were before the checks
	if cfg_before != "":
		var fw := FileAccess.open(Settings.path, FileAccess.WRITE)
		fw.store_string(cfg_before)
		fw.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.character = char_before   # (with no saved file, _ready keeps what's in memory)
	Settings._ready()
	_on_settings_changed("all")
	# (9 Dec) with drawing on its own thread this runs on from the picture above inside a physics step, where Godot's
	# physics can't be unpaused: _unpause waits for the frame proper (it logged 'p_elem->_root' 40 to 120 times before)
	var mid_step := Engine.is_in_physics_frame()
	menu.hide_menu()
	await _on_resume()
	var resumed := not get_tree().paused
	await get_tree().process_frame
	_log("AUTOTEST resume: paused=%s (asked for inside a physics step=%s, unpaused once it was asked=%s)" % [get_tree().paused, mid_step, resumed])
	# the crosshair (Pete, 27 Nov): red over an enemy in reach, and a different style from the settings
	if not dummies.is_empty():
		var dx: Node = dummies[0]
		dx.shield_t = 0.0
		player.give_gun("mp5", 20)
		Settings.camera_mode = "first"   # (so the crosshair is on the line _face aims down)
		player.apply_camera_mode()
		player.place(dx.global_position + Vector3(10.0, 0.05, 0), 0.0)   # (along the front lawn: in front of it is the hedge since 1 Dec)
		_face(player, dx.global_position + Vector3.UP * 1.2)
		await _wait(0.5)
		var red_on: bool = hud._on_target
		await _snap("p5_05_crosshair_on_target.png")
		player.yaw += 0.5
		await _wait(0.2)
		var red_off: bool = hud._on_target
		Settings.xh_style = "circle"
		Settings.xh_color = "#3dff6e"
		Settings.xh_size = "l"
		await _wait(0.2)
		await _snap("p5_06_crosshair_circle_green.png")
		_log("AUTOTEST crosshair: red on an enemy=%s, off them=%s, style %s" % [red_on, red_off, Settings.xh_style])
		Settings._ready()   # back to what's saved
		player.apply_camera_mode()
		player.gun_id = ""
		player.select_slot("melee")
