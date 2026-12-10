// Afternoon sky (AAA phase 3): a blue gradient to a pale horizon, a soft sun and drifting-looking but still
// fair-weather clouds. Nothing here moves, so the sky light is worked out once, not every frame.
// (Visual review, 3 Dec) the clouds were hard-edged flat slabs: the old sin() hash lost precision away from overhead and
// value noise drew straight edges. Now: a precision-safe hash, smooth gradient noise warped by itself so the clouds
// billow, soft edges, and a thin haze band so the far clouds melt into the horizon.
shader_type sky;

uniform vec3 top : source_color = vec3(0.30, 0.50, 0.84);
uniform vec3 horizon : source_color = vec3(0.74, 0.82, 0.91);
uniform vec3 ground : source_color = vec3(0.62, 0.66, 0.6);
uniform float cover = 0.46;            // 0 clear .. 1 overcast
uniform float cloud_scale = 0.55;
uniform vec3 warm : source_color = vec3(1.0, 0.8, 0.6);   // (a map's golden hour, maps.gd "sky_warm") the low sky round the sun
uniform float warm_amt = 0.0;          // 0 none (the Mansion, the Valley)

vec2 hash2(vec2 p) {   // (Dave Hoskins' hash: no sin(), so no streaks far from the origin)
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy) * 2.0 - 1.0;
}

float gnoise(vec2 p) {   // gradient noise, -1..1
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hash2(i), f);
	float b = dot(hash2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hash2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hash2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {   // 0..1
	float a = 0.5;
	float s = 0.0;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // each octave turned, so no grid shows
	for (int i = 0; i < 6; i++) {
		s += gnoise(p) * a;
		p = r * p * 2.02 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return s * 0.5 + 0.5;
}

float clouds(vec2 uv) {
	vec2 w = vec2(fbm(uv * 0.7 + vec2(1.7, 9.2)), fbm(uv * 0.7 + vec2(8.3, 2.8)));
	return clamp((fbm(uv + (w - 0.5) * 1.6) - 0.5) * 1.9 + 0.5, 0.0, 1.0);   // (gradient fbm sits near 0.5: spread it)
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col;
	if (d.y >= 0.0) {
		col = mix(horizon, top, pow(d.y, 0.55));
	} else {
		col = mix(horizon, ground, clamp(-d.y * 6.0, 0.0, 1.0));
	}
	vec3 sun_dir = LIGHT0_DIRECTION;
	float sa = max(dot(d, sun_dir), 0.0);
	vec3 sun_col = LIGHT0_COLOR * LIGHT0_ENERGY;
	// (Lighthouse Cove's golden hour) the sky warms towards the horizon, most on the sun's side
	vec2 hz = normalize(d.xz + vec2(1e-4));
	vec2 sz = normalize(sun_dir.xz + vec2(1e-4));
	col = mix(col, warm, warm_amt * pow(1.0 - abs(d.y), 5.0) * (0.35 + 0.65 * (0.5 + 0.5 * dot(hz, sz))));
	col += sun_col * (pow(sa, 600.0) * 0.6 + pow(sa, 12.0) * 0.07);   // glare round the sun
	if (d.y > 0.0) {
		// clouds on a flat layer overhead, thinning towards the horizon
		vec2 uv = d.xz / (d.y + 0.15) * cloud_scale * 1.6;
		float n = clouds(uv);
		float lo = 1.0 - cover;
		float c = smoothstep(lo, lo + 0.22, n);
		// light from the sun's side: sample a little towards the sun; denser there means a shaded belly
		float n2 = clouds(uv + sun_dir.xz * 0.09);
		float shade = clamp((n2 - n) * 4.0 + smoothstep(lo, 1.0, n) * 0.6, 0.0, 1.0);
		vec3 lit = mix(vec3(1.0, 0.985, 0.96), mix(horizon, top, 0.25) * 0.86, shade * 0.75);   // sunny tops, grey-blue bellies
		lit += sun_col * pow(sa, 6.0) * 0.22 * (1.0 - shade);                                     // silver lining near the sun
		c *= smoothstep(0.0, 0.22, d.y);                     // far clouds fade into the horizon haze
		col = mix(col, lit, c * 0.85);
		col = mix(col, horizon, (1.0 - smoothstep(0.0, 0.12, d.y)) * 0.35);   // a thin haze band at the horizon
	}
	if (!AT_CUBEMAP_PASS) {
		col += sun_col * smoothstep(0.99985, 0.99995, sa) * 12.0;   // the disc itself (kept out of the sky light)
	}
	COLOR = col;
}
