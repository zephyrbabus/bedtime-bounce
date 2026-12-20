shader_type spatial;
// Dreamy striped wallpaper with a staggered diamond motif.
// World-space mapped so every wall chunk lines up seamlessly.

uniform vec3 base_col : source_color = vec3(0.2, 0.22, 0.45);
uniform vec3 stripe_col : source_color = vec3(0.245, 0.265, 0.535);
uniform vec3 motif_col : source_color = vec3(0.46, 0.42, 0.78);
uniform float stripe_w = 1.6;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float u = abs(wnrm.z) > abs(wnrm.x) ? wpos.x : wpos.z;
	float v = wpos.y;
	// soft-edged vertical stripes
	float s = abs(fract(u / stripe_w) - 0.5);
	float stripe = smoothstep(0.17, 0.2, s);
	vec3 c = mix(stripe_col, base_col, stripe);
	// thin pinstripe at stripe edges for a printed-paper feel
	c = mix(c, motif_col * 0.7, (1.0 - smoothstep(0.0, 0.012, abs(s - 0.185))) * 0.5);
	// staggered little diamonds down the centre of each wide stripe
	vec2 g = vec2(u / stripe_w, v / stripe_w);
	vec2 cell = vec2(fract(g.x) - 0.5, fract(g.y + 0.5 * mod(floor(g.x), 2.0)) - 0.5);
	float d = abs(cell.x) * 1.4 + abs(cell.y);
	float motif = 1.0 - smoothstep(0.07, 0.095, d);
	c = mix(c, motif_col, motif * 0.75);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
