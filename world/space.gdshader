shader_type canvas_item;

// (https://www.shadertoy.com/view/Md2SR3)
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

void vertex() {
	//
}

const float cell_size = 0.007;

void fragment() {
	vec2 cell = UV - mod(UV, cell_size);
	vec2 local = mod(UV, cell_size) / cell_size;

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
	vec3 star_color = vec3(star * hash1(cell.x + cell.y), star * hash1(cell.x * cell.y), star * hash1(cell.x * cell.x));
	COLOR = vec4(max(COLOR.rgb, star_color), 1.0);
}