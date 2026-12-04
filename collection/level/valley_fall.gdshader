// The Valley's waterfall (Pete, 4 Dec: "Improve the waterfall dramatically so it matches the new water"). Drawn on 1v1's
// three curved sheets in place of their streak pictures, one behind the other (valley_fall.gd sets `layer`):
// 0: the body of the fall. Glassy river-blue as it comes over the lip, tearing into white the further it drops.
// 1: white curtains of broken water in front of it, in clumps with a shaded underside.
// 2: loose strands and flecks at the very front.
// The drawing is carried down at the speed water really falls (slow off the lip, 18 m/s at the foot), so it stretches
// into streaks on the way; each layer a little faster than the one behind. Ragged at the sides, all white at the foot,
// where valley_fall.gd's crashing spray and mist take over.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float top_y = 16.9;            // the lip
uniform float bottom_y = -0.5;         // the water it lands in
uniform float mid_x = -39.0;
uniform float half_w = 5.5;            // half the sheet's width at the foot (it's narrower at the lip)
uniform float lip_w = 0.78;            // the lip's width as a share of the foot's
uniform float layer = 0.0;
uniform float rate = 1.0;              // this layer's speed
uniform vec3 water : source_color = vec3(0.07, 0.5, 0.8);
uniform vec3 pale : source_color = vec3(0.42, 0.84, 0.94);
uniform vec3 foam : source_color = vec3(0.96, 0.99, 1.0);
uniform vec3 shade : source_color = vec3(0.62, 0.82, 0.95);   // the white water's shaded side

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
	float drop = max(top_y - wpos.y, 0.0);                    // metres fallen
	float fallen = clamp(drop / (top_y - bottom_y), 0.0, 1.0);
	// seconds since it left the lip (it goes over at 2 m/s and gravity does the rest)
	float tau = (-2.0 + sqrt(4.0 + 19.6 * drop)) / 9.8;
	float born = TIME * rate - tau;                           // when this bit of water went over: what the drawing hangs on
	float across = wpos.x - mid_x;
	float wide = half_w * mix(lip_w, 1.0, smoothstep(0.0, 0.5, fallen));
	// ragged sides that waver as they fall
	float side = abs(across) + gnoise(vec2(born * 2.3, sign(across) * 7.0 + layer * 3.0)) * 0.5 * (0.3 + fallen);
	float inside = 1.0 - smoothstep(wide - 0.9 - layer * 0.35, wide - 0.05, side);
	float foot = smoothstep(0.93, 1.0, fallen);               // all white where it lands
	float lip = 1.0 - smoothstep(0.0, 0.06, fallen);

	vec3 col;
	float a;
	if (layer < 0.5) {
		// the body: streaks of white in blue water, more white the further it drops
		float s = gnoise(vec2(across * 2.4, born * 4.2)) * 0.55 + gnoise(vec2(across * 6.5 + 3.1, born * 8.0)) * 0.3 + gnoise(vec2(across * 15.0, born * 13.0 + 5.0)) * 0.15;
		float white = smoothstep(0.34 - fallen * 0.42, 0.52 - fallen * 0.32, s + 0.12);
		// thin bright lines in the glassy part, as on the river
		float lines = (1.0 - smoothstep(0.0, 0.1, abs(fract(s * 3.1 + 0.5) - 0.5) * 2.0)) * (1.0 - white) * 0.6;
		col = mix(water, pale, smoothstep(-0.4, 0.5, s) * 0.7 + lip * 0.5);
		col += lines * vec3(0.5, 0.7, 0.75);
		col = mix(col, mix(shade, foam, smoothstep(-0.1, 0.45, s)), white);
		// it breaks white as it tips over the lip
		float brk = (1.0 - smoothstep(0.012, 0.05, fallen + gnoise(vec2(across * 3.0, TIME * 1.3)) * 0.012)) * 0.85;
		col = mix(col, foam, max(brk, foot));
		a = 0.95 * inside;
	} else if (layer < 1.5) {
		// curtains: big clumps of broken white water, lit on top and shaded underneath
		float c = gnoise(vec2(across * 0.9 + 11.0, born * 2.6)) * 0.6 + gnoise(vec2(across * 2.7, born * 5.5 + 2.0)) * 0.4;
		float c_up = gnoise(vec2(across * 0.9 + 11.0, (born + 0.035) * 2.6)) * 0.6 + gnoise(vec2(across * 2.7, (born + 0.035) * 5.5 + 2.0)) * 0.4;
		float thick = smoothstep(0.1 - fallen * 0.28, 0.42 - fallen * 0.2, c + 0.05);
		float lit = smoothstep(-0.12, 0.12, c - c_up);        // thicker below than above: its underside
		col = mix(foam, shade, lit * 0.75);
		col = mix(col, foam, foot);
		a = thick * mix(0.5, 0.92, smoothstep(0.05, 0.6, fallen)) * inside * (1.0 - lip);
		a = max(a, foot * inside * 0.9);
	} else {
		// strands: thin bright threads and flecks, loose from the rest
		float n = gnoise(vec2(across * 8.5, born * 3.4 + 9.0)) * 0.65 + gnoise(vec2(across * 21.0 + 4.0, born * 9.0)) * 0.35;
		float strand = smoothstep(0.26, 0.42, n) * (0.25 + 0.75 * fallen);
		col = foam;
		a = strand * 0.85 * inside * (1.0 - lip);
	}

	ALBEDO = col * 0.3;
	// mostly its own light, so the white stays white and the blue stays blue in the cliffs' and the rock arch's shadow
	// (as the spray and mist round it are); the rest lit as if it faced out and up (the sheets curve, and you see
	// them from both sides)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.5, 0.86, 0.0)).xyz);
	EMISSION = col * 0.74;
	ROUGHNESS = mix(0.2, 0.7, clamp(a, 0.0, 1.0) * step(0.5, layer) + foot);
	SPECULAR = 0.4;
	ALPHA = clamp(a, 0.0, 1.0);
}
