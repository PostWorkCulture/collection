extends RefCounted
## Which build this is (18 Dec, the review's T7: a tester's report couldn't be tied to a build). tools/export/windows.ps1
## writes it into the exported copy's project.godot as application/config/version: the commit's date and main's commit
## count (the .exe's own version), then the commit ("2026.12.18.1534 abc1234"). Run from the editor or a checkout,
## there is none: "dev build". Shown small on the start and pause screens (ui/menu.gd _hints) and logged with the
## graphics card at the start (main.gd), in the log Settings → Gameplay → Log folder opens.

static func text() -> String:
	var v := String(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	return ("v" + v.replace(" ", " · ")) if v != "" else "dev build"

## a line for the log: the build, the graphics card and its driver, the renderer, the system and the screen
static func report() -> String:
	return "FunTazeeYah %s · %s (%s) · %s %s · %s · %s %s · screen %s" % [text(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version(),
		RenderingServer.get_current_rendering_method(), OS.get_name(), OS.get_version(), str(DisplayServer.screen_get_size())]

## the folder the log is in
static func log_dir() -> String:
	return ProjectSettings.globalize_path("user://logs")
