shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.035,0.055,0.10);
	ALPHA = 0.64 * (1.0 - smoothstep(0.35,1.0,dot(p*p,p*p)));
}
