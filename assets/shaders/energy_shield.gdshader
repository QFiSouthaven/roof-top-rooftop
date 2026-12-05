shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 shield_color : source_color = vec4(0.25, 0.72, 1.0, 0.35);
uniform float pulse_speed = 3.0;

void fragment() {
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float pulse = 0.75 + 0.25 * sin(TIME * pulse_speed);
	ALBEDO = shield_color.rgb;
	ALPHA = clamp(fresnel * shield_color.a * pulse * 1.8, 0.0, 0.85);
}
