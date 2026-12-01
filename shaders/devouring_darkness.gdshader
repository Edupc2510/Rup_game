// SOMBRA — black fog devouring the screen from the edges inward (canvas overlay). `progress` 0..1:
// at 0 nothing, at 1 the whole screen is black. The front is ragged and alive (moving fbm), it
// leaves smoky wisps ahead of it and distorts what is about to be swallowed. `red` tints the
// innermost fringe with the Extractor's light. Used by the Star Gate sequence, the open world's
// dread vignette and the boss's final chase.
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float red : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(0.0, 0.0, 0.005, 1.0);
uniform vec4 red_color : source_color = vec4(0.75, 0.04, 0.02, 1.0);
uniform float raggedness = 0.22;
uniform float speed = 0.35;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

// Sine-free hash (stable precision on every GPU: no blocky artefacts).
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.55; for (int i = 0; i < 5; i++) { v += noise(p) * a; p = p * 2.03 + 7.1; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = (uv - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(c);
	// Domain-warped noise in screen space: billowing smoke, not radial streaks.
	vec2 q = c * 3.2;
	vec2 warp_n = vec2(fbm(q + vec2(TIME * speed, 0.0)), fbm(q + vec2(5.2, -TIME * speed)));
	// Distance from the screen's edge (1 at the centre, 0 at the corners).
	float reach = 1.0 - r / 0.92;
	float n = fbm(q * 1.3 + warp_n * 2.2 + vec2(-TIME * speed * 0.6, TIME * speed * 0.4));
	float front = progress * 1.15 - 0.08;      // the darkness covers where reach < front
	float d = reach - front + (n - 0.5) * raggedness * 2.0;
	float dark = smoothstep(-0.02, -0.14, d);              // fully swallowed
	float wisps = smoothstep(0.08, -0.04, d) * (1.0 - dark) * smoothstep(0.35, 0.75, fbm(uv * 9.0 + TIME * 0.6));
	// Heat-like warp just ahead of the front.
	float warp = smoothstep(0.12, 0.0, abs(d)) * 0.012 * progress;
	vec3 scene = texture(screen_tex, uv + vec2(n - 0.5, fbm(uv * 4.0 + TIME) - 0.5) * warp).rgb;
	vec3 fringe = red_color.rgb * red * smoothstep(0.1, 0.0, abs(d + 0.05));
	vec3 col = mix(scene, ink.rgb, clamp(dark + wisps * 0.7, 0.0, 1.0)) + fringe * (1.0 - dark * 0.6);
	COLOR = vec4(col, 1.0);
}
