shader_type spatial;
// The glowing bits of a fight (weapons/fx.gd): tracers, muzzle flashes, rings, sparks. A soft drawn shape, added onto
// what is behind it. `tint` is each one's own colour and fade (an instance uniform, so they all share one material);
// a particle's colour comes in as COLOR. A shape with its colours drawn in (`baked`: the flash's flame and star) keeps
// them; the others are white shapes that take the tint, white-hot where the shape is thickest (`hot`).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float baked = 0.0;
uniform float hot = 0.6;
uniform float boost = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 base = tint.rgb * COLOR.rgb;
	vec3 white_hot = mix(base, vec3(1.0), t.a * t.a * t.a * hot);
	ALBEDO = mix(white_hot, t.rgb * base, baked) * boost;
	ALPHA = t.a * tint.a * COLOR.a;
}
