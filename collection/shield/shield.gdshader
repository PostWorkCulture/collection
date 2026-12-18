shader_type spatial;
// The protection bubble (shield/shield.gd): a glassy shell of honeycomb cells round whoever nothing can hurt just now.
// Clear in the middle so you see who is in it, bright round its edge, the cells' lines lit by bands of light that climb
// it, one glossy highlight, and a slow wobble so it reads as a soft bubble and not a hard ball. Unshaded: the same in
// any room's light. Each bubble's colour, how much of it shows and whether you are inside it are instance uniforms, so
// every bubble shares one material.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(0.36, 0.86, 1.0, 1.0);   // a: how much shows (in, out, the flicker)
instance uniform float inside = 0.0;    // 1 = seen from inside (your own, in first person): faint, so you can aim
instance uniform float flash = 0.0;     // 1 → 0 as it arrives: lit white all over, then settles
instance uniform float seed = 0.0;

// distance from p to the nearest honeycomb cell's edge: 0 on an edge, 0.5 in a cell's middle
float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}

void vertex() {
	// a soft wobble: two slow waves round it
	float w = sin(TIME * 2.6 + VERTEX.y * 3.0 + seed) * 0.5 + sin(TIME * 1.7 + VERTEX.x * 4.0 + VERTEX.z * 3.0 + seed * 2.0) * 0.5;
	VERTEX += NORMAL * w * 0.014;
}

void fragment() {
	vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	float ndv = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.4);
	// the cells (the sphere's own map: x round it, y from its top to its bottom), thinning out towards the poles
	float poles = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.78, 1.0, UV.y));
	vec2 cuv = vec2(UV.x * 26.0, UV.y * 15.0 + TIME * 0.35 + seed);
	float e = hex_edge(cuv);
	float line = (1.0 - smoothstep(0.02, 0.055, e)) * poles;
	float fill = smoothstep(0.1, 0.5, e) * poles;
	// two bands of light climbing it, one slow and wide, one quick and thin
	float b1 = fract(UV.y * 1.0 + TIME * 0.42 + seed * 0.37);
	float b2 = fract(UV.y * 1.0 + TIME * 0.95 + seed * 0.71 + 0.5);
	float band = smoothstep(0.0, 0.16, b1) * (1.0 - smoothstep(0.16, 0.42, b1)) + 0.6 * smoothstep(0.0, 0.05, b2) * (1.0 - smoothstep(0.05, 0.14, b2));
	// one glossy highlight, up and to the left of the view, and a small one under it
	float gl = smoothstep(0.86, 0.95, dot(n, normalize(vec3(-0.5, 0.62, 0.6)))) + 0.5 * smoothstep(0.93, 0.975, dot(n, normalize(vec3(-0.66, 0.34, 0.67))));
	float front = FRONT_FACING ? 1.0 : 0.0;
	// from outside: clear glass in the middle (you see who is in it), a bright edge, fine lines the bands light up; its
	// far side shows through faintly. From inside: only a whisper of the lines, so you can aim
	float edge = smoothstep(0.72, 0.97, 1.0 - ndv);   // a crisp line round its outline
	float a = 0.03 + rim * 0.55 + edge * 0.3 + line * (0.16 + 0.55 * band) + fill * band * 0.05 + gl * 0.6;
	a *= mix(0.3, 1.0, front);
	a = mix(a, line * (0.025 + 0.07 * band), inside);
	a += flash * (0.22 + 0.4 * line + 0.25 * rim) * (1.0 - 0.85 * inside);
	vec3 col = mix(tint.rgb, vec3(1.0), clamp(rim * 0.4 + edge * 0.35 + gl * front + line * band * 0.45 + flash * 0.6, 0.0, 1.0));
	// (kept under the glow's threshold: bloom from the whole shell washed it white, 18 Dec; only the flash as it
	// arrives goes over it)
	ALBEDO = col * (1.0 + 0.9 * flash * (1.0 - inside));
	ALPHA = clamp(a, 0.0, 1.0) * tint.a;
}
