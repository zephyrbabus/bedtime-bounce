shader_type sky;

uniform vec3 top_color : source_color = vec3(0.04, 0.03, 0.16);
uniform vec3 mid_color : source_color = vec3(0.2, 0.13, 0.42);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.42, 0.72);
uniform vec3 bottom_color : source_color = vec3(0.22, 0.16, 0.42);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float stars(vec3 dir, float scale, float t) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	vec3 f = fract(p) - 0.5;
	float h = hash(cell);
	if (h < 0.93) return 0.0;
	vec3 off = vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1)) - 0.5;
	float d = length(f - off * 0.6);
	float tw = 0.6 + 0.4 * sin(t * (1.0 + h * 3.0) + h * 40.0);
	return smoothstep(0.08, 0.0, d) * tw;
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	vec3 col;
	if (y > 0.0) {
		col = mix(horizon_color, mid_color, smoothstep(0.0, 0.25, y));
		col = mix(col, top_color, smoothstep(0.25, 0.9, y));
	} else {
		col = mix(horizon_color, bottom_color, smoothstep(0.0, -0.4, y));
	}
	float neb = noise(d * 3.0) * 0.6 + noise(d * 7.0) * 0.4;
	col += vec3(0.35, 0.18, 0.5) * smoothstep(0.55, 0.85, neb) * 0.35 * smoothstep(-0.1, 0.3, y);
	float t = TIME;
	float s = stars(d, 90.0, t) + stars(d, 160.0, t) * 0.7;
	col += vec3(1.0, 0.95, 0.85) * s * 2.5 * smoothstep(-0.05, 0.15, y);
	COLOR = col;
}
