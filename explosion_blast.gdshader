shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float pixel_size : hint_range(1.0, 200.0) = 1.0;
uniform vec2 rect_world_size = vec2(6000.0, 6000.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.7, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.6, 0.1, 1.0);
uniform vec4 mid_color : source_color = vec4(0.9, 0.2, 0.05, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.15, 0.13, 0.12, 1.0);

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453123);
}

void fragment() {
	vec2 uv_pixel_size = pixel_size / max(rect_world_size, vec2(0.001));
	vec2 cell = floor(UV / uv_pixel_size) * uv_pixel_size;
	vec2 p = (cell + uv_pixel_size * 0.5) - vec2(0.5);
	float d = length(p) * 2.0;

	float expand = sqrt(progress);
	float blast_radius = mix(0.55, 0.75, expand);
	float ring_width = mix(0.2, 0.1, expand);

	float jitter = (hash1(cell * 37.0) - 0.5) * 0.08;
	float rd = d - jitter;

	float inside = 1.0 - smoothstep(blast_radius - ring_width, blast_radius, rd);

	float heat = clamp(1.0 - rd / max(blast_radius, 0.001), 0.0, 1.0);
	vec3 col;
	if (heat > 0.75) {
		col = mix(hot_color.rgb, core_color.rgb, (heat - 0.75) / 0.25);
	} else if (heat > 0.4) {
		col = mix(mid_color.rgb, hot_color.rgb, (heat - 0.4) / 0.35);
	} else {
		col = mix(smoke_color.rgb, mid_color.rgb, heat / 0.4);
	}

	float fade_progress = smoothstep(0.5, 1.0, progress);
	float fade_edge = blast_radius * fade_progress;
	float fade_out = smoothstep(fade_edge - ring_width, fade_edge, rd);
	float overall_fade = 1.0 - smoothstep(0.9, 1.0, progress);
	float alpha = inside * fade_out * overall_fade;

	COLOR = vec4(col, alpha);
}
