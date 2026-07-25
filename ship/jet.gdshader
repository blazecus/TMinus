shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 grid = vec2(8.0, 24.0);
uniform float nozzle_width = 2.0;
uniform float scroll_speed = 90.0;
uniform vec4 core_color : source_color = vec4(0.98, 0.99, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.85, 0.9, 0.95, 1.0);
uniform vec4 edge_color : source_color = vec4(0.62, 0.7, 0.78, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	if (intensity <= 0.01) {
		discard;
	}
	vec2 cell = floor(UV * grid) / grid;
	float t = cell.y / intensity;
	if (t > 1.0) {
		discard;
	}
	float half_w = mix(0.5 * nozzle_width / grid.x, 0.5, t);
	float d = abs(cell.x - 0.5) / half_w;
	if (d > 1.0) {
		discard;
	}
	float n = noise(vec2(cell.x * 12.0, cell.y * 5.0 - TIME * scroll_speed));
	float v = (1.0 - d * 0.7) * (0.35 + 1.1 * n);
	if (v < 0.3 + 0.75 * t * t) {
		discard;
	}
	vec3 col = edge_color.rgb;
	float heat = v + (1.0 - t) * 0.3;
	if (heat > 0.7) {
		col = core_color.rgb;
	} else if (heat > 0.42) {
		col = mid_color.rgb;
	}
	COLOR = vec4(col, 1.0);
}
