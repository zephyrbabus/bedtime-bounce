shader_type canvas_item;
// Soft dreamy backdrop: blurred, tinted copy of the screen behind modal cards.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur : hint_range(0.0, 6.0) = 2.6;
uniform vec4 tint : source_color = vec4(0.08, 0.05, 0.22, 0.55);

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, blur).rgb;
	// gentle radial vignette so the card in the middle pops
	float v = smoothstep(0.25, 0.95, distance(SCREEN_UV, vec2(0.5)));
	c = mix(c, tint.rgb, clamp(tint.a + v * 0.35, 0.0, 1.0));
	COLOR = vec4(c, COLOR.a);
}
