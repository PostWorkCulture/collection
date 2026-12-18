shader_type spatial;
// The parachute's canopy (chute/chute.gd): its own colours (vertex colours, already linear), the back edge fluttering
// in the wind, more the faster you go (`flap`, per canopy), and the fine square weave of ripstop nylon, a few percent
// darker along its threads, seen only up close (it fades out before it could shimmer). Both sides drawn: you see its
// underside from below, lit through by the sun (BACKLIGHT), as thin nylon is.
render_mode cull_disabled;

instance uniform float flap = 1.0;

void vertex() {
	float v = UV2.y;
	float u = UV2.x;
	float w = sin(TIME * 21.0 + u * 13.0) * 0.6 + sin(TIME * 33.0 - u * 7.0) * 0.4;
	VERTEX += NORMAL * w * 0.045 * v * v * v * flap;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 g = abs(fract(UV * 9.0) - 0.5);
	float thread = smoothstep(0.44, 0.5, max(g.x, g.y));
	float fw = max(fwidth(UV.x * 9.0), fwidth(UV.y * 9.0));
	thread *= 1.0 - smoothstep(0.12, 0.4, fw);
	ALBEDO = c * (1.0 - 0.07 * thread);
	ROUGHNESS = 0.58;
	SPECULAR = 0.35;
	RIM = 0.3;
	RIM_TINT = 0.6;
	BACKLIGHT = c * 0.6;   // the sun through the cloth: seen from under it, it glows in its own colours
}
