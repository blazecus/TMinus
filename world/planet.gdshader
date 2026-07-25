shader_type canvas_item;

uniform vec4 surface_color : source_color = vec4(0.33, 0.55, 0.29, 1.0);
uniform vec4 core_color : source_color = vec4(0.16, 0.2, 0.17, 1.0);
uniform float world_size = 160000.0;
uniform float pixel_size : hint_range(1.0, 64.0) = 4.0;
uniform float noise_strength : hint_range(0.0, 0.2) = 0.035;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float aa = fwidth(d);
	float alpha = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
	float depth = smoothstep(1.0, 0.0, d);
	vec3 col = mix(surface_color.rgb, core_color.rgb, depth);
	vec2 cell = mod(floor(UV * world_size / pixel_size), 1024.0);
	col += (hash(cell) - 0.5) * noise_strength;
	COLOR = vec4(col, alpha);
}
