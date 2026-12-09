extends RefCounted
## (the checks, "move_sweep": true) how smoothly you run round the map (Pete, 8 Dec: "The game feels slightly janky, I
## kept getting stuck on rocks/boxes when running around ... Review both maps for this"; and "I also just got stuck in
## the lair and couldn't move on Valley"). From SAMPLES spots spread over the map (seeded, so before and after compare),
## you run one way for RUN_T s and it notes how far you got against a clear run:
## - a snag: under SNAG of a clear run while brushing something at a glancing angle (not a wall met head-on, where
##   stopping is right): the run caught on an edge or corner instead of sliding past it;
## - stuck: from there, not even 0.7 m in any of 8 ways, walking or jumping.
## Writes the totals and the worst spots to the log, and the cave's own sweep on the Valley (the lair).
## "move_sweep": "edges" instead aims runs to clip the edges of crates, posts, furniture and walls, and (the Valley) to
## brush along rock faces (edges()); "both" runs everything with the edge sliding (fighter.gd _glide) off, then on.

const SAMPLES := 220
const RUN_T := 0.9
const SNAG := 0.5
const HEAD_ON := 0.82        # a wall this square to the run (cos ~35°) is met head-on: stopping there is right

static func run(m: Node, glide_on := true) -> Dictionary:
	var player: CharacterBody3D = m.player
	player.glide = glide_on
	var g0: int = player.glides
	var level: Node = m.level
	var game: Node = m.game
	var valley: bool = level.valley_map != null
	var was_state: String = game.state
	game.state = "fight"
	var was_inv: bool = player.invulnerable
	player.invulnerable = true
	player.autopilot = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	# a clear run first: how far a run of RUN_T goes with nothing in the way
	var clear := RUN_T * 9.0
	var res := {"runs": 0, "snags": 0, "stuck": 0, "corners": 0, "perched": 0, "ratio_sum": 0.0, "worst": [], "stuck_at": [], "corner_at": [], "perched_at": []}
	for i in SAMPLES:
		var p := _start(rng, space, valley, player)
		if p == Vector3.INF or _no_room(player, p):
			continue
		var yaw := rng.randf() * TAU
		var hop := i % 3 == 0   # a third of the runs start with a jump, as you'd hop about
		var r: Dictionary = await _run(m, player, p, yaw, RUN_T, hop)
		res.runs += 1
		if r.perched:
			res.perched += 1
			res.perched_at.append(player.global_position)
		var ratio: float = minf(1.0, r.d / clear)
		res.ratio_sum += ratio
		if ratio < SNAG and r.glance and not r.head_on:
			res.snags += 1
			res.worst.append([ratio, p, rad_to_deg(yaw), r.what])
		elif ratio < SNAG and r.head_on and _way_round(player, yaw):
			# stopped square on against something with a way past it within a short step to the side: an edge or a
			# corner that could have pushed you round it
			res.corners += 1
			res.corner_at.append([ratio, p, rad_to_deg(yaw), r.what])
		if r.d < 0.7:
			var out := false
			for k in 8:
				var r2: Dictionary = await _run(m, player, p, yaw + TAU * k / 8.0, 0.5, k % 2 == 1)
				if r2.d > 0.7:
					out = true
					break
			if not out:
				res.stuck += 1
				res.stuck_at.append([p, r.what])
	res.worst.sort_custom(func(a, b): return a[0] < b[0])
	if m.get("sweep_trace"):
		for w in res.worst.slice(0, 3):
			await _trace(m, player, w[1], deg_to_rad(w[2]))
	if valley and level.valley_map.fort:
		res.cave = await _cave(m, player, level.valley_map.fort)
	player.in_move = Vector2.ZERO
	player.in_jump = false
	player.autopilot = false
	player.invulnerable = was_inv
	game.state = was_state
	res.glides = player.glides - g0
	player.glide = true
	return res

## somewhere a player can stand: straight down from above the map (the Mansion: from just under one of its floors'
## ceilings, so the upstairs and the roof are tried too)
static func _start(rng: RandomNumberGenerator, space: PhysicsDirectSpaceState3D, valley: bool, player: Node) -> Vector3:
	for t in 20:
		var x := rng.randf_range(-74.0, 74.0) if valley else rng.randf_range(-52.0, 52.0)
		var z := rng.randf_range(-62.0, 62.0) if valley else rng.randf_range(-44.0, 40.0)
		var tops: Array[float] = [2.5, 8.0, 14.0]
		var top: float = 60.0 if valley else tops[rng.randi() % 3]
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 80.0, z))
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.normal.y < 0.75:
			continue
		if hit.position.y < (-1.5 if valley else -3.0):   # (the river bed, the pool's floor)
			continue
		return hit.position + Vector3.UP * 0.05
	return Vector3.INF

## (looking into a snag) the run again, frame by frame: where the body is, its speed, and what it touched
static func _trace(m: Node, player: CharacterBody3D, p: Vector3, yaw: float) -> void:
	player.place(p, yaw)
	player.velocity = Vector3.ZERO
	await m.get_tree().physics_frame
	await m.get_tree().physics_frame
	var lines: Array = []
	var t := 0.0
	var g0: int = player.glides
	while t < RUN_T:
		player.yaw = yaw
		player.in_move = Vector2(0, 1)
		await m.get_tree().physics_frame
		t += player.get_physics_process_delta_time()
		var cs: Array = []
		for i in player.get_slide_collision_count():
			var c := player.get_slide_collision(i)
			var col := c.get_collider() as Node3D
			cs.append("n(%.2f,%.2f,%.2f)@%.2f %s" % [c.get_normal().x, c.get_normal().y, c.get_normal().z, c.get_position().y - player.global_position.y, col.name if col else "?"])
		var gp := player.global_position
		lines.append("%.2f: (%.2f,%.2f,%.2f) v%.1f g%d fl%s %s" % [t, gp.x, gp.y, gp.z, Vector2(player.velocity.x, player.velocity.z).length(), player.glides - g0, player.is_on_floor(), ", ".join(cs)])
	player.in_move = Vector2.ZERO
	m._log("AUTOTEST move sweep trace at (%.1f, %.1f, %.1f) %.0f°: %s" % [p.x, p.y, p.z, rad_to_deg(yaw), " | ".join(lines.slice(0, 40))])

## a standing body at p would be inside something (a spot nobody can get to: not a test of moving)
static func _no_room(player: CharacterBody3D, p: Vector3) -> bool:
	var keep := player.global_position
	player.global_position = p
	var jam: bool = player._squeezed()
	player.global_position = keep
	return jam

## from where the body stands now, a clear way on (1 m) after a step of at most 0.6 m to one side
static func _way_round(player: CharacterBody3D, yaw: float) -> bool:
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(dir.z, 0, -dir.x)
	var xf := player.global_transform
	xf.origin.y += 0.08
	for s in [0.2, 0.4, 0.6]:
		for sg in [1.0, -1.0]:
			var off: Vector3 = side * s * sg
			if player.test_move(xf, off):
				continue
			var t2 := xf
			t2.origin += off
			if not player.test_move(t2, dir * 1.0):
				return true
	return false

## a run from p facing yaw for secs: how far it went (flat), whether it brushed something at a glancing angle, whether
## the last thing it ran into was square on, and what that was
## (9 Dec) a bot can cash in 10 stars during a long check set, and after a win nobody moves: every run after it read as
## trapped (seen as 144 "trapped" in the Fort cave under Jolt, where the bots' match ran differently). Take the
## winner's stars back and carry on fighting.
static func _keep_playing(m: Node) -> void:
	if m.game.state != "won":
		return
	if m.game.winner != null and "stars" in m.game.winner:
		m.game.winner.stars = 0
	m.game.winner = null
	m.game.cash_t.clear()
	m.game._cash_seen.clear()
	m.game.state = "fight"

static func _run(m: Node, player: CharacterBody3D, p: Vector3, yaw: float, secs: float, jump := false) -> Dictionary:
	_keep_playing(m)
	player.place(p, yaw)
	player.velocity = Vector3.ZERO
	await m.get_tree().physics_frame
	await m.get_tree().physics_frame
	var s := player.global_position
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var glance := false
	var head_on := false
	var what := ""
	var t := 0.0
	while t < secs:
		player.yaw = yaw
		player.in_move = Vector2(0, 1)
		player.in_jump = jump and t < 0.1
		await m.get_tree().physics_frame
		t += player.get_physics_process_delta_time()
		for i in player.get_slide_collision_count():
			var c := player.get_slide_collision(i)
			var n := c.get_normal()
			if n.y > 0.7:
				continue   # the floor
			var hn := Vector3(n.x, 0, n.z).normalized()
			var into := -hn.dot(dir)
			if into < 0.1:
				continue
			head_on = into > HEAD_ON
			if not head_on:
				glance = true
			var col := c.get_collider() as Node
			what = (String(col.get_parent().name) + "/" + String(col.name)) if col and col.get_parent() else str(col)
	player.in_move = Vector2.ZERO
	player.in_jump = false
	var e := player.global_position
	# held up off the floor at the end, not falling: resting on an edge or in a V
	var y0 := e.y
	await m.get_tree().physics_frame
	await m.get_tree().physics_frame
	var perched: bool = not player.is_on_floor() and absf(player.global_position.y - y0) < 0.01 and player.get_slide_collision_count() > 0
	return {"d": Vector2(e.x - s.x, e.z - s.z).length(), "glance": glance, "head_on": head_on, "what": what, "perched": perched}

## ("move_sweep": "edges") runs aimed past the edge of a rock, a crate, a post or a piece of furniture, the way you'd
## cut past one running about: from 2 m short of it, offset to one side so the body clips its edge (EDGE_CLIP of the
## way in from just touching). Each run should carry on past it; a run held to under EDGE_CATCH of a clear run while
## touching that thing caught on it. Totals by kind (the name, without its numbers) and the worst runs.
const EDGE_N := 45
const EDGE_T := 1.1
const EDGE_CATCH := 0.6
const EDGE_CLIP := [0.35, 0.7]
const ROCK_RUNS := 60
const ROCK_INTO := 0.45     # rock runs lean this much into the face (about 24°): you brush along it, not into it
static func edges(m: Node, glide_on: bool) -> Dictionary:
	var player: CharacterBody3D = m.player
	player.glide = glide_on
	var g0: int = player.glides
	var game: Node = m.game
	var was_state: String = game.state
	game.state = "fight"
	player.invulnerable = true
	player.autopilot = true
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var rad: float = (player.get("_shape") as CapsuleShape3D).radius
	# the things: anything standing alone that's taller than a step and narrow enough to run past
	var obs: Array = []
	_ground.clear()
	for b in m.level.find_children("*", "StaticBody3D", true, false):
		var body := b as StaticBody3D
		var ab := AABB()
		var any := false
		for c in body.get_children():
			var cs := c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			var a: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
			ab = ab.merge(a) if any else a
			any = true
		if not any:
			continue
		var w := maxf(ab.size.x, ab.size.z)
		if w > 30.0:
			_ground.append(body.get_rid())
		if w < 0.25 or w > 14.0 or ab.size.y < 0.55:
			continue
		obs.append([body, ab])
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var clear := EDGE_T * 9.0
	var res := {"things": obs.size(), "runs": 0, "caught": 0, "kinds": {}, "worst": [], "progress": 0.0}
	var tried := 0
	var tries := 0
	while tried < EDGE_N and tries < EDGE_N * 6 and not obs.is_empty():
		tries += 1
		var o: Array = obs[rng.randi() % obs.size()]
		if not is_instance_valid(o[0]) or not (o[0] as Node).is_inside_tree():
			continue   # (gone since: a crate burst, a window broke)
		var body: StaticBody3D = o[0]
		var ab: AABB = o[1]
		var c := ab.get_center()
		var r := 0.5 * maxf(ab.size.x, ab.size.z)
		var kind := _kind(body)
		var bid := body.get_instance_id()
		var ran := false
		for k in 3:
			var yaw := rng.randf() * TAU
			var dir := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(dir.z, 0, -dir.x)
			var sg := 1.0 if rng.randf() < 0.5 else -1.0
			var base := Vector3(c.x, 0, c.z) - dir * (r + 2.0)
			var q := PhysicsRayQueryParameters3D.create(Vector3(base.x, ab.position.y + 2.2, base.z), Vector3(base.x, ab.position.y - 2.0, base.z))
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.normal.y < 0.75 or absf(hit.position.y - ab.position.y) > 0.9:
				continue
			var y0: float = hit.position.y + 0.05
			# the line that just grazes it: from far out to the side (clear past it) in to the middle (into it), halving
			var far := r + rad + 0.4
			if _line_hits(player, Vector3(base.x, y0, base.z) + side * sg * far, dir, r * 2.0 + 4.0) != 0:
				continue   # something else in the way, or it's too wide to get past
			if _line_hits(player, Vector3(base.x, y0, base.z), dir, r * 2.0 + 4.0) != bid:
				continue   # through the middle it doesn't even meet this
			var lo := 0.0
			var hi := far
			for it in 7:
				var mid := (lo + hi) * 0.5
				if _line_hits(player, Vector3(base.x, y0, base.z) + side * sg * mid, dir, r * 2.0 + 4.0) == bid:
					lo = mid
				else:
					hi = mid
			# a clear run alongside it first, over the same ground: what a run there should make
			var pc: Vector3 = Vector3(base.x, y0, base.z) + side * sg * far
			if _no_room(player, pc):
				continue
			var rc: Dictionary = await _run_by(m, player, pc, yaw, bid)
			if rc.touched or rc.on < clear * 0.5:
				continue
			for f in EDGE_CLIP:
				var p: Vector3 = Vector3(base.x, y0, base.z) + side * sg * (hi - float(f) * rad)   # its edge EDGE_CLIP of the body in
				if _no_room(player, p):
					continue
				var rr: Dictionary = await _run_by(m, player, p, yaw, bid)
				if not rr.touched:
					continue
				ran = true
				res.runs += 1
				var ratio: float = minf(1.0, rr.on / rc.on)
				res.progress += ratio
				if not res.kinds.has(kind):
					res.kinds[kind] = [0, 0]
				res.kinds[kind][0] += 1
				if ratio < EDGE_CATCH:
					res.caught += 1
					res.kinds[kind][1] += 1
					res.worst.append([ratio, p, rad_to_deg(yaw), kind])
		if ran:
			tried += 1
	# (the Valley) its rocks are big shared meshes, not things standing alone: runs glancing along their faces instead
	res.rock_runs = 0
	res.rock_caught = 0
	res.rock_worst = []
	if m.level.valley_map:
		var rrng := RandomNumberGenerator.new()
		rrng.seed = 707
		var n := 0
		while res.rock_runs < ROCK_RUNS and n < ROCK_RUNS * 30:
			n += 1
			var p := _start(rrng, space, true, player)
			if p == Vector3.INF or _no_room(player, p):
				continue
			var a0 := rrng.randf() * TAU
			for k in 8:
				var a := a0 + TAU * k / 8.0
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.7, p + Vector3.UP * 0.7 + Vector3(sin(a), 0, cos(a)) * 3.0)
				q.exclude = [player.get_rid()]
				var hit := space.intersect_ray(q)
				if hit.is_empty() or not String((hit.collider as Node).name).begins_with("rock_") or absf(hit.normal.y) > 0.5:
					continue
				var hn := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
				var along := Vector3(hn.z, 0, -hn.x) * (1.0 if rrng.randf() < 0.5 else -1.0)
				var dir := (along - hn * ROCK_INTO).normalized()   # along the face, leaning into it
				var yaw := atan2(dir.x, dir.z)
				var rr: Dictionary = await _run_by(m, player, p, yaw, (hit.collider as Node).get_instance_id())
				if not rr.touched:
					break
				res.rock_runs += 1
				# (how far you got, any way: brushing a rock you may be turned along it, which is right)
				var ratio: float = minf(1.0, rr.moved / (EDGE_T * 9.0))
				if ratio < 0.5:
					res.rock_caught += 1
					res.rock_worst.append([ratio, p, rad_to_deg(yaw)])
				break
		res.rock_worst.sort_custom(func(a, b): return a[0] < b[0])
	res.worst.sort_custom(func(a, b): return a[0] < b[0])
	player.in_move = Vector2.ZERO
	player.autopilot = false
	game.state = was_state
	res.glides = player.glides - g0
	player.glide = true
	return res

## a run of EDGE_T from p facing yaw: how far on it got (along the run) and whether it touched that body
## what a standing body sliding from p along dir for dist would meet first (lifted a step's height, so the floor and
## kerbs don't count): its instance id, 0 for nothing
static var _ground: Array[RID] = []   # the ground and anything as big: hills aren't the thing being run past
static func _line_hits(player: CharacterBody3D, p: Vector3, dir: Vector3, dist: float) -> int:
	var prm := PhysicsTestMotionParameters3D.new()
	prm.from = player.global_transform
	prm.from.origin = p + Vector3.UP * 0.4
	prm.motion = dir * dist
	prm.exclude_bodies = _ground
	var out := PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(player.get_rid(), prm, out):
		return out.get_collider_id()
	return 0

static func _run_by(m: Node, player: CharacterBody3D, p: Vector3, yaw: float, body: int) -> Dictionary:
	player.place(p, yaw)
	player.velocity = Vector3.ZERO
	await m.get_tree().physics_frame
	await m.get_tree().physics_frame
	var s := player.global_position
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var touched := false
	var t := 0.0
	while t < EDGE_T:
		player.yaw = yaw
		player.in_move = Vector2(0, 1)
		await m.get_tree().physics_frame
		t += player.get_physics_process_delta_time()
		for i in player.get_slide_collision_count():
			if player.get_slide_collision(i).get_collider_id() == body:
				touched = true
	player.in_move = Vector2.ZERO
	var e := player.global_position - s
	return {"on": e.dot(dir), "moved": Vector2(e.x, e.z).length(), "touched": touched}

## what a thing is, by name: rock_26_col -> rock; a built box -> its parent's name without the numbers
static func _kind(body: Node) -> String:
	var nm := String(body.name)
	var n: Node = body
	while nm.begins_with("@") and n.get_parent():   # (built in code, unnamed: the first named one up)
		n = n.get_parent()
		nm = String(n.name)
		if not nm.begins_with("@"):
			nm += " piece"
	var re := RegEx.create_from_string("[@0-9_]+|col$")
	var k := re.sub(nm, " ", true).strip_edges()
	if k.ends_with(" col"):
		k = k.trim_suffix(" col")
	return k if k != "" and k != "MeshInstance3D" and k != "StaticBody3D" else "built box"

## (9 Dec, Pete: "I got stuck inside dragons lair again in the corner by the door") runs pushed into the corners round
## the crack: from a 1 m grid of spots inside it and in the crack, 8 ways for 1 s each (half of them jumping), and from
## wherever a run ends, 8 ways out; an end you can't leave is trapped. The dragon is asleep for it.
static func lair_corners(m: Node) -> Dictionary:
	var player: CharacterBody3D = m.player
	var fort: Node = m.level.valley_map.fort
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var was_state: String = m.game.state
	m.game.state = "fight"
	player.invulnerable = true
	player.autopilot = true
	var out := {"spots": 0, "runs": 0, "trapped": [], "slow": []}
	var ix1: float = fort.X1 - fort.WALL
	var x: float = ix1 - 2.6
	while x < fort.X1 + 0.6:
		var z: float = fort.DOOR_Z.x - 3.2
		while z < fort.DOOR_Z.y + 3.3:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, fort.CEIL_Y - 0.5, z), Vector3(x, fort.FLOOR_Y - 1.0, z))
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			z += 1.0
			if hit.is_empty() or hit.normal.y < 0.7 or hit.position.y > fort.FLOOR_Y + 1.5:
				continue
			var p: Vector3 = hit.position + Vector3.UP * 0.05
			if _no_room(player, p):
				continue
			out.spots += 1
			for k in 8:
				await _run(m, player, p, TAU * k / 8.0 + 0.2, 1.0, k % 2 == 1)
				out.runs += 1
				player.in_move = Vector2.ZERO   # (let it land first: a run can end mid-jump)
				player.in_jump = false
				var tl := 0.0
				while tl < 1.5 and not player.is_on_floor():
					await m.get_tree().physics_frame
					tl += m.get_physics_process_delta_time()
				var e: Vector3 = player.global_position
				var landed := "floor=%s vel=%s waited %.2f" % [player.is_on_floor(), str(player.velocity.snapped(Vector3.ONE * 0.01)), tl]
				var best := 0.0
				var what := ""
				for j in 8:
					var r2: Dictionary = await _run(m, player, e, TAU * j / 8.0, 0.5, j % 2 == 1)
					best = maxf(best, r2.d)
					what = str(r2.get("what", ""))
					if best > 1.2:
						break
				if best < 0.7:
					out.trapped.append(e)
					player.place(e, 0.0)
					var pc0: int = player.perches
					var y0 := player.global_position.y
					var hits := {}
					for f in 20:
						await m.get_tree().physics_frame
						for i in player.get_slide_collision_count():
							var c := player.get_slide_collision(i)
							hits["%s n%s" % [(c.get_collider() as Node).name if c.get_collider() is Node else "?", str(c.get_normal().snapped(Vector3.ONE * 0.01))]] = true
					landed += " | zip_ride=%s ride=%s ladder=%s crouch=%s downed=%s alive=%s autopilot=%s" % [player.zip_ride, player.ride, player.on_ladder, player.crouching, player.downed, player.alive, player.autopilot]
					landed += " | state %s, physics on %s, weapon %s, ads %s, daze %.2f, in_move %s, wish %s, hp %.0f, process_mode %d" % [m.game.state, player.is_physics_processing(), player.current_weapon(), player.ads, player.daze_t, str(player.in_move), str(player.wish_dir), player.hp, player.process_mode]
					var kc := KinematicCollision3D.new()
					var down_hit := player.test_move(player.global_transform, Vector3.DOWN * 0.5, kc)
					landed += " | engine %s; test down: %s %s n%s at %s travel %s; vel now %s" % [ProjectSettings.get_setting("physics/3d/physics_engine"), down_hit, (kc.get_collider() as Node).name if down_hit and kc.get_collider() is Node else "", str(kc.get_normal().snapped(Vector3.ONE * 0.01)) if down_hit else "", str(kc.get_position().snapped(Vector3.ONE * 0.01)) if down_hit else "", str(kc.get_travel().snapped(Vector3.ONE * 0.01)) if down_hit else "", str(player.velocity.snapped(Vector3.ONE * 0.01))]
					landed += " | still: dy %.2f perches +%d floor=%s ceil=%s wall=%s squeezed=%s hits %s" % [player.global_position.y - y0, player.perches - pc0, player.is_on_floor(), player.is_on_ceiling(), player.is_on_wall(), player._squeezed(), str(hits.keys())]
					out.what = str(out.get("what", "")) + " [%s from (%.1f, %.1f, %.1f) at %.0f deg: %s; touching %s]" % [str(e.snapped(Vector3.ONE * 0.1)), p.x, p.y, p.z, rad_to_deg(TAU * k / 8.0 + 0.2), what + " " + landed, _touching(player, e)]
				elif best < 1.2:
					out.slow.append(e)
		x += 1.0
	player.in_move = Vector2.ZERO
	player.in_jump = false
	player.autopilot = false
	m.game.state = was_state
	return out

## what a body standing at p touches (within 8 cm of its skin): each collider's middle, its box's size and turn
static func _touching(player: CharacterBody3D, p: Vector3) -> String:
	var cap := CapsuleShape3D.new()
	cap.radius = player.RADIUS + 0.08
	cap.height = player.HEIGHT + 0.16
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3.UP * player.HEIGHT * 0.5)
	q.exclude = [player.get_rid()]
	var bits: Array[String] = []
	for h in player.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var col: Object = h.collider
		var cs := (col as Node).get_child(0) as CollisionShape3D if col is Node and (col as Node).get_child_count() > 0 else null
		var sz := "?"
		if cs and cs.shape is BoxShape3D:
			sz = str((cs.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.01))
		elif cs and cs.shape:
			sz = cs.shape.get_class()
		var n3 := col as Node3D
		bits.append("%s at %s size %s turn %s" % [(col as Node).get_parent().name if col is Node else "?", str(n3.global_position.snapped(Vector3.ONE * 0.01)) if n3 else "?", sz, str(n3.global_rotation_degrees.snapped(Vector3.ONE)) if n3 else "?"])
	return ", ".join(bits)

## the Fort's cave, the lair: a 0.6 m grid over its floor and the dragon's shelf; from each spot that has room, 8 ways
## walking and jumping; a spot you can't leave at all is stuck
static func _cave(m: Node, player: CharacterBody3D, fort: Node) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var out := {"spots": 0, "stuck": [], "slow": []}
	var x: float = fort.X0 + fort.WALL + 0.4
	while x < fort.X1 - fort.WALL - 0.3:
		var z: float = fort.Z0 + fort.WALL + 0.4
		while z < fort.Z1 - fort.WALL - 0.3:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, fort.CEIL_Y - 0.5, z), Vector3(x, fort.FLOOR_Y - 1.0, z))
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			z += 0.6
			if hit.is_empty() or hit.normal.y < 0.7 or hit.position.y > fort.CEIL_Y - 2.4:
				continue
			var p: Vector3 = hit.position + Vector3.UP * 0.05
			if _no_room(player, p):
				continue
			out.spots += 1
			var best := 0.0
			for k in 8:
				var r: Dictionary = await _run(m, player, p, TAU * k / 8.0, 0.45, k % 2 == 1)
				best = maxf(best, r.d)
				if best > 1.5:
					break
			if best < 0.7:
				out.stuck.append(p)
			elif best < 1.5:
				out.slow.append(p)
		x += 0.6
	return out
