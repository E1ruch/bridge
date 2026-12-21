shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec2 reflection;
uniform bool detailed;
uniform float glow;
uniform float clock;
uniform float daylight;
uniform float storm;
uniform float rise;
uniform vec2 boat;
uniform float turn;
uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	// Keep the distant town above the waterline in the compressed valley perspective.
	VERTEX.y -= rise * (1.0 - smoothstep(-24.0, -13.0, world.y));
}

void fragment() {
	vec2 p = world;
	// Broad, slow ripples stay readable at a grazing camera angle.
	vec2 uv = p * vec2(0.054,0.125);
	float a = texture(flow_map,uv + vec2(0.008,-0.016)*clock).r;
	float b = texture(flow_map,uv*1.76 + vec2(-0.006,-0.012)*clock).r;
	float waves = a*0.68 + b*0.32;
	float far_bank = 1.0-smoothstep(-23.0,4.0,p.y);
	float bank = smoothstep(8.5,14.4,abs(p.x)+1.4*(a-0.5));
	float light = smoothstep(0.54,0.78,waves);
	vec3 water = mix(vec3(0.14,0.445,0.52),vec3(0.31,0.64,0.65),0.38+0.38*bank+0.24*far_bank);
	water += (waves-0.5)*0.115 + light*0.049;
	water = mix(water,vec3(0.46,0.68,0.70),far_bank*0.43);
	// A soft projected band under the span, independent of shadow-map resolution.
	float shade = 1.0-smoothstep(0.8,3.3,abs(p.y+4.0+0.5*(a-0.5)));
	water *= 1.0-0.16*shade-0.09*bank;
	float ripple = (waves-0.5)*7.5;
	float path = 1.0-smoothstep(0.6,6.4,abs(p.x-reflection.x+ripple));
	water = mix(vec3(0.058,0.155,0.25)+0.4*water,water,daylight);
	water = mix(water,vec3(0.81,0.56,0.43),glow*(0.13+path*(0.19+light*0.5)));
	if (detailed) {
		// Broken bands of light stretch across the ripples at a grazing angle.
		float fine = texture(flow_map,p*vec2(0.093,0.46)+vec2(-0.027,0.043)*clock).r;
		float sparkle = smoothstep(0.60,0.79,fine+0.38*(b-0.5));
		float moon = 1.0-smoothstep(0.15,3.4,abs(p.x-reflection.y+ripple));
		float night = 1.0-daylight;
		vec3 gold = mix(vec3(0.88,0.99,0.94),vec3(1.0,0.72,0.33),glow);
		water += (1.0-storm)*(
			gold*daylight*(0.035*path+sparkle*(0.09+0.37*path)) +
			vec3(0.58,0.79,1.0)*night*moon*(0.095+sparkle*0.47));
		// Reflectors on the far rail are spaced one road section apart.
		float pin = abs(fract((p.x+(fine-0.5)*2.1)/3.75)-0.5);
		float streak = (1.0-smoothstep(0.01,0.12,pin))*smoothstep(-14.0,-2.0,p.y)
			*(1.0-smoothstep(2.0,11.0,p.y))*(1.0-bank);
		water += vec3(1.0,0.62,0.25)*night*streak*(0.045+sparkle*0.48);
	}
	water = mix(water,vec3(0.21,0.32,0.40),storm*0.37);
	vec2 axes = vec2(7.8,5.25);
	vec2 tangent = normalize(vec2(axes.x*cos(turn),-axes.y*sin(turn)));
	vec2 d = p-boat;
	vec2 q = vec2(dot(d,vec2(tangent.y,-tangent.x)),dot(d,tangent));
	// Evaluate the wake in the same elliptical coordinates as the boat.
	vec2 radial = (p+vec2(0.0,7.9))/axes;
	float behind = dot(radial,vec2(-cos(turn),sin(turn)));
	float along = dot(radial,vec2(sin(turn),cos(turn)));
	float trail = max(0.0,behind*6.5);
	float wake = abs(length(radial)-1.0)*6.5-0.37-0.22*trail-(b-0.5)*0.38;
	float foam = 1.0-smoothstep(0.02,0.25+trail*0.04,abs(wake));
	foam += 0.21*(1.0-smoothstep(0.0,0.36,abs(wake+0.56)));
	foam *= smoothstep(-0.06,0.08,behind)*smoothstep(0.54,0.9,along)*(1.0-smoothstep(0.6,6.2,trail));
	water *= 1.0-0.36*(1.0-smoothstep(0.28,1.0,length(q*vec2(1.0,0.54))));
	ALBEDO = mix(water,vec3(0.83,0.93,0.9),foam*(0.3+daylight*0.47));
}
