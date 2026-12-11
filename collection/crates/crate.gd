extends RefCounted
## A wooden crate (Pete, 4 Dec: "we will likely re use them somewhere else again"; then "they're good for using to
## contain pickups that explode on collection": pickups/pickup.gd puts each placed pickup in one, with the item's picture
## on its sides, and crate_burst.gd breaks it apart), made in code so any map can place them: a chunky darker frame round every edge,
## planks on each face with a groove between them, and a diagonal brace across each side, in the studio's look (fun and
## cartoony, made to a premium standard). Solid: a box collider the crate's size, on the world layer.
##   var c := Crate.make(1.2)            # a 1.2 m cube, the "pine" finish
##   c.position = ...; add_child(c)
##   Crate.stack(parent, at, 3, 1.2, 0.1) # three high, each turned a little from the one under it
## The mesh and materials are made once per size and finish and shared by every crate.

const FINISHES := {
	"pine": {"plank": Color("#d39a5c"), "frame": Color("#8c5530"), "groove": Color("#6e3f20")},
	"weathered": {"plank": Color("#b59a78"), "frame": Color("#6f5a46"), "groove": Color("#4f4033")},
	# painted frames on pine boards: what kind of thing a pickup's crate holds (pickups/pickup.gd; Pete, 10 Dec).
	# "edge": the grain in the paint (the planks keep pine's groove)
	"lime": {"plank": Color("#d39a5c"), "frame": Color("#8fd420"), "groove": Color("#6e3f20"), "edge": Color("#5d8a15")},
	"black": {"plank": Color("#d39a5c"), "frame": Color("#1d1e22"), "groove": Color("#6e3f20"), "edge": Color("#131316")},
	"grey": {"plank": Color("#d39a5c"), "frame": Color("#8b9099"), "groove": Color("#6e3f20"), "edge": Color("#5a5e63")},
	"red": {"plank": Color("#d39a5c"), "frame": Color("#cf2029"), "groove": Color("#6e3f20"), "edge": Color("#87151b")},
	# the sniper's own (Pete, 11 Dec: "Yes, own colour"): purple, a hue no other crate or pickup picture uses
	"purple": {"plank": Color("#d39a5c"), "frame": Color("#7a3fd6"), "groove": Color("#6e3f20"), "edge": Color("#4e2391")},
	# Splat Snipers' rainbow sniper (Pete, 11 Dec: "one golden crate")
	"gold": {"plank": Color("#e8b860"), "frame": Color("#ffc83a"), "groove": Color("#8a5a1c"), "edge": Color("#c8901a")},
}
const FRAME := 0.11        # the frame's beams, as a share of the crate's size
const PLANKS := 4          # planks across a face
const PROUD := 0.012       # how far the frame and braces stand out from the planks, as a share of the size

static var _meshes := {}   # "size/finish" -> ArrayMesh
static var _mats := {}     # finish -> [plank material, frame material]

## a crate `size` m on a side, its base at its origin
static func make(size := 1.2, finish := "pine") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Crate"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3.ONE * size
	cs.shape = sh
	cs.position.y = size * 0.5
	body.add_child(cs)
	body.add_child(look(size, finish))
	return body

## just the crate's look (no collider), its base at its origin. braces: the diagonal brace across each side (a
## pickup's crate has none: its picture is there)
static func look(size := 1.2, finish := "pine", braces := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = _mesh(size, finish, braces)
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

## the plank and frame materials (crate_burst.gd's pieces use them)
static func materials(finish := "pine") -> Array:
	return _materials(finish)

## `high` crates one on another at `at` (the bottom one's base, in parent's space), each turned `twist` radians more than the one under it;
## returns them, bottom first
static func stack(parent: Node3D, at: Vector3, high: int, size := 1.2, turn := 0.0, twist := 0.08, finish := "pine") -> Array:
	var out := []
	for i in high:
		var c := make(size, finish)
		parent.add_child(c)
		c.position = at + Vector3.UP * size * i
		c.rotation.y = turn + twist * (1.0 if i % 2 == 0 else -1.0) * float(i)
		out.append(c)
	return out

static func _mesh(size: float, finish: String, braces := true) -> ArrayMesh:
	var key := "%.3f/%s%s" % [size, finish, "" if braces else "/plain"]
	if _meshes.has(key):
		return _meshes[key]
	var m := _materials(finish)
	var h := size * 0.5
	var fw := size * FRAME
	var pr := size * PROUD
	var planks := SurfaceTool.new()
	planks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the body: one box just inside the frame; the planks' grooves are in its texture
	_box(planks, Vector3(0, h, 0), Vector3.ONE * (size - pr * 2.0), Basis(), size)
	# the frame: 12 beams along the edges, standing out a little
	var t := fw
	for ax in 3:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var s := Vector3.ONE * t
				s[ax] = size
				var c := Vector3.ZERO
				c[(ax + 1) % 3] = (h - t * 0.5) * a   # (flush with the crate's size; the planks sit pr further in)
				c[(ax + 2) % 3] = (h - t * 0.5) * b
				_box(frame, c + Vector3(0, h, 0), s, Basis(), size)
	# a diagonal brace across each of the four sides (corner to corner inside the frame)
	var inner := size - t * 2.0
	var diag := sqrt(2.0) * inner
	for side in (4 if braces else 0):
		var yaw := side * PI * 0.5
		var out := Vector3(sin(yaw), 0, cos(yaw))
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.25 * (1.0 if side % 2 == 0 else -1.0))
		var d := t * 0.5   # the brace's depth: its face just short of the frame's
		_box(frame, Vector3(0, h, 0) + out * (h - pr * 0.3 - d * 0.5), Vector3(diag - t * 0.6, t * 0.85, d), bs, size)
	var am := ArrayMesh.new()
	planks.generate_tangents()
	planks.commit(am)
	am.surface_set_material(0, m[0])
	frame.generate_tangents()
	frame.commit(am)
	am.surface_set_material(1, m[1])
	_meshes[key] = am
	return am

## a box into st: centre c, size s, turned by bs; UVs in metres over `size` (so each face shows the whole plank texture)
static func _box(st: SurfaceTool, c: Vector3, s: Vector3, bs: Basis, size: float) -> void:
	var hs := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var hu := absf((u * hs).x + (u * hs).y + (u * hs).z)
		var hv := absf((v * hs).x + (v * hs).y + (v * hs).z)
		var hn := absf((n * hs).x + (n * hs).y + (n * hs).z)
		var corners := [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
		var p := []
		var uv := []
		for k in corners:
			p.append(c + bs * (n * hn + u * hu * k[0] + v * hv * k[1]))
			uv.append(Vector2(0.5 + hu * k[0] / size, 0.5 - hv * k[1] / size))
		var wn := (bs * n).normalized()
		for idx in [0, 2, 1, 0, 3, 2]:   # (Godot's front faces wind clockwise)
			st.set_normal(wn)
			st.set_uv(uv[idx])
			st.add_vertex(p[idx])

static func _materials(finish: String) -> Array:
	if _mats.has(finish):
		return _mats[finish]
	var f: Dictionary = FINISHES.get(finish, FINISHES.pine)
	var plank := StandardMaterial3D.new()
	plank.albedo_texture = _wood_tex(f.plank, f.groove, PLANKS, 11)
	plank.roughness = 0.82
	plank.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var frame := StandardMaterial3D.new()
	frame.albedo_texture = _wood_tex(f.frame, f.get("edge", f.groove), 1, 23)
	frame.roughness = 0.78
	frame.uv1_scale = Vector3(3, 3, 1)
	frame.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[finish] = [plank, frame]
	return _mats[finish]

## soft cartoon wood: a base colour with long gentle grain streaks, each plank a touch lighter or darker, and a dark
## groove between planks (horizontal planks: they run along u)
static func _wood_tex(base: Color, groove: Color, planks: int, seed_n: int) -> ImageTexture:
	const W := 256
	var img := Image.create(W, W, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var noise := FastNoiseLite.new()
	noise.seed = seed_n
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	var shade := []
	for i in planks:
		shade.append(rng.randf_range(-0.06, 0.06))
	var ph := float(W) / planks
	for y in W:
		var pi := mini(int(y / ph), planks - 1)
		var in_p := fmod(float(y), ph)
		for x in W:
			# grain: streaks stretched along x
			var g := noise.get_noise_2d(x * 0.12, y * 2.2) * 0.5 + noise.get_noise_2d(x * 0.03, y * 0.9) * 0.5
			var c := base.lightened(0.0)
			var k: float = g * 0.10 + float(shade[pi])
			c = c.lightened(k) if k > 0.0 else c.darkened(-k)
			if planks > 1 and (in_p < 3.0 or in_p > ph - 2.0):   # the groove, with a soft lit edge under it
				c = groove if in_p < 2.0 or in_p > ph - 2.0 else c.lerp(groove, 0.5)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
