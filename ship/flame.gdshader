shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 grid = vec2(16.0, 48.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.7, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform vec4 edge_color : source_color = vec4(0.9, 0.25, 0.05, 1.0);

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
	float flicker_speed = 15.0 + 40.0 * intensity;
	float n = noise(vec2(cell.x * 6.0, cell.y * 10.0 - TIME * flicker_speed));
	float half_w = mix(0.45, 0.06, t);
	float d = abs(cell.x - 0.5) / half_w;
	float base = (1.0 - t) * (1.0 - d);
	float v = base * (0.55 + 0.9 * n);
	if (v < 0.1) {
		discard;
	}
	float heat = v + (1.0 - t) * 0.35;
	vec3 col = edge_color.rgb;
	if (heat > 0.75) {
		col = core_color.rgb;
	} else if (heat > 0.45) {
		col = mid_color.rgb;
	}
	COLOR = vec4(col, 1.0);
}
