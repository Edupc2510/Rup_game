// SOMBRA — main menu backdrop: a deep underground space in cold blue-violet fog, giant rock
// silhouettes far away and the warm island of a single lantern at the bottom (the `ambience`
// reference: cold world, warm light). Everything is procedural and editable from the material.
shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.035, 0.045, 0.075, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.16, 0.19, 0.27, 1.0);
uniform vec4 fog_color : source_color = vec4(0.42, 0.47, 0.6, 1.0);
uniform vec4 rock_color : source_color = vec4(0.02, 0.025, 0.04, 1.0);
uniform vec4 lantern_color : source_color = vec4(1.0, 0.62, 0.28, 1.0);
uniform vec2 lantern_position = vec2(0.5, 0.93);
uniform float lantern_strength = 0.55;
uniform float fog_speed = 0.012;
uniform float aspect = 1.7778;
// 1 = the shader draws its own rocks, stalactites and ground; 0 = only sky, fog, lantern and dust
// (menu v2: the shapes come from the "Detalles" drawings, layered above).
uniform float procedural_shapes : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}
// A row of rock spires: their top edge as a function of x (smooth base + pointed spires).
float ridge(float x, float seed, float height, float jag, float count) {
	float base = height + (fbm(vec2(x * 2.0 + seed, seed)) - 0.5) * jag;
	float cell = x * count + seed;
	float k = fract(cell) - 0.5;
	float tall = hash(vec2(floor(cell), seed));
	float spire = pow(max(0.0, 1.0 - abs(k) * (2.2 + tall * 2.0)), 2.2) * jag * (0.6 + tall * 1.6);
	return base + spire;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * fog_speed;
	// Sky of the cavern: dark at the top, a pale cold glow low behind the rocks.
	vec3 col = mix(horizon_color.rgb, top_color.rgb, smoothstep(0.35, 0.0, uv.y) * 0.85 + 0.15 * (1.0 - uv.y));
	col = mix(top_color.rgb, col, smoothstep(0.0, 0.75, uv.y));
	// Far spires, then nearer ones: each layer darker and less fogged.
	float y = 1.0 - uv.y;
	float far = smoothstep(0.004, -0.004, y - ridge(uv.x + t * 0.3, 3.1, 0.36, 0.2, 7.0));
	col = mix(col, mix(rock_color.rgb, fog_color.rgb, 0.5), far * 0.8 * procedural_shapes);
	float mid = smoothstep(0.004, -0.004, y - ridge(uv.x * 0.8 - t * 0.2, 9.7, 0.2, 0.22, 4.0));
	col = mix(col, mix(rock_color.rgb, fog_color.rgb, 0.22), mid * 0.92 * procedural_shapes);
	// Hanging stalactites from the unseen ceiling.
	float cc = uv.x * 9.0 + 0.37;
	float drip = pow(max(0.0, 1.0 - abs(fract(cc) - 0.5) * (2.5 + hash(vec2(floor(cc), 2.0)) * 3.0)), 2.5) * (0.08 + hash(vec2(floor(cc), 5.0)) * 0.2);
	float ceil_edge = 0.03 + fbm(vec2(uv.x * 4.0, 2.0)) * 0.08 + drip;
	col = mix(col, rock_color.rgb, smoothstep(0.004, -0.004, uv.y - ceil_edge) * 0.95 * procedural_shapes);
	// Drifting fog banks.
	float fog = fbm(vec2(uv.x * 2.2 * aspect * 0.5 + t * 3.0, uv.y * 3.5 - t));
	fog *= smoothstep(0.25, 0.85, uv.y);
	col = mix(col, fog_color.rgb, fog * 0.38);
	// Ground in the front.
	float ground = smoothstep(0.003, -0.003, y - (0.07 + fbm(vec2(uv.x * 5.0, 4.0)) * 0.05));
	col = mix(col, rock_color.rgb * 0.7, ground * procedural_shapes);
	// The warm lantern island.
	vec2 d = (uv - lantern_position) * vec2(aspect, 1.0);
	float flicker = 0.92 + 0.08 * noise(vec2(TIME * 6.0, 1.0));
	// A small warm pool on the ground (wide and flat) and the bright cage of the lantern itself.
	vec2 pool = d * vec2(1.0, 3.2);
	float glow = exp(-dot(pool, pool) * 14.0) * lantern_strength * flicker;
	col += lantern_color.rgb * glow;
	col += lantern_color.rgb * exp(-dot(d, d) * 2200.0) * 2.0 * flicker;
	col += lantern_color.rgb * exp(-dot(d, d) * 60.0) * 0.12 * flicker;
	// Dust motes catching the light.
	vec2 g = uv * vec2(aspect, 1.0) * 60.0 + vec2(0.0, TIME * 0.6);
	float mote = step(0.996, hash(floor(g))) * smoothstep(0.5, 0.0, length(fract(g) - 0.5));
	col += mix(fog_color.rgb, lantern_color.rgb, glow * 2.0) * mote * 0.5;
	// Soft frame.
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.9;
	COLOR = vec4(col, 1.0);
}
