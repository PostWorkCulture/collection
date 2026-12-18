extends Node
## Saved player settings, stored in user://settings.cfg (the checks: settings_checks.cfg). Phase 1: camera, field of view, mouse sensitivity; phase 4:
## bot difficulty; phase 5: graphics quality, volumes in 10% steps, key bindings. 27 Nov (Pete: "professional menus
## with all the options you'd typically find in an FPS", 1v1's settings as the base): display, aim and controller
## feel, the crosshair and hit feedback, and a reset. ui/menu.gd shows them; main.gd, fighter.gd and hud.gd use them.

# ---- view and graphics
var camera_mode := "third"   # "third" (default, as on the web) or "first"
var fov := 70.0
var quality := "high"        # graphics: "low", "medium" or "high"
var aa := "msaa2"            # anti-aliasing: "off", "fxaa", "smaa", "msaa2", "msaa4", "taa", "fsr2"
var render_scale := 100      # % of the screen's resolution the 3D view is drawn at
var brightness := 100        # %
var preset := "high"         # graphics preset: "low", "medium", "high", "ultra", or "custom" once one of its settings is changed
var shadows := "high"        # "low" (sun's only, shorter), "medium", "high", "ultra" (further, softer edges)
var ssao := true             # ambient occlusion
var ssil := true             # indirect light (screen-space)
var ssr := true              # reflections (screen-space, and the rooms' reflection probes)
var fog := true              # light shafts: the faint haze the sun lights
var glow := true             # glow round bright lamps and signs
## what each graphics preset sets (Settings → Graphics); render resolution, field of view and brightness are left alone
const PRESETS := {
	"low": {"quality": "low", "aa": "off", "shadows": "low", "ssao": false, "ssil": false, "ssr": false, "fog": false, "glow": false},
	"medium": {"quality": "medium", "aa": "msaa2", "shadows": "medium", "ssao": true, "ssil": false, "ssr": false, "fog": false, "glow": true},
	"high": {"quality": "high", "aa": "msaa2", "shadows": "high", "ssao": true, "ssil": true, "ssr": true, "fog": true, "glow": true},
	"ultra": {"quality": "high", "aa": "msaa4", "shadows": "ultra", "ssao": true, "ssil": true, "ssr": true, "fog": true, "glow": true},
}
# ---- display
var window_mode := "borderless"   # "windowed", "borderless" (full screen without a border) or "fullscreen"
## (Pete, 6 Dec: the game starts full screen, borderless; it was windowed. A file saved before then with "windowed",
## the old default, moves to borderless once; one saved since keeps whatever you picked)
var window_v := 2
var vsync := true
var max_fps := 0             # 0 = no limit
var show_fps := true
var show_help := true        # the controls line along the bottom of the screen
var colour_blind := "off"    # the markers' colours (ui/ui_style.gd PALETTES): "off", "red_green" or "blue_yellow"
var ui_scale := 100          # % size of the HUD and menus
var shake := true            # the view shakes with explosions, and the game holds a blink on your hardest hits (feel/feel.gd)
var reduce_flash := false    # a stun's white flash on your screen is a soft grey veil instead (Pete, 18 Dec: the review's P11)
# ---- sound
var vol_master := 10         # volumes 0-10 (each step is 10%)
var vol_weapons := 8
var vol_sfx := 8
var vol_music := 6
var vol_voice := 8
var hit_sound := true        # the thud when you land a hit
var mute_unfocused := true   # quiet while the game is in the background
var subtitles := false       # sound captions: what you hear and which way (ui/captions.gd)
# ---- mouse and controller
var sensitivity := 7.0       # 3-39 in notches of 4, shown 1-10 (Pete, 12 Dec); 7 is notch 2 (the web game's slider went to 10; Pete, 1 Dec: much higher), same curve
var ads_sensitivity := 100   # % of your look speed while aiming down sights
var invert_y := false
var pad_sensitivity := 6.0   # 2-20 in notches of 2, shown 1-10 (12 Dec); the right stick
var pad_invert_y := false
var aim_toggle := false      # aim: hold (false) or press to toggle
var crouch_hold := false     # crouch: press to toggle (false) or hold
var vibration := true        # the controller rumbles (fighter.gd rumble)
var aim_assist := "on"       # controller only: "off", "easy" (on Easy bots only) or "on" (the default since 18 Dec, Pete: the review's P7; "easy" before)
var assist_v := 2           # (a file saved before then, without this, still has the old default "easy": it moves to "on" once)
# ---- crosshair and hits
var xh_style := "crossdot"   # "crossdot", "cross", "tee", "dot", "circle"
var xh_color := "#ffffff"
var xh_size := "m"           # "s", "m", "l"
var xh_thick := "m"          # "s", "m", "l"
var xh_opacity := 100        # %
var xh_outline := true
var xh_dynamic := true       # opens with your gun's spread
var xh_red := true           # turns red when an enemy is under it and in reach
var hit_marker := true
var dmg_numbers := true
# ---- game
var bots := "normal"         # bot difficulty: "easy", "normal" or "hard"
var map := "mansion"         # which map: "mansion" or "valley" (Pete, 1 Dec: the Valley as a second map)
var mode := "collection"     # which game mode: "collection", "hide" (Hide & Seek) or "king" (King of the Hill; Pete, 6 Dec)
var hide_role := "random"    # Hide & Seek: who you start round 1 as, "hider", "seeker" or "random" (Pete, 13 Dec)
var character := "wednesday" # who you play (character select, AAA phase 6); kept by Reset all settings
var tips := true             # the first-run tutorial's tips (ui/tutorial.gd): on until your first match has shown them
var tips_king := true        # and King of the Hill's own, till your first match of it (Settings' Tutorial tips row sets all three)
var tips_splat := true       # and Sniper Splat!'s (15 Dec)
var menu_song := 0           # the menu song heard last (1-4, main.gd MENU_SONGS; 0: none yet): the next menu plays another
var start_done: Array = []   # the start screen's rows chosen ("mode", "map", "bots", "hide_role"): kept between launches, so PLAY is
                             # ready with your last choices (Pete, 16 Dec: "Yes, remember them"; till then only till the game closed)
var keys := {}               # action -> saved binding ("k:<physical keycode>" or "m:<mouse button>"), only rebound ones
var play_now := false        # "Play again" from the results skips the start screen once (not saved)
var mode_next := ""          # a mode Random drew, or Play again's: the mode the next load plays (not saved)
var map_next := ""        # the win screen's Play again / Next map: the map the next load builds, whatever else says (not saved)
var quick_load := false     # the start screen's Map choice: the next load doesn't wait to show the rules (not saved)
var open_select := false     # and opens character select once it's built (Play pressed with another map chosen; not saved)
var kept := {}               # path -> resource: the models, textures and lightmap already read, kept between reloads (main.gd, not saved)

const PATH := "user://settings.cfg"
## (18 Dec, the review's T4) the checks (autotest.json, or --autotest=<file>, "enabled": true) keep their own settings
## file: they read and wrote the player's own (the 17 Dec menu check left its character in it)
const CHECKS_PATH := "user://settings_checks.cfg"
var path := PATH
## what's saved: [section, key, property]
const SAVED := [
	["view", "camera", "camera_mode"], ["view", "fov", "fov"], ["view", "quality", "quality"], ["view", "aa", "aa"],
	["view", "render_scale", "render_scale"], ["view", "brightness", "brightness"], ["view", "preset", "preset"],
	["view", "shadows", "shadows"], ["view", "ssao", "ssao"], ["view", "ssil", "ssil"], ["view", "ssr", "ssr"],
	["view", "fog", "fog"], ["view", "glow", "glow"],
	["display", "window_mode", "window_mode"], ["display", "window_v", "window_v"], ["display", "vsync", "vsync"], ["display", "max_fps", "max_fps"],
	["display", "show_fps", "show_fps"], ["display", "show_help", "show_help"], ["display", "colour_blind", "colour_blind"], ["display", "ui_scale", "ui_scale"], ["display", "shake", "shake"], ["display", "reduce_flash", "reduce_flash"],
	["audio", "master", "vol_master"], ["audio", "weapons", "vol_weapons"], ["audio", "sfx", "vol_sfx"],
	["audio", "music", "vol_music"], ["audio", "voice", "vol_voice"], ["audio", "hit_sound", "hit_sound"],
	["audio", "mute_unfocused", "mute_unfocused"], ["audio", "subtitles", "subtitles"],
	["input", "sensitivity", "sensitivity"], ["input", "ads_sensitivity", "ads_sensitivity"], ["input", "invert_y", "invert_y"],
	["input", "pad_sensitivity", "pad_sensitivity"], ["input", "pad_invert_y", "pad_invert_y"], ["input", "aim_toggle", "aim_toggle"],
	["input", "crouch_hold", "crouch_hold"], ["input", "aim_assist", "aim_assist"], ["input", "assist_v", "assist_v"], ["input", "vibration", "vibration"], ["input", "keys", "keys"],
	["crosshair", "style", "xh_style"], ["crosshair", "color", "xh_color"], ["crosshair", "size", "xh_size"],
	["crosshair", "thickness", "xh_thick"], ["crosshair", "opacity", "xh_opacity"], ["crosshair", "outline", "xh_outline"],
	["crosshair", "dynamic", "xh_dynamic"], ["crosshair", "red_on_target", "xh_red"], ["crosshair", "hit_marker", "hit_marker"],
	["crosshair", "damage_numbers", "dmg_numbers"],
	["game", "bots", "bots"], ["game", "map", "map"], ["game", "mode", "mode"], ["game", "hide_role", "hide_role"], ["game", "character", "character"], ["game", "menu_song", "menu_song"], ["game", "tips", "tips"], ["game", "tips_king", "tips_king"], ["game", "tips_splat", "tips_splat"], ["game", "start_done", "start_done"],
]
var _defaults := {}

func _ready() -> void:
	for s in SAVED:
		var v: Variant = get(s[2])
		_defaults[s[2]] = v.duplicate() if v is Dictionary else v
	if _checks_running():
		path = CHECKS_PATH
	else:
		_carry_over()
	var c := ConfigFile.new()
	if c.load(path) == OK:
		for s in SAVED:
			set(s[2], c.get_value(s[0], s[1], get(s[2])))
		if not c.has_section_key("display", "window_v"):   # saved when windowed was the default
			if window_mode == "windowed":
				window_mode = "borderless"
			window_v = 2
		if not c.has_section_key("input", "assist_v"):   # saved when aim assist was Easy bots only by default
			if aim_assist == "easy":
				aim_assist = "on"
			assist_v = 2
		if not c.has_section_key("view", "preset"):   # saved before the presets: the preset its quality was
			var aa_was: String = aa
			apply_preset(quality if PRESETS.has(quality) else "high")
			if aa_was != aa:
				aa = aa_was
				preset = "custom"
	if path == CHECKS_PATH:
		window_mode = "windowed"   # (the checks run in a window, at the size --resolution gives)

## the checks are running: autotest.json (or the file --autotest= names) with "enabled": true, as main.gd reads it
static func _checks_running() -> bool:
	var file := "res://autotest.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			file = a.trim_prefix("--autotest=")
			if not file.begins_with("res://") and not file.is_absolute_path():
				file = "res://" + file
	if not FileAccess.file_exists(file):
		return false
	var t: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	return t is Dictionary and bool((t as Dictionary).get("enabled", false))

## (Pete, 11 Dec: the game renamed FunTazeeYah, "remove imok completely") the user folder is named after the game, so
## it moved from app_userdata\imok Collection to app_userdata\FunTazeeYah: the first start under the new name copies
## the old folder's settings across, so nobody loses theirs
const OLD_DIR := "imok Collection"
func _carry_over() -> void:
	var here := OS.get_user_data_dir()
	if FileAccess.file_exists(PATH) or here.get_file() == OLD_DIR:
		return
	var old := here.get_base_dir().path_join(OLD_DIR).path_join("settings.cfg")
	if FileAccess.file_exists(old):
		DirAccess.copy_absolute(old, ProjectSettings.globalize_path(PATH))

## developer tools (F3's bot view, which names the open shop): run from the editor, or a build started with --dev
## (review, 2 Dec: it was open to every player and listed on the controls line)
func dev_tools() -> bool:
	return OS.has_feature("editor") or OS.get_cmdline_user_args().has("--dev") or OS.get_cmdline_args().has("--dev")

## set every graphics setting a preset covers
func apply_preset(p: String) -> void:
	if not PRESETS.has(p):
		return
	preset = p
	var d: Dictionary = PRESETS[p]
	for k in d:
		set(k, d[k])

## the preset whose settings match the ones now, or "custom" (its base quality isn't a setting you see, so it isn't compared)
func matching_preset() -> String:
	for p in PRESETS:
		var same := true
		for k in PRESETS[p]:
			if k != "quality" and get(k) != PRESETS[p][k]:
				same = false
				break
		if same:
			return p
	return "custom"

func save() -> void:
	var c := ConfigFile.new()
	for s in SAVED:
		c.set_value(s[0], s[1], get(s[2]))
	c.save(path)

## save one setting and leave the rest of the file as it was (the menu's song: nothing you set, so nothing else you
## were part-way through changing is written with it)
func save_one(prop: String) -> void:
	var c := ConfigFile.new()
	c.load(path)
	for s in SAVED:
		if s[2] == prop:
			c.set_value(s[0], s[1], get(prop))
	c.save(path)

## every setting back to how it came, keys included (then saved)
func reset_all() -> void:
	var who := character
	for p in _defaults:
		var v: Variant = _defaults[p]
		set(p, v.duplicate() if v is Dictionary else v)
	character = who   # your character isn't a setting to reset
	save()

func default_of(prop: String) -> Variant:
	return _defaults.get(prop)
