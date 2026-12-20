shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
// Billboarded crescent moon with a soft halo, hung far away in the sky.

uniform vec3 moon_col : source_color = vec3(1.0, 0.88, 0.6);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r0 = 0.5;
	float outer = length(p);
	float inner = length(p - vec2(0.27, 0.17));
	float moon = smoothstep(r0, r0 - 0.015, outer) * smoothstep(r0 * 0.86 - 0.015, r0 * 0.86, inner);
	float halo = exp(-max(outer - r0 * 0.7, 0.0) * 5.0) * 0.32 * smoothstep(1.0, 0.6, outer);
	ALBEDO = moon_col * (moon * 1.8 + halo);
	ALPHA = clamp(moon + halo, 0.0, 1.0);
}
