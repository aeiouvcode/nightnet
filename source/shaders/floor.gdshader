shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float heat : hint_range(0.0, 1.0) = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

float ln(float d, float w) {
	float aa = fwidth(d) * 1.2 + 0.002;
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + aa, abs(d));
}

void fragment() {
	vec2 p = wp.xz;
	float pw = 0.14;
	float pid = floor(p.x / pw);
	float seg = floor((p.y + h1(pid) * 4.0) / 2.7);
	float h = h1(pid * 7.13 + seg * 3.71);
	vec3 wood = mix(vec3(0.60, 0.40, 0.22), vec3(0.76, 0.53, 0.31), h);
	float grain = sin(p.y * 38.0 + h * 30.0 + sin(p.x * 11.0 + h * 5.0) * 2.5);
	wood *= 0.93 + 0.07 * grain;
	float ex = abs(fract(p.x / pw) - 0.5) * 2.0;
	float ey = abs(fract((p.y + h1(pid) * 4.0) / 2.7) - 0.5) * 2.0;
	wood *= mix(1.0, 0.72, smoothstep(0.93, 1.0, ex));
	wood *= mix(1.0, 0.75, smoothstep(0.995, 1.0, ey));
	vec3 col = wood;
	float rough = 0.2;

	vec3 purple = vec3(0.24, 0.09, 0.40);
	vec3 deep = vec3(0.10, 0.05, 0.17);
	bool outside = abs(p.x) > 7.5 || p.y < 0.0 || p.y > 14.3;
	if (outside) { col = mix(col, deep, 0.8); rough = 0.3; }
	if (abs(p.x) < 2.44 && p.y > 0.0 && p.y < 5.8) { col = mix(col, purple, 0.86); rough = 0.28; }
	if (length(p - vec2(0.0, 14.3)) < 1.8) { col = mix(col, purple, 0.7); }

	float L = 0.0;
	L = max(L, ln(abs(p.x) - 7.5, 0.05) * step(-0.03, p.y) * step(p.y, 14.33));
	L = max(L, ln(p.y, 0.05) * step(abs(p.x), 7.53));
	L = max(L, ln(p.y - 14.3, 0.05) * step(abs(p.x), 7.53));
	L = max(L, ln(abs(p.x) - 2.44, 0.05) * step(0.0, p.y) * step(p.y, 5.8));
	L = max(L, ln(p.y - 5.8, 0.05) * step(abs(p.x), 2.46));
	float fc = length(p - vec2(0.0, 5.8));
	L = max(L, ln(fc - 1.8, 0.05) * step(5.8, p.y));
	L = max(L, ln(fc - 1.8, 0.05) * step(p.y, 5.8) * step(0.5, fract(atan(p.y - 5.8, p.x) * 3.0)));
	float r3 = length(p - vec2(0.0, 1.575));
	L = max(L, ln(r3 - 6.75, 0.05) * step(2.99, p.y));
	L = max(L, ln(abs(p.x) - 6.6, 0.05) * step(0.0, p.y) * step(p.y, 2.99));
	L = max(L, ln(r3 - 1.25, 0.05) * step(1.575, p.y));
	L = max(L, ln(length(p - vec2(0.0, 14.3)) - 1.8, 0.05));
	L = max(L, ln(length(p - vec2(0.0, 14.3)) - 0.6, 0.05));
	vec3 linec = mix(vec3(0.92, 0.90, 0.86), vec3(1.0, 0.55, 0.2), heat);
	col = mix(col, linec, L);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.65;
	EMISSION = linec * L * heat * 0.6;
}
