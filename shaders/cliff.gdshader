shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Storybook cliff: frosted grass cap that "drips" over the rim, vertical crack
// streaks down the rock. Meshes from dream_island.gd encode
//   UV.x = arc length around the column (m), UV.y = depth below the top (m),
// with top caps using UV.y = -1 (always grass).

uniform vec3 grass_color : source_color = vec3(0.74, 0.4, 0.84);
uniform vec3 grass_light : source_color = vec3(0.86, 0.56, 0.94);
uniform vec3 rock_color : source_color = vec3(0.35, 0.27, 0.4);
uniform vec3 rock_dark : source_color = vec3(0.17, 0.12, 0.22);
uniform float drip = 0.45;
uniform float streak_density = 0.8;

varying vec3 wpos;

float hash1(float n) { return fract(sin(n) * 43758.5453); }
float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}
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
	float arc = UV.x;
	float depth = UV.y;
	float edge = drip * (0.5 + 0.9 * vnoise(arc * 1.1 + 3.0)) + 0.2 * vnoise(arc * 5.3);
	vec3 col;
	if (depth < edge) {
		float n = vnoise2(wpos.xz * 0.3) * 0.6 + vnoise2(wpos.xz * 1.1) * 0.4;
		col = mix(grass_color, grass_light, smoothstep(0.3, 0.85, n));
		float rim = smoothstep(edge - 0.14, edge, depth) * step(0.0, depth);
		col = mix(col, grass_color * 0.7, rim);
	} else {
		float band = vnoise(arc * 0.9) * 0.5 + vnoise(arc * 2.7) * 0.5;
		col = rock_color * (0.82 + 0.32 * band);
		float x = arc * streak_density;
		float cell = floor(x);
		float wob = x + 0.1 * sin(depth * 1.7 + cell * 3.1);
		float line = 1.0 - smoothstep(0.015, 0.055, abs(fract(wob) - 0.5));
		float start = edge + hash1(cell) * 1.4;
		float len = 1.2 + hash1(cell + 7.0) * 5.5;
		line *= step(start, depth) * step(depth, start + len);
		col = mix(col, rock_dark, line * 0.85);
		// soft shadow tucked under the grass lip, and a darker underbelly
		col *= mix(0.62, 1.0, smoothstep(edge, edge + 0.6, depth));
		col *= mix(1.0, 0.62, smoothstep(2.0, 11.0, depth));
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
