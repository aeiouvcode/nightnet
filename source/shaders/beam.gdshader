shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint = vec3(1.0, 0.86, 0.66);
uniform float strength = 0.07;
void fragment() {
	float f = pow(abs(dot(NORMAL, VIEW)), 2.0);
	float fall = mix(1.0, 0.25, UV.y);
	ALBEDO = tint * strength * f * fall;
}
