extends SceneTree
## Splat Snipers' paint pictures (Pete, 11 Dec): makes collection/paint/tex/*.png, white with alpha, tinted in the game.
## Run once from the repo root (they're committed; run again only to change them):
##   godot --headless --path collection -s ../tools/paint_tex/make_paint.gd
## splat_0..3: a blob with a wobbly edge, rays thrown out from it ending in drops, and drops round it (a paintball's
## splat). drip: a run of paint, thick at the top and ending in a bead. print: a shoe's sole, heel at the bottom.
## glint: a scope's glint, a soft core with four long rays and four short ones.

const OUT := "res://paint/tex/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for k in 4:
		_save(_splat(1000 + k * 77, 128), "splat_%d" % k)
	_save(_drip(), "drip")
	_save(_print(), "print")
	_save(_glint(), "glint")
	print("paint pictures made in ", OUT)
	quit()

func _save(img: Image, name: String) -> void:
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))

## the signed size of the shape at v (-1..1 across), > 0 inside, in half-widths
static func _splat_field(v: Vector2, harm: Array, rays: Array, drops: Array) -> float:
	var d := v.length()
	var a := atan2(v.y, v.x)
	var r := 0.48   # (0.34 left the blob a third of the decal: a dab once on a body, played 11 Dec)
	for h: Array in harm:
		r += float(h[1]) * sin(float(h[0]) * a + float(h[2]))
	var val := r - d
	for ray: Array in rays:
		# a tapering streak from inside the blob out to a bead: the distance to the segment, its width shrinking
		var dir := Vector2(cos(float(ray[0])), sin(float(ray[0])))
		var a0 := dir * 0.32
		var a1 := dir * (0.48 + float(ray[1]))
		var seg := a1 - a0
		var t := clampf((v - a0).dot(seg) / seg.length_squared(), 0.0, 1.0)
		var w := float(ray[2]) * lerpf(1.0, 0.3, t)
		val = maxf(val, w - (v - (a0 + seg * t)).length())
		val = maxf(val, float(ray[2]) * 0.85 - (v - a1).length())
	for dr: Array in drops:
		val = maxf(val, float(dr[1]) - (v - (dr[0] as Vector2)).length())
	return val

static func _splat(seed_n: int, n: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var harm := []
	for k in 4:
		harm.append([rng.randi_range(3, 9), rng.randf_range(0.015, 0.045), rng.randf() * TAU])
	var rays := []
	for k in rng.randi_range(6, 10):
		rays.append([rng.randf() * TAU, rng.randf_range(0.1, 0.38), rng.randf_range(0.04, 0.08)])
	var drops := []
	for k in rng.randi_range(6, 11):
		var a := rng.randf() * TAU
		drops.append([Vector2(cos(a), sin(a)) * rng.randf_range(0.64, 0.92), rng.randf_range(0.02, 0.05)])
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := n * 0.5
	for y in n:
		for x in n:
			var v := Vector2((x + 0.5 - half) / half, (y + 0.5 - half) / half)
			var val := _splat_field(v, harm, rays, drops)
			var a := clampf(val * half / 1.3 + 0.5, 0.0, 1.0)   # a soft edge 1.3 px wide
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return img

static func _drip() -> Image:
	var w := 24
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var t := (y + 0.5) / h                       # 0 at the top
			var cx := (x + 0.5) - w * 0.5
			var width := lerpf(0.36, 0.16, t) * w * 0.5   # thick at the top, thinning
			var val := width - absf(cx)
			var bead := Vector2(cx, (y + 0.5) - h * 0.88)
			val = maxf(val, w * 0.27 - bead.length())
			if y > h * 0.9:
				val = minf(val, w * 0.27 - bead.length())
			img.set_pixel(x, y, Color(1, 1, 1, clampf(val / 1.2 + 0.5, 0.0, 1.0)))
	return img

static func _print() -> Image:
	var w := 48
	var h := 112
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var p := Vector2((x + 0.5) / w - 0.5, (y + 0.5) / h)   # toe at the top (y 0), heel at the bottom
			# the ball of the foot: an ellipse, and the heel: a smaller one, joined by a narrow waist
			var ball := Vector2(p.x / 0.42, (p.y - 0.3) / 0.27).length()
			var heel := Vector2(p.x / 0.34, (p.y - 0.8) / 0.17).length()
			var waist := Vector2(p.x / 0.26, (p.y - 0.56) / 0.2).length()
			var inside := minf(minf(ball, heel), waist)
			var a := clampf((1.0 - inside) * 14.0, 0.0, 1.0)
			# tread: a few bars across, the paint thinner between them
			var tread := 0.9 + 0.1 * clampf(sin(p.y * 48.0) * 3.0, -1.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * tread))
	return img

static func _glint() -> Image:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5) * 2.0
			var d := v.length()
			var core := pow(clampf(1.0 - d / 0.35, 0.0, 1.0), 2.0)
			var long := pow(clampf(1.0 - absf(v.y) / 0.035, 0.0, 1.0), 2.0) * clampf(1.0 - absf(v.x), 0.0, 1.0)
			long = maxf(long, pow(clampf(1.0 - absf(v.x) / 0.035, 0.0, 1.0), 2.0) * clampf(1.0 - absf(v.y), 0.0, 1.0))
			var dg := Vector2(v.x + v.y, v.x - v.y) * 0.7071
			var short := pow(clampf(1.0 - absf(dg.y) / 0.03, 0.0, 1.0), 2.0) * clampf(1.0 - absf(dg.x) / 0.5, 0.0, 1.0)
			short = maxf(short, pow(clampf(1.0 - absf(dg.x) / 0.03, 0.0, 1.0), 2.0) * clampf(1.0 - absf(dg.y) / 0.5, 0.0, 1.0))
			var a := clampf(core + long * 0.9 + short * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return img
