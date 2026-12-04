// The Valley's flowing water (Pete, 4 Dec: "free flowing like we have on Lifes a Beach"; that water is a bright band
// with rolling lines travelling along it, drifting foam and bubbles). One surface over the river, the lakes and the
// plunge pool, driven by a map made from the ground (valley_water.gd): which way and how fast the water runs at each
// spot, how deep it is, and how far it has come from the waterfall.
// - rolling waves: bright crest lines across the stream that travel down it, and lift the surface a little
// - the surface drawing is carried along by the flow (two copies half a turn apart, cross-faded, so it never stretches)
// - white flecks where it runs fast, foam lapping in and out along the banks
// - white round whatever stands in it (rocks, posts, the Fort, your legs), from the picture's depth
// - bright and clear in the shallows (you see the bed), deeper blue in the middle
// - under the waterfall: boiling white where it lands, foam streaming away, bubbles coming up further out
// The time is valley_water.gd's own clock (now), and the crests' bends are plain sines, so valley_spray.gd can tell
// when a crest reaches a spot on the bank and throw spray up there.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D flow_map : filter_linear, repeat_disable;   // rg: flow (m/s, x and z), b: depth (m), a: way from the waterfall (m)
uniform vec4 map_rect;                 // world x0, z0 of the first texel's middle; 1 / (cell size * cells) each way
uniform vec2 map_texel;                // half a texel
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow : source_color = vec3(0.36, 0.86, 0.9);
uniform vec3 mid : source_color = vec3(0.06, 0.5, 0.8);
uniform vec3 deep : source_color = vec3(0.04, 0.3, 0.56);
uniform vec3 foam : source_color = vec3(0.96, 0.99, 1.0);
uniform float wave_len = 3.6;          // metres between rolling crests
uniform float wave_speed = 1.5;        // how fast they travel, m/s
uniform float wave_height = 0.022;     // metres the surface lifts on a crest
uniform float period = 3.2;            // seconds one copy of the drawing is carried before it's swapped
uniform float chop = 0.55;
uniform float now = 0.0;               // valley_water.gd's clock, seconds
uniform vec4 fall = vec4(0.0, 0.0, 0.0, 0.0);   // the waterfall's foot: x middle, z, half its width, how far its foam reaches (0: none)

varying vec3 wpos;
varying float lift;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(dot(hash2(i), f), dot(hash2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
			mix(dot(hash2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(hash2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y);
}

vec4 flow_at(vec2 xz) {
	return texture(flow_map, (xz - map_rect.xy) * map_rect.zw + map_texel);
}

// where a spot is on the rolling wave (its sine is 1 on a crest); they run down the stream, bent a little so they
// aren't ruled lines
float roll(float way, vec2 xz, float t) {
	float bend = sin(xz.x * 0.21 + xz.y * 0.13) * 1.3 + sin(xz.y * 0.17 - xz.x * 0.11 + 2.0) * 1.5 + sin((xz.x + xz.y) * 0.045 + 4.0) * 2.2;   // (valley_water.gd bend() is the same)
	return (way + bend - t * wave_speed) * 6.2832 / wave_len;
}

// metres from the foot of the waterfall (0 under it)
float fall_dist(vec2 xz) {
	return length(vec2(max(abs(xz.x - fall.x) - fall.z, 0.0), max(xz.y - fall.y, 0.0)));
}

// round bubbles: a grid of cells, one bubble in some of them, each swelling and going in its own time.
// x: the bubble's rim, y: its inside
vec2 bubbles(vec2 p, float t, float many) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			vec2 h = hash2(i + c) * 0.5 + 0.5;
			vec2 h2 = hash2(i + c + 37.0) * 0.5 + 0.5;
			float life = fract(t * (0.35 + h2.x * 0.4) + h.y * 7.0);   // 0: comes up, 1: gone
			float r = (0.14 + h2.y * 0.2) * smoothstep(0.0, 0.25, life);
			float d = length(c + 0.2 + h * 0.6 - f);
			float on = step(h2.x * 0.999, many) * (1.0 - smoothstep(0.8, 1.0, life));
			float rim = smoothstep(r, r - 0.03, d) * smoothstep(r - 0.085, r - 0.04, d);
			float inside = smoothstep(r - 0.03, r - 0.08, d);
			best = max(best, vec2(rim, inside) * on);
		}
	}
	return best;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 f = textureLod(flow_map, (wpos.xz - map_rect.xy) * map_rect.zw + map_texel, 0.0);
	float run = clamp(length(f.rg) * 1.4, 0.25, 1.0);
	// (nothing lifts at the very edge, so the bank line stays put)
	lift = sin(roll(f.a, wpos.xz, now)) * run * smoothstep(0.03, 0.3, f.b);
	VERTEX.y += lift * wave_height + sin(now * 0.9 + wpos.x * 0.35 + wpos.z * 0.27) * 0.006;
	// the water heaves where the fall lands
	float fd = fall_dist(wpos.xz);
	VERTEX.y += (sin(now * 5.1 + wpos.x * 2.3) + sin(now * 6.7 + wpos.z * 3.1 + wpos.x * 1.1)) * 0.022 * (1.0 - smoothstep(0.0, 4.5, fd)) * step(0.001, fall.w) * smoothstep(0.03, 0.3, f.b);
}

// the surface drawing at p: small ripples that slide over each other
float ripples(vec2 p, float t) {
	return gnoise(p * 0.75 + vec2(t * 0.07, -t * 0.05)) * 0.6 + gnoise(p * 1.9 - vec2(t * 0.11, t * 0.08) + 3.7) * 0.4;
}

void fragment() {
	vec4 f = flow_at(wpos.xz);
	vec2 flow = f.rg;
	float depth = f.b;
	float spd = length(flow);
	float t = now;

	// carried along by the flow: two copies, each drawn where the water it shows has got to, swapped in turn
	float ph0 = fract(t / period);
	float ph1 = fract(t / period + 0.5);
	float w1 = abs(ph0 * 2.0 - 1.0);
	vec2 p0 = wpos.xz - flow * (ph0 - 0.5) * period;
	vec2 p1 = wpos.xz - flow * (ph1 - 0.5) * period + vec2(17.3, 9.1);
	float e = 0.12;
	float h = mix(ripples(p0, t), ripples(p1, t), w1);
	float hx = mix(ripples(p0 + vec2(e, 0.0), t), ripples(p1 + vec2(e, 0.0), t), w1);
	float hz = mix(ripples(p0 + vec2(0.0, e), t), ripples(p1 + vec2(0.0, e), t), w1);
	vec2 g = vec2(hx - h, hz - h) / e;

	// the rolling crests (and their slope, for the light)
	float run = clamp(spd * 1.4, 0.25, 1.0);
	// (white on the crest: a sharp front and foam trailing off behind it, in stretches that come and go as it travels;
	// strong on the river, faint out on the lake)
	float ph = roll(f.a, wpos.xz + g * 0.4, t);
	float behind = fract(ph / 6.2832 - 0.25);
	float stretch = smoothstep(-0.12, 0.3, gnoise(wpos.xz * 0.3 + vec2(t * 0.11, -t * 0.07)) + gnoise(wpos.xz * 0.9 - flow * t * 0.4) * 0.35);
	float crest = smoothstep(0.74, 0.99, behind) * (1.0 - smoothstep(0.992, 1.0, behind)) * stretch
			* mix(0.22, 1.0, smoothstep(0.3, 1.0, spd)) * smoothstep(0.04, 0.3, depth);
	vec2 dir = spd > 0.001 ? flow / spd : vec2(0.0);
	g += dir * cos(ph) * 0.35 * run;

	vec3 nw = normalize(vec3(-g.x * chop, 1.0, -g.y * chop));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// thin light lines drawn on the surface (the ripples' contour lines), brighter where it runs
	float c = abs(fract(h * 2.6 + 0.5) - 0.5) * 2.0;
	float lines = (1.0 - smoothstep(0.0, 0.085, c)) * (0.35 + 0.5 * run) * smoothstep(0.05, 0.35, depth);

	// white flecks carried down the fast water
	float fl0 = gnoise(p0 * 2.3 + 11.0);
	float fl1 = gnoise(p1 * 2.3 + 11.0);
	float flecks = smoothstep(mix(0.62, 0.3, clamp(spd, 0.0, 1.0)), 0.75, mix(fl0, fl1, w1) + h * 0.25) * smoothstep(0.35, 1.0, spd);

	// the banks: a thin white edge, and foam that laps in and out
	float edge = 1.0 - smoothstep(0.015, 0.07, depth + h * 0.02);
	float lap = smoothstep(0.55, 0.95, sin(depth * 34.0 - t * 1.7 + h * 5.0)) * (1.0 - smoothstep(0.06, 0.34, depth)) * 0.75;
	// whatever stands in the water: how far behind the surface the picture is here
	vec4 sv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - sv.z / sv.w;
	float touch = (1.0 - smoothstep(0.03, 0.2 + h * 0.08, gap)) * smoothstep(0.02, 0.12, depth);
	// the waterfall's foot: boiling white under it, torn foam streaming off, and bubbles coming up beyond that
	float boil = 0.0;
	vec2 bub = vec2(0.0);
	if (fall.w > 0.0) {
		float fd = fall_dist(wpos.xz);
		float near = 1.0 - smoothstep(0.0, fall.w, fd);
		if (near > 0.0) {
			float churn = gnoise(wpos.xz * 1.5 + vec2(t * 0.9, -t * 2.3)) * 0.6 + gnoise(wpos.xz * 3.4 - vec2(t * 1.7, t * 2.9)) * 0.4;
			float torn = mix(gnoise(p0 * 1.1 + 4.0), gnoise(p1 * 1.1 + 4.0), w1) + churn * 0.5;
			boil = (1.0 - smoothstep(1.2, 3.4, fd + churn * 1.5)) * (0.86 + churn * 0.25);
			boil = max(boil, smoothstep(0.52 - near * 0.62, 0.72 - near * 0.5, torn + 0.3) * near * 0.92);
			float out_there = smoothstep(0.6, 2.6, fd) * near;
			bub = mix(bubbles(p0 * 3.4, t, out_there * 0.7), bubbles(p1 * 3.4, t, out_there * 0.7), w1) * smoothstep(0.05, 0.3, depth);
			boil *= smoothstep(0.0, 0.1, depth);
		}
	}
	float white = clamp(max(max(max(edge, lap), boil), max(max(flecks, touch), crest)), 0.0, 1.0);
	white = max(white, bub.x * 0.9);

	vec3 col = mix(shallow, mid, smoothstep(0.0, 0.38, depth));
	col = mix(col, deep, smoothstep(0.35, 1.5, depth));
	col += lines * vec3(0.55, 0.75, 0.8) * 0.5;
	col = mix(col, shallow * 1.08, bub.y * 0.55 * (1.0 - white));   // (a bubble's inside: paler water)
	col = mix(col, foam, white);
	col = mix(col, foam * vec3(0.86, 0.93, 0.98), boil * 0.35 * (0.5 + 0.5 * gnoise(wpos.xz * 5.0 + vec2(0.0, -t * 3.0))));   // (shade in the boil, so it isn't a flat white)

	ALBEDO = col;
	ROUGHNESS = mix(0.14, 0.6, white);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	// clear in the shallows (the bed shows), fuller in the deep; nothing at all past the bank
	float body = mix(0.58, 0.93, smoothstep(0.0, 0.7, depth));
	ALPHA = smoothstep(-0.02, 0.012, depth) * max(body, white * 0.95);
}
