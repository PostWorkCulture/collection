shader_type spatial;
// (Pete, 18 Dec, the review's G7) a glint of light that sweeps across a star now and then, so a star reads as a star and
// not as one more piece of the Mansion's gold rails, trim and frames (the same palette gold). Drawn over the star as its
// overlay (stars/star.gd), added on top of it, unlit: a soft diagonal band crosses the face in SWEEP seconds once every
// PERIOD, each star at its own moment (phase).
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

instance uniform float phase = 0.0;
uniform float period = 3.4;
uniform float sweep = 0.5;
uniform vec4 tint : source_color = vec4(1.0, 0.97, 0.86, 1.0);
uniform float strength = 1.5;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float k = mod(TIME + phase, period) / sweep;
	if (k > 1.0) {
		discard;
	}
	float d = (lp.x + lp.y) * 0.7071 - mix(-0.62, 0.62, k);
	float band = exp(-d * d / 0.0045);
	ALBEDO = tint.rgb * band * sin(k * PI) * strength;
}
