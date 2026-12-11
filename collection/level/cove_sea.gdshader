// Lighthouse Cove's sea (cove.gd _water), one surface over the whole bay that the tide lifts and lowers.
// Its depth at each spot comes from a map of the ground under it (ground_map, cove.gd), so the colours and the foam
// follow the shore as the tide moves:
// - bright and clear in the shallows over the sand, turquoise, then a deep blue out in the bay and past the harbour
// - lines of surf rolling in to the beach, breaking white as they reach the shallows and washing up the sand
// - white water churning in the sea caves' mouths when the tide reaches them
// - a thin white edge where the water meets the sand or the rocks, and foam round whatever stands in it (the pier's
//   posts, the harbour wall, the wreck, your legs) from the picture's depth
// - a moving rippled surface (two drifting layers of noise bent into the normal) with the low gold sun on it
// The same look as the Valley's water (valley_water.gdshader): bright, cartoony, clear.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// (shadows_disabled, the second review, 10 Dec: the quay's lamps' and steps' shadows lay on the clear water as dark
// sawtooth shapes)
// (no screen-space reflections on it: the water's alpha keeps it out of the SSR pass, and its reflection is the sky colour)

uniform sampler2D ground_map : filter_linear, repeat_disable;   // r: the ground's height (m) at each grid point
uniform vec4 map_rect;                 // world x0, z0 of the first texel's middle; 1 / (size in metres) each way
uniform vec2 map_texel;                // half a texel
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow : source_color = vec3(0.34, 0.8, 0.78);
uniform vec3 mid : source_color = vec3(0.09, 0.58, 0.68);
uniform vec3 deep : source_color = vec3(0.05, 0.38, 0.55);
uniform vec3 far_col : source_color = vec3(0.1, 0.45, 0.62);
uniform vec3 foam : source_color = vec3(0.97, 0.99, 1.0);
uniform vec3 sky_col : source_color = vec3(0.66, 0.8, 0.93);
uniform float now = 0.0;               // cove.gd's clock, seconds
uniform float water_y = 0.0;           // the water's height now
uniform vec2 surf_dir = vec2(0.0, -1.0);   // which way the swell rolls in (towards the beach, north)
uniform vec4 mouths = vec4(-4.0, -43.6, 16.0, -43.6);   // the two sea caves' mouths (x, z each)

varying vec3 wpos;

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

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = now;
	vec2 uvm = (wpos.xz - map_rect.xy) * map_rect.zw + map_texel;
	bool on_map = uvm.x > 0.0 && uvm.y > 0.0 && uvm.x < 1.0 && uvm.y < 1.0;
	float ground = on_map ? texture(ground_map, uvm).r : -8.0;
	float depth = water_y - ground;
	float dist = length(VERTEX);

	// the surface: two layers of ripples drifting different ways, bent into the normal (weaker far away)
	vec2 p = wpos.xz;
	float e = 0.15;
	float a0 = gnoise(p * 0.45 + vec2(t * 0.11, t * 0.07)) + 0.5 * gnoise(p * 1.3 - vec2(t * 0.16, -t * 0.12));
	float ax = gnoise((p + vec2(e, 0.0)) * 0.45 + vec2(t * 0.11, t * 0.07)) + 0.5 * gnoise((p + vec2(e, 0.0)) * 1.3 - vec2(t * 0.16, -t * 0.12));
	float az = gnoise((p + vec2(0.0, e)) * 0.45 + vec2(t * 0.11, t * 0.07)) + 0.5 * gnoise((p + vec2(0.0, e)) * 1.3 - vec2(t * 0.16, -t * 0.12));
	float strength = mix(0.13, 0.04, smoothstep(25.0, 160.0, dist));   // (the review, 10 Dec: gentler: big ripples read as oily blotches)
	vec3 wn = normalize(vec3(-(ax - a0) / e * strength, 1.0, -(az - a0) / e * strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// the surf: crests rolling in towards the shore, bunching up and breaking as the water shallows
	float swell = dot(p, -surf_dir);
	float bend = sin(p.x * 0.09) * 2.2 + sin(p.x * 0.031 + 1.7) * 4.0;
	float ph = (swell * 0.32 + bend * 0.32 + depth * 2.4) - t * 1.1;
	float crest = pow(max(0.0, sin(ph)), 14.0);
	float breaking = crest * (1.0 - smoothstep(0.15, 1.3, depth)) * smoothstep(0.0, 0.05, depth);
	// the wash: a sheet of white running up the last of the sand and sliding back
	float wash = smoothstep(0.5, 1.0, sin(t * 0.78 + bend * 0.2)) * (1.0 - smoothstep(0.0, 0.16, depth)) * 0.8;
	// the water's edge
	float edge = 1.0 - smoothstep(0.0, 0.06, depth + a0 * 0.02);
	// whatever stands in the water
	vec4 sv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - sv.z / sv.w;
	float touch = (1.0 - smoothstep(0.04, 0.3 + a0 * 0.1, gap)) * (1.0 - smoothstep(60.0, 120.0, dist));
	// foam breaking up into lace
	float lace = smoothstep(0.0, 0.35, gnoise(p * 1.9 + vec2(t * 0.2, 0.0)) + 0.25);
	// (the fourth review, 11 Dec) the sea surging in and out of the caves' mouths: white water churning there, in
	// pulses, whenever the tide is deep enough to reach them
	float churn = 0.0;
	for (int m = 0; m < 2; m++) {
		vec2 mo = m == 0 ? mouths.xy : mouths.zw;
		float dm = length(p - mo);
		churn = max(churn, exp(-dm * dm / 14.0) * (0.55 + 0.45 * sin(t * 1.6 - dm * 1.3 + float(m) * 2.0)));
	}
	churn *= smoothstep(0.12, 0.45, depth);
	float white = clamp(max(max(edge, breaking * lace), max(max(wash, churn) * lace, touch * 0.85)), 0.0, 1.0);

	vec3 col = mix(shallow, mid, smoothstep(0.05, 0.9, depth));
	col = mix(col, deep, smoothstep(0.8, 4.5, depth));
	// (the second review, 10 Dec: the shallows read as glass) the water between the eye and what's under it, along the
	// line of sight: shallow water seen at a slant fills in with the sea's colour, as real water does
	float thick = max(gap, 0.0);
	float fill = 1.0 - exp(-thick * 0.45);
	col = mix(col, mix(mid, deep, smoothstep(0.5, 3.0, thick)), fill * 0.55);
	col = mix(col, far_col, smoothstep(140.0, 600.0, dist));
	col *= 0.94 + 0.1 * a0;
	// (the review, 10 Dec: the sky's own colour at a glancing angle, not the screen's reflections: no oily blotches)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, sky_col, fres * 0.4 * (1.0 - white));
	col = mix(col, foam, white);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.24, 0.36, smoothstep(30.0, 200.0, dist)), 0.6, white);   // (calmer far off: no sea of glints)
	SPECULAR = 0.25;
	float body = max(mix(0.32, 0.95, smoothstep(0.0, 1.6, depth)), mix(0.3, 0.97, fill));   // (clear in the shallows looking down: the sand shows through)
	ALPHA = (on_map ? smoothstep(-0.03, 0.02, depth) : 1.0) * max(body, white * 0.95);
}
