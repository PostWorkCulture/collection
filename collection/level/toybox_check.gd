extends RefCounted
## Toybox's rides and the toys that harm, checked (autotest.json "toybox_ways": true with "map": "toybox" and
## "bots": false; main.gd runs it): nothing solid in any ride's or toy's way, a wagon, the truck's bed and the
## biplane's wing each carry you, the engine moves you off its way without harm, and the biplane's wing passes level
## with the wall shelf and the wardrobe's top, close enough to run across. Phase 3: the truck's front harms at speed
## and not as it pulls away; the robot's stamp reaches 4 m and no further, not while it's run down, and its shoulders
## carry you; each jack-in-the-box plays its tune, punches whoever is on its mat and throws whoever is on its lid up
## to its high place unhurt, and rests; a marble hits in its lane and not beside it; an elimination by a toy says so
## in the feed and is nobody's kill.

const Train := preload("res://toys/train.gd")
const Truck := preload("res://toys/truck.gd")
const Biplane := preload("res://toys/biplane.gd")
const Robot := preload("res://toys/robot.gd")
const JackBox := preload("res://toys/jack_box.gd")
const Marbles := preload("res://toys/marbles.gd")
const Sfx := preload("res://audio/sfx.gd")
const Surfaces := preload("res://audio/surfaces.gd")

static func run(m: Node) -> void:
	var site: Node3D = m.level.site
	var pl: CharacterBody3D = m.player
	var say := func(t: String) -> void: m._log("AUTOTEST toybox ways: " + t)
	while not site._rides_in:
		await m.get_tree().physics_frame
	say.call(site.ride_report())
	var tr: Node3D = site.trains[0]
	var truck: Node3D = site.truck
	var plane: Node3D = site.plane
	# 1. nothing solid in a ride's way, all round its loop (its own boxes, set where it would be every metre)
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var own: Array[RID] = []
	for t2 in site.trains:
		for c in t2.cars:
			own.append((c as CollisionObject3D).get_rid())
	own.append(truck.body.get_rid())
	own.append(plane.body.get_rid())
	own.append(site.robot.body.get_rid())
	for job: Array in [["the engine", tr.cars[0], site.track, Train.ENGINE * 0.32, false], ["a wagon", tr.cars[1], site.track, Train.WAGON * 0.32, false],
			["the truck", truck.body, site.road, Truck.LENGTH * 0.3, false], ["the biplane", plane.body, site.sky, 0.0, true]]:
		var body: Node3D = job[1]
		var path = job[2]
		var hits := 0
		var eg := PackedStringArray()
		var s := 0.0
		while s < float(path.length):
			var xf: Transform3D
			if bool(job[4]):
				var d: Vector3 = path.dir(s)
				xf = Transform3D(Basis.looking_at(Vector3(d.x, 0.0, d.z), Vector3.UP), path.at(s))
			else:
				var a: Vector3 = path.at(s + float(job[3]))
				var b: Vector3 = path.at(s - float(job[3]))
				xf = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)
			var bad := false
			for cs in body.get_children():
				if not (cs is CollisionShape3D):
					continue
				var pq := PhysicsShapeQueryParameters3D.new()
				pq.shape = (cs as CollisionShape3D).shape
				pq.transform = xf * (cs as CollisionShape3D).transform
				pq.collision_mask = 1
				pq.exclude = own
				pq.margin = 0.0
				for h in space.intersect_shape(pq, 2):
					bad = true
					if eg.size() < 4:
						eg.append("%s at %s" % [str((h.collider as Node).name), str((xf.origin).snappedf(0.1))])
			if bad:
				hits += 1
			s += 1.0
		say.call("%s's way round its loop (%.0f m): %d places where something solid is in it %s: %s" % [job[0], float(path.length), hits, ", ".join(eg), "PASS" if hits == 0 else "FAIL"])
	# 2. a wagon carries you: on the middle one a second and a half before the train leaves a station, 20 s aboard
	tr.t = float(site.track.stops[0][3]) - 1.5 - float(tr.ahead)
	await m.get_tree().physics_frame
	await m.get_tree().physics_frame
	var from: Vector3 = tr.wagon_spot(1)
	pl.place(from + Vector3.UP * 0.1, 0.0)
	var hp: float = float(pl.hp)
	await m._wait(6.0)
	var w: int = tr.aboard(pl)
	var moved: float = from.distance_to(pl.global_position)
	await m._wait(14.0)
	var w2: int = tr.aboard(pl)
	var off := Vector2(pl.global_position.x - tr.wagon_spot(1).x, pl.global_position.z - tr.wagon_spot(1).z).length()
	say.call("a wagon carried you %.1f m in its first 4.5 s away from %s, and after 20 s you are %.1f m from the station, on wagon %d, %.2f m from its middle, health %.0f of %.0f: %s" % [
			moved, site.station_names[0], from.distance_to(pl.global_position), w2, off, float(pl.hp), hp, "PASS" if w == 1 and w2 == 1 and moved > 8.0 and float(pl.hp) >= hp else "FAIL"])
	# 3. the engine moves you off the track, no harm: stood on the rails 6 m ahead of it at speed
	for job: Array in [["the engine", tr, site.track, Train.ENGINE * 0.5, Train.WIDTH * 0.5, 6.0]]:
		var ride: Node3D = job[1]
		var path = job[2]
		var tries := 0
		while float(ride.speed_now) < float(path.speed) * 0.95 and tries < 1200:   # (wait till it's at speed)
			tries += 1
			await m.get_tree().physics_frame
		var lead: Node3D = ride.cars[0] if "cars" in ride else ride.body
		var s0: float = path.nearest(lead.global_position)
		pl.place((path.at(s0 + float(job[3]) + float(job[5])) as Vector3) + Vector3.UP * 0.1, 0.0)
		var was: int = ride.shoved
		hp = float(pl.hp)
		await m._wait(2.5)
		var p := pl.global_position
		var near: Vector3 = path.at(path.nearest(p))
		var side := Vector2(p.x - near.x, p.z - near.z).length()
		say.call("%s met you on its way at %.1f m/s: %d ticks of moving you aside, you ended %.2f m off its line (its side is %.2f m off), at y %.2f, health %.0f of %.0f: %s" % [
				job[0], float(path.speed), int(ride.shoved) - was, side, float(job[4]), p.y, float(pl.hp), hp,
				"PASS" if side > float(job[4]) + 0.3 and int(ride.shoved) > was and float(pl.hp) >= hp and pl.alive and p.y < 1.0 else "FAIL"])
	# 4. the truck's bed carries you: on it a second before it leaves its charger, then a whole lap
	truck.t = float(site.road.stops[0][3]) - 1.0
	await m.get_tree().physics_frame
	await m.get_tree().physics_frame
	from = truck.bed_spot()
	pl.place(from + Vector3.UP * 0.1, 0.0)
	await m._wait(4.0)
	var on_a: bool = truck.aboard(pl)
	moved = from.distance_to(pl.global_position)
	await m._wait(float(site.road.lap) - 4.0)
	var bed: Vector3 = truck.bed_spot()
	say.call("the truck's bed carried you %.1f m in its first 3 s away from the charger (aboard: %s); after a whole lap (%.1f s, four bends at %.0f m/s) you are %s, %.2f m from the bed's middle: %s" % [
			moved, str(on_a), float(site.road.lap), Truck.SPEED, "aboard" if truck.aboard(pl) else "off it", Vector2(pl.global_position.x - bed.x, pl.global_position.z - bed.z).length(),
			"PASS" if on_a and moved > 10.0 else "FAIL"])
	# 5. the biplane's wing carries you, 12 s
	from = plane.body.global_transform * Vector3(2.6, 0.1, Biplane.WING_Z)
	pl.place(from, 0.0)
	await m._wait(12.0)
	var wing: Vector3 = plane.body.global_transform * Vector3(2.6, 0.0, Biplane.WING_Z)
	say.call("the biplane's wing carried you %.1f m in 12 s (aboard: %s, %.2f m from where you stood on it, parachute open: %s): %s" % [from.distance_to(pl.global_position), str(plane.aboard(pl)),
			wing.distance_to(pl.global_position), str(pl.chute_on), "PASS" if plane.aboard(pl) and from.distance_to(pl.global_position) > 25.0 and not pl.chute_on else "FAIL"])
	# 6. its wing passes level with the wall shelf and the wardrobe's top, close enough to run across: how long a run
	var lo := INF
	var hi := -INF
	var runs := [0.0, 0.0]
	var gaps := [INF, INF]
	var decks := [[AABB(Vector3(-75.0, 41.0, -52.0), Vector3(6.0, 1.0, 32.0)), "the wall shelf"], [AABB(Vector3(10.0, 47.0, 49.0), Vector3(32.0, 1.0, 16.0)), "the wardrobe's top"]]
	var s := 0.0
	while s < float(site.sky.length):
		var p: Vector3 = site.sky.at(s)
		var d: Vector3 = site.sky.dir(s)
		var right := Vector3(-d.z, 0.0, d.x).normalized()
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		for i in 2:
			var box: AABB = decks[i][0]
			if absf(p.y - box.end.y) > 0.03:
				continue
			for sx: float in [-1.0, 1.0]:
				var tip := p + right * sx * Biplane.SPAN * 0.5
				var gap := Vector2(maxf(maxf(box.position.x - tip.x, tip.x - box.end.x), 0.0), maxf(maxf(box.position.z - tip.z, tip.z - box.end.z), 0.0)).length()
				if gap < 0.8:
					runs[i] += 0.5
					gaps[i] = minf(gaps[i], gap)
		s += 0.5
	say.call("the biplane flies between %.1f and %.1f m; its wing tip runs level with %s for %.0f m (%.2f m off at the nearest) and with %s for %.0f m (%.2f m off): %s" % [lo, hi,
			decks[0][1], runs[0], gaps[0], decks[1][1], runs[1], gaps[1], "PASS" if runs[0] >= 12.0 and runs[1] >= 12.0 and gaps[0] > 0.2 and gaps[1] > 0.2 else "FAIL"])
	await _dangers(m, site, pl, say, space, own)
	site.reset_match()

## whether a ball of radius r at p touches anything solid but `own`
static func _blocked(space: PhysicsDirectSpaceState3D, p: Vector3, r: float, own: Array[RID]) -> String:
	var sh := SphereShape3D.new()
	sh.radius = r
	var pq := PhysicsShapeQueryParameters3D.new()
	pq.shape = sh
	pq.transform = Transform3D(Basis(), p)
	pq.collision_mask = 1
	pq.exclude = own
	pq.margin = 0.0
	for h in space.intersect_shape(pq, 1):
		return str((h.collider as Node).name)
	return ""

static func _full(pl: Node) -> float:
	pl.hp = pl.hp_max
	pl.shield_t = 0.0
	return float(pl.hp)

## phase 3: the toys that harm
static func _dangers(m: Node, site: Node3D, pl: CharacterBody3D, say: Callable, space: PhysicsDirectSpaceState3D, own: Array[RID]) -> void:
	var tree: SceneTree = m.get_tree()
	var truck: Node3D = site.truck
	var robot: Node3D = site.robot
	var marbles: Node3D = site.marbles
	var knocks: Node = site.knocks
	# 7. nothing solid on the robot's line (its own shapes, every half metre) or in the marbles' lane (a ball its size)
	var hits := 0
	var eg := PackedStringArray()
	var d := 0.0
	var line: Vector3 = robot.b - robot.a
	while d <= line.length():
		var xf := Transform3D(Basis.looking_at(line.normalized(), Vector3.UP), robot.a + line.normalized() * d)
		for cs in robot.body.get_children():
			if not (cs is CollisionShape3D):
				continue
			var pq := PhysicsShapeQueryParameters3D.new()
			pq.shape = (cs as CollisionShape3D).shape
			pq.transform = xf * (cs as CollisionShape3D).transform * Transform3D(Basis(), Vector3.UP * 0.06)   # (a hair off the floor it stands on)
			pq.collision_mask = 1
			pq.exclude = own
			pq.margin = 0.0
			for h in space.intersect_shape(pq, 2):
				hits += 1
				if eg.size() < 4:
					eg.append("%s at %s" % [str((h.collider as Node).name), str(xf.origin.snappedf(0.1))])
		d += 0.5
	var lane_hits := 0
	d = 0.0
	var lane: Vector3 = marbles.end - marbles.foot
	while d <= lane.length():
		var what := _blocked(space, marbles.foot + lane.normalized() * d + Vector3.UP * (Marbles.R + 0.06), Marbles.R, own)
		if what != "":
			lane_hits += 1
			if eg.size() < 6:
				eg.append("%s in the lane at %.0f m" % [what, d])
		d += 1.0
	say.call("the robot's line (%.0f m) and the marbles' lane (%.0f m): %d and %d places where something solid is in the way %s: %s" % [line.length(), lane.length(), hits, lane_hits, ", ".join(eg), "PASS" if hits + lane_hits == 0 else "FAIL"])
	# 8. the truck's front: at speed 60 and a throw; as it pulls away from its charger, moved aside and no harm
	var tries := 0
	while float(truck.speed_now) < Truck.SPEED * 0.95 and tries < 1200:
		tries += 1
		await tree.physics_frame
	var s0: float = site.road.nearest(truck.body.global_position)
	var stood: Vector3 = (site.road.at(s0 + Truck.LENGTH * 0.5 + 9.0) as Vector3) + Vector3.UP * 0.1
	pl.place(stood, 0.0)
	var hp := _full(pl)
	var far := 0.0
	var high := 0.0
	for i in 150:
		await tree.physics_frame
		far = maxf(far, Vector2(pl.global_position.x - stood.x, pl.global_position.z - stood.z).length())
		high = maxf(high, pl.global_position.y)
	var lost := hp - float(pl.hp)
	hp = _full(pl)
	truck.t = float(site.road.stops[0][3]) - 0.3   # (about to leave its charger)
	await tree.physics_frame
	await tree.physics_frame
	var nose: Vector3 = truck.body.global_transform * Vector3(0, 0.1, -Truck.LENGTH * 0.5 - 0.7)
	pl.place(nose, 0.0)
	var was: int = truck.shoved
	await m._wait(1.6)
	var p := pl.global_position
	var on_road: Vector3 = site.road.at(site.road.nearest(p))
	var side := Vector2(p.x - on_road.x, p.z - on_road.z).length()
	say.call("the truck's front at %.0f m/s took %.0f health and threw you %.1f m, %.1f m up (want %.0f, 6 m or more); pulling away from its charger it moved you aside (%d ticks, %.2f m off its line) and took %.0f: %s" % [
			Truck.SPEED, lost, far, high, Truck.HARM, int(truck.shoved) - was, side, hp - float(pl.hp),
			"PASS" if is_equal_approx(lost, Truck.HARM) and far >= 6.0 and int(truck.shoved) > was and float(pl.hp) >= hp and side > Truck.WIDTH * 0.5 else "FAIL"])
	# 9. the robot: its stamp at 3 m (hit and pushed away), at 6 m (nothing), run down (nothing); its shoulders carry you
	var res: Array = []
	for want: float in [3.0, 6.0]:
		tries = 0
		while not (String(robot.phase) == "step" and int(robot._steps) == 0 and float(robot.wound) > 12.0) and tries < 6000:
			tries += 1
			await tree.physics_frame
		# (three steps on, its foot comes down here: stand `want` to its side of that)
		tries = 0
		while String(robot.phase) != "raise" and tries < 600:
			tries += 1
			await tree.physics_frame
		var foot: Vector3 = robot.foot_spot()
		var out: Vector3 = robot.body.global_basis.x * signf(float(robot._foot))
		stood = foot + out * want + Vector3.UP * 0.1
		pl.place(stood, 0.0)
		hp = _full(pl)
		var n0: int = robot.stamps
		await m._wait(Robot.RAISE + 0.8)
		res.append([hp - float(pl.hp), Vector2(pl.global_position.x - stood.x, pl.global_position.z - stood.z).length(), int(robot.stamps) - n0])
	# run down: stood right by its foot, through what would have been two stamps
	robot.wound = 0.05
	tries = 0
	while String(robot.phase) != "down" and tries < 900:
		tries += 1
		await tree.physics_frame
	stood = robot.body.global_position + robot.body.global_basis.x * 3.4 + Vector3.UP * 0.1
	pl.place(stood, 0.0)
	hp = _full(pl)
	var n1: int = robot.stamps
	await m._wait(6.0)
	var down_lost := hp - float(pl.hp)
	var down_stamps: int = int(robot.stamps) - n1
	# its shoulders: up there as it winds up, carried along its walk
	pl.place(robot.body.global_transform * Vector3(2.6, Robot.SHOULDER + 0.1, 0.0), 0.0)
	var start := pl.global_position
	hp = _full(pl)
	robot._t = Robot.DOWN - 0.5
	var rode := 0.0   # (the way it went, not how far it ended from the start: it turns round at its line's end)
	for i in 9 * Engine.physics_ticks_per_second:
		await tree.physics_frame
		rode += Vector2(pl.global_position.x - start.x, pl.global_position.z - start.z).length()
		start = pl.global_position
	var up: bool = robot.aboard(pl)
	say.call("the robot's stamp: stood 3 m from its foot %.0f health and pushed %.1f m (want %.0f, 2 m or more), stood 6 m off %.0f and %.1f m (%d and %d stamps came); run down 6 s beside its foot: %d stamps, %.0f health; on its shoulder for 9 s of its walk: carried %.1f m, still up there %s, health lost %.0f: %s" % [
			float(res[0][0]), float(res[0][1]), Robot.HARM, float(res[1][0]), float(res[1][1]), int(res[0][2]), int(res[1][2]), down_stamps, down_lost, rode, str(up), hp - float(pl.hp),
			"PASS" if is_equal_approx(float(res[0][0]), Robot.HARM) and float(res[0][1]) >= 2.0 and float(res[1][0]) == 0.0 and float(res[1][1]) < 0.5 and int(res[0][2]) == 1 and int(res[1][2]) == 1
					and down_stamps == 0 and down_lost == 0.0 and rode > 12.0 and up and float(pl.hp) >= hp else "FAIL"])
	# 10. each jack-in-the-box: stood on its mat it plays its tune and punches (40, thrown 8 m or more); stood on its lid
	# you're thrown up onto its high place unhurt; and it does nothing while it rests
	for i in site.jacks.size():
		var jb: Node3D = site.jacks[i]
		jb.reset()
		var mat: Vector3 = jb.to_global(Vector3(0.0, 0.1, -(JackBox.SIZE * 0.5 + 1.6)))
		pl.place(mat, 0.0)
		hp = _full(pl)
		var t0 := 0.0
		var tuned := false
		while String(jb.phase) != "open" and t0 < 5.0:
			await tree.physics_frame
			t0 += 1.0 / Engine.physics_ticks_per_second
			tuned = tuned or String(jb.phase) == "tune"
		var least := hp   # (health starts coming back while you lie where it threw you)
		for k in int(2.2 * Engine.physics_ticks_per_second):
			await tree.physics_frame
			least = minf(least, float(pl.hp))
		var thrown := Vector2(pl.global_position.x - mat.x, pl.global_position.z - mat.z).length()
		var took := hp - least
		var came_to := pl.global_position
		# resting: back on the mat, nothing happens
		pl.place(mat, 0.0)
		hp = _full(pl)
		var pops0: int = jb.pops
		await m._wait(2.0)
		var rest_ok: bool = int(jb.pops) == pops0 and float(pl.hp) >= hp and String(jb.phase) in ["open", "rest"]
		# its lid
		jb.reset()
		pl.place(jb.to_global(Vector3(0.0, JackBox.TOP + 0.1, 0.0)), 0.0)
		hp = _full(pl)
		await m._wait(JackBox.TUNE + 4.0)
		var land: Vector3 = jb.land
		var miss := Vector2(pl.global_position.x - land.x, pl.global_position.z - land.z).length()
		var dy := pl.global_position.y - land.y
		say.call("the jack-in-the-box at %s: its tune %s, then %.1f s after you stepped on its mat it took %.0f health and threw you %.1f m (want %.0f, 8 m or more); back on the mat while it rests: %s; off its lid you came down %.1f m from its high place, %.2f m off its height, on the floor %s, health lost %.0f (the punch left you at %s, the lid at %s): %s" % [
				String(site.JACKS[i][0]), "played" if tuned else "DID NOT PLAY", t0, took, thrown, JackBox.HARM, "nothing" if rest_ok else "IT WENT AGAIN", miss, dy, str(pl.is_on_floor()), hp - float(pl.hp),
				str(came_to.snappedf(0.1)), str(pl.global_position.snappedf(0.1)),
				"PASS" if tuned and absf(t0 - JackBox.TUNE) < 0.3 and is_equal_approx(took, JackBox.HARM) and thrown >= 8.0 and rest_ok and miss < 2.5 and absf(dy) < 0.6 and float(pl.hp) >= hp else "FAIL"])
		jb.reset()
	# 11. a marble: in its lane 50 and knocked out of it; 3 m beside the lane nothing
	var mres: Array = []
	for beside: float in [0.0, 3.0]:
		marbles.t = Marbles.FIRST - 0.2
		var mid: Vector3 = marbles.foot.lerp(marbles.end, 0.4) + Vector3(0.0, 0.1, beside)
		pl.place(mid, 0.0)
		hp = _full(pl)
		var least := hp   # (health comes back by itself while the rest roll by)
		for i in int((marbles.busy_secs() + 0.6) * Engine.physics_ticks_per_second):
			await tree.physics_frame
			least = minf(least, float(pl.hp))
		mres.append([hp - least, absf(pl.global_position.z - marbles.foot.z)])
	say.call("a marble: stood in its lane it took %.0f health and left you %.1f m from the lane's middle (want %.0f or more as three come by, 2 m or more); stood 3 m beside the lane: %.0f health, %.1f m: %s" % [
			float(mres[0][0]), float(mres[0][1]), Marbles.HARM, float(mres[1][0]), float(mres[1][1]),
			"PASS" if float(mres[0][0]) >= Marbles.HARM and float(mres[0][1]) >= 2.0 and float(mres[1][0]) == 0.0 else "FAIL"])
	# 12. an elimination by a toy: the feed names it and it's nobody's kill
	var lines: Array = []
	var heard := func(text: String, _mine: bool) -> void: lines.append(text)
	m.game.feed_msg.connect(heard)
	_full(pl)
	var kills0: int = m.game.fighters.reduce(func(a: int, f: Node) -> int: return a + int(f.kills), 0)
	var deaths0: int = pl.deaths
	pl.hp = 1.0
	knocks._cool.clear()
	knocks.knock(pl, robot, Robot.HARM, Vector3.UP * 3.0, pl.global_position + Vector3.FORWARD)
	var went_down: bool = pl.downed
	pl.dhp = 1.0
	knocks._cool.clear()
	knocks.knock(pl, robot, Robot.HARM, Vector3.UP * 3.0, pl.global_position + Vector3.FORWARD)
	await m._wait(0.5)
	var kills1: int = m.game.fighters.reduce(func(a: int, f: Node) -> int: return a + int(f.kills), 0)
	m.game.feed_msg.disconnect(heard)
	say.call("a toy's elimination: down %s, then eliminated %s; the feed says %s; kills among everyone %d (was %d): %s" % [str(went_down), str(not pl.alive or int(pl.deaths) > deaths0), str(lines), kills1, kills0,
			"PASS" if went_down and int(pl.deaths) > deaths0 and lines.size() == 1 and String(lines[0]).begins_with("The robot eliminated") and kills1 == kills0 else "FAIL"])
	tries = 0
	while not pl.alive and tries < 900:
		tries += 1
		await tree.physics_frame
	say.call(site.danger_report())
	await _life(m, site, pl, say)

## phase 6's life and sound: a mouse squeaks and dashes off as you come near, the music box's stand carries you round,
## a train whistles before a station, the loops are playing, and the new kinds of footstep are where they should be
static func _life(m: Node, site: Node3D, pl: CharacterBody3D, say: Callable) -> void:
	var life: Node3D = site.life
	var tree: SceneTree = m.get_tree()
	_full(pl)
	var runs := PackedStringArray()
	for mo2: Dictionary in life.mice:
		runs.append("(%.0f, %.0f) to (%.0f, %.0f)" % [(mo2.a as Vector3).x, (mo2.a as Vector3).z, (mo2.b as Vector3).x, (mo2.b as Vector3).z])
	say.call("the mice's runs along the skirting: " + ", ".join(runs))
	# 13. a mouse
	if life.mice.is_empty():
		say.call("a mouse: none in the room: FAIL")
	else:
		var mo: Dictionary = life.mice[0]
		var a: Vector3 = mo.a
		var b: Vector3 = mo.b
		var along := (b - a).normalized()
		var s0 := float(mo.s)
		var runs0: int = life.mouse_runs
		var sq0 := int(Sfx.played.get("mouse_squeak", 0))
		var side := -4.0 if s0 > 6.0 else 4.0
		pl.place(a + along * (s0 + side) + Vector3.UP * 0.2, 0.0)
		await m._wait(2.2)
		say.call("a mouse: stood 4 m from one of %d, it ran %.1f m along the skirting (want 6 or more), ran off %d times, squeaked %d: %s" % [life.mice.size(), absf(float(mo.s) - s0),
				int(life.mouse_runs) - runs0, int(Sfx.played.get("mouse_squeak", 0)) - sq0,
				"PASS" if absf(float(mo.s) - s0) >= 6.0 and int(life.mouse_runs) > runs0 and int(Sfx.played.get("mouse_squeak", 0)) > sq0 else "FAIL"])
	# 14. the music box: stood on its stand you go round with it
	var c: Vector3 = life.BOX
	pl.place(c + Vector3(1.8, 0.4, 0.0), 0.0)
	await m._wait(0.8)
	var v0 := pl.global_position - c
	var on0: bool = pl.is_on_floor()
	await m._wait(2.0)
	var v1 := pl.global_position - c
	var turned := absf(angle_difference(atan2(v0.z, v0.x), atan2(v1.z, v1.x)))
	var want: float = float(life.BOX_TURN) * 2.0
	say.call("the music box: on its stand %s, in 2 s you went %.2f of a turn round it (want about %.2f), %.1f m from its middle (was %.1f), %.2f m up: %s" % [str(on0), turned / TAU, want / TAU,
			Vector2(v1.x, v1.z).length(), Vector2(v0.x, v0.z).length(), v1.y,
			"PASS" if on0 and turned > want * 0.7 and turned < want * 1.3 and absf(Vector2(v1.x, v1.z).length() - 1.8) < 0.5 else "FAIL"])
	# 15. the trains' whistles, and what should be playing
	var tries := 0
	while int(site.trains[0].whistles) + int(site.trains[1].whistles) == 0 and tries < 2400:
		tries += 1
		await tree.physics_frame
	var quiet := PackedStringArray()
	for pair: Array in [["birdsong and the clock", life._loops], ["the trains' wheels", [site.trains[0]._wheels, site.trains[1]._wheels]], ["the biplane's hum", [site.plane._hum]]]:
		for p2 in (pair[1] as Array):
			if p2 == null or not (p2 as AudioStreamPlayer3D).playing:
				quiet.append(String(pair[0]))
				break
	var tune: Node = life.box.get_node_or_null("MusicBox") if life.box != null else null
	if tune == null or not (tune as AudioStreamPlayer3D).playing:
		quiet.append("the music box's tune")
	say.call("sounds: the trains have whistled %d and %d times (heard %d), not playing: %s: %s" % [int(site.trains[0].whistles), int(site.trains[1].whistles),
			int(Sfx.played.get("train_whistle", 0)), str(quiet),
			"PASS" if int(site.trains[0].whistles) + int(site.trains[1].whistles) >= 1 and int(Sfx.played.get("train_whistle", 0)) >= 1 and quiet.is_empty() else "FAIL"])
	# 16. what's underfoot
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var got := PackedStringArray()
	var wrong := 0
	for spot: Array in STEPS:
		var q := PhysicsRayQueryParameters3D.create(Vector3(float(spot[1]), float(spot[2]), float(spot[3])), Vector3(float(spot[1]), -1.0, float(spot[3])), 1)
		var hit := space.intersect_ray(q)
		var kind := "nothing" if hit.is_empty() else Surfaces.at(m.level, hit.position, hit.collider)
		got.append("%s %s%s" % [String(spot[0]), kind, "" if hit.is_empty() else " (at %.1f)" % float(hit.position.y)])
		if kind != String(spot[4]):
			wrong += 1
			if not hit.is_empty():
				got[-1] += " on %s" % str((hit.collider as Node).get_path())
	say.call("footsteps: %s; %d of %d not as wanted: %s" % [", ".join(got), wrong, STEPS.size(), "PASS" if wrong == 0 else "FAIL"])
	# 17. the den's dust bunnies roll away; the horse's and the lamp shade's looks give under you, and settle
	var rolled := 0
	for u: Dictionary in life.bunnies:
		var b0: int = life.bunny_runs
		pl.place((u.p as Vector3) + Vector3(1.6, 0.2, 0.0), 0.0)
		await m._wait(0.8)
		if int(life.bunny_runs) > b0:
			rolled += 1
	pl.place((life.HORSE as Vector3) + Vector3(4.2, 12.4, 0.0), 0.0)
	await m._wait(1.6)
	var horse_on: float = life.horse_tip
	pl.place((life.SHADE as Vector3) + Vector3(2.6, 1.4, 2.0), 0.0)
	await m._wait(1.6)
	var shade_on: float = life.shade_tip
	var stood: float = pl.global_position.y
	pl.place(Vector3(30.0, 0.2, 40.0), 0.0)
	await m._wait(6.0)
	say.call("the looks that give: %d of %d dust bunnies rolled away from you (want 1 or more); on the horse's back its look tipped %.2f degrees (want over 0.2, %.2f at most), on the lamp's shade %.2f (over 0.2, %.2f at most; you stood at %.2f, want 36.0: its top doesn't move); 6 s after you left they lean %.3f and %.3f degrees (want under 0.1): %s" % [
			rolled, life.bunnies.size(), horse_on, rad_to_deg(float(life.TIP_MAX)), shade_on, rad_to_deg(float(life.TIP_MAX)), stood, absf(rad_to_deg(float(life._horse_a))), rad_to_deg((life._shade_a as Vector2).length()),
			"PASS" if rolled >= 1 and horse_on > 0.2 and horse_on <= rad_to_deg(float(life.TIP_MAX)) + 0.01 and shade_on > 0.2 and shade_on <= rad_to_deg(float(life.TIP_MAX)) + 0.01 and absf(stood - 36.0) < 0.05
			and absf(rad_to_deg(float(life._horse_a))) < 0.1 and rad_to_deg((life._shade_a as Vector2).length()) < 0.1 else "FAIL"])
	say.call("life: " + life.report())

## where each kind of footstep should be: [what, x, the height to look down from, z, the kind]
const STEPS := [["the floor", 30.0, 3.0, 40.0, "wood"], ["the rug", 2.0, 3.0, 27.0, "carpet"], ["the bed", -60.0, 30.0, -22.0, "soft"], ["the castle's keep", -1.4, 60.0, 9.4, "brick"],
		["the box fort's roof", -22.0, 60.0, -55.0, "card"], ["the desk", 61.0, 26.0, -36.0, "wood"], ["the music box", 67.6, 24.0, -45.5, "tile"], ["the wardrobe's top", 26.0, 70.0, 57.0, "wood"], ["the windowsill", 20.0, 40.0, -62.0, "wood"]]
