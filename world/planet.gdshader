shader_type canvas_item;

uniform vec4 surface_color : source_color = vec4(0.33, 0.55, 0.29, 1.0);
uniform vec4 core_color : source_color = vec4(0.16, 0.2, 0.17, 1.0);
uniform float world_size = 160000.0;
uniform float pixel_size : hint_range(1.0, 64.0) = 4.0;
uniform float noise_strength : hint_range(0.0, 0.2) = 0.035;
uniform float region_scale : hint_range(1.0, 64.0) = 16.0;
uniform float detail_scale : hint_range(1.0, 32.0) = 4.0;
uniform sampler2D damage_mask : hint_default_white;
uniform float crater_strength : hint_range(0.0, 1.0) = 0.0;
uniform float crater_count : hint_range(1.0, 40.0) = 10.0;
uniform bool hard_edge = false;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec2 grad_dir(vec2 p) {
	float angle = hash(p) * 6.2831853;
	return vec2(cos(angle), sin(angle));
}

float gradient_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = dot(grad_dir(i), f);
	float b = dot(grad_dir(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad_dir(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad_dir(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float fbm(vec2 p) {
	float total = 0.0;
	float amp = 0.5;
	float freq = 1.0;
	for (int i = 0; i < 3; i++) {
		float angle = float(i) * 0.7;
		mat2 rot = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		total += gradient_noise(rot * p * freq + float(i) * 17.3) * amp;
		amp *= 0.5;
		freq *= 2.03;
	}
	return total;
}

float craters(vec2 pixel_uv) {
	float result = 0.0;
	for (int octave = 0; octave < 3; octave++) {
		float scale = crater_count * pow(1.8, float(octave));
		vec2 gp = pixel_uv * scale;
		vec2 base_cell = floor(gp);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 neighbor = base_cell + vec2(float(x), float(y));
				vec2 seed = neighbor + float(octave) * 91.7;
				vec2 center = neighbor + hash2(seed * 3.1);
				float exists = step(0.72, hash(seed * 7.7));
				float radius = mix(0.2, 0.42, hash(seed * 9.3 + 5.0));
				float dist = length(gp - center) / radius;
				float bowl = -step(dist, 0.7);
				float rim = step(0.7, dist) * step(dist, 0.95);
				result += exists * (bowl * 0.6 + rim * 0.35) / pow(1.4, float(octave));
			}
		}
	}
	return result;
}

void fragment() {
	vec2 pixel_uv = floor(UV * world_size / pixel_size) * pixel_size / world_size;

	vec2 edge_uv = hard_edge ? pixel_uv : UV;
	vec2 p = edge_uv * 2.0 - 1.0;
	float d = length(p);
	float alpha;
	if (hard_edge) {
		alpha = step(d, 1.0);
	} else {
		float aa = fwidth(d);
		alpha = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
	}
	alpha *= texture(damage_mask, UV).a;
	float depth = smoothstep(1.0, 0.0, d);
	vec3 col = mix(surface_color.rgb, core_color.rgb, depth);

	float fine = fbm(pixel_uv * world_size / pixel_size / detail_scale) - 0.5;
	float coarse = fbm(pixel_uv * world_size / (pixel_size * region_scale)) - 0.5;
	col += fine * noise_strength * 3.0 + coarse * noise_strength * 4.0;

	if (crater_strength > 0.0) {
		col += craters(pixel_uv) * crater_strength;
	}

	COLOR = vec4(col, alpha);
}
