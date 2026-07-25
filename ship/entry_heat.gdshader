shader_type canvas_item;

uniform sampler2D ship_mask : filter_nearest;
uniform vec2 tex_size = vec2(128.0, 192.0);
uniform vec2 wind_dir = vec2(0.0, -1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.85, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.55, 0.1, 1.0);
uniform vec4 edge_color : source_color = vec4(0.85, 0.2, 0.05, 1.0);

const int MAX_DEPTH = 5;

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

float sample_solid(vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(ship_mask, uv).a;
}

void fragment() {
	if (intensity <= 0.02) {
		discard;
	}
	vec2 cell = (floor(UV * tex_size) + 0.5) / tex_size;
	float here = sample_solid(cell);
	vec2 step_uv = wind_dir / tex_size;
	float n = noise(vec2(dot(cell * tex_size, vec2(-wind_dir.y, wind_dir.x)) * 0.7,
			dot(cell * tex_size, wind_dir) * 0.15 - TIME * 35.0));
	float v = 0.0;
	if (here > 0.5) {
		float open = 0.0;
		float weight = 0.0;
		for (int i = 1; i <= MAX_DEPTH; i++) {
			float w = 1.0 - float(i - 1) / float(MAX_DEPTH);
			open += w * (1.0 - step(0.5, sample_solid(cell + step_uv * float(i))));
			weight += w;
		}
		open /= weight;
		v = open * intensity * (0.5 + 0.8 * n);
	} else {
		float depth = 0.0;
		for (int i = 1; i <= MAX_DEPTH; i++) {
			if (sample_solid(cell - step_uv * float(i)) > 0.5) {
				depth = 1.0 - float(i - 1) / float(MAX_DEPTH);
				break;
			}
		}
		if (depth > 0.0) {
			v = intensity * (0.35 + 0.75 * n) * depth;
		}
	}
	if (v < 0.3) {
		discard;
	}
	vec3 col = edge_color.rgb;
	if (v > 0.62) {
		col = core_color.rgb;
	} else if (v > 0.45) {
		col = mid_color.rgb;
	}
	COLOR = vec4(col, 1.0);
}
