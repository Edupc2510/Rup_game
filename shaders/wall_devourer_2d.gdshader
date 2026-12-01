// SOMBRA 2D — the Extractor in the shadow tutorial: not a figure, a mass of black energy eating
// the wall from the left. Drawn on a big ColorRect child of the chaser (local pixels; the front is
// at x = front_px). Its edge is ragged and alive, tendrils lick ahead of it, red embers smoulder in
// the edge, and just ahead of it the wall ripples as if it were being pulled in.
shader_type canvas_item;

// Front of the mass in the ColorRect's own pixels (its left offset + the chaser's reach).
uniform float front_px = 8208.0;
uniform vec4 ink : source_color = vec4(0.0, 0.0, 0.006, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.16, 0.06, 1.0);
uniform float edge_wobble = 120.0;    // px the edge moves in and out
uniform float tendril_reach = 340.0;  // px tendrils can run ahead of the edge
uniform float ripple = 7.0;           // px of distortion of the wall ahead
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
	// The edge: big slow bulges plus fast small boiling.
	float edge = front_px + (fbm(vec2(local.y * 0.0035, t * 0.35)) - 0.5) * edge_wobble * 2.0
		+ (fbm(vec2(local.y * 0.02, t * 1.4)) - 0.5) * edge_wobble * 0.5;
	// Tendrils: thin bands that reach far ahead and pull back.
	float wy = local.y + sin(local.x * 0.012 + t * 1.3) * 26.0;      // tendrils curl as they reach
	float band = pow(fbm(vec2(wy * 0.011, t * 0.22)), 3.2) * 4.5;
	float tendril = clamp(band, 0.0, 1.0) * tendril_reach * (0.6 + 0.4 * sin(t * 1.7 + local.y * 0.01));
	float d = local.x - edge;                     // < 0 inside the mass
	float body = smoothstep(18.0, -40.0, d);
	float lick = smoothstep(18.0, -10.0, d - tendril) * step(0.0, d) * 0.92;
	// Inside: not flat black, a slow churning smoke.
	float churn = fbm(local * 0.006 + vec2(t * 0.15, -t * 0.1));
	vec3 col = ink.rgb + vec3(0.02, 0.022, 0.03) * churn;
	// Embers along the edge (its red sensor, everywhere at once).
	float sparks = smoothstep(0.78, 0.95, fbm(local * 0.03 + vec2(-t * 1.2, t * 0.4))) * smoothstep(70.0, 0.0, abs(d));
	col += ember.rgb * sparks * 1.4;
	// A haze of black smoke drifting ahead of the edge.
	float haze = smoothstep(240.0, 0.0, d) * step(0.0, d) * fbm(local * 0.008 + vec2(-t * 0.5, t * 0.2)) * 0.55;
	float a = clamp(max(max(body, lick), haze), 0.0, 1.0);
	// The wall ahead quivers toward the mass.
	float pull = smoothstep(260.0, 0.0, d) * step(0.0, d) * (1.0 - a);
	if (pull > 0.001) {
		vec2 off = vec2(-(noise(vec2(local.y * 0.05, t * 3.0)) - 0.2), noise(vec2(local.x * 0.04, t * 2.5)) - 0.5) * ripple * pull * SCREEN_PIXEL_SIZE;
		vec3 wall = texture(screen_tex, SCREEN_UV + off).rgb;
		col = mix(wall, col, a);
		COLOR = vec4(mix(wall, col, a), 1.0);
	} else {
		COLOR = vec4(col, a);
	}
}
