// SOMBRA — the "sky" of the underground world (hub): never black. An immense cavern whose far
// air is a cold blue-violet mist, darker toward the unseen ceiling, with slow mist bands near the
// horizon. The scene's fog (fog_sky_affect) blends the distant rock silhouettes into it.
shader_type sky;

uniform vec3 ceiling_color : source_color = vec3(0.025, 0.03, 0.05);
uniform vec3 high_color : source_color = vec3(0.07, 0.085, 0.13);
uniform vec3 horizon_color : source_color = vec3(0.2, 0.235, 0.32);
uniform vec3 deep_color : source_color = vec3(0.09, 0.1, 0.14);
uniform vec3 mist_color : source_color = vec3(0.36, 0.4, 0.5);
uniform float mist_strength = 0.35;
uniform float drift = 0.004;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.1; a *= 0.5; }
	return v;
}

void sky() {
	float y = EYEDIR.y;
	vec3 col;
	if (y >= 0.0) {
		col = mix(horizon_color, high_color, smoothstep(0.0, 0.35, y));
		col = mix(col, ceiling_color, smoothstep(0.3, 0.9, y));
	} else {
		col = mix(horizon_color, deep_color, smoothstep(0.0, -0.4, y));
	}
	// Mist bands around the horizon, slowly drifting.
	float az = atan(EYEDIR.x, EYEDIR.z);
	float band = fbm(vec2(az * 3.0 + TIME * drift, y * 9.0));
	float near_horizon = exp(-abs(y - 0.05) * 7.0);
	col = mix(col, mist_color, band * near_horizon * mist_strength);
	COLOR = col;
}
