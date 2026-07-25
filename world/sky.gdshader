shader_type canvas_item;

uniform float altitude = 0.0;
uniform float space_altitude = 5000.0;
uniform vec4 sky_color : source_color = vec4(0.45, 0.68, 0.9, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.72, 0.83, 0.92, 1.0);
uniform vec4 space_color : source_color = vec4(0.01, 0.01, 0.03, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float base = clamp(altitude / space_altitude, 0.0, 1.0);
	float t = clamp(base + (1.0 - UV.y) * 0.25, 0.0, 1.0);
	vec3 atmosphere = mix(horizon_color.rgb, sky_color.rgb, 1.0 - UV.y);
	vec3 col = mix(atmosphere, space_color.rgb, t);
	float star = step(0.9992, hash(floor(FRAGCOORD.xy / 2.0))) * smoothstep(0.6, 1.0, t);
	col += vec3(star);
	COLOR = vec4(col, 1.0);
}
