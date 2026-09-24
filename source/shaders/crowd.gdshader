shader_type spatial;
varying vec3 wp;
uniform float glow = 0.0;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 cell = floor(vec2(wp.x + wp.z, wp.y) * vec2(2.2, 2.6));
	float r = h(cell);
	vec3 seat = mix(vec3(0.05, 0.05, 0.08), vec3(0.12, 0.07, 0.16), step(0.5, r));
	vec2 f = fract(vec2(wp.x + wp.z, wp.y) * vec2(2.2, 2.6));
	float back = step(0.15, f.x) * step(f.x, 0.85) * step(0.2, f.y);
	vec3 col = seat * (0.5 + 0.5 * back);
	float phone = step(0.985, h(cell + 7.0)) * step(0.3, f.x) * step(f.x, 0.5) * step(0.4, f.y) * step(f.y, 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	EMISSION = vec3(0.7, 0.8, 1.0) * phone * (0.6 + glow);
}
