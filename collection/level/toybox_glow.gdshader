// Toybox's fairy lights (level/toybox_toys.gd): every string in the room is one mesh, each bulb its own colour in its
// corners, lit by itself (no light of its own: the place's one warm light does that) and twinkling at its own pace
// (the colour's alpha is the bulb's number; a wire's is 0 and it stays dark).
shader_type spatial;
render_mode unshaded;

uniform float glow = 2.4;

void fragment() {
	float tw = 0.74 + 0.26 * sin(TIME * (1.1 + COLOR.a * 2.3) + COLOR.a * 61.0);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(1.0, glow * tw, step(0.001, COLOR.a));
}
