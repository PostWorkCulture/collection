extends SceneTree
## prof.gd: where a frame goes in a bot match (8 Dec; see README.md). Started from the command line, no editor:
## godot --path <checkout>\collection -s <checkout>\tools\profile\prof.gd --windowed --resolution 1920x1080 -- --secs=90 --map=mansion
## Options after the "--": --map=mansion|valley, --secs=N, --hz=N (physics steps a second for this run), --ab,
## --nodraw (frames counted without the drawing stamps; set by itself when drawing has its own thread, which it has
## since 8 Dec: put Godot's own "--render-thread safe" before the "--" to time drawing on the main thread).
## It plays Collection on Normal in a window with v-sync off, whatever the saved settings say (nothing is saved).
## You play as a bot too (as the bot-match check does). Each rendered frame is split by time stamps:
##   physics steps (120 a second): the bots' thinking, the fighters' own step (both called from here so they can be
##   timed), the other things' physics scripts, then the physics engine and navigation
##   the frame: scripts, the HUD and menus, the animation trees, then skeletons / IK / tweens, then drawing
## --ab: every 2 s one thing is switched off in turn (see AB), to see what each costs.

var main: Node
var game: Node
var running := false
var acc := {}
var frames := 0
var steps := 0
var t_prev_post := 0     # the last frame's end of drawing
var t_pe := 0            # the end of the last physics step's scripts
var t_p0 := 0
var t_mark := {}
var brains: Array = []
var fighters: Array = []
var vps: Array = []
var secs := 90.0
var ab := false
var nodraw := false
var ab_i := 0
var ab_t := 0.0
var ab_acc := {}         # mode -> [frames, usec, steps]
var ab_frame0 := 0
var trees: Array = []
var win_t := 0
var win_f := 0
var wins: Array = []
var win_rows: PackedStringArray = []
var win_tot := 0
var win_fs := 0
var win_steps := 0
var split := false       # --split: every other script's own step and frame, timed by script
var sp_phys: Array = []  # [node, script path]
var sp_proc: Array = []
var sp_new: Array = []   # nodes added since the last frame, looked at once they're ready
var sp_pacc := {}        # script path -> usec in its physics steps
var sp_facc := {}        # script path -> usec in its frames
var sp_n := {}           # script path -> nodes taken over
var sp_left := {}        # scripts left alone (they switch their own processing on and off)
var AB := ["normal", "no animation", "characters hidden", "no HUD", "bots not thinking", "no shadows"]
var burn := 0             # --burn=N: with --ab, "normal" against the main thread kept busy N usec more a frame
var burning := false
var gpu := false         # --gpu: every 7 s the match is held still and each screen effect switched off in turn, for the graphics card's time with and without it
var gpu_acc := {}        # what was switched -> [ms in all, samples]
const GPU := ["as it is", "no SSIL", "SSIL low", "no SSR", "SSR 24 steps", "no SSAO", "no light shafts", "light shafts 48", "no glow", "no TAA", "no sun shadow", "sun shadow 4096", "no lamp shadows", "no ink outlines", "3D at 77%", "as it is again"]

func _initialize() -> void:
	_go.call_deferred()

func add(k: String, us: int) -> void:
	acc[k] = int(acc.get(k, 0)) + us

func mark(k: String, physics: bool) -> void:
	if not running:
		return
	var now := Time.get_ticks_usec()
	if physics:
		t_pe = now
	else:
		t_mark[k] = now

func _physics_process(delta: float) -> bool:
	if not running:
		return false
	var now := Time.get_ticks_usec()
	if t_pe > 0:
		add("physics engine + navigation", now - t_pe)
	elif t_prev_post > 0:
		add("present, input, waiting", now - t_prev_post)
		t_prev_post = 0
	t_pe = 0
	steps += 1
	var u := Time.get_ticks_usec()
	if not (ab and AB[ab_i] == "bots not thinking"):
		for b in brains:
			b._physics_process(delta)
	var u2 := Time.get_ticks_usec()
	add("bots thinking", u2 - u)
	for f in fighters:
		f._physics_process(delta)
	var u3 := Time.get_ticks_usec()
	add("fighters' step", u3 - u2)
	if split:
		for e: Array in sp_phys:
			if not is_instance_valid(e[0]):
				continue
			var n: Node = e[0]
			if not n.is_inside_tree() or not n.can_process():
				continue
			var a := Time.get_ticks_usec()
			n._physics_process(delta)
			sp_pacc[e[1]] = int(sp_pacc.get(e[1], 0)) + Time.get_ticks_usec() - a
		add("split physics scripts", Time.get_ticks_usec() - u3)
		u3 = Time.get_ticks_usec()
	t_mark["phys_nodes0"] = u3
	return false

func _process(_delta: float) -> bool:
	if not running:
		return false
	var now := Time.get_ticks_usec()
	if t_pe > 0:
		add("other physics scripts", t_pe - int(t_mark.get("phys_nodes0", t_pe)))   # (the last step's; earlier steps' are in the engine figure)
		add("physics engine + navigation", now - t_pe)
	elif t_prev_post > 0:
		add("present, input, waiting", now - t_prev_post)
	t_prev_post = 0
	t_pe = 0
	t_p0 = now
	if burning:   # (is the main thread what holds the frame rate? if so each frame gets this much longer)
		while Time.get_ticks_usec() - now < burn:
			pass
	if split:
		_split_take()
		var s0 := Time.get_ticks_usec()
		for e: Array in sp_proc:
			if not is_instance_valid(e[0]):
				continue
			var n: Node = e[0]
			if not n.is_inside_tree() or not n.can_process():
				continue
			var a := Time.get_ticks_usec()
			n._process(_delta)
			sp_facc[e[1]] = int(sp_facc.get(e[1], 0)) + Time.get_ticks_usec() - a
		add("split frame scripts", Time.get_ticks_usec() - s0)
	if nodraw:   # (a separate drawing thread: its signals come from that thread, so frames are counted here)
		frames += 1
		win_f += 1
		if now - win_t >= 5000000:
			wins.append(roundi(win_f * 1000000.0 / (now - win_t)))
			# what grew: the timed scripts' share of a frame, things drawn, nodes, bodies moving, each fighters' step
			var tot := 0
			for k in acc:
				tot += int(acc[k])
			var fs := int(acc.get("fighters' step", 0))
			win_rows.append("%d fps: timed %.2f ms a frame (fighters %.2f ms a step), %d objects, %d draw calls, %d nodes, %d bodies moving" % [wins[-1], (tot - win_tot) / 1000.0 / win_f, (fs - win_fs) / 1000.0 / maxi(steps - win_steps, 1),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS)])
			win_tot = tot
			win_fs = fs
			win_steps = steps
			win_t = now
			win_f = 0
		return false
	for v in vps:
		var rid: RID = v.get_viewport_rid()
		add("view cpu " + String(v.name), int(RenderingServer.viewport_get_measured_render_time_cpu(rid) * 1000.0))
		add("view gpu " + String(v.name), int(RenderingServer.viewport_get_measured_render_time_gpu(rid) * 1000.0))
	add("draw calls", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	add("objects drawn", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	add("bodies moving", PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS))
	return false

func _pre_draw() -> void:
	if not running or t_p0 == 0:
		return
	var now := Time.get_ticks_usec()
	var e: int = int(t_mark.get("end", now))
	var a: int = int(t_mark.get("anim0", e))
	var u: int = int(t_mark.get("ui0", a))
	add("scripts each frame", u - t_p0)
	add("HUD and menus", a - u)
	add("animation trees", e - a)
	add("skeletons, IK, tweens, timers", now - e)
	t_mark["draw0"] = now

func _post_draw() -> void:
	if not running or t_p0 == 0:
		return
	var now := Time.get_ticks_usec()
	add("drawing", now - int(t_mark.get("draw0", now)))
	t_prev_post = now
	frames += 1
	win_f += 1
	if now - win_t >= 5000000:
		wins.append(roundi(win_f * 1000000.0 / (now - win_t)))
		win_t = now
		win_f = 0

## (--split) takes over the step and the frame of every script node added since the last look, but the fighters and
## brains (timed already) and scripts that switch their own processing on and off (those stay as they are)
func _split_take() -> void:
	var todo := sp_new
	sp_new = []
	for i in todo.size():
		if not is_instance_valid(todo[i]):
			continue
		var n: Node = todo[i]
		if not n.is_inside_tree():
			continue
		var s: GDScript = n.get_script() as GDScript
		if s == null or s.resource_path == "" or n in fighters or n in brains or String(n.name).begins_with("ProfMark"):
			continue
		var key := s.resource_path.trim_prefix("res://")
		if key.begins_with("addons/"):
			continue
		var src := ""
		var b: GDScript = s
		while b != null:
			src += b.source_code
			b = b.get_base_script() as GDScript
		if n.is_physics_processing() and n.has_method("_physics_process"):
			if src.contains("set_physics_process("):
				sp_left[key + " (step)"] = true
			else:
				n.set_physics_process(false)
				sp_phys.append([n, key])
				sp_n[key] = int(sp_n.get(key, 0)) + 1
		if n.is_processing() and n.has_method("_process"):
			if src.contains("set_process("):
				sp_left[key + " (frame)"] = true
			else:
				n.set_process(false)
				sp_proc.append([n, key])
				sp_n[key] = int(sp_n.get(key, 0)) + 1
	if frames % 600 == 0:   # (drop the freed ones now and then)
		sp_phys = sp_phys.filter(func(e): return is_instance_valid(e[0]))
		sp_proc = sp_proc.filter(func(e): return is_instance_valid(e[0]))

func _gpu_set(k: String, on: bool) -> void:
	var env: Environment = main.get("_env")
	var sun: DirectionalLight3D = main.get("_sun")
	match k:
		"no SSIL":
			env.ssil_enabled = not on
		"SSIL low":
			RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW if on else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 2 if on else 4, 50.0, 300.0)
		"no SSR":
			env.ssr_enabled = not on
		"SSR 24 steps":
			env.ssr_max_steps = 24 if on else 48
		"no SSAO":
			env.ssao_enabled = not on
		"no light shafts":
			env.volumetric_fog_enabled = not on
		"light shafts 48":
			RenderingServer.environment_set_volumetric_fog_volume_size(48 if on else 64, 48 if on else 64)
		"no glow":
			env.glow_enabled = not on
		"no TAA":
			root.use_taa = not on
		"no sun shadow":
			sun.shadow_enabled = not on
		"sun shadow 4096":
			RenderingServer.directional_shadow_atlas_set_size(4096 if on else 8192, true)
		"no lamp shadows":
			for l in root.find_children("*", "Light3D", true, false):
				if l == sun:
					continue
				if on and l.shadow_enabled:
					l.set_meta("prof_sh", true)
					l.shadow_enabled = false
				elif not on and l.has_meta("prof_sh"):
					l.shadow_enabled = true
					l.remove_meta("prof_sh")
		"no ink outlines":
			for f in main.game.fighters:
				if f.model:
					f.model.set_ink(not on)
		"3D at 77%":
			root.scaling_3d_scale = 0.77 if on else 1.0

## (--gpu) the match held still where it is, each effect off for 40 frames, the graphics card's time for the last 25 kept
func _gpu_probe() -> void:
	running = false
	paused = true
	var rid := root.get_viewport_rid()
	for k: String in GPU:
		_gpu_set(k, true)
		var sum := 0.0
		for i in 40:
			await process_frame
			if i >= 15:
				sum += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		_gpu_set(k, false)
		var r: Array = gpu_acc.get(k, [0.0, 0])
		r[0] += sum / 25.0
		r[1] += 1
		gpu_acc[k] = r
	paused = false
	running = true

func _marker(k: String, prio: int, physics: bool) -> void:
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar k := \"\"\nfunc _physics_process(_d: float) -> void:\n\tget_tree().call(\"mark\", k, true)\nfunc _process(_d: float) -> void:\n\tget_tree().call(\"mark\", k, false)\n"
	gs.reload()
	var n: Node = gs.new()
	n.set("k", k)
	n.name = "ProfMark_" + k
	n.process_priority = prio
	n.process_physics_priority = prio
	root.add_child(n)
	n.set_physics_process(physics)

func _set_ab(mode: String, on: bool) -> void:
	match mode:
		"no animation":
			for t in trees:
				if is_instance_valid(t):
					t.active = not on
		"characters hidden":
			for f in fighters:
				if f.get("model") and is_instance_valid(f.model):
					f.model.visible = not on
		"main thread busy":
			burning = on
		"no HUD":
			var hud: Node = main.get("hud")
			if hud:
				hud.visible = not on
				hud.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
		"no shadows":
			for l in root.find_children("*", "Light3D", true, false):
				if on and l.shadow_enabled:
					l.set_meta("prof_sh", true)
					l.shadow_enabled = false
				elif not on and l.has_meta("prof_sh"):
					l.shadow_enabled = true
					l.remove_meta("prof_sh")

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.substr(7))
		if a == "--ab":
			ab = true
		if a == "--split":
			split = true
		if a == "--gpu":
			gpu = true
		if a.begins_with("--burn="):
			burn = int(a.substr(7))
			AB = ["normal", "main thread busy"]
	var st: Node = root.get_node("Settings")
	st.window_mode = "windowed"
	st.vsync = false
	st.max_fps = 0
	st.play_now = true
	st.mode = "collection"
	st.bots = "normal"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			st.map = a.substr(6)
		if a.begins_with("--hz="):
			Engine.physics_ticks_per_second = int(a.substr(5))
	print("PROF settings: map %s mode %s preset %s shadows %s aa %s scale %s bots %s" % [st.map, st.mode, st.preset, st.shadows, st.aa, st.render_scale, st.bots])
	change_scene_to_file("res://main.tscn")
	while true:
		await process_frame
		main = current_scene
		if main and main.get("game") and main.game.get("state") == "fight":
			break
	game = main.game
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var player: Node = main.player
	player.autopilot = true
	main._add_brain(player, "duelist")
	await create_timer(4.0).timeout
	fighters = game.fighters.duplicate()
	for f in fighters:
		var b: Node = main._brain(f)
		if b:
			brains.append(b)
			b.set_physics_process(false)
		f.set_physics_process(false)
	trees = root.find_children("*", "AnimationTree", true, false)
	for t in trees:
		t.process_priority = 500000
	var ui_n := 0
	for n in root.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s and s.resource_path.begins_with("res://ui/"):
			n.process_priority = 400000
			ui_n += 1
	_marker("ui0", 399999, false)
	_marker("anim0", 499999, false)
	_marker("end", 1000000, true)
	vps = [root]
	for v in root.find_children("*", "SubViewport", true, false):
		vps.append(v)
	for v in vps:
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	nodraw = OS.get_cmdline_user_args().has("--nodraw") or not RenderingServer.is_on_render_thread()
	if not nodraw:
		RenderingServer.frame_pre_draw.connect(_pre_draw)
		RenderingServer.frame_post_draw.connect(_post_draw)
	print("PROF start: window %s, screen %s at %.0f Hz, %d fighters, %d brains, %d animation trees, %d ui scripts, %d viewports, physics %d a second" % [DisplayServer.window_get_size(), DisplayServer.screen_get_size(), DisplayServer.screen_get_refresh_rate(), fighters.size(), brains.size(), trees.size(), ui_n, vps.size(), Engine.physics_ticks_per_second])
	# what there is to bump into
	var kinds := {}
	var faces := 0
	var big: Array = []
	var bodies := {}
	for n in root.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.shape == null or cs.disabled:
			continue
		var par: Node = cs.get_parent()
		var k := "%s / %s" % [par.get_class(), cs.shape.get_class()]
		kinds[k] = int(kinds.get(k, 0)) + 1
		bodies[par] = true
		if cs.shape is ConcavePolygonShape3D:
			var fc: int = (cs.shape as ConcavePolygonShape3D).get_faces().size() / 3
			faces += fc
			big.append([fc, String(par.name) + "/" + String(cs.name)])
	big.sort_custom(func(x, y): return x[0] > y[0])
	print("PROF world: physics engine '%s', %d bodies and areas, shapes %s, %d trimesh triangles, biggest %s" % [ProjectSettings.get_setting("physics/3d/physics_engine"), bodies.size(), str(kinds), faces, str(big.slice(0, 6))])
	var f0: CharacterBody3D = fighters[0]
	print("PROF fighter body: layer %d mask %d, margin %.3f, max slides %d, floor snap %.2f, shapes %s" % [f0.collision_layer, f0.collision_mask, f0.safe_margin, f0.max_slides, f0.floor_snap_length, str(f0.find_children("*", "CollisionShape3D", false, false).map(func(c): return c.shape.get_class()))])
	if split:
		sp_new = root.find_children("*", "", true, false)
		node_added.connect(func(n: Node): sp_new.append(n))
	await process_frame
	for sc in [fighters[0].get_script() as GDScript, load("res://characters/character_model.gd") as GDScript]:
		var d: Variant = sc.get("prof")
		if d is Dictionary:
			(d as Dictionary).clear()
	(fighters[0].get_script() as GDScript).set("view_skips", 0)
	if OS.get_cmdline_user_args().has("--nocull"):   # (every body animated, in the picture or not: fighter.gd _in_view)
		(fighters[0].get_script() as GDScript).set("view_cull", false)
	running = true
	var t0 := Time.get_ticks_usec()
	win_t = t0
	ab_frame0 = 0
	var ab_u := t0
	var ab_steps0 := 0
	var gpu_u := t0
	while game.state == "fight" and Time.get_ticks_usec() - t0 < secs * 1000000.0:
		await process_frame
		if gpu and Time.get_ticks_usec() - gpu_u >= 7000000:
			await _gpu_probe()
			gpu_u = Time.get_ticks_usec()
		if ab and Time.get_ticks_usec() - ab_u >= 2000000:
			var now := Time.get_ticks_usec()
			var r: Array = ab_acc.get(AB[ab_i], [0, 0, 0])
			# the first 0.4 s of each window is left out by starting its count late (below)
			r[0] += frames - ab_frame0
			r[1] += now - ab_u - 400000
			r[2] += steps - ab_steps0
			ab_acc[AB[ab_i]] = r
			_set_ab(AB[ab_i], false)
			ab_i = (ab_i + 1) % AB.size()
			_set_ab(AB[ab_i], true)
			await create_timer(0.4).timeout
			ab_u = Time.get_ticks_usec() - 400000
			ab_frame0 = frames
			ab_steps0 = steps
	running = false
	var el := (Time.get_ticks_usec() - t0) / 1000000.0
	print("PROF done: %.1f s, %d frames, %.1f fps, %.2f ms a frame, %.2f physics steps a frame, state %s" % [el, frames, frames / el, el * 1000.0 / frames, steps / float(frames), game.state])
	print("PROF fps by 5 s: %s" % str(wins))
	for r in win_rows:
		print("PROF   5 s: " + r)
	var ks: Array = acc.keys()
	ks.sort_custom(func(x, y): return int(acc[x]) > int(acc[y]))
	for k in ks:
		if k in ["draw calls", "objects drawn", "bodies moving"]:
			print("PROF   %-34s %8.0f a frame" % [k, float(acc[k]) / frames])
		else:
			print("PROF   %-34s %6.2f ms a frame  %5.1f%%" % [k, float(acc[k]) / 1000.0 / frames, 100.0 * float(acc[k]) / (el * 1000000.0)])
	print("PROF   per physics step: bots %.3f ms, fighters %.3f ms" % [float(acc.get("bots thinking", 0)) / 1000.0 / steps, float(acc.get("fighters' step", 0)) / 1000.0 / steps])
	var vs: Variant = (fighters[0].get_script() as GDScript).get("view_skips")
	if vs != null:
		print("PROF   bodies out of the picture, not animated: %.0f%% of the others' steps" % (100.0 * float(vs) / maxf(1.0, steps * (fighters.size() - 1.0))))
	var fp: Variant = (fighters[0].get_script() as GDScript).get("prof")
	if fp is Dictionary:
		var fk: Array = (fp as Dictionary).keys()
		fk.sort()
		for k in fk:
			print("PROF   fighter: %-46s %6.3f ms a step  %6.2f ms a frame" % [k, float(fp[k]) / 1000.0 / steps, float(fp[k]) / 1000.0 / frames])
	var cp: Variant = (load("res://characters/character_model.gd") as GDScript).get("prof")
	if cp is Dictionary:
		var ck: Array = (cp as Dictionary).keys()
		ck.sort()
		for k in ck:
			print("PROF   model: %-48s %6.3f ms a step  %6.2f ms a frame" % [k, float(cp[k]) / 1000.0 / steps, float(cp[k]) / 1000.0 / frames])
	if split:
		var pk: Array = sp_pacc.keys()
		pk.sort_custom(func(x, y): return int(sp_pacc[x]) > int(sp_pacc[y]))
		for k in pk.slice(0, 24):
			print("PROF   step: %-44s %6.3f ms a step  %6.2f ms a frame  (%d nodes)" % [k, float(sp_pacc[k]) / 1000.0 / steps, float(sp_pacc[k]) / 1000.0 / frames, int(sp_n.get(k, 0))])
		var fk2: Array = sp_facc.keys()
		fk2.sort_custom(func(x, y): return int(sp_facc[x]) > int(sp_facc[y]))
		for k in fk2.slice(0, 30):
			print("PROF   frame: %-43s %6.3f ms a frame  (%d nodes)" % [k, float(sp_facc[k]) / 1000.0 / frames, int(sp_n.get(k, 0))])
		print("PROF   left as they are (they switch themselves on and off): %s" % str(sp_left.keys()))
	if gpu:
		var base: float = (float(gpu_acc["as it is"][0]) + float(gpu_acc["as it is again"][0])) / (2.0 * maxi(int(gpu_acc["as it is"][1]), 1))
		for k: String in GPU:
			var r: Array = gpu_acc.get(k, [0.0, 1])
			var ms := float(r[0]) / maxi(int(r[1]), 1)
			print("PROF   gpu: %-18s %6.2f ms a frame  (%+.2f)  over %d views" % [k, ms, ms - base, int(r[1])])
	if ab:
		for k in AB:
			var r: Array = ab_acc.get(k, [0, 1, 0])
			print("PROF   switched: %-20s %6.1f fps  %6.2f ms a frame (%d frames)" % [k, r[0] * 1000000.0 / maxf(1.0, r[1]), r[1] / 1000.0 / maxf(1.0, r[0]), r[0]])
	print("PROF end")
	quit()
