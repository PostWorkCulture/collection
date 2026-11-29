shader_type canvas_item;
// The match (or the start screen's camera) blurred and darkened behind the pause and settings screens.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float lod = 2.5;      // how blurred: each step halves the detail
uniform float darken = 0.3;   // 0 = as it is, 1 = black

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * exp2(lod);
	vec3 c = vec3(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			c += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px, lod).rgb;
		}
	}
	COLOR = vec4(c / 9.0 * (1.0 - darken), 1.0);
}
