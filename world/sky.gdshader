shader_type canvas_item;

uniform float altitude = 0.0;
uniform float space_altitude = 5000.0;
uniform vec2 away_from_planet = vec2(0.0, -1.0);
uniform vec4 sky_color : source_color = vec4(0.45, 0.68, 0.9, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.72, 0.83, 0.92, 1.0);
uniform vec4 space_color : source_color = vec4(0.01, 0.01, 0.03, 1.0);

const float cell_size = 0.007;

float noise2d( in vec2 x, in float seed) {
    float xhash = cos( x.x * 37.0 + seed);
    float yhash = cos( x.y * 57.0 - seed);
    return fract( 415.92653 * ( xhash + yhash ) );
}

float hash1(float n) {
	return fract(sin(n) * 43758.5453123);
}

float valueNoise1D(float t) {
	float i = floor(t);
	float f = fract(t);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}

vec3 stars(vec2 uv) {
	vec2 cell = uv - mod(uv, cell_size);
	vec2 local = mod(uv, cell_size) / cell_size;

	float cell_seed = noise2d(cell, 3.7) * 1000.0;
	float raw = valueNoise1D(TIME * 0.04 + cell_seed);
	float exists = smoothstep(0.97, 1.0, raw);

	float size_hash = noise2d(cell, 91.7);
	float radius = mix(0.4, 1.0, size_hash);

	vec2 p = local - vec2(0.5);
	float p_len = radius * 2.2;
	float p_width = radius * 0.12;

	float core = 1.0 - smoothstep(radius * 0.25, radius * 0.5, length(p));
	float horiz = max(0.0, 1.0 - abs(p.y) / p_width) * max(0.0, 1.0 - abs(p.x) / p_len);
	float vert = max(0.0, 1.0 - abs(p.x) / p_width) * max(0.0, 1.0 - abs(p.y) / p_len);
	float dot_shape = max(core, max(horiz, vert));

	float star = exists * dot_shape * 0.5;
	return vec3(star * hash1(cell.x + cell.y), star * hash1(cell.x * cell.y), star * hash1(cell.x * cell.x));
}

void fragment() {
	float base = clamp(altitude / space_altitude, 0.0, 1.0);
	vec2 centered = UV - vec2(0.5);
	// how far this pixel sits along the camera->planet axis, accounting for
	// camera rotation: 0 = toward the planet (horizon), 1 = away (space)
	float axis = clamp(dot(centered, away_from_planet) + 0.5, 0.0, 1.0);
	float t = clamp(base + axis * 0.5, 0.0, 1.0);

	vec3 atmosphere = mix(horizon_color.rgb, sky_color.rgb, axis);
	vec3 col = mix(atmosphere, space_color.rgb, t);

	float star_visibility = smoothstep(0.6, 1.0, t);
	col += stars(UV) * star_visibility;

	COLOR = vec4(col, 1.0);
}
