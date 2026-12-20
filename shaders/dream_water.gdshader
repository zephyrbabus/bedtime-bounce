shader_type spatial;
// Cartoon dream lake: soft sky-blue with drifting squiggle wave strokes.

uniform vec3 shallow : source_color = vec3(0.72, 0.9, 1.0);
uniform vec3 deep : source_color = vec3(0.5, 0.76, 0.98);
uniform vec3 line_col : source_color = vec3(0.36, 0.58, 0.9);

varying vec3 wpos;

float hash1(float n) { return fract(sin(n) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = vnoise2(p * 0.12 + TIME * 0.04) * 0.7 + vnoise2(p * 0.4 - TIME * 0.06) * 0.3;
	vec3 col = mix(deep, shallow, n);
	// rows of short wavy strokes, each row drifting at its own pace
	vec2 q = p * vec2(0.45, 0.55);
	float row = floor(q.y);
	float drift = TIME * (0.15 + 0.2 * hash1(row + 3.0));
	float shift = hash1(row) * 17.0 + drift;
	float wave = sin((q.x + shift) * 4.0) * 0.09;
	float d = abs(fract(q.y + wave) - 0.5);
	float dash = smoothstep(0.55, 0.62, vnoise2(vec2((q.x + shift) * 0.7, row * 3.1)));
	float stroke = (1.0 - smoothstep(0.025, 0.06, d)) * dash;
	col = mix(col, line_col, stroke * 0.75);
	ALBEDO = col;
	ROUGHNESS = 0.2;
	SPECULAR = 0.6;
	EMISSION = col * 0.22;
}
