shader_type spatial;
render_mode cull_disabled;
uniform float swish = 0.0;
uniform float t = 0.0;
void vertex() {
	float d = UV.y;
	float pull = swish * d * d;
	VERTEX.xz *= 1.0 - pull * 0.35;
	VERTEX.y -= pull * 0.12;
	VERTEX.x += sin(t * 9.0 + d * 4.0) * 0.02 * swish * d;
}
void fragment() {
	float u = UV.x * 12.0;
	float v = UV.y * 5.0;
	float a = abs(fract(u + v) - 0.5);
	float b = abs(fract(u - v) - 0.5);
	float m = max(smoothstep(0.38, 0.47, a), smoothstep(0.38, 0.47, b));
	if (m < 0.5 && UV.y > 0.03) { discard; }
	ALBEDO = vec3(0.95, 0.95, 0.98);
	EMISSION = vec3(0.18, 0.18, 0.2);
	ROUGHNESS = 0.9;
}
