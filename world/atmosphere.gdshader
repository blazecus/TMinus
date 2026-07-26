shader_type canvas_item;

// Renders the sky/cloud layer as an actual world-space object centered on the
// planet, sized to `extent`. Each pixel's "altitude" is computed directly from
// its real distance to the planet center (via UV * extent), so the gradient and
// clouds are stable properties of world position rather than faked from the
// camera's screen-space view.
uniform float planet_radius = 80000.0;
uniform float atmosphere_height = 25000.0;
uniform float extent = 220000.0;
uniform vec4 sky_color : source_color = vec4(0.55, 0.78, 0.95, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.05, 0.2, 0.55, 1.0);
uniform vec4 space_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.98, 0.99, 1.0, 1.0);
uniform float cloud_scale = 0.00018;
uniform float cloud_speed = 130.0;
uniform float cloud_coverage = 0.35;
uniform float cloud_opacity = 0.85;
uniform float cloud_band_start : hint_range(0.0, 1.0) = 0.2;
uniform float cloud_band_end : hint_range(0.0, 1.0) = 0.6;
uniform float cloud_fade_width : hint_range(0.01, 0.5) = 0.15;

float cloudHash(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 cloudGradDir(vec2 p) {
	float angle = cloudHash(p) * 6.2831853;
	return vec2(cos(angle), sin(angle));
}

float cloudGradientNoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = dot(cloudGradDir(i), f);
	float b = dot(cloudGradDir(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(cloudGradDir(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(cloudGradDir(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float cloudFbm(vec2 p) {
	float total = 0.0;
	float amp = 0.5;
	float freq = 1.0;
	for (int i = 0; i < 4; i++) {
		float angle = float(i) * 0.7;
		mat2 rot = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		total += cloudGradientNoise(rot * p * freq + float(i) * 17.3) * amp;
		amp *= 0.5;
		freq *= 2.03;
	}
	return total;
}

void fragment() {
	vec2 local = (UV - vec2(0.5)) * extent;
	float dist = length(local);
	float altitude = dist - planet_radius;
	float base = clamp(altitude / atmosphere_height, 0.0, 1.0);

	vec3 atmosphere = mix(horizon_color.rgb, sky_color.rgb, smoothstep(0.0, 0.3, base));
	vec3 col = mix(atmosphere, space_color.rgb, base);

	float cloud_fade = smoothstep(cloud_band_start, cloud_band_start + cloud_fade_width, base)
			* (1.0 - smoothstep(cloud_band_end - cloud_fade_width, cloud_band_end, base));
	vec2 cloud_uv = local * cloud_scale + vec2(TIME * cloud_speed * cloud_scale, 0.0);
	float clouds = cloudFbm(cloud_uv);
	float cloud_mask = smoothstep(cloud_coverage, cloud_coverage + 0.15, clouds);
	col = mix(col, cloud_color.rgb, cloud_mask * cloud_fade * cloud_opacity);

	float alpha = 1.0 - smoothstep(0.85, 1.0, base);
	COLOR = vec4(col, alpha);
}
