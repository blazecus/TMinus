shader_type canvas_item;

uniform float pixels_size : hint_range(0.1, 8.0) = 0.25;
uniform vec4 surface_color : source_color = vec4(0.42, 0.38, 0.34, 1.0);
uniform vec4 core_color : source_color = vec4(0.18, 0.16, 0.14, 1.0);

const float SIDES = 6.0;

varying float world_scale;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453123);
}

float chunk_radius(float angle, float chunk_seed) {
	float t = angle / TAU * SIDES;
	float i = floor(t);
	float f = fract(t);
	float r0 = hash1(vec2(mod(i, SIDES), chunk_seed));
	float r1 = hash1(vec2(mod(i + 1.0, SIDES), chunk_seed));
	return mix(r0, r1, f);
}

void vertex() {
	world_scale = length(MODEL_MATRIX[0].xy);
}

void fragment() {
	float stable_scale = round(world_scale * 256.0) / 256.0;
	float seed = hash1(vec2(stable_scale, stable_scale * 7.0));

	float pixels_across = max(world_scale / pixels_size, 6.0);
	vec2 cell_index = floor(UV * pixels_across);
	vec2 snapped_uv = (cell_index + 0.5) / pixels_across;

	vec2 p = snapped_uv - vec2(0.5);
	float angle = atan(p.y, p.x) + PI;
	float radius = mix(0.1, 0.5, chunk_radius(angle, seed));
	float alpha = step(length(p), radius);

	float color_t = hash1(vec2(seed * 12.9, seed * 78.2));
	vec3 col = mix(core_color.rgb, surface_color.rgb, color_t);

	COLOR = vec4(col, alpha > 0.2 ? 1.0 : 0.0);
}
