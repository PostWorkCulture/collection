// The face's drawn parts, over the body as its overlay: the mouth, the eyes and their blink. Everything else is
// discarded.
//
// The mouth and eyes (Pete, 13 Dec: "Some of the characters mouths have rough edges, check those and any other flaws
// that could be smoothed out"): the texture's own mouth is about four texels thick, jagged close up, and its eyes are
// soft lumpy blobs, some cut in two by a seam. They are drawn here instead, the mouth a curve with round ends and each
// eye a rounded oval, sharp at any distance, over patches of the face's own skin colour that cover the old ones.
// Where a fragment is on the face comes from the second UV set (x across, y up from the mouth's middle, in the
// model's units; everything that isn't the face's front is sent far away), the shapes and colours from the
// character's json ("_mouth", and "drawn" in "_eyes"); both are made by tools/characters/draw_face.py.
//
// Blinking (Pete, 27 Nov): a skin-coloured lid comes down from the top of each eye to `shut` (0 open, 1 shut) with a
// dark edge; shut, that edge is the closed-eye curve along the bottom of the eye. It is the face itself: lit like
// it, and behind the hair wherever the hair is in front. On a drawn eye the lid is the eye's own patch; a character
// without drawn eyes still gets the older lid, inside each eye's oval in the texture.
//
// The drawn lines are matt: no shine or rim light on them, which had turned the texture's dark eyes and smiles grey
// under the lights.
//
// They also soak up the glow (Pete, 13 Dec, asked whether to stop the bloom washing them out: "Yes, tone it down").
// The screen's glow is light added over the picture, so the glow off a bright face landed on its black lines too and
// turned them grey-brown: in the studio a mouth read up to 129 of 255. Turning the glow down for the whole game was
// tried first and dropped: the dragon's fire, for one, is made by it. Instead the lines are given a colour a little
// below black (`soak` times the skin's own colour there, taken away), so they come out that much darker than no
// light at all; the glow added on top then brings them back up to black and no further. It scales with the light on
// the face by itself, since it is lit like the skin: nothing in shade, more in the sun. With no glow at all the
// screen shows below-black as black. Only the body of a line goes below black (its cover cubed): its soft edge stays
// the plain blend from skin to black, or the edge would harden and pick up a coloured fringe.
// The mouth takes 0.6, measured in play: 0.3 held in the sun and in the studio but left a mouth brown (61 of 255) on
// a face under the Mansion's brightest light, where 0.6 reads 4. The eyes take half that (EYE_SOAK): they wash out
// less than the thin mouth, and they are big enough for the screen's reflections to pick their below-black up: at
// 0.6 the shiny underside of Kitty's hat brim, just over each eye, went black in a blob with white specks.
// Past what it can take (a face lit till it is all white with a bright window behind it, the glow there at its
// limit) a line can pick up a pale fleck where it used to wash out whole. It relies on the glow being put on before
// the picture is tone mapped, as Godot 4.7 does.
//
// It is drawn with the solid things, a hair nearer the eye than the body so it always wins over it (vertex()), and
// writes depth: a material that writes none is drawn with the see-through things, after the screen's ambient
// occlusion and bounce light are in, and the patches then stood out pale on a face in shade (seen in a match in the
// Valley, 13 Dec; the lids had always done it, too briefly to notice). Front faces only: some faces have folded
// slivers by the mouth, which showed white when their backs were drawn too; the body still draws those itself.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 skin_uv;            // a skin texel just under the eyes
uniform float shut = 0.0;
uniform int eye_count = 0;
uniform vec2 eye_c[2];           // each eye's centre in the texture
uniform vec2 eye_r[2];           // its half-width (towards the face's right) in the texture
uniform vec2 eye_u[2];           // its half-height (up the face) in the texture
uniform float roughness_v = 0.62;
uniform float metallic_v = 0.05;
uniform float rim_v = 0.5;
uniform float rim_tint_v = 0.6;

uniform bool mouth_on = false;
uniform vec3 mouth_curve;        // y = curve.x + curve.y * x + curve.z * x * x
uniform vec2 mouth_x;            // between these two ends
uniform float mouth_half = 0.008;   // half its thickness
uniform vec2 mouth_patch;        // the skin patch is whole out to .x from the curve and gone by .y
uniform vec3 mouth_dark;         // the line's colour (linear)
uniform vec2 mouth_ref;          // a quiet skin texel by the mouth
uniform vec3 mouth_skin[6];      // the skin's shade across the patch, as times that texel: 1, x, y, x^2, y^2, xy

uniform int drawn_eyes = 0;
uniform vec2 drawn_c[2];         // each eye's middle on the face (as the second UV set)
uniform vec2 drawn_ab = vec2(0.02, 0.04);   // their half-width and half-height
uniform float drawn_n = 2.0;     // how round: 2 an oval, more a rounded box
uniform vec2 drawn_patch = vec2(1.6, 2.2);  // the skin patch is whole out to .x eye-sizes and gone by .y
uniform vec3 drawn_dark;         // their colour (linear)
uniform vec3 drawn_skin[12];     // the skin's shade across each eye's patch, as mouth_skin, from the eye's middle
uniform float soak = 0.6;        // how much of the glow the lines soak up (see the top)

const float EYE_SOAK = 0.5;      // the eyes soak up half what the mouth does (see the top)
const float SIZE = 1.6;         // the lid is bigger than the dark of the eye, so none of its rim shows round it
const float LINE = 0.2;          // how thick the lid's edge is (eye half-heights)
const float LID = 1.3;           // a drawn eye's lid comes down from this far above its middle to as far below

void vertex() {
	// towards the eye by a little, more the further off it is (model units; a body is about 3 tall), and never by
	// as much as a fringe stands off the face
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 to_eye = eye - VERTEX;
	float far = length(to_eye);
	VERTEX += to_eye / max(far, 0.0001) * min(min(0.002 + 0.0005 * far, 0.008), far * 0.5);
}

void fragment() {
	// ---- the mouth
	float patch = 0.0;
	vec3 mouth_col = vec3(0.0);
	float mouth_ink = 0.0;
	float eye_ink = 0.0;
	float px = length(fwidth(UV2)) * 0.7;   // (a pixel, in the face's units)
	bool on_face = abs(UV2.y) < 0.5 && abs(UV2.x) < 0.5;
	vec3 ref = vec3(1.0);
	if (on_face && (mouth_on || drawn_eyes > 0)) {
		vec2 t = 1.0 / vec2(textureSize(albedo_tex, 0));
		ref = (textureLod(albedo_tex, mouth_ref, 0.0).rgb + textureLod(albedo_tex, mouth_ref + vec2(t.x, 0.0), 0.0).rgb
			+ textureLod(albedo_tex, mouth_ref - vec2(t.x, 0.0), 0.0).rgb + textureLod(albedo_tex, mouth_ref + vec2(0.0, t.y), 0.0).rgb
			+ textureLod(albedo_tex, mouth_ref - vec2(0.0, t.y), 0.0).rgb) / 5.0;
	}
	if (mouth_on && on_face) {
		vec2 q = UV2;
		float x = clamp(q.x, mouth_x.x, mouth_x.y);   // the curve's nearest point, by Newton's method
		for (int i = 0; i < 4; i++) {
			float f = mouth_curve.x + mouth_curve.y * x + mouth_curve.z * x * x;
			float d1 = mouth_curve.y + 2.0 * mouth_curve.z * x;
			float g1 = (x - q.x) + (f - q.y) * d1;
			float g2 = 1.0 + d1 * d1 + (f - q.y) * 2.0 * mouth_curve.z;
			x = clamp(x - g1 / max(g2, 0.25), mouth_x.x, mouth_x.y);
		}
		float d = distance(q, vec2(x, mouth_curve.x + mouth_curve.y * x + mouth_curve.z * x * x));
		if (d < mouth_patch.y) {
			patch = 1.0 - smoothstep(mouth_patch.x, mouth_patch.y, d);
			vec3 shade = mouth_skin[0] + mouth_skin[1] * q.x + mouth_skin[2] * q.y + mouth_skin[3] * q.x * q.x
				+ mouth_skin[4] * q.y * q.y + mouth_skin[5] * q.x * q.y;
			float aa = max(px, 0.00002);
			// (its edge a pixel soft; thinner than a pixel, far off, it fades instead of flickering)
			float line = clamp((mouth_half - d) / aa + 0.5, 0.0, 1.0) * clamp(2.0 * mouth_half / aa, 0.0, 1.0);
			vec3 sk = ref * shade;
			mouth_col = mix(sk, mouth_dark, line) - sk * (soak * line * line * line);
			mouth_ink = line;
		}
	}
	// ---- the drawn eyes, and their lids
	float eye = 0.0;
	vec3 eye_col = vec3(0.0);
	if (on_face) {
		for (int i = 0; i < 2; i++) {
			if (i >= drawn_eyes) { break; }
			vec2 d = UV2 - drawn_c[i];
			vec2 p = d / drawn_ab;
			if (max(abs(p.x), abs(p.y)) >= drawn_patch.y) { continue; }
			float f = pow(pow(abs(p.x), drawn_n) + pow(abs(p.y), drawn_n), 1.0 / drawn_n);   // 1 on the eye's edge
			if (f >= drawn_patch.y) { continue; }
			vec3 shade = drawn_skin[i * 6] + drawn_skin[i * 6 + 1] * d.x + drawn_skin[i * 6 + 2] * d.y
				+ drawn_skin[i * 6 + 3] * d.x * d.x + drawn_skin[i * 6 + 4] * d.y * d.y + drawn_skin[i * 6 + 5] * d.x * d.y;
			float aa = max(px / min(drawn_ab.x, drawn_ab.y), 0.001);
			// (as the mouth: a pixel soft, and fading once the whole eye is under a pixel)
			float ink = clamp((1.0 - f) / aa + 0.5, 0.0, 1.0) * clamp(2.0 / aa, 0.0, 1.0);
			float edge = LID - 2.0 * LID * shut;                    // where the lid has come down to
			float open = clamp((edge - p.y) / aa + 0.5, 0.0, 1.0);   // 1 below it
			float across = (1.0 - smoothstep(0.0, LINE, p.y - edge)) * step(0.04, shut) * (1.0 - smoothstep(0.7, 0.95, shut))
				* (1.0 - smoothstep(1.0, 1.25, f));
			float arc = (1.0 - smoothstep(0.07, 0.16, abs(f - 0.95))) * smoothstep(0.1, -0.2, p.y) * smoothstep(0.6, 0.9, shut);
			float dark = max(ink * open, max(across, arc) * (1.0 - open));
			vec3 sk = ref * shade;
			eye_col = mix(sk, drawn_dark, dark) - sk * (soak * EYE_SOAK * dark * dark * dark);
			eye_ink = dark;
			eye = 1.0 - smoothstep(drawn_patch.x, drawn_patch.y, f);
		}
	}
	// ---- the older lids, in the texture
	float lid = 0.0;
	float edge_line = 0.0;
	vec3 skin = texture(albedo_tex, skin_uv).rgb;
	for (int i = 0; i < 2; i++) {
		if (i >= eye_count) { break; }
		mat2 m = mat2(eye_r[i], eye_u[i]);
		vec2 q = inverse(m) * (UV - eye_c[i]);   // x: -1 left .. 1 right, y: -1 bottom .. 1 top of the eye
		float r = length(q);
		if (r > SIZE) { continue; }
		float edge = SIZE - 2.0 * SIZE * shut;   // where the lid has come down to
		if (q.y >= edge) {
			// the lid's colour: blended from the face just outside the eye on all four sides, so it carries on the
			// texture's own shading with no seam round it
			float o = SIZE + 0.25;
			vec3 up = texture(albedo_tex, eye_c[i] + eye_r[i] * q.x + eye_u[i] * o).rgb;
			vec3 dn = texture(albedo_tex, eye_c[i] + eye_r[i] * q.x - eye_u[i] * o).rgb;
			vec3 rt = texture(albedo_tex, eye_c[i] + eye_r[i] * o + eye_u[i] * q.y).rgb;
			vec3 lf = texture(albedo_tex, eye_c[i] - eye_r[i] * o + eye_u[i] * q.y).rgb;
			vec4 w = 1.0 / max(vec4(o - q.y, o + q.y, o - q.x, o + q.x), vec4(0.05));
			skin = (up * w.x + dn * w.y + rt * w.z + lf * w.w) / (w.x + w.y + w.z + w.w);
			lid = 1.0 - smoothstep(SIZE - 0.2, SIZE, r);   // a soft rim, so no hard oval shows
			float across = (1.0 - smoothstep(0.0, LINE, q.y - edge)) * step(0.04, shut) * (1.0 - smoothstep(0.7, 0.95, shut));
			// shut: a curve like the bottom of the eye (a U), as a drawn closed eye
			float arc = (1.0 - smoothstep(0.07, 0.16, abs(r - 0.95))) * smoothstep(0.1, -0.2, q.y) * smoothstep(0.6, 0.9, shut);
			edge_line = max(across, arc);
		}
	}
	// opaque, so it gets the same ambient occlusion and bounce light as the face round it (the transparent pass
	// doesn't): the soft rim is a fine dither instead of a blend
	float n = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	float ink = 0.0;
	if (eye > n * 0.999) {
		ALBEDO = eye_col;
		ink = eye_ink;
	} else if (lid > n * 0.999) {
		ALBEDO = mix(skin, vec3(0.045, 0.04, 0.045), edge_line);
	} else if (patch > n * 0.999) {
		ALBEDO = mouth_col;
		ink = mouth_ink;
	} else {
		discard;
	}
	ROUGHNESS = mix(roughness_v, 1.0, ink);
	METALLIC = metallic_v * (1.0 - ink);
	SPECULAR = 0.5 * (1.0 - ink);
	RIM = rim_v * (1.0 - ink);
	RIM_TINT = rim_tint_v;
}
