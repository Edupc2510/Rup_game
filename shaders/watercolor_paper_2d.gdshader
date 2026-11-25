// SOMBRA 2D — background of the shadow tutorial (references/tutorial_sombra_*.png): pale blue-grey
// watercolor paper with cloudy stains, fibre grain, soft diagonal beams of light and a vignette.
// Procedural, so it has no size limit; cover it with painted pieces (Background/Fondo) if you like.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 paper_color : source_color = vec4(0.84, 0.88, 0.92, 1.0);
uniform vec4 stain_color : source_color = vec4(0.6, 0.68, 0.76, 1.0);
// How much the cloudy stains show (0 = flat paper).
uniform float stains : hint_range(0.0, 1.0) = 0.55;
// Size of the stains in pixels (bigger = larger clouds).
uniform float stain_size = 900.0;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
// Diagonal beams of light falling from the top left.
uniform float beams : hint_range(0.0, 1.0) = 0.6;
uniform float beam_angle = -0.42;
uniform float beam_spacing = 1700.0;
// Darker screen edges.
uniform float vignette : hint_range(0.0, 1.0) = 0.35;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// Gradient noise: smooth like a wash of water, without the square plateaus of value noise.
vec2 grad(vec2 i) { float a = hash(i) * 6.2831853; return vec2(cos(a), sin(a)); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f);
	float b = dot(grad(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return clamp(0.5 + 0.7 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y), 0.0, 1.0);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + vec2(17.1, 9.4);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = world_pos / stain_size;
	// Watercolor clouds: soft blotches with darker pigment gathered at their edges.
	float cloud = fbm(p);
	float edge = 1.0 - abs(fbm(p * 1.7 + 3.0) - 0.5) * 2.0;
	float pigment = smoothstep(0.3, 0.8, cloud) * 0.85 + pow(edge, 5.0) * 0.25;
	vec3 c = mix(paper_color.rgb, stain_color.rgb, pigment * stains);
	// Beams: wide, soft, lighter bands.
	vec2 d = vec2(cos(beam_angle), sin(beam_angle));
	float along = dot(world_pos, vec2(-d.y, d.x)) / beam_spacing;
	float band = smoothstep(0.55, 0.95, 0.5 + 0.5 * sin(along * 6.2831 + fbm(p * 0.5) * 2.0));
	c = mix(c, vec3(0.95, 0.97, 0.99), band * beams * 0.6);
	// Paper fibre.
	c += (hash(floor(world_pos * 0.7)) - 0.5) * grain * 0.6 + (fbm(world_pos * 0.012) - 0.5) * grain * 1.5;
	// Vignette in screen space.
	vec2 s = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * smoothstep(0.25, 0.75, length(s * vec2(1.1, 1.4)));
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
