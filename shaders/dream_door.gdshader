shader_type spatial;
render_mode unshaded, cull_disabled;
// The orange spiral Dream Door face (rounded-top slab). Size in metres is
// passed in so the silhouette and the spiral stay round.

uniform vec2 size = vec2(1.8, 3.0);
uniform float open_amt : hint_range(0.0, 1.0) = 0.0;
uniform float spin = 0.0;
uniform vec3 wood : source_color = vec3(0.45, 0.25, 0.12);
uniform vec3 face : source_color = vec3(1.0, 0.56, 0.16);
uniform vec3 face_light : source_color = vec3(1.0, 0.78, 0.5);
uniform vec3 swirl : source_color = vec3(0.86, 0.34, 0.08);

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (0.5 - UV.y) * size.y);
	float hw = size.x * 0.5;
	vec2 c = vec2(0.0, size.y * 0.5 - hw);
	float d;
	if (p.y < c.y) {
		d = min(hw - abs(p.x), p.y + size.y * 0.5);
	} else {
		d = hw - length(p - c);
	}
	if (d < 0.0) {
		discard;
	}
	vec3 col;
	if (d < 0.13) {
		col = wood * (0.8 + 0.4 * smoothstep(0.0, 0.13, d));
	} else {
		vec2 sc = vec2(0.0, size.y * 0.08);
		vec2 q = p - sc;
		float r = length(q);
		float a = atan(q.y, q.x);
		col = mix(face, face_light, smoothstep(0.9, 0.0, r));
		float s = fract(a / 6.2831853 - r * 1.9 + spin);
		float line = 1.0 - smoothstep(0.06, 0.12, abs(s - 0.5));
		line *= smoothstep(0.85, 0.7, r);
		vec3 sw = mix(swirl, vec3(1.0, 0.6, 0.95), open_amt);
		col = mix(col, sw, line);
		// glowing heart once open
		col += vec3(1.0, 0.75, 0.9) * open_amt * (0.9 * exp(-r * 3.0) + 0.6 * line);
		// inner bevel shadow
		col *= mix(0.72, 1.0, smoothstep(0.13, 0.26, d));
	}
	ALBEDO = col;
}
