// The Valley mill's water (mill_water.gd), drawn on its ribbons: the run down the chute, the pour off its lip and
// the water carried round in the wheel's buckets. UV.x is across (0..1), UV.y metres along the way it flows, so the
// drawing is carried along at `speed` m/s: blue water with white streaks, more white the rougher it is, ragged sides.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float speed = 2.0;              // m/s along UV.y
uniform float white = 0.2;              // 0 glassy .. 1 all broken white
uniform float walls = 0.0;              // foam where it runs along the chute's sides
uniform float ragged = 0.0;             // how far its sides waver (the pour, the buckets)
uniform float gap = 0.0;                // > 0: it comes in clumps this far apart (one per bucket)
uniform float run_len = 10.0;               // its length (m), for fading the ends
uniform float fade_in = 0.0;
uniform float fade_out = 0.0;
uniform float opacity = 0.92;
uniform vec3 water : source_color = vec3(0.1, 0.55, 0.82);
uniform vec3 pale : source_color = vec3(0.5, 0.86, 0.95);
uniform vec3 foam : source_color = vec3(0.96, 0.99, 1.0);
uniform vec3 shade : source_color = vec3(0.62, 0.82, 0.95);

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

void fragment() {
	float u = UV.x;
	float v = UV.y - TIME * speed;          // where this bit of water was when the clock started
	float s = gnoise(vec2(u * 3.0, v * 1.6)) * 0.55 + gnoise(vec2(u * 8.0 + 3.1, v * 4.2)) * 0.3 + gnoise(vec2(u * 18.0, v * 9.0 + 5.0)) * 0.15;
	float wh = smoothstep(0.34 - white * 0.6, 0.52 - white * 0.45, s + 0.1);
	float lines = (1.0 - smoothstep(0.0, 0.12, abs(fract(s * 3.1 + 0.5) - 0.5) * 2.0)) * (1.0 - wh) * 0.55;
	float edge = min(u, 1.0 - u);
	wh = max(wh, walls * (1.0 - smoothstep(0.02, 0.16, edge + gnoise(vec2(u * 5.0, v * 3.0)) * 0.05)));
	vec3 col = mix(water, pale, smoothstep(-0.4, 0.5, s) * 0.7);
	col += lines * vec3(0.5, 0.7, 0.75);
	col = mix(col, mix(shade, foam, smoothstep(-0.1, 0.45, s)), wh);

	float a = opacity;
	if (ragged > 0.0) {                     // wavering sides
		float side = edge + gnoise(vec2(v * 2.2, step(0.5, u) * 7.0)) * 0.12 * ragged;
		a *= smoothstep(0.0, 0.14, side);
	}
	if (gap > 0.0) {                        // a clump of water in each bucket, white where it slops over
		float k = fract(v / gap);
		float body = smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.55, 0.85, k + gnoise(vec2(u * 4.0, v)) * 0.15));
		a *= mix(0.04, 1.0, body);
		col = mix(col, foam, smoothstep(0.4, 0.75, k) * 0.6);
	}
	a *= smoothstep(0.0, max(fade_in, 0.001), UV.y) * (1.0 - smoothstep(run_len - max(fade_out, 0.001), run_len, UV.y));
	ALBEDO = col * 0.35;
	EMISSION = col * 0.6;
	ROUGHNESS = mix(0.12, 0.6, wh);
	SPECULAR = 0.5;
	ALPHA = clamp(a, 0.0, 1.0);
}
