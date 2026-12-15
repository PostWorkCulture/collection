extends RefCounted
## The minimap's pictures drawn smooth (Pete, 15 Dec: "Yes, smooth the minimap"). They were made a metre to a pixel and
## stretched, so the shore came out in steps a metre or two wide and every footprint's edge snapped to a whole metre
## (on the Mansion, to a quarter). Now the shore is drawn where the ground's heights cross the water's, and a footprint
## covers the pixels at its edges only as far as it reaches into them; both a pixel soft, so they stay smooth as the
## map turns under you (ui/minimap.gd). Used by the Valley's and the Cove's builders (minimap_image) and the Mansion's
## floor plans.

const WATER := Color(0.3, 0.45, 0.55, 1)
const NEXT: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]   # each neighbour pair once

## a map built by its own builder: land and water, px pixels a metre, over w_m x d_m metres from (x0, z0).
## height(x, z) is sampled at every whole metre; the ground goes from low at the sea to high at top metres up.
static func ground(x0: float, z0: float, w_m: int, d_m: int, px: int, height: Callable, sea: float, low: Color, high: Color, top: float) -> Image:
	var gw := w_m + 1
	var hts := PackedFloat32Array()
	hts.resize(gw * (d_m + 1))
	for j in d_m + 1:
		for i in gw:
			hts[j * gw + i] = float(height.call(x0 + float(i), z0 + float(j)))
	# each metre's square coloured from its middle and stretched smooth: right everywhere but by the shore
	var img := Image.create(w_m, d_m, false, Image.FORMAT_RGBA8)
	var wet := PackedByteArray()
	wet.resize(w_m * d_m)
	for j in d_m:
		for i in w_m:
			var k := j * gw + i
			var h := (hts[k] + hts[k + 1] + hts[k + gw] + hts[k + gw + 1]) * 0.25
			wet[j * w_m + i] = 1 if h < sea else 0
			img.set_pixel(i, j, WATER if h < sea else low.lerp(high, clampf(h / top, 0.0, 1.0)))
	img.resize(w_m * px, d_m * px, Image.INTERPOLATE_BILINEAR)
	# by the shore (a square the water line crosses, or one touching a square of the other kind, the stretch blends
	# them): drawn again pixel by pixel from the heights, the line where they cross the sea's
	var shore := PackedByteArray()
	shore.resize(w_m * d_m)
	for j in d_m:
		for i in w_m:
			var c := j * w_m + i
			var k := j * gw + i
			var lo := minf(minf(hts[k], hts[k + 1]), minf(hts[k + gw], hts[k + gw + 1]))
			var hi := maxf(maxf(hts[k], hts[k + 1]), maxf(hts[k + gw], hts[k + gw + 1]))
			if lo < sea and hi >= sea:
				shore[c] = 1
			for n in NEXT:
				var a: int = i + n.x
				var b: int = j + n.y
				if a >= 0 and a < w_m and b < d_m and wet[b * w_m + a] != wet[c]:
					shore[c] = 1
					shore[b * w_m + a] = 1
	for j in d_m:
		for i in w_m:
			if shore[j * w_m + i] == 1:
				_shore_square(img, hts, gw, i, j, px, sea, low, high, top)
	return img

static func _shore_square(img: Image, hts: PackedFloat32Array, gw: int, i: int, j: int, px: int, sea: float, low: Color, high: Color, top: float) -> void:
	var k := j * gw + i
	var h00 := hts[k]
	var h10 := hts[k + 1]
	var h01 := hts[k + gw]
	var h11 := hts[k + gw + 1]
	var inv := 1.0 / float(px)
	for b in px:
		var tz := (float(b) + 0.5) * inv
		var hl := lerpf(h00, h01, tz)
		var hr := lerpf(h10, h11, tz)
		for a in px:
			var tx := (float(a) + 0.5) * inv
			var h := lerpf(hl, hr, tx)
			# how far the water line is, in pixels: the height left to go over how much it changes a pixel
			var gx := (hr - hl) * inv
			var gz := lerpf(h01 - h00, h11 - h10, tx) * inv
			var g := maxf(sqrt(gx * gx + gz * gz), 0.0001)
			var w := clampf(0.5 + (sea - h) / g, 0.0, 1.0)
			var c := low.lerp(high, clampf(maxf(h, sea) / top, 0.0, 1.0))
			img.set_pixel(i * px + a, j * px + b, c.lerp(WATER, w))

## a map's solid pieces as one outline (its builder's minimap_blocks(): footprints, Rect2 in metres, x by z): how much
## of each metre's square they cover, a pixel a metre. The minimap's shader draws them where that is over a half,
## read smooth between the squares, so a rock built from a stack of boxes comes out as one rounded shape and a
## building's corners round off a little.
static func blocks(x0: float, z0: float, w_m: int, d_m: int, rects: Array) -> Image:
	var img := Image.create(w_m, d_m, false, Image.FORMAT_L8)
	for r: Rect2 in rects:
		rect(img, 1, r.position.x - x0, r.position.y - z0, r.end.x - x0, r.end.y - z0, Color.WHITE)
	return img

## a footprint, x0..x1 by z0..z1 in metres from the picture's corner, laid over what's there: the pixels it covers in
## one go, those at its edges as much as it covers them. One narrower than a pixel still shows a pixel wide.
static func rect(img: Image, px: int, x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
	var a := Vector2(minf(x0, x1), minf(z0, z1)) * float(px)
	var b := Vector2(maxf(x0, x1), maxf(z0, z1)) * float(px)
	if b.x - a.x < 1.0:   # (the whole pixel it's in, so a thin wall still shows in the outline's threshold)
		a.x = floorf((a.x + b.x) * 0.5)
		b.x = a.x + 1.0
	if b.y - a.y < 1.0:
		a.y = floorf((a.y + b.y) * 0.5)
		b.y = a.y + 1.0
	var w := img.get_width()
	var h := img.get_height()
	var i0 := clampi(floori(a.x), 0, w)
	var i1 := clampi(ceili(b.x), 0, w)
	var j0 := clampi(floori(a.y), 0, h)
	var j1 := clampi(ceili(b.y), 0, h)
	if i0 >= i1 or j0 >= j1:
		return
	var fi0 := clampi(ceili(a.x), 0, w)
	var fi1 := clampi(floori(b.x), 0, w)
	var fj0 := clampi(ceili(a.y), 0, h)
	var fj1 := clampi(floori(b.y), 0, h)
	if fi1 > fi0 and fj1 > fj0:
		img.fill_rect(Rect2i(fi0, fj0, fi1 - fi0, fj1 - fj0), c)
	for j in range(j0, j1):
		var cz := minf(b.y, float(j) + 1.0) - maxf(a.y, float(j))
		var inner := j >= fj0 and j < fj1
		var i := i0
		while i < i1:
			if inner and i >= fi0 and i < fi1:
				i = fi1
				continue
			var cx := minf(b.x, float(i) + 1.0) - maxf(a.x, float(i))
			img.set_pixel(i, j, _over(img.get_pixel(i, j), c, clampf(cx * cz, 0.0, 1.0)))
			i += 1

## c laid over old as far as cov of the pixel
static func _over(old: Color, c: Color, cov: float) -> Color:
	if c.a >= 1.0 and old.a >= 1.0:
		return old.lerp(c, cov)
	var sa := c.a * cov
	var oa := sa + old.a * (1.0 - sa)
	if oa <= 0.0:
		return Color(c.r, c.g, c.b, 0.0)
	var k := old.a * (1.0 - sa)
	return Color((c.r * sa + old.r * k) / oa, (c.g * sa + old.g * k) / oa, (c.b * sa + old.b * k) / oa, oa)
