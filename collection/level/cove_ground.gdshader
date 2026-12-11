// Lighthouse Cove's ground (cove.gd _ground_look), one mesh for all of it: the meadow on the tops and terraces, sand on
// the beach, cobbles on the quay and the lanes, the sea floor under the water, and the rock of the cliffs, which comes
// in by the slope at each point (so where grass meets cliff the edge is drawn, not the grid's triangles).
// Each point carries how much of each flat kind it is (CUSTOM0: grass, sand, stone, sea floor), blended over a metre
// or two and then sharpened with a wobble, the cartoon way (as valley_ground.gdshader does with its paths).
// - grass: a wild meadow, not a lawn: big soft patches of lighter and darker green, clumps, a fine speckle of blades
// - sand: warm, wind ripples, darker and glossy where the tide has just left it (a wet band that follows the water
//   down the beach) and a pale line of dry sand and shells at its top
// - stone: tight-packed rounded setts, each its own shade, with dark gritty joints
// - the sea floor: sand, darker and greener the deeper it lies
// - rock: the Valley's cartoon rock drawing (its cracks and specks) laid on from three sides, warped and blended at two
//   sizes so it doesn't repeat, in a warm sandstone laid down in beds of different shades with dark seams between,
//   lighter on its upward faces, streaked, lichen on the upper rock, dark and wet up to the high-tide line
// Matte; the joints, ripples and cracks cut in a little (screen-space bump), fading out far away.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 grass_col : source_color = vec4(0.42, 0.6, 0.27, 1.0);
uniform vec4 grass_dry : source_color = vec4(0.62, 0.66, 0.34, 1.0);
uniform vec4 sand_col : source_color = vec4(0.93, 0.83, 0.62, 1.0);
uniform vec4 wet_col : source_color = vec4(0.66, 0.55, 0.4, 1.0);
uniform vec4 stone_col : source_color = vec4(0.68, 0.65, 0.6, 1.0);
uniform vec4 floor_col : source_color = vec4(0.62, 0.58, 0.43, 1.0);
uniform vec4 rock_col : source_color = vec4(0.77, 0.64, 0.49, 1.0);
uniform float rock_tile = 9.0;            // metres per copy of the rock drawing
uniform float high_y = 1.4;               // the high-tide line: the rock's dark wet foot reaches up to here
uniform float tide_y = 0.0;               // the water now (cove.gd)
uniform float wet_to = 0.0;               // the highest the water's been lately: the sand's wet up to here
uniform float edge = 0.18;                // how sharp the edges between kinds are
uniform float wobble = 0.35;
uniform bool use_fixed = false;           // (pieces made without the weights: the rock over the caves) one kind for all
uniform vec4 fixed_kind = vec4(1.0, 0.0, 0.0, 0.0);
uniform bool rock_on = true;              // false: no rock by slope (a piece that's all one kind)

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 kind;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	kind = use_fixed ? fixed_kind : CUSTOM0;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.03 + 7.1) * 0.3 + vnoise(p * 4.1 + 13.7) * 0.15;
}

// tight-packed setts: how far to the joint with the next stone (the gap between the nearest two middles on a jittered
// grid), which stone it is, and how far from its middle (its rounded top)
vec3 cobble(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 31.7)) * 0.5 + 0.25;
			float d = length(g + o - f);
			if (d < best) {
				second = best;
				best = d;
				id = hash(i + g + 5.3);
			} else if (d < second) {
				second = d;
			}
		}
	}
	return vec3(second - best, id, best);
}

// the rock drawing from three sides
vec3 tri_rock(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = p / scale;
	return texture(rock_tex, q.zy).rgb * w.x + texture(rock_tex, q.xz).rgb * w.y + texture(rock_tex, q.xy).rgb * w.z;
}

void fragment() {
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 70.0, dist);
	float n = fbm(wpos.xz * 0.35);
	vec4 k = max(kind, vec4(0.0));
	// sharpen: the strongest kind wins over a short, wavy edge
	k += (vec4(n, 1.0 - n, n * 0.7, 0.5) - 0.5) * wobble * 0.3;
	float top = max(max(k.x, k.y), max(k.z, k.w));
	k = smoothstep(top - edge, top, k);
	k /= max(k.x + k.y + k.z + k.w, 0.001);

	// grass: patches of lush and drier green, darker clumps, a speckle of blades close up
	float lushness = smoothstep(0.3, 0.75, fbm(wpos.xz * 0.045 + 3.0));
	vec3 g = mix(grass_col.rgb, grass_dry.rgb, lushness * 0.55);
	float clump = fbm(wpos.xz * 0.9 + 11.0);
	g *= 0.86 + 0.22 * clump;
	g *= 1.0 + (vnoise(wpos.xz * 14.0) - 0.5) * 0.22 * near;
	// sand: wind ripples (long, wavy, across the beach), speckles, wet below the tide's reach
	float rip = sin(wpos.z * 5.2 + fbm(wpos.xz * 0.5) * 6.0 + wpos.x * 0.4);
	vec3 s = sand_col.rgb * (0.95 + 0.05 * rip * near) * (0.93 + 0.12 * vnoise(wpos.xz * 9.0));
	float wet = 1.0 - smoothstep(wet_to - 0.05, wet_to + 0.25 + n * 0.15, wpos.y);
	float under = 1.0 - smoothstep(tide_y - 0.02, tide_y + 0.04, wpos.y);
	s = mix(s, wet_col.rgb * (0.95 + 0.05 * rip), wet * 0.85);
	// (a pale line of washed-up shells and dry sand at the top of the wet)
	s *= 1.0 + 0.12 * smoothstep(0.06, 0.0, abs(wpos.y - wet_to - 0.3 - n * 0.15));
	// stone: cobbles
	vec3 cb = cobble(wpos.xz * 3.2);
	float joint = 1.0 - smoothstep(0.05, 0.16, cb.x);
	// (each stone its own shade, some warmer, some cooler; the joints dark with grit; tops rubbed a little lighter)
	vec3 tone = mix(vec3(1.05, 0.98, 0.9), vec3(0.92, 0.95, 1.0), hash(vec2(cb.y * 91.0, 3.0)));
	vec3 st = stone_col.rgb * tone * (0.8 + 0.32 * cb.y) * (1.0 + 0.1 * (0.5 - cb.z));
	st = mix(st, stone_col.rgb * vec3(0.42, 0.4, 0.36), joint * (0.35 + 0.5 * near));
	st *= 0.92 + 0.12 * n;
	// the sea floor: sand, darker and greener with depth
	float depth = clamp(tide_y - wpos.y, 0.0, 6.0);
	vec3 fl = mix(floor_col.rgb, floor_col.rgb * vec3(0.55, 0.72, 0.7), smoothstep(0.0, 4.0, depth)) * (0.92 + 0.1 * rip);
	vec3 col = g * k.x + s * k.y + st * k.z + fl * k.w;
	float rough = 0.95;
	float h = (1.0 - joint) * k.z + rip * 0.15 * k.y;

	// rock, by the slope here (a wavy edge where it meets the flat kinds)
	vec3 wn = normalize(wnrm);
	float steep = rock_on ? 1.0 - smoothstep(0.64, 0.8, wn.y + (n - 0.5) * 0.14) : 0.0;
	if (steep > 0.001) {
		// (the fourth review, 11 Dec: the rock drawing repeated, one pattern of cracks every 9 m) the drawing is warped
		// and blended between two copies at different sizes, so no two stretches line up
		vec3 wp = wpos + vec3(fbm(wpos.yz * 0.07) - 0.5, 0.0, fbm(wpos.xy * 0.07 + 5.0) - 0.5) * 4.0;
		float pick = smoothstep(0.38, 0.62, fbm(wpos.xz * 0.025 + wpos.y * 0.015 + 9.0));
		vec3 dr = mix(tri_rock(wp, wn, rock_tile), tri_rock(wp + 31.0, wn, rock_tile * 1.43), pick);
		vec3 dr2 = tri_rock(wpos + 17.0, wn, rock_tile * 3.7);
		float lum = dot(dr, vec3(0.333));
		vec3 r = rock_col.rgb * mix(vec3(1.0), dr * 1.35, 0.72) * mix(0.9, 1.1, dot(dr2, vec3(0.333)));
		// its beds: layers of sandstone 1.2-2.4 m thick, dipping and bending gently along the coast, each its own shade
		// (ochre, pale cream, rust, a grey one), with a dark seam where one bed sits on the next
		float bed_y = wpos.y + (fbm(vec2(wpos.x + wpos.z * 0.6, 3.0) * 0.035) - 0.5) * 5.0 + (wpos.x - wpos.z) * 0.03;
		float bed_h = 1.8;
		float bid = floor(bed_y / bed_h);
		float bf = fract(bed_y / bed_h);
		float hb = hash(vec2(bid, 7.0));
		vec3 bed = hb < 0.3 ? vec3(1.07, 0.96, 0.84) : (hb < 0.55 ? vec3(1.13, 1.08, 0.98) : (hb < 0.82 ? vec3(1.02, 0.83, 0.68) : vec3(0.92, 0.91, 0.88)));
		float hb2 = hash(vec2(bid + 1.0, 7.0));
		vec3 bed2 = hb2 < 0.3 ? vec3(1.07, 0.96, 0.84) : (hb2 < 0.55 ? vec3(1.13, 1.08, 0.98) : (hb2 < 0.82 ? vec3(1.02, 0.83, 0.68) : vec3(0.92, 0.91, 0.88)));
		r *= mix(bed, bed2, smoothstep(0.82, 1.0, bf));
		float seam = (1.0 - smoothstep(0.0, 0.07, bf)) * (0.6 + 0.4 * vnoise(wpos.xz * 1.7));
		r *= 1.0 - 0.28 * seam;
		// weathering: dark streaks running down the face from its top, and lichen, yellow and orange, on the upper rock
		float streak = smoothstep(0.55, 0.8, vnoise(vec2((wpos.x + wpos.z) * 1.1, wpos.y * 0.05)));
		r *= 1.0 - 0.16 * streak * smoothstep(3.0, 9.0, wpos.y);
		float lichen = smoothstep(0.6, 0.72, fbm(wpos.xz * 0.45 + vec2(wpos.y * 0.3))) * smoothstep(7.5, 12.0, wpos.y);
		r = mix(r, mix(vec3(0.86, 0.72, 0.26), vec3(0.9, 0.55, 0.22), vnoise(wpos.xz * 2.0)), lichen * 0.45);
		r *= 0.92 + 0.16 * fbm(vec2(wpos.x + wpos.z, wpos.y * 2.5) * 0.08);      // soft bands
		r *= 1.0 + 0.1 * max(wn.y, 0.0);                                         // lighter where it faces up
		lum = mix(lum, lum - 0.3, seam);
		float foot = smoothstep(high_y - 0.4, high_y + 1.4 + n * 0.6, wpos.y);
		r *= mix(vec3(0.5, 0.52, 0.5), vec3(1.0), foot);                        // dark and wet below high water
		col = mix(col, r, steep);
		rough = mix(rough, mix(0.55, 0.9, foot), steep);
		h = mix(h, lum * 2.0, steep);
	}
	// (the second review, 10 Dec) everything under the water darkens to a blue-green with depth, rock too
	col *= mix(vec3(1.0), vec3(0.42, 0.6, 0.64), smoothstep(0.2, 5.0, depth));
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.35, (wet * k.y + under * (k.y + k.w)) * 0.8 * (1.0 - steep));
	SPECULAR = mix(0.3, 0.55, wet * k.y * (1.0 - steep));
	// the joints, ripples and cracks cut in a little (screen-space bump), fading out far away
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.03 * near * smoothstep(2.0, 6.0, dist));   // (the third review, 11 Dec: close up the screen-space bump broke into blocks and streaks)
}
