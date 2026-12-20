shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

uniform float clock;
uniform float intensity;
uniform vec3 tint;
varying float strength;

void vertex() {
	float seed = INSTANCE_CUSTOM.r;
	float travel = fract(INSTANCE_CUSTOM.g + clock*(0.004+seed*0.005));
	float phase = seed*63.0;
	float flutter = sin(clock*0.72+phase);
	// The camera faces down -Z. World-space drift is independent of sprite size.
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world.x += (travel-0.5)*37.0 + flutter*0.29;
	world.y += sin(clock*0.47+phase)*0.37+sin(clock*0.92+phase*2.7)*0.13;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.0);
	strength = (0.53+0.25*flutter+0.21*sin(clock*1.4+phase*1.9))*intensity;
}
void fragment() {
	float d = length(UV-0.5)*2.0;
	ALBEDO = tint;
	ALPHA = strength*(0.71*(1.0-smoothstep(0.04,0.39,d))+0.29*(1.0-smoothstep(0.09,1.0,d)));
}
