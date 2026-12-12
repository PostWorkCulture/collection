extends Node3D
## Two ziplines up to the roof (Pete, 26 Nov): one each side of the top of the grand staircase, on the walkway you
## reach coming in through the front door. Step onto a zipline's pad and jump to grab the handle: it whisks you up
## over the hall at 11 m/s and you smash through the big glass skylight pane above, out onto the roof. The pane
## rebuilds 5 s after it breaks, so most people who ride get to smash it.
## Four fast vertical zips up to the roof (Pete, 29 Nov) in place of the ladders that went up there: the two at the
## front, the one at the back and the terrace's. Stand under the handle at the foot of the wall and jump to grab it
## (no sign since 30 Nov; a faint ring on the ground since 9 Dec, _marker): it pulls you straight up the wall at the same 11 m/s (about a second from the lawn) and drops you through
## the gap in the parapet onto the roof. They only go up; the way down is jumping off (there's no fall damage).
## The rider is moved here (fighter.gd's zip_ride skips its own movement); the handle slides back down afterwards.
## (the Valley) jump off any time (Pete, 4 Dec: "You should also be able to jump off them anytime"): a jump while
## riding lets go with a hop, carrying the ride's speed (off a lift up a wall: a push out from it), double jump still
## to come. The Mansion's zips are unchanged (asked for the Valley).
## The Valley's kit is simple (Pete, 4 Dec: "less space, less architecture ... super simple"): no pads, one cable and
## a handle, a slim timber post with a short arm at the top of each lift, a slim pole at each end of a cross zip.

const Sfx := preload("res://audio/sfx.gd")

const SPEED := 11.0
const HANG := 2.15            # from the handle down to the rider's feet
## (Pete, 10 Dec: "make the activation space a bit bigger") every zip's grab area half as wide again: the hall's
## lines 1.0 → 1.5 m, the roof zips 0.7 → 1.0, the Valley's 1.2 → 1.8; the floor rings follow (_marker)
const PAD_R := 1.5
const GLASS_BACK := 5.0       # (Pete, 26 Nov)
## the roof zips: the rider hangs this far out from the middle of the old ladder (0.72 m clear of the wall face, so
## the body doesn't touch the bricks); the cable runs a little nearer the wall, just in front of the rider's chest
const ROOF_OUT := 0.6
const ROOF_CABLE := 0.25
const ROOF_PAD_R := 1.0
const ROOF_OVER := 0.5        # the rider's feet end this far above the roof, then step in through the gap
const STEP_OVER := 0.3        # seconds for that step, onto the roof 1 m in from the old ladder's middle
const WALK_IN := 1.0          # m/s towards the wall (or pushing that way) on a roof zip's pad takes you up, no jump (Pete, 4 Dec)
## the Valley's zips grab as 1v1's do (Pete, 1 Dec: "ziplines don't work on Valley": he stood on the pad, as in 1v1, and
## ours wanted a jump right under the handle): half a second anywhere on the pad and you're on, or jump for it at once;
## after a ride no zip takes you by standing for 3 s (1v1's, so the far pad doesn't send you straight back)
const STAND_WAIT := 0.5
const STAND_CD := 3.0
const VALLEY_PAD_R := 1.8     # under the handle (no pad since 4 Dec; 1v1's was 2.8 m square, x 1.3; 1.2 until 10 Dec)
const JUMP_OFF_UP := 9.0      # a jump off: this much up (a hop of about 1.1 m; the press is used up, so no jump on top)
const JUMP_OFF_KEEP := 0.6    # and this share of the ride's speed along it (out from the wall on a lift)
const REGRAB := 0.6           # seconds after letting go before a jump grabs a handle again
const BACK := 6.0             # the handle's way back down, m/s
const VALLEY_BACK := 25.0     # (the Valley's long cables: back in under 2 s, not 7.5)
const GRAB_EASE := 0.18       # seconds to swing in under the handle from where you grabbed it
## per side: the pad (feet) at the top of the stairs, the handle's start and end, and the skylight pane it goes through
const LINES := [
	{"pad": Vector3(-3.0, 5.8, 7.5), "end": Vector3(-1.6, 13.55, -6.0), "pane": Vector3(-1.6, 11.18, -1.9)},
	{"pad": Vector3(3.0, 5.8, 7.5), "end": Vector3(1.6, 13.55, -6.0), "pane": Vector3(1.6, 11.18, -1.9)},
]

var game: Node = null
var level: Node3D = null
var lines: Array = []          # {a (handle start), b (handle end), pad, pad_r, off (rider from the handle, across),
                               #  yaw (rider's facing), exit (velocity on letting go at the top), pane (its glass body,
                               #  hall lines only), pane_at, handle (Node3D), t (handle along the line), rider, roof}
var rides := 0
var _cd := {}                  # fighter (instance id) → the time (ms) until which standing on a pad doesn't grab
var _look_t := 0.0
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _yellow: StandardMaterial3D
var _timber: StandardMaterial3D   # (the Valley) its posts and arms
var _brass: StandardMaterial3D    # (the Valley) its handles
var jump_offs := 0                # (the checks)
var _jcd := {}                    # fighter (instance id) → the time (ms) until which a jump doesn't grab

## where a roof zip's rider stands to grab it (bot_brain.gd heads here): out from the old ladder's middle, on its floor
static func roof_pad(z: Dictionary) -> Vector3:
	var box: AABB = z.box
	var c := box.get_center()
	return Vector3(c.x, box.position.y, c.z) + (z.n as Vector3) * ROOF_OUT

func setup(g: Node, lv: Node3D) -> void:
	game = g
	level = lv
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.74, 0.77)
	steel.metallic = 0.9
	steel.roughness = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.13)
	dark.metallic = 0.6
	dark.roughness = 0.4
	var yellow := StandardMaterial3D.new()   # the handle's bar: red, not gold (Pete, 12 Dec)
	yellow.albedo_color = Color("#e0352b")
	yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_steel = steel
	_dark = dark
	_yellow = yellow
	_timber = StandardMaterial3D.new()
	_timber.albedo_color = Color("#7a5a3c")
	_timber.roughness = 0.85
	_brass = StandardMaterial3D.new()
	_brass.albedo_color = Color("#d4342a")   # red painted metal, not brass (Pete, 12 Dec)
	_brass.metallic = 0.3
	_brass.roughness = 0.4
	for L in (LINES if lv == null or not lv.get("house").is_empty() else []):   # (the hall's two lines: the Mansion only)
		var a: Vector3 = (L.pad as Vector3) + Vector3.UP * HANG
		var b: Vector3 = L.end
		var d: Vector3 = b - a
		var line := {"a": a, "b": b, "pad": L.pad, "pad_r": PAD_R, "off": Vector3.ZERO, "yaw": atan2(d.x, d.z),
				"exit": Vector3(d.x, 0, d.z).normalized() * 4.0 + Vector3.UP * 2.0, "pane": null, "pane_at": L.pane,
				"handle": null, "t": 0.0, "rider": null, "roof": false}
		# the cable, a post at the bottom with its arm out over the pad, and a block at the top on the roof
		_rod(a + Vector3.UP * 0.05, b + Vector3.UP * 0.05, 0.014, steel)
		var post_at: Vector3 = (L.pad as Vector3) + Vector3(0, 0, 0.9)
		_rod(post_at, post_at + Vector3.UP * (HANG + 0.4), 0.06, dark)
		_rod(post_at + Vector3.UP * (HANG + 0.3), a + Vector3.UP * 0.1, 0.035, dark)
		var top := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.4, 0.5, 0.4)
		top.mesh = tb
		top.material_override = dark
		add_child(top)
		top.global_position = b + Vector3(0, 0.1, -0.3)
		_rod(b + Vector3(0, -0.15, -0.3), Vector3(b.x, 11.35, b.z - 0.3), 0.05, dark)
		# (no sign: Pete, 30 Nov; the faint ring on the floor is _marker's, 9 Dec)
		# the handle: a trolley on the cable with a bar to hold
		var h := Node3D.new()
		add_child(h)
		var tro := MeshInstance3D.new()
		var trb := BoxMesh.new()
		trb.size = Vector3(0.12, 0.14, 0.3)
		tro.mesh = trb
		tro.material_override = dark
		h.add_child(tro)
		var bar := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.022
		bc.bottom_radius = 0.022
		bc.height = 0.55
		bar.mesh = bc
		bar.rotation.z = PI * 0.5
		bar.position = Vector3(0, -0.3, 0)
		bar.material_override = yellow
		h.add_child(bar)
		_rod_local(h, Vector3(0, -0.05, 0), Vector3(0, -0.3, 0), 0.012, steel)
		line.handle = h
		lines.append(line)
		_place_handle(line)
	# the two skylight panes the lines go through: they come back 5 s after breaking
	for line in lines:
		line.pane = _pane_near(line.pane_at)
	if level != null and "roof_zips" in level:
		for z in level.roof_zips:
			_add_roof_zip(z)
	if level != null and "cross_zips" in level:
		for c in level.cross_zips:
			_add_cross(c)
	for line in lines:
		_marker(line)
	_fit_markers()

## (Pete, 9 Dec: "At the bottom of zips add a subtle circle marker to show thats where you stand to activate") a thin
## soft white ring on the ground round where you grab (its radius is the grab's), laid on as a decal so it follows the
## ground and the rock, the level's surfaces only (not whoever stands in it). The yellow floor rings of 26-30 Nov were
## solid and bright; this is a faint line.
const MARK_COLOUR := Color(1.0, 0.97, 0.88, 0.6)
static var _ring_tex: ImageTexture
static var _ring_glow: ImageTexture   # (the glow's own: dark where the ring isn't, or the whole square lights up)
var markers := 0   # (the checks)

func _marker(line: Dictionary) -> void:
	if _ring_tex == null:
		var n := 256
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var glow := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var half := n * 0.5
		for y in n:
			for x in n:
				var r := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half   # 0 at the middle, 1 at the edge
				var ring := smoothstep(0.86, 0.9, r) * (1.0 - smoothstep(0.95, 0.99, r))
				var fill := 0.07 * (1.0 - smoothstep(0.86, 0.9, r))
				img.set_pixel(x, y, Color(1, 1, 1, maxf(ring, fill)))
				glow.set_pixel(x, y, Color(ring, ring, ring, ring))
		img.generate_mipmaps()
		glow.generate_mipmaps()
		_ring_tex = ImageTexture.create_from_image(img)
		_ring_glow = ImageTexture.create_from_image(glow)
	var r: float = float(line.pad_r)
	var d := Decal.new()
	d.texture_albedo = _ring_tex
	d.texture_emission = _ring_glow
	d.emission_energy = 0.35
	d.modulate = MARK_COLOUR
	d.size = Vector3(r * 2.0 / 0.97, 1.0, r * 2.0 / 0.97)   # (the ring's outer edge at the grab's radius)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.cull_mask = 1   # the level only, not people
	d.distance_fade_enabled = true
	d.distance_fade_begin = 40.0
	d.distance_fade_length = 15.0
	add_child(d)
	d.global_position = (line.pad as Vector3) + Vector3.UP * 0.1
	line.marker = d
	markers += 1

## The ring is always a whole circle (Pete, 10 Dec: "There appears like some incomplete circles below zip when they
## should always be a full circle"). It was centred where you grab, at the grab's radius: a lift zip's foot is against
## its rock and a roof zip's against the house wall, so the rock or the wall took a bite out of it, and on a slope the
## far side fell outside the decal. Once the level's colliders are in (two physics ticks on), each ring is fitted, one
## a tick: the ground round the grab is felt on a grid (FIT_STEP apart: open if it is within FIT_DY of the foot's
## height with nothing over it to head height, and nothing stands between it and the foot), and the ring becomes
## the biggest whole circle inside the grab's circle that lies on open ground all the way round, as near the foot as
## it can be. So anywhere in the ring still grabs; the grab itself is as it was. The decal is tall enough for the
## slope under it.
const FIT_STEP := 0.15
const FIT_DY := 0.7
const FIT_MIN := 0.5   # (no whole circle this big: the ring stays where it was)
var fitted := 0        # (the checks) rings looked at, and how many of them moved or shrank
var fit_changed := 0

func _fit_markers() -> void:
	if not is_inside_tree():
		await ready
	await get_tree().physics_frame
	await get_tree().physics_frame
	for line in lines.duplicate():
		if not is_inside_tree():
			return
		var d: Decal = line.get("marker")
		if d == null or not is_instance_valid(d):
			continue
		_fit_marker(line, d, get_world_3d().direct_space_state)
		await get_tree().physics_frame

func _fit_marker(line: Dictionary, d: Decal, space: PhysicsDirectSpaceState3D) -> void:
	var pad: Vector3 = line.pad
	var r := float(line.pad_r)
	var y0 := _ground(space, pad.x, pad.z, pad.y)
	var see := true
	if is_nan(y0) or absf(y0 - pad.y) > FIT_DY:
		# something stands on the foot itself (the Fort roof's zip comes down beside one of its rocks): the ring goes on
		# the floor beside it, and nothing can be seen from inside it
		y0 = pad.y
		see = false
	var n := int(ceil(r / FIT_STEP))
	var w := n * 2 + 1
	var open := PackedByteArray()
	open.resize(w * w)
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	for j in w:
		for i in w:
			var off := Vector2(i - n, j - n) * FIT_STEP
			if off.length() > r + FIT_STEP:
				continue
			var gy := _ground(space, pad.x + off.x, pad.z + off.y, y0)
			if is_nan(gy) or absf(gy - y0) > FIT_DY:
				continue
			var ok := true
			if see and off.length() > 0.3:   # nothing between the foot and here, at knee and at chest height
				for h in [0.5, 1.3]:
					q.from = Vector3(pad.x, y0 + h, pad.z)
					q.to = Vector3(pad.x + off.x, gy + h, pad.z + off.y)
					if not space.intersect_ray(q).is_empty():
						ok = false
						break
			open[j * w + i] = 1 if ok else 0
	# the biggest whole circle inside the grab's, the nearest to the foot of those as big
	var cands: Array[Vector2] = []
	for j in w:
		for i in w:
			var c := Vector2(i - n, j - n) * FIT_STEP
			if c.length() < r - FIT_MIN:
				cands.append(c)
	cands.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	var best_c := Vector2.ZERO
	var best_r := 0.0
	for c in cands:
		var rho := r - c.length()
		while rho > best_r + 0.04 and not _ring_open(open, w, n, c, rho):
			rho -= 0.05
		if rho > best_r + 0.04:
			best_r = rho
			best_c = c
	fitted += 1
	line.ring_r = r
	line.ring_at = pad
	if best_r < FIT_MIN:
		return
	if best_r < r - 0.01 or best_c != Vector2.ZERO:
		fit_changed += 1
	line.ring_r = best_r
	line.ring_at = Vector3(pad.x + best_c.x, y0, pad.z + best_c.y)
	d.size = Vector3(best_r * 2.0 / 0.97, (FIT_DY + 0.5) * 2.0, best_r * 2.0 / 0.97)
	d.upper_fade = 0.1
	d.lower_fade = 0.1
	d.global_position = Vector3(pad.x + best_c.x, y0, pad.z + best_c.y)

## the ground under a spot near a zip's foot (NAN: none within reach, or something over it lower than a head)
func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float, y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 2.0, z), Vector3(x, y - 1.6, z), 1)
	q.hit_from_inside = true
	var hit := space.intersect_ray(q)
	if hit.is_empty() or float(hit.position.y) > y + 1.9:
		return NAN
	return float(hit.position.y)

## whether a ring's line (its inner and outer edge) lies on open ground all the way round
func _ring_open(open: PackedByteArray, w: int, n: int, c: Vector2, rho: float) -> bool:
	for k in 48:
		var dir := Vector2.from_angle(TAU * k / 48.0)
		for f in [0.88, 1.03]:
			var p: Vector2 = (c + dir * rho * f) / FIT_STEP
			var i := int(round(p.x)) + n
			var j := int(round(p.y)) + n
			if i < 0 or j < 0 or i >= w or j >= w or open[j * w + i] == 0:
				return false
	return true

## a vertical zip where a roof ladder was (Pete, 29 Nov): a steel davit on the roof beside the parapet gap holds a
## pulley out over the wall; the cable runs from it down to an anchor at the foot of the wall, with the handle
## waiting at grabbing height
func _add_roof_zip(z: Dictionary) -> void:
	var box: AABB = z.box
	var n: Vector3 = z.n                       # out from the wall
	var side := Vector3(n.z, 0, -n.x)          # along the wall
	var c := box.get_center()
	var floor_y := box.position.y
	var roof_y := box.end.y
	var pad := roof_pad(z)
	var cable := Vector3(c.x, 0, c.z) + n * ROOF_CABLE
	var a := Vector3(cable.x, floor_y + HANG, cable.z)
	var b := Vector3(cable.x, roof_y + ROOF_OVER + HANG, cable.z)
	var line := {"a": a, "b": b, "pad": pad, "pad_r": ROOF_PAD_R, "off": n * (ROOF_OUT - ROOF_CABLE),
			"yaw": atan2(-n.x, -n.z), "exit": Vector3.ZERO, "pane": null, "pane_at": null,
			"handle": null, "t": 0.0, "rider": null, "roof": true, "s": 0.0,
			"over": Vector3(c.x, roof_y + 0.02, c.z) - n * 1.0, "into": -n}
	if z.has("over"):   # (the Valley's rock lifts) a landing further in: the hop over takes longer
		line.over = z.over
		line.step = maxf(STEP_OVER, Vector2(z.over.x - c.x, z.over.z - c.z).length() / 9.0)
		line.stand = float(z.get("stand", VALLEY_PAD_R))
		line.pad_r = line.stand
		line.back = VALLEY_BACK
	# cable, anchor plate at the foot, davit (post on the roof behind the parapet, arm out over the wall) and pulley
	var top := b + Vector3.UP * 0.45
	if z.has("edge"):
		# (the Valley's rock lifts, 4 Dec: simple) a slim timber post just in from the rock's edge, a short arm out over
		# the foot, and the cable straight down from its end to a peg in the ground
		var e: Vector3 = z.edge
		var arm_y := top.y + 0.05
		_rod(e, Vector3(e.x, arm_y + 0.12, e.z), 0.07, _timber)
		_rod(Vector3(e.x, arm_y, e.z), Vector3(cable.x, arm_y, cable.z), 0.05, _timber)
		_rod(Vector3(cable.x, floor_y + 0.05, cable.z), Vector3(cable.x, arm_y, cable.z), 0.014, _steel)
		_box(Vector3(cable.x, floor_y + 0.06, cable.z), Vector3(0.16, 0.12, 0.16), _timber)
	elif not z.has("over"):
		_rod(Vector3(cable.x, floor_y + 0.12, cable.z), top, 0.014, _steel)
		_box(Vector3(cable.x, floor_y + 0.04, cable.z) - n * 0.05, Vector3(0.3, 0.08, 0.3), _dark)
		var post := Vector3(c.x, 0, c.z) - n * 0.64 + side * 1.2   # just inside the parapet, beside the gap
		_rod(Vector3(post.x, roof_y, post.z), Vector3(post.x, top.y + 0.15, post.z), 0.07, _dark)
		_rod(Vector3(post.x, top.y + 0.1, post.z), top + Vector3.UP * 0.1, 0.045, _dark)
		_box(top + Vector3.UP * 0.02, Vector3(0.22, 0.3, 0.22), _dark)
	# (no sign: Pete, 30 Nov; the faint ring on the ground is _marker's, 9 Dec)
	line.handle = _handle(0.3, _brass if z.has("over") else _yellow)
	lines.append(line)
	_place_handle(line)

## a handle: a clamp on the cable with a bar to hold
func _handle(clamp_h: float, bar_mat: Material) -> Node3D:
	var h := Node3D.new()
	# (5 Dec) it moves at the physics tick with its rider, who is drawn between ticks: so is the handle, or it juddered
	# against their hands on screens faster than 120 Hz
	h.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(h)
	var cl := MeshInstance3D.new()
	var clb := BoxMesh.new()
	clb.size = Vector3(0.12, clamp_h, 0.14)
	cl.mesh = clb
	cl.material_override = _dark
	h.add_child(cl)
	var bar := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.022
	bc.bottom_radius = 0.022
	bc.height = 0.55
	bar.mesh = bc
	bar.rotation.z = PI * 0.5
	bar.position = Vector3(0, -0.3, 0)
	bar.material_override = bar_mat
	h.add_child(bar)
	_rod_local(h, Vector3(0, -clamp_h * 0.4, 0), Vector3(0, -0.3, 0), 0.012, _steel)
	return h

func _box(at: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	add_child(mi)
	mi.global_position = at

func _pane_near(at: Vector3) -> StaticBody3D:
	if level == null:
		return null
	var best: StaticBody3D = null
	var bd := 2.0
	for i in level.bodies:
		var o: Variant = level.bodies[i]
		if not is_instance_valid(o) or not (o is StaticBody3D) or not (o as Node).has_meta("glass") or (o as Node).has_meta("broken"):
			continue
		var b := o as StaticBody3D
		var d := b.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = b
	if best:
		best.set_meta("rebuild", GLASS_BACK)
	return best

func _rod(a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 8
	mi.mesh = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.global_basis = Basis(side, up, side.cross(up))

func _rod_local(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	mi.mesh = c
	mi.material_override = m
	mi.position = (a + b) * 0.5
	parent.add_child(mi)

func _hook(line: Dictionary) -> Vector3:
	var t := float(line.t)
	return (line.a as Vector3).lerp(line.b, t) - Vector3.UP * float(line.get("sag", 0.0)) * 4.0 * t * (1.0 - t)

## a zip from one rock to another (the Valley, 1v1's: both ways, Pete 1 Dec): stand on the start's pad and jump to grab
## the handle; it carries you along the cable (sagging as 1v1's does) at the same 11 m/s and lets go over the far pad.
## c: {pad (feet at the start), to (feet at the end), sag}. The cable, posts and pads are in the Valley's own look
func _add_cross(c: Dictionary) -> void:
	var pad: Vector3 = c.pad
	var to: Vector3 = c.to
	var a := pad + Vector3.UP * HANG
	var b := to + Vector3.UP * HANG
	var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var line := {"a": a, "b": b, "pad": pad, "pad_r": VALLEY_PAD_R, "off": Vector3.ZERO, "yaw": atan2(d.x, d.z),
			"exit": d * 3.0 + Vector3.UP * 1.5, "pane": null, "pane_at": null, "handle": null, "t": 0.0, "rider": null,
			"roof": false, "sag": float(c.get("sag", 0.0)), "stand": VALLEY_PAD_R, "back": VALLEY_BACK}
	if c.get("kit", false):
		# (4 Dec: simple) a slim timber pole behind each end and the one cable between them, sagging as the ride does
		var poles: Array[Vector3] = []
		for e in [[a, pad, -d], [b, to, d]]:
			var top: Vector3 = (e[0] as Vector3) + Vector3.UP * 0.12 + (e[2] as Vector3) * 0.7
			_rod(Vector3(top.x, (e[1] as Vector3).y - 0.05, top.z), top + Vector3.UP * 0.25, 0.08, _timber)
			poles.append(top)
		var prev := poles[0]
		for k in range(0, 25):
			var s := k / 24.0
			var q := a.lerp(b, s) - Vector3.UP * (float(line.sag) * 4.0 * s * (1.0 - s) - 0.12)
			_rod(prev, q, 0.014, _steel)
			prev = q
		_rod(prev, poles[1], 0.014, _steel)
	line.handle = _handle(0.14, _brass)
	lines.append(line)
	_place_handle(line)

func _place_handle(line: Dictionary) -> void:
	var h: Node3D = line.handle
	h.global_position = _hook(line)
	h.rotation.y = float(line.yaw)
	if not line.get("placed", false):   # (first placed: no slide in from the middle of the world)
		line.placed = true
		h.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	if game == null:
		return
	var length: float = 1.0
	for line in lines:
		length = (line.a as Vector3).distance_to(line.b)
		var f: Node = line.rider
		if f != null:
			if not is_instance_valid(f) or not f.alive or f.downed:
				_let_go(line, false)
				continue
			# a jump lets go, any time (once the jump that grabbed it, if any, has been let go of)
			if not f.in_jump:
				line.jr = true
			elif bool(line.get("jr", false)) and float(line.get("stand", 0.0)) > 0.0:   # (the Valley's lines)
				_jump_off(line, f)
				continue
			var hook := _hook(line)
			if line.roof and float(line.t) >= 1.0:
				# at the top of a roof zip: step in over the wall through the parapet gap (a quick hop, 0.3 s), then let go
				line.s = minf(1.0, float(line.s) + dt / float(line.get("step", STEP_OVER)))
				var from: Vector3 = hook + (line.off as Vector3) - Vector3.UP * HANG
				var s: float = line.s
				f.global_position = from.lerp(line.over, s) + Vector3.UP * sin(s * PI) * (0.35 if float(line.get("step", STEP_OVER)) <= STEP_OVER else 1.2)
				f.zip_handle = hook
				if s >= 1.0:
					_let_go(line, false)
				continue
			line.t = minf(1.0, float(line.t) + SPEED * dt / length)
			hook = _hook(line)
			var run: AudioStreamPlayer3D = line.get("run")
			if run and is_instance_valid(run):
				run.global_position = hook
			line.gt = float(line.get("gt", 9.0)) + dt
			var swing: Vector3 = (line.get("g", Vector3.ZERO) as Vector3) * maxf(0.0, 1.0 - float(line.gt) / GRAB_EASE)
			f.global_position = hook + (line.off as Vector3) - Vector3.UP * HANG + swing
			f.zip_handle = hook
			# through the skylight
			# (10 Dec) checked before it goes in a typed variable: a pane already broken (a shot, a jump) is a freed
			# object, and putting one in a typed variable is a script error that stopped the ride every frame
			var pv: Variant = line.pane
			var pane: StaticBody3D = pv if is_instance_valid(pv) else null
			if line.pane_at != null and pane and game.glass_whole(pane) and hook.y - 1.0 > float(line.pane_at.y) - 0.6:
				game.break_glass(pane, line.pane_at)
				line.pane = null
			if float(line.t) >= 1.0 and not line.roof:
				_let_go(line, true)
		else:
			# the handle slides back down to the pad once it's been ridden
			if float(line.t) > 0.0:
				line.t = maxf(0.0, float(line.t) - float(line.get("back", BACK)) * dt / length)
			elif float(line.t) <= 0.0:
				var stood := false
				for o in game.fighters:
					if not o.alive or o.downed or o.zip_ride:
						continue
					var d: Vector3 = o.global_position - (line.pad as Vector3)
					if Vector2(d.x, d.z).length() >= float(line.pad_r) or absf(d.y) >= 0.8:
						continue
					if o.in_jump and Time.get_ticks_msec() >= int(_jcd.get(o.get_instance_id(), 0)):
						_grab(line, o)
						break
					# (the roof zips, where the ladders were) walking into the wall here takes you up, no jump needed
					# (Pete, 4 Dec: "Ensure you automatically climb ladders")
					var into: Vector3 = line.get("into", Vector3.ZERO)
					if into != Vector3.ZERO and o.is_on_floor() and Time.get_ticks_msec() >= int(_cd.get(o.get_instance_id(), 0)) \
							and ((o.wish_dir as Vector3).dot(into) > 0.5 or Vector2(o.velocity.x, o.velocity.z).dot(Vector2(into.x, into.z)) > WALK_IN):
						_grab(line, o)
						break
					# (the Valley) standing on the pad: on after half a second
					var id: int = o.get_instance_id()
					if float(line.get("stand", 0.0)) > 0.0 and o.is_on_floor() and Time.get_ticks_msec() >= int(_cd.get(id, 0)):
						stood = true
						line.on_t = (float(line.get("on_t", 0.0)) + dt) if int(line.get("on", 0)) == id else dt
						line.on = id
						if float(line.on_t) >= STAND_WAIT:
							_grab(line, o)
						break
				if not stood:
					line.on = 0
			if line.pane == null and line.pane_at != null:   # it rebuilds 5 s after breaking: look for the new one now and then
				_look_t -= dt
				if _look_t <= 0.0:
					_look_t = 0.5
					line.pane = _pane_near(line.pane_at)
		_place_handle(line)

func _grab(line: Dictionary, f: Node) -> void:
	line.rider = f
	line.t = 0.0
	line.s = 0.0
	line.on = 0
	line.jr = false
	line.g = (f.global_position as Vector3) - (_hook(line) + (line.off as Vector3) - Vector3.UP * HANG)   # swing in from here
	line.gt = 0.0
	f.zip_ride = true
	f.velocity = Vector3.ZERO
	f.yaw = float(line.yaw)
	rides += 1
	Sfx.play(self, "fistwhoosh", f.global_position + Vector3.UP * 2.0, 0.0, 0.5, 20.0)
	# (7 Dec) the trolley's whine along the cable while they ride, from the handle
	var run: AudioStreamPlayer3D = line.get("run")
	if run == null or not is_instance_valid(run):
		run = Sfx.looping(self, "zip_run", -8.0, 22.0)
		line.run = run
	if run:
		run.global_position = _hook(line)
		run.pitch_scale = randf_range(0.95, 1.05)
		run.play()

func _let_go(line: Dictionary, at_top: bool) -> void:
	var f: Node = line.rider
	line.rider = null
	var run: AudioStreamPlayer3D = line.get("run")
	if run and is_instance_valid(run) and run.playing:
		run.stop()
		Sfx.play(self, "zip_end", run.global_position, -4.0, 1.0, 16.0, 0.06)
	if f == null or not is_instance_valid(f):
		return
	f.zip_ride = false
	f.zip_handle = Vector3.INF
	_cd[f.get_instance_id()] = Time.get_ticks_msec() + int(STAND_CD * 1000.0)
	if at_top:   # off at the top: a little forward onto the roof (in through the parapet gap for a roof zip)
		f.velocity = line.exit

## (9 Dec, the pause menu's Reset position) whoever this is lets go of their zip where they are, with no hop
func drop(f: Node) -> void:
	for line in lines:
		if line.rider == f:
			_let_go(line, false)
	f.zip_ride = false
	f.zip_handle = Vector3.INF

## (12 Dec, a new match in the same world: main.gd _reset_match) everyone off, every handle back at its pad
func reset_match() -> void:
	for line in lines:
		var f: Variant = line.get("rider")
		if f != null and is_instance_valid(f):
			drop(f)
		line.rider = null
		line.t = 0.0
		line.on = 0
		var run: Variant = line.get("run")
		if run != null and is_instance_valid(run):
			(run as AudioStreamPlayer3D).stop()
		_place_handle(line)
	_cd.clear()
	_jcd.clear()

## a jump while riding: off with a hop, keeping some of the ride's speed (a lift up a wall: up, and out from the wall)
func _jump_off(line: Dictionary, f: Node) -> void:
	var v: Vector3
	var into: Vector3 = line.get("into", Vector3.ZERO)
	if line.roof and float(line.t) >= 1.0:   # already stepping over the top: on over it
		v = into * 3.5 + Vector3.UP * JUMP_OFF_UP
	elif line.roof:
		v = -into * 3.5 + Vector3.UP * maxf(JUMP_OFF_UP, SPEED * JUMP_OFF_KEEP)
	else:
		var t := float(line.t)
		var dt := 0.02
		var ahead := (line.a as Vector3).lerp(line.b, minf(1.0, t + dt)) - Vector3.UP * float(line.get("sag", 0.0)) * 4.0 * minf(1.0, t + dt) * (1.0 - minf(1.0, t + dt))
		var dir := (ahead - _hook(line)).normalized() if t < 1.0 else ((line.b as Vector3) - (line.a as Vector3)).normalized()
		v = dir * SPEED * JUMP_OFF_KEEP
		v.y = maxf(v.y, 0.0) + JUMP_OFF_UP
	_let_go(line, false)
	f.velocity = v
	f.air_jumps = 1
	f._jump_held = true   # (this press is the hop: the fighter's floor flag is stale from before the ride)
	_jcd[f.get_instance_id()] = Time.get_ticks_msec() + int(REGRAB * 1000.0)
	jump_offs += 1
