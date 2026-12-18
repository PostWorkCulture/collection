extends RefCounted
## Toybox's rides, checked (autotest.json "toybox_ways": true with "map": "toybox" and "bots": false; main.gd runs
## it): nothing solid in any ride's way all round its loop, a wagon, the truck's bed and the biplane's wing each carry
## you, the engine and the truck move you off their way without harm, and the biplane's wing passes level with the
## wall shelf and the wardrobe's top, close enough to run across.

const Train := preload("res://toys/train.gd")
const Truck := preload("res://toys/truck.gd")
const Biplane := preload("res://toys/biplane.gd")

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
	for job: Array in [["the engine", tr, site.track, Train.ENGINE * 0.5, Train.WIDTH * 0.5, 6.0], ["the truck", truck, site.road, Truck.LENGTH * 0.5, Truck.WIDTH * 0.5, 9.0]]:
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
	site.reset_match()
