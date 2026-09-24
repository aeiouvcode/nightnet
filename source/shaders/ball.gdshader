shader_type spatial;
varying vec3 ln;
uniform float heat = 0.0;
void vertex() { ln = VERTEX; }
void fragment() {
	vec3 n = normalize(ln);
	float s = min(abs(n.x), abs(n.y));
	float c1 = abs(length(vec2(n.y, n.z) - vec2(0.0, 1.15)) - 0.82);
	float c2 = abs(length(vec2(n.y, n.z) - vec2(0.0, -1.15)) - 0.82);
	s = min(s, min(c1, c2));
	float pebble = fract(sin(dot(floor(n * 60.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
	vec3 base = vec3(0.80, 0.33, 0.09) * (0.92 + 0.08 * pebble);
	vec3 col = mix(vec3(0.04, 0.02, 0.01), base, smoothstep(0.018, 0.04, s));
	ALBEDO = col;
	ROUGHNESS = 0.62;
	EMISSION = vec3(1.0, 0.4, 0.05) * heat * 0.35;
}
