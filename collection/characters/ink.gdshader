shader_type spatial;
// The ink line round every character (Pete, 15 Dec, on the preview: "Characters only"): the body drawn a second time,
// a little fatter, its back faces only, in near-black, so a dark edge shows all round it. It is each body material's
// next pass (character_model.gd _ink_on), so it bends with the same skeleton.
// The fatter body is also pushed straight away from the camera by `back`, which leaves the line round the outside
// where it is and loses the ones inside it, between locks of hair and folds of cloth: in the preview those made
// Toxic's buns and Kitty's hair heavy, and turned everyone darker from across the pond.
// It writes the X-ray's stencil number, as the body does: a marked player's red would show in the line otherwise.
render_mode unshaded, cull_front, shadows_disabled;
stencil_mode write, 1;

uniform vec3 ink : source_color = vec3(0.035, 0.03, 0.045);
uniform float width = 0.010;       // metres, at the distances people fight at
uniform float back = 0.035;        // metres away from the camera
const float THIN = 0.0005;         // never thinner than this much of the picture's height (half a pixel at 1080) ...
const float THICK = 0.0032;        // ... nor thicker than this (three and a half): close up, or through a scope
const float WIDEST = 0.022;        // metres, whatever the distance, till THIN takes over again
// (18 Dec, the review's B5) the cap came after the half-pixel floor, so past about 38 m the line went under half a
// pixel and far players lost their outline and shimmered: the floor wins now. Far off the line fades a little towards
// a soft dark grey, so the half pixel round a small figure isn't heavy
const float FADE_FROM = 35.0;      // metres
const float FADE_TO = 110.0;
const vec3 FAR_INK = vec3(0.13, 0.13, 0.15);
varying float far;

void vertex() {
	if (IN_SHADOW_PASS) {
		VERTEX = vec3(0.0);        // (the body casts the shadow; every triangle here is a point)
	} else {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 away = wp - CAMERA_POSITION_WORLD;
		float dist = max(length(away), 0.01);
		float tall = 2.0 * dist / abs(PROJECTION_MATRIX[1][1]);   // the picture's height at that distance, in metres
		float w = max(min(clamp(width, THIN * tall, THICK * tall), WIDEST), THIN * tall);
		wp += normalize(mat3(MODEL_MATRIX) * NORMAL) * w + away / dist * back;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		far = smoothstep(FADE_FROM, FADE_TO, dist) * 0.6;
	}
}

void fragment() {
	ALBEDO = mix(ink, FAR_INK, far);
}