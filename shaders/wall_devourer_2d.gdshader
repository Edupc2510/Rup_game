// SOMBRA 2D — the Extractor in the shadow tutorial: not a creature, an ink stain soaking into the
// paper of the wall and eating it from the left. Drawn on a big ColorRect child of the chaser
// (its front is at x = front_px in the rect's own pixels).
// The shape lives in WORLD space (origin_px, set by the chaser every frame): the stain does not
// boil or slide, it spreads over fixed paper fibers as the front advances, like real ink:
//  - an irregular edge with big lobes, bleeding further along the paper's horizontal fibers;
//  - fine capillary hairs just outside the edge;
//  - a darker rim where the pigment pools, a mottled inside;
//  - satellite drops ahead of the front that the stain then swallows;
//  - a halo of wet, darkened, cockled paper just ahead.
shader_type canvas_item;

uniform float front_px = 8208.0;
// Global position (px) of the ColorRect's origin: makes the pattern fixed to the paper.
uniform vec2 origin_px = vec2(0.0);
uniform vec4 ink : source_color = vec4(0.012, 0.014, 0.03, 1.0);
uniform vec4 rim_ink : source_color = vec4(0.0, 0.0, 0.008, 1.0);
// Dull red deep in the pooled rim: the Extractor's sensor, barely there.
uniform vec4 ember : source_color = vec4(0.55, 0.06, 0.03, 1.0);
uniform float lobe_size = 900.0;      // px the big lobes of the edge reach in and out
uniform float drop_reach = 420.0;     // px ahead of the front where satellite drops appear
uniform float wet_halo = 120.0;       // px of wet paper ahead of the edge
uniform float cockle = 4.0;           // px of distortion of the wet paper
uniform float creep = 25.0;           // px the edge slowly breathes forward and back
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

varying vec2 local;

float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.55; for (int i = 0; i < 5; i++) { v += noise(p) * a; p = p * 2.07 + 3.1; a *= 0.5; } return v; }

void vertex() { local = VERTEX; }

void fragment() {
	float t = TIME;
	vec2 w = local + origin_px;                 // world pixels: the paper
	float d0 = local.x - front_px;              // < 0 behind the nominal front
	// How far the ink has soaked at this point of the paper (> 0 = stained).
	float lobes = (fbm(w * 0.0022) - 0.5) + (fbm(w * 0.006 + 2.0) - 0.5) * 0.35;
	float detail = fbm(w * 0.02) - 0.5;
	float fibers = fbm(vec2(w.x * 0.012, w.y * 0.06)) - 0.5;   // paper grain runs horizontally
	float breathe = fbm(vec2(w.y * 0.01, t * 0.15)) - 0.5;
	float field = -d0 + lobes * lobe_size + detail * 90.0 + fibers * 70.0 + breathe * creep;
	// Satellite drops ahead of the front, swallowed as it arrives.
	float drop_mask = smoothstep(drop_reach, 0.0, d0) * step(0.0, field + 400.0);
	float drop = smoothstep(0.715, 0.73, fbm(w * 0.011 + 7.3)) * drop_mask;
	float stained = max(smoothstep(-1.5, 1.5, field), drop);
	// Capillary hairs just outside the edge, along the fibers.
	float outside = max(-field, 0.0);
	float hairs = smoothstep(0.62, 0.78, noise(vec2(w.x * 0.16, w.y * 1.3)) * 0.6 + fbm(vec2(w.x * 0.05, w.y * 0.4)) * 0.5)
		* smoothstep(38.0, 4.0, outside) * step(field, 0.0);
	float a = clamp(max(stained, hairs * 0.85), 0.0, 1.0);
	// Colour: pooled dark rim, mottled inside, a faint red deep in the rim.
	float rim = smoothstep(30.0, 2.0, abs(field)) * step(0.0, field);
	float mottle = fbm(w * 0.009 + 11.0);
	vec3 col = ink.rgb * (0.7 + 0.6 * mottle);
	col = mix(col, rim_ink.rgb, rim * 0.9);
	float glint = smoothstep(0.7, 0.88, fbm(w * 0.025 + vec2(t * 0.2, -t * 0.1))) * rim;
	col += ember.rgb * glint * 0.35;
	// Wet paper just ahead: darker, slightly sepia, cockled.
	float wet = smoothstep(wet_halo, 0.0, outside) * step(field, 0.0) * (1.0 - a);
	if (wet > 0.001) {
		vec2 off = vec2(noise(w * 0.05 + t * 0.2) - 0.5, noise(w.yx * 0.05) - 0.5) * cockle * wet * SCREEN_PIXEL_SIZE;
		vec3 paper = texture(screen_tex, SCREEN_UV + off).rgb;
		paper = mix(paper, paper * vec3(0.62, 0.58, 0.56), wet * 0.8);
		COLOR = vec4(mix(paper, col, a), 1.0);
	} else {
		COLOR = vec4(col, a);
	}
}
