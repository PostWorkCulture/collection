shader_type spatial;
// Hide & Seek's cloth sheets (covers/sheet.gd): soft fabric, two-sided, with stripes, a hem, light through it, a slow
// sway (more outdoors) and bulging out round anyone pressed against it. The mesh is built in world-aligned space (the
// node only moved, never turned), so its vertices plus the node's origin are world positions.
// UV: x across the sheet in metres, y down it in metres. UV2.x: how free the cloth is there (0 pinned, 1 loose).
// One material for every sheet (a new one costs a wait on the drawing thread, ~13 ms each); each piece of cloth's own
// fabric and whoever presses on it are instance uniforms, set on its MeshInstance3D.
render_mode cull_disabled, depth_draw_opaque;

instance uniform vec3 base_col : source_color = vec3(0.93, 0.89, 0.81);
instance uniform vec3 stripe_col : source_color = vec3(0.56, 0.68, 0.48);
instance uniform float stripe_every = 0.0;    // metres between stripe centres (0: plain)
instance uniform float stripe_w = 0.18;       // a stripe's width, metres
instance uniform vec3 hem_col : source_color = vec3(0.8, 0.74, 0.64);
instance uniform float hem_at = 4.6;          // metres down where the hem starts (past the bottom: none)
instance uniform float sway = 0.25;           // 1 outdoors, less in a still room
// how much light comes through from behind, and the rim's brightness (the roof's cabanas, out in the sun on every
// side, want less of both: at the drapes' and lean-tos' they glowed)
instance uniform float through = 0.45;
instance uniform float rim = 0.35;
uniform vec3 wind_dir = vec3(1.0, 0.0, 0.3);
// anyone close: xyz their feet, w 1 (0 for an empty slot); four, as instance uniforms can't be arrays
instance uniform vec4 push0 = vec4(0.0);
instance uniform vec4 push1 = vec4(0.0);
instance uniform vec4 push2 = vec4(0.0);
instance uniform vec4 push3 = vec4(0.0);

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = VERTEX + o;
	float fr = UV2.x;
	// the sway: a slow lean with the breeze, and ripples running across
	float ph = dot(o, vec3(0.37, 0.0, 0.61));
	vec3 wd = normalize(wind_dir);
	vec3 d = wd * (sin(TIME * 1.1 + ph) * 0.5 + 0.5) * 0.06 * sway * fr;
	d += NORMAL * sin(TIME * 2.3 + UV.x * 2.1 + UV.y * 1.3 + ph) * 0.025 * (0.3 + sway) * fr;
	// bulges where someone presses on it: held at least 0.55 m off their middle from their feet to over their hair
	// (2.2 m, so nothing pokes through), the cloth round it drawn out a little after it
	for (int i = 0; i < 4; i++) {
		vec4 p = i == 0 ? push0 : (i == 1 ? push1 : (i == 2 ? push2 : push3));
		if (p.w <= 0.0) continue;
		vec3 a = w - p.xyz;
		float r = length(a.xz);
		float up = a.y;
		float h = smoothstep(-0.3, 0.1, up) * (1.0 - smoothstep(2.3, 2.7, up));
		float hard = max(0.0, 0.55 - r);
		float soft = (1.0 - smoothstep(0.3, 1.0, r)) * 0.12;
		vec2 dir = r > 0.001 ? a.xz / r : vec2(0.0);
		d += vec3(dir.x, 0.0, dir.y) * (hard + soft * max(fr, 0.3)) * h * p.w;
	}
	VERTEX += d;
}

void fragment() {
	vec3 c = base_col;
	if (stripe_every > 0.0) {
		float x = abs(fract(UV.x / stripe_every) - 0.5) * stripe_every;   // metres from the nearest stripe's centre
		float aa = max(fwidth(UV.x), 0.002);
		c = mix(c, stripe_col, 1.0 - smoothstep(stripe_w * 0.5 - aa, stripe_w * 0.5 + aa, x));
	}
	float aa2 = max(fwidth(UV.y), 0.002);
	float hem = smoothstep(hem_at - aa2, hem_at + aa2, UV.y);
	c = mix(c, hem_col, hem);
	// a stitched line just above the hem
	float st = 1.0 - smoothstep(0.006, 0.006 + aa2, abs(UV.y - (hem_at - 0.05)));
	st *= step(0.5, fract(UV.x * 14.0));
	c = mix(c, hem_col * 0.8, st * 0.6);
	// the inside a shade darker, so the two sides read apart
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.86;
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.18;
	RIM = rim;
	RIM_TINT = 0.6;
	BACKLIGHT = c * through;   // thin cloth: the light behind shows through
}
