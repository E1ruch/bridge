shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform float headlights;
void fragment() {
	vec2 p = abs(UV * vec2(4.0,2.0) - 1.0);
	ALBEDO = vec3(0.035,0.055,0.10);
	ALPHA = 0.64 * (1.0 - smoothstep(0.35,1.0,dot(p*p,p*p)));
	float ahead = (UV.x-0.5)*2.0;
	if (ahead>0.0) {
		float beam = 1.0-smoothstep(0.24,0.65+0.38*ahead,p.y);
		ALBEDO = vec3(1.0,0.83,0.47);
		ALPHA = headlights * beam * 0.53 * smoothstep(0.0,0.07,ahead) * (1.0-smoothstep(0.0,0.95,ahead));
	}
}
