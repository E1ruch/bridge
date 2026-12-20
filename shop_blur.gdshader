shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec3 valley = textureLod(scene, SCREEN_UV, 2.15).rgb;
	COLOR = vec4(mix(valley, vec3(0.035, 0.075, 0.155), 0.36), COLOR.a);
}
