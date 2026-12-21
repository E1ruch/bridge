shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float daylight;
uniform float dusk;
uniform float storm;
uniform vec2 solar;
uniform vec2 lunar;
uniform bool detailed;

float star_field(vec2 p) {
	vec2 cell = floor(p);
	float seed = fract(sin(dot(cell,vec2(23.17,71.67))) * 9321.7);
	vec2 offset = fract(seed * vec2(87.21,43.72)) * 0.72 + 0.14;
	float radius = length(fract(p)-offset);
	return step(0.81,seed)*(1.0-smoothstep(0.018,0.09,radius))*(0.42+0.09*sin(clock*0.8+seed*74.0));
}

void fragment() {
	vec2 sky_uv = (UV - 0.5) * 2.0 + 0.5;
	vec2 p = sky_uv * vec2(1.77778,1.0);
	float low = smoothstep(-0.05,0.38,sky_uv.y);
	vec3 zenith = mix(vec3(0.035,0.069,0.19),vec3(0.37,0.62,0.77),daylight);
	vec3 horizon = mix(vec3(0.22,0.34,0.54),vec3(0.96,0.89,0.76),daylight);
	zenith = mix(zenith,vec3(0.41,0.37,0.67),dusk);
	horizon = mix(horizon,vec3(0.97,0.71,0.49),dusk);
	vec3 col = mix(zenith,horizon,low);
	float s = distance(p,solar);
	float m = distance(p,lunar);
	if (daylight<0.7) {
		col += star_field(p*32.0)*(1.0-smoothstep(0.0,0.7,daylight))*(1.0-low);
	}
	col += vec3(1.0,0.71,0.32)*0.24*exp(-s*12.0)*daylight;
	col = mix(col,vec3(1.0,0.98,0.82),smoothstep(0.14,0.6,daylight)*(1.0-smoothstep(0.034,0.037,s)));
	col += vec3(0.42,0.64,1.0)*0.32*exp(-m*15.0)*(1.0-daylight);
	float moon = (1.0-smoothstep(0.026,0.028,m))*smoothstep(0.021,0.024,distance(p,lunar+vec2(0.012,-0.009)));
	col = mix(col,vec3(0.91,0.97,1.0),moon*(1.0-daylight));
	if (detailed) {
		vec2 wind = vec2(clock*0.004,clock*0.0005);
		vec2 uv = p*vec2(0.48,1.18);
		float layer = texture(cloud_map,uv-wind).r;
		float haze = texture(cloud_map,uv*1.71-wind*0.48+0.35).r;
		float field = layer*0.78+haze*0.22+storm*0.18;
		float cover = smoothstep(0.52,0.72,field);
		vec3 cloud = mix(vec3(0.16,0.23,0.39),vec3(0.97,0.94,0.87),daylight);
		cloud = mix(cloud,vec3(1.0,0.77,0.63),dusk*0.93);
		cloud *= 0.93+0.07*smoothstep(0.59,0.73,field);
		col = mix(col,cloud,0.66*cover+0.075*smoothstep(0.55,0.71,haze));
	}
	col = mix(col,vec3(0.23,0.31,0.43)+daylight*0.21,storm*0.67);
	ALBEDO = col;
}
